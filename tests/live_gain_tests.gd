extends RefCounted
## Ganho sentido durante a fase (1.42, plano .ai/09 Pilar F e item Q):
##   - regras (run_unit, tests/run_tests.gd): a bandeja do saque é a regra de Economy.apply_result (vitória e derrota,
##     com distritos abertos) e, no fim de uma partida do bot, o número da bandeja é o que o resultado paga; as
##     estrelas ao vivo espelham Sim.stars em todos os tipos de objetivo das missões e ao longo da partida; o cristal de
##     fragmento sai só onde a economia dá fragmentos; o item de cada evento; o resumo dos Ecos;
##   - HUD (run_view, tests/integration_tests.gd): a estrela "sem dano" trinca no primeiro casco perdido; um item cai
##     por evento (núcleo, cristal, página, glifo) e o oricalco do núcleo só entra na bandeja quando ele chega; o Eco de
##     Estilo sai do campo para o resumo do trecho vencido; a linha some fora da campanha;
##   - encaixe (check_layout, chamado por tests/layout_tests.gd run_hud_case): a linha com números grandes cabe na área
##     segura e não encosta no rádio, na faixa dos trechos, na barra do chefe, no Profundímetro nem na dica.
## shots() grava as capturas do modo --loot de tests/game_shots_runner.gd.

const GAME := preload("res://scenes/game/Game.tscn")
const PORTRAIT := Vector2(305, 678)


# --- Regras ----------------------------------------------------------------------------------

func run_unit(check: Callable) -> void:
	_economy(check)
	_objectives(check)
	_bot_run(check)
	_drops(check)
	_echoes(check)


static func _profile() -> Dictionary:
	return {"wallet": {"credits": 0, "orichalcum": 0, "pearls": 0}, "earned": {"credits": 0, "orichalcum": 0,
			"pearls": 0}, "missions": {}, "unlocked": {"ships": ["falcon"], "missions": []},
			"hangar": {"fragments": {}, "ship_levels": {"falcon": 1}, "modules": {}},
			"story": {"endings": [], "glyphs": [], "logs": []}, "rescued_total": 0, "selected": {"wings": []}}


func _economy(check: Callable) -> void:
	for rescued: int in [0, 35, 160]:
		for won: bool in [true, false]:
			var p := _profile()
			p["rescued_total"] = rescued
			var loot := Economy.loot_gain(p, 37, 133, won)
			var out := Economy.apply_result(p.duplicate(true), {"mission": "c1m1", "cleared": won, "score": 1000,
					"orichalcum": 37, "pearls": 133, "stars": [won, false, false, false]}, [], [])
			check.call(int(out["orichalcum_gain"]) == int(loot["orichalcum"]) and int(out["pearls_gain"])
					== int(loot["pearls"]), "Bandeja: loot_gain igual ao resultado (resgatados %d, vitória %s: %s)"
					% [rescued, won, loot])
	var p := _profile()
	p["rescued_total"] = 160
	check.call(Economy.loot_gain(p, 37, 133, false)["orichalcum"] == 0 and Economy.loot_gain(p, 37, 133, true)[
			"orichalcum"] == roundi(37 * 1.25) and Economy.loot_gain(p, 0, 133, true)["pearls"] == roundi(13 * 1.2),
			"Bandeja: oricalco só na vitória, pérolas de 10 em 10, com os distritos")
	# O cristal só cai onde a economia dá fragmentos.
	var ships := Economy.data_rows("ships")
	for id: StringName in [&"c1m1", &"c1m2", &"c2m3", &"s1"]:
		var fresh := _profile()
		var out := Economy.apply_result(fresh.duplicate(true), {"mission": String(id), "cleared": true, "score": 0,
				"stars": [true, false, false, false]}, ships, [])
		check.call(LiveGain.fragments_pending(fresh, id, ships) == not (out["fragments"] as Dictionary).is_empty(),
				"Bandeja: cristal de fragmento em %s só se o resultado der fragmentos" % id)


