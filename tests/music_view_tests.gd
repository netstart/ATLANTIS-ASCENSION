extends RefCounted
## Visão da música que sobe junto (1.42.0; MusicDirector, com autoloads): o Diretor na Sim não muda o hash da
## partida; a mistura neutra sem trechos; o silêncio antes do chefe de meio de fase começa a 1,5 s e o tema dele
## entra seco; os sons do Diretor existem; o fim da partida devolve a música ao normal.
## As regras puras ficam em tests/music_tests.gd. Chamado por tests/integration_tests.gd.

const HASH_FRAMES := 60 * 40


func run_view(_host: Node, check: Callable) -> void:
	var tables := Sim.load_tables()
	# O Diretor não anda com o relógio pausado (menu de pausa): aqui a Sim roda direto, então o relógio fica solto.
	var was_paused := GameClock.paused
	GameClock.paused = false
	_hash(check, tables)
	_neutral(check, tables)
	await _silence(_host, check, tables)
	_sounds(check)
	GameClock.paused = was_paused


## O Diretor lê a Sim a cada passo e recebe todos os eventos: o hash da partida é o mesmo sem ele.
func _hash(check: Callable, tables: Dictionary) -> void:
	var hashes: Array[String] = []
	for with_director: bool in [false, true]:
		var sim := Sim.new()
		sim.setup(Sim.load_mission(&"c1m1"), tables, &"falcon", 7)
		var director := MusicDirector.new()
		director.setup(sim)
		var bot := BotPilot.new()
		for f: int in range(HASH_FRAMES):
			sim.step(bot.decide(sim))
			var events := sim.take_events()
			if with_director:
				for ev: Dictionary in events:
					director.on_event(ev, sim)
				director.update(sim, 1.0 / 60.0)
		hashes.append(sim.state_hash())
		director.finish()
	check.call(hashes[0] == hashes[1], "Música: o Diretor não muda a partida (hash igual em %d passos)" % HASH_FRAMES)


## Missão sem ops "section" (replays antigos, Abismo): mistura neutra.
func _neutral(check: Callable, tables: Dictionary) -> void:
	var sim := Sim.new()
	sim.setup({"id": "music_test", "chapter": 1, "backdrop": "ocean", "length_s": 10.0, "music": "flow_tactical_combat",
			"events": [{"op": "end", "t": 9.0}]}, tables, &"falcon", 7)
	sim.step(SimInput.new())
	var mix := MusicDirector.mix_for(sim, MusicTheory.section_starts(sim.stage.events), 10.0)
	check.call(mix == MusicTheory.section_mix(-1, 0.0), "Música: sem trechos o Diretor deixa a trilha como mixada")


## Chefe de meio de fase a 3 s: o silêncio começa a 90 passos (1,5 s) e o tema entra seco quando ele chega.
func _silence(host: Node, check: Callable, tables: Dictionary) -> void:
	var mid := ""
	for id: StringName in tables["bosses"]:
		if String((tables["bosses"][id] as Dictionary).get("tier", "")) == "mid":
			mid = String(id)
			break
	var sim := Sim.new()
	sim.setup({"id": "music_test", "chapter": 1, "backdrop": "ocean", "length_s": 20.0, "music": "flow_tactical_combat",
			"events": [{"op": "section", "index": 1, "name_key": "x", "t": 0.0},
			{"op": "miniboss", "id": mid, "t": 3.0}, {"op": "end", "t": 19.0}]}, tables, &"falcon", 7)
	sim.player.invuln = 1000000
	AudioManager.play_music("flow_tactical_combat", 0.01)
	var director := MusicDirector.new()
	director.setup(sim)
	var started := -1
	var intro := false
	for f: int in range(240):
		sim.step(SimInput.new())
		for ev: Dictionary in sim.take_events():
			director.on_event(ev, sim)
			intro = intro or ev["type"] == &"boss_intro"
		director.update(sim, 1.0 / 60.0)
		if director.silent() and started < 0:
			started = sim.stage.frame
		if intro:
			break
	check.call(started == 180 - MusicTheory.PREBOSS_FRAMES, "Pré-chefe: silêncio no passo %d (pedido %d)"
			% [started, 180 - MusicTheory.PREBOSS_FRAMES])
	await host.get_tree().create_timer(0.3).timeout
	check.call(intro and not director.silent() and AudioManager.music_id() == Game.MID_BOSS_MUSIC
			and is_zero_approx(AudioManager.music_gain()),
			"Pré-chefe: o chefe chega, o silêncio acaba e o tema dele entra (%s)" % AudioManager.music_id())
	director.finish()
	check.call(AudioManager.music_layer().is_empty() and AudioManager.music_filter() == AudioManager.MUFFLE_OPEN_HZ
			and AudioManager.presence_floor() == 1.0, "Música: o fim da partida devolve a música ao normal")
	AudioManager.stop_music(0.01)


## Todos os sons do Diretor existem (nada cai em `missing`), para cada trilha de fase.
func _sounds(check: Callable) -> void:
	var before := AudioManager.missing.duplicate()
	var director := MusicDirector.new()
	for id: String in ["flow_tactical_combat", "fardifferent_temples", "bogart_cyber_power"]:
		AudioManager.play_music(id, 0.01)
		director.stinger()
		for chain: int in range(1, 10):
			director.kill_note(chain)
		director.pearl()
		AudioManager.set_music_layer("layer_perc_" + id, -1.0, float(MusicTheory.track(id)["offset"]), 0.01)
	var missing := AudioManager.missing.keys().filter(func(id: Variant) -> bool:
		return int(AudioManager.missing[id]) > int(before.get(id, 0)))
	AudioManager.reset_music_fx(0.01)
	AudioManager.stop_music(0.01)
	check.call(missing.is_empty(), "Música: stingers, notas, pérolas e percussão existem %s" % [missing])