## Toda missão usa um objetivo conhecido e, com o estado forçado, a estrela ao vivo é a do resultado.
func _objectives(check: Callable) -> void:
	var known := LiveGain.objective_types()
	var unknown: Array[String] = []
	for path: String in DirAccess.get_files_at("res://data/stages"):
		if not path.ends_with(".json"):
			continue
		var m: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/stages/" + path))
		if typeof(m) != TYPE_DICTIONARY:
			continue
		var type := String(((m as Dictionary).get("objective", {}) as Dictionary).get("type", ""))
		if not type.is_empty() and not type in known:
			unknown.append("%s:%s" % [path, type])
	check.call(unknown.is_empty(), "Estrelas: todo objetivo das missões é conhecido pela estrela ao vivo %s" % [unknown])
	var tables := Sim.load_tables()
	for type: String in known:
		for met: bool in [true, false]:
			var sim := Sim.new()
			sim.setup(Sim.load_mission(&"c1m1"), tables, Sim.default_loadout(&"falcon"), 7)
			sim.mission["objective"] = {"type": type, "count": 5, "seconds": 30.0}
			_force(sim, type, met)
			sim.cleared = true
			check.call(LiveGain.final_stars(sim) == sim.stars() and LiveGain.objective_met(sim) == met,
					"Estrelas: objetivo %s %s igual ao resultado" % [type, "cumprido" if met else "pendente"])


static func _force(sim: Sim, type: String, met: bool) -> void:
	match type:
		"miniboss_time":
			sim.miniboss_seconds = 20.0 if met else 45.0
		"boss_time":
			sim.boss_seconds = 20.0 if met else -1.0
		"no_bomb":
			sim.scoring.bombs_used = 0 if met else 1
		"log":
			sim.log_found = met
		"grazes":
			sim.scoring.grazes = 5 if met else 4
		"chain":
			sim.scoring.max_chain = 5 if met else 4
		"secret":
			sim.secret_found = &"s1" if met else &""
		"score":
			sim.scoring.score = 5 if met else 4
		"rescue":
			sim.rescued = 5 if met else 4
		"capsule_combo":
			sim.max_capsule_combo = 5 if met else 4


## Partida inteira do bot (c1m2: chefe de meio e fonte de fragmentos): a cada segundo as estrelas ao vivo são as do
## resultado (com a vitória forçada só para a conta) e, no fim, a bandeja é o que o resultado paga.
func _bot_run(check: Callable) -> void:
	var sim := Sim.new()
	sim.setup(Sim.load_mission(&"c1m2"), Sim.load_tables(), Sim.default_loadout(&"falcon"), 7)
	var bot := BotPilot.new()
	var mismatch := -1
	var drops: Array[StringName] = []
	var outro := false
	var profile := _profile()
	profile["rescued_total"] = 160
	var fragments := LiveGain.fragments_pending(profile, &"c1m2", Economy.data_rows("ships"))
	while not sim.finished and sim.frame < 60 * 600:
		sim.step(bot.decide(sim))
		for ev: Dictionary in sim.take_events():
			outro = outro or String(ev.get("type", "")) == "outro"
			var kind := LiveGain.drop_for(ev, fragments and not drops.has(&"fragment"),
					outro or LiveGain.last_boss(sim))
			if kind != &"":
				drops.append(kind)
		if sim.frame % 60 == 0 and mismatch < 0:
			var was := sim.cleared
			sim.cleared = true
			if LiveGain.final_stars(sim) != sim.stars():
				mismatch = sim.frame
			sim.cleared = was
	check.call(sim.cleared, "Bandeja: o bot vence a 1-2")
	check.call(mismatch < 0, "Estrelas: ao vivo iguais às do resultado em toda a partida (primeira diferença: %d)"
			% mismatch)
	check.call(LiveGain.final_stars(sim) == sim.stars(), "Estrelas: no fim, iguais às do resultado")
	var loot := LiveGain.loot(sim, profile)
	var out := Economy.apply_result(profile.duplicate(true), sim.result(), Economy.data_rows("ships"), [])
	check.call(int(loot["orichalcum"]) == int(out["orichalcum_gain"]) and int(loot["pearls"]) == int(out["pearls_gain"])
			and int(loot["rescued"]) == int(out["rescued"]),
			"Bandeja: no fim da 1-2 é o que o resultado paga (%s; resultado %d, %d, %d)" % [loot, out["orichalcum_gain"],
			out["pearls_gain"], out["rescued"]])
	check.call(drops.has(&"core") and drops.count(&"fragment") == (1 if fragments else 0),
			"Bandeja: na 1-2 cai o núcleo do chefe e o cristal só com fragmentos (%s)" % [drops])


func _drops(check: Callable) -> void:
	var cases := [[{"type": "boss_dead", "final": false}, false, &"core"], [{"type": "boss_dead", "final": true}, true,
			&"fragment"], [{"type": "boss_dead", "final": true}, false, &"core"], [{"type": "log"}, true, &"page"],
			[{"type": "glyph", "index": 0, "of": 3}, false, &"glyph"], [{"type": "kill"}, true, &""],
			[{"type": "medal"}, true, &""]]
	for c: Array in cases:
		check.call(LiveGain.drop_for(c[0], c[1]) == c[2], "Itens: %s (fragmentos %s) solta %s" % [c[0]["type"], c[1],
				c[2]])


func _echoes(check: Callable) -> void:
	var echoes := [{"key": "style.chain", "arg": 4, "tier": 0}, {"key": "style.graze_dance", "arg": 0, "tier": 1},
			{"key": "style.point_blank", "arg": 0, "tier": 1}]
	var text := HudSections.echo_text(echoes)
	check.call(text.begins_with(TranslationServer.translate("hud.section_echoes").replace("%d", "3"))
			and text.ends_with(TranslationServer.translate("style.point_blank").trim_suffix("!").strip_edges()),
			"Ecos: resumo com a contagem e o mais alto (o último no empate): %s" % text)
	check.call(HudSections.echo_text([]).is_empty(), "Ecos: sem Ecos, sem resumo")


# --- HUD -------------------------------------------------------------------------------------

func run_view(host: Node, check: Callable) -> void:
	var game := await _game(host, &"c1m2")
	var hud := game.hud()
	var gain := hud.gain()
	var sim := game.sim
	check.call(gain.visible, "Bandeja: à vista na campanha")
	check.call(gain.stars_shown()[LiveGain.Star.FLAWLESS] and not gain.cracked(),
			"Estrelas: começa com o \"sem dano\" aceso (%s)" % [gain.stars_shown()])
	# Trinca no primeiro casco perdido.
	sim.scoring.hull_lost = 1
	hud.refresh(sim, 0.05)
	check.call(gain.cracked() and not gain.stars_shown()[LiveGain.Star.FLAWLESS], "Estrelas: o \"sem dano\" trinca")
	sim.scoring.hull_lost = 0
	hud.refresh(sim, 0.05)
	check.call(gain.cracked(), "Estrelas: a trinca não some (o resultado não volta a dar a estrela)")
	# Um item por evento; o núcleo segura o oricalco até chegar.
	var profile := SaveManager.data.duplicate(true)
	profile["unlocked"]["ships"] = ["falcon"]
	profile["story"]["endings"] = []
	gain.setup(sim, profile, true, DB.rows("ships"))
	var before := gain.shown()[0]
	sim.bosses_killed += 1
	var events: Array[Dictionary] = [{"type": "boss_dead", "id": "x", "pos": Vector2(135, 120), "final": false},
			{"type": "log", "pos": Vector2(100, 300)}, {"type": "kill", "pos": Vector2(60, 200)},
			{"type": "glyph", "index": 0, "of": 3}, {"type": "boss_dead", "id": "y", "pos": Vector2(135, 100),
			"final": true}]
	for ev: Dictionary in events:
		game.call("_on_event", ev)
	var want: Array[StringName] = [&"core", &"page", &"glyph",
			&"fragment" if LiveGain.fragments_pending(profile, &"c1m2", DB.rows("ships")) else &"core"]
	check.call(hud.drops().kinds() == want, "Itens: um por evento %s (esperado %s)" % [hud.drops().kinds(), want])
	hud.refresh(sim, 0.05)
	check.call(gain.held() > 0 and gain.shown()[0] == int(LiveGain.loot(sim, profile)["orichalcum"]) - gain.held(),
			"Bandeja: o oricalco do núcleo espera ele chegar (mostra %d, a caminho %d)" % [gain.shown()[0], gain.held()])
	for i: int in range(150):
		await host.get_tree().process_frame
	hud.refresh(sim, 0.05)
	check.call(hud.drops().live() == 0 and gain.held() == 0 and gain.shown()[0] == int(LiveGain.loot(sim, profile)[
			"orichalcum"]) and gain.shown()[0] > before, "Bandeja: os itens chegam e o oricalco entra (%d)"
			% gain.shown()[0])
	check.call(gain.found().has(&"page") and gain.found().has(&"glyph"), "Bandeja: página e glifo na bandeja %s"
			% [gain.found()])
	game.call("_on_event", {"type": "glyph_reset"})
	check.call(not gain.found().has(&"glyph"), "Bandeja: glifo fora de ordem some da bandeja")
	# Ecos: no meio do trecho vão para o resumo, não para o campo.
	Settings.set_value("style_callouts", true)
	sim.stage.sections.enabled = true
	sim.stage.sections.index = 0
	var callouts := game.callouts()
	var live := callouts.live_count()
	game.call("_show_style", {"key": "style.graze_dance", "arg": 0, "tier": 1})
	game.call("_show_style", {"key": "style.chain", "arg": 8, "tier": 1})
	check.call(callouts.live_count() == live, "Ecos: no meio do trecho a frase não aparece no campo")
	hud.set("_objective_left", 0.0)
	game.call("_on_event", {"type": "section_clear", "index": 0, "name_key": "section.c1m2.1", "kills_pct": 0.9,
			"grade": "A", "bonus": 1000, "score": 5000})
	hud.refresh(sim, 0.2)
	var echo := hud.sections().echo_label()
	var echoes_two := TranslationServer.translate("hud.section_echoes").replace("%d", "2")
	check.call(echo.is_visible_in_tree() and echo.text.begins_with(echoes_two),
			"Ecos: resumo na faixa do trecho vencido (%s)" % echo.text)
	game.call("_show_style", {"key": "style.flawless", "arg": 0, "tier": 3})
	check.call(callouts.live_count() == live + 1, "Ecos: o do fim (chefe final sem dano) segue no campo")
	game.queue_free()
	await host.get_tree().process_frame
	# Fora da campanha (modos, treino, replay): a linha some.
	var mode := GAME.instantiate() as Game
	mode.configure(&"c1m1", &"falcon", 7, true)
	mode.rewards = false
	mode.screen = PORTRAIT
	host.add_child(mode)
	await host.get_tree().process_frame
	check.call(not mode.hud().gain().visible, "Bandeja: some fora da campanha")
	mode.queue_free()
	await host.get_tree().process_frame


func _game(host: Node, mission: StringName) -> Game:
	var game := GAME.instantiate() as Game
	game.configure(mission, &"falcon", 7, true)
	game.screen = PORTRAIT
	host.add_child(game)
	await host.get_tree().process_frame
	game.relayout_for(PORTRAIT)
	game.hud().size = PORTRAIT / game.hud_scale()
	game.paused = true
	game.sim.take_events()
	for i: int in range(4):
		game.hud().refresh(game.sim, 2.0)
	return game


# --- Encaixe ---------------------------------------------------------------------------------

## A linha com números grandes e os achados cabe e não encosta no que fica no alto do campo.
static func check_layout(game: Game, hsafe: Rect2, check: Callable, tag: String, fit: Callable) -> void:
	var hud := game.hud()
	var gain := hud.gain()
	var sim := game.sim
	var keep := [sim.scoring.marked_total, sim.scoring.marked_killed, sim.scoring.pearls, sim.scoring.medals, sim.rescued]
	sim.scoring.marked_total = 18
	sim.scoring.marked_killed = 17
	sim.scoring.pearls = 99990
	sim.scoring.medals = 1998
	sim.rescued = 99
	for kind: StringName in [&"fragment", &"page", &"glyph", &"glyph", &"glyph"]:
		gain.call("_landed", kind, 0)
	hud.set("_objective_left", 0.0)
	# A bandeja conta até o alvo (e só então quebra em duas linhas): aqui, já no tamanho final.
	for i: int in range(8):
		hud.refresh(sim, 1.0)
	check.call(gain.visible, "%s: bandeja à vista" % tag)
	fit.call(hud.layout_controls(), hsafe, check, tag + " bandeja")
	var rect := gain.get_global_rect()
	check.call((hud.layout["field"] as Rect2).grow(0.5).encloses(rect) or game.screen.x > game.screen.y,
			"%s: bandeja dentro do campo (%s)" % [tag, rect])
	# O que fica abaixo dela no alto do campo (retrato): barra do chefe, rádio, faixa dos trechos, Profundímetro.
	var boss := hud.get("_boss_root") as Control
	check.call(game.screen.x > game.screen.y or boss.position.y >= rect.end.y, "%s: barra do chefe abaixo da bandeja"
			% tag)
	hud.show_radio_text(TranslationServer.translate("mini.sabotage_warn") % 3, UiTheme.GOLD, 3.0)
	# O rádio entra transparente 6 unidades acima e desce em 0,2 s: aqui, já no lugar.
	hud.call("_place_radio")
	var echoes: Array[Dictionary] = [{"key": "style.pearl_rain", "arg": 0, "tier": 1},
			{"key": "style.storm_master", "arg": 0, "tier": 2}]
	hud.sections().echo_source = func() -> Array[Dictionary]: return echoes
	hud.sections().cleared("88.888", "88.888 m", 0.92, "SS", 123456, -1234567)
	hud.refresh(sim, 0.2)
	var others: Array[Control] = [hud.get("_radio_panel") as Control, hud.sections().band(),
			hud.depth_gauge().label, hud.get("_hint") as Control]
	rect = gain.get_global_rect()
	for c: Control in others:
		check.call(not c.is_visible_in_tree() or not c.get_global_rect().intersects(rect),
				"%s: bandeja não encosta em %s" % [tag, c.name])
	var labels := hud.layout_controls()
	labels.append_array(hud.sections().visible_labels())
	fit.call(labels, hsafe, check, tag + " bandeja e resumo dos Ecos")
	hud.sections().echo_source = gain.take_echoes
	for i: int in range(6):
		hud.refresh(sim, 2.0)
	sim.scoring.marked_total = keep[0]
	sim.scoring.marked_killed = keep[1]
	sim.scoring.pearls = keep[2]
	sim.scoring.medals = keep[3]
	sim.rescued = keep[4]
	gain.set("_found", [] as Array[StringName])
	hud.refresh(sim, 0.1)


# --- Capturas (game_shots_runner --loot) -----------------------------------------------------

## No segundo de --at: estrela trincada, núcleo, página e glifo caindo com o feixe (loot_<s>_1), já na bandeja
## (loot_<s>_2) e o trecho vencido com o resumo dos Ecos (loot_<s>_3).
static func shots(runner: Node, game: Game, out: String, tag: String, label: String) -> void:
	var shooter: Variant = runner
	game.paused = true
	var sim := game.sim
	var hud := game.hud()
	sim.scoring.hull_lost = maxi(1, sim.scoring.hull_lost)
	sim.bosses_killed += 1
	var p := sim.player.pos
	for ev: Dictionary in [{"type": "boss_dead", "id": "x", "pos": Vector2(150, 140), "final": false},
			{"type": "log", "pos": p + Vector2(-40, -60)}, {"type": "kill", "pos": Vector2(70, 230)},
			{"type": "glyph", "index": 0, "of": 3}]:
		game.call("_on_event", ev)
	for i: int in range(55):
		await runner.get_tree().process_frame
	await shooter._capture("%s/loot_%s_1_%s.png" % [out, tag, label])
	for i: int in range(90):
		await runner.get_tree().process_frame
	await shooter._capture("%s/loot_%s_2_%s.png" % [out, tag, label])
	Settings.set_value("style_callouts", true)
	for c: Dictionary in [{"key": "style.graze_dance", "arg": 0, "tier": 1}, {"key": "style.chain", "arg": 8, "tier": 1},
			{"key": "style.medal_max", "arg": 0, "tier": 2}]:
		hud.gain().absorb_echo(c, sim)
	hud.set("_objective_left", 0.0)
	game.call("_on_event", {"type": "section_clear", "index": maxi(0, sim.stage.sections.index), "name_key":
			sim.stage.sections.name_key, "kills_pct": 0.92, "grade": "A", "bonus": 4200, "score": sim.scoring.score})
	for i: int in range(20):
		await runner.get_tree().process_frame
	await shooter._capture("%s/loot_%s_3_%s.png" % [out, tag, label])
	game.paused = false
