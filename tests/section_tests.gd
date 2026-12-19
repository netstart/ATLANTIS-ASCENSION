extends RefCounted
## Testes dos trechos (1.40; plano 09, Pilar C e item I; SimSections, revisão 11 da Sim):
## - roteiro gerado (tools/gen_missions.py): toda missão com 4 trechos em ordem, checkpoints nas fronteiras, uma
##   muralha no fim da Virada e outra no Rompimento, com aviso 3 s antes e nada que pause o roteiro no meio;
## - densidade: o Rompimento tem ao menos DENSITY_RATIO vezes as ondas por segundo da Descida;
## - eventos e pontos: section_start/section_clear, formation_clear (com medalha), wall_warn/wall_start/wall_clear
##   (perfeita: chuva de pérolas) e checkpoint, numa missão montada aqui;
## - revisão antiga: a mesma missão na revisão 10 não emite nada disso nem soma bônus, e o replay gravado na revisão
##   10 (tests/fixtures, c1m1 de antes dos trechos) reproduz o mesmo hash;
## - reviver depois de um checkpoint: tela limpa, 2 s sem dano, a nave no ponto de partida e o relógio sem voltar;
## - co-op: duas partidas iguais com os trechos dão o mesmo hash e os mesmos eventos.
## Chamado por tests/run_tests.gd (regras, sem autoloads).

const SimTests := preload("res://tests/sim_tests.gd")
## Replay da c1m1 na revisão 10 (60 s do bot, semente 7) com o hash e o passo do fim, gravado antes dos trechos.
const FIXTURE := "res://tests/fixtures/replay_c1m1_rev10.json"
const DENSITY_RATIO := 1.6
## Ondas que não contam na densidade: glifos, o mar (só mísseis o ferem) e as escoltas que entram com um chefe.
const NOT_DENSITY := ["glyph", "sea_submarine", "sea_warship"]
const PAUSES := ["boss", "miniboss", "blessing", "module"]
const WALL_WARN := 3.0
const COOP_FRAMES := 60 * 60

var _tables: Dictionary = {}


func run_unit(check: Callable) -> void:
	_tables = Sim.load_tables()
	_scripts(check)
	_density(check)
	_events(check)
	_old_revision(check)
	_fixture(check)
	_revive(check)
	_coop(check)
	_remix(check)


## Fronteiras dos trechos (começo de cada um e a duração da missão no fim).
static func bounds_of(mission: Dictionary) -> Array[float]:
	var out: Array[float] = []
	for ev: Variant in mission.get("events", []):
		# Bifurcação (1.45): o trecho III da m2 vem nos dois ramos, no mesmo instante; conta o do lado calmo.
		if String((ev as Dictionary)["op"]) == "section" and SimFork.runs(ev, SimFork.CALM):
			out.append(float((ev as Dictionary)["t"]))
	out.append(float(mission.get("length_s", 0.0)))
	return out


func _scripts(check: Callable) -> void:
	var bad: Array[String] = []
	for id: StringName in SimTests.mission_ids():
		var m := Sim.load_mission(id)
		var events: Array = m.get("events", [])
		var sections: Array[Dictionary] = []
		var checkpoints: Array[float] = []
		var walls: Array[Dictionary] = []
		var warns: Array[float] = []
		var times := {}
		for ev: Variant in events:
			var e := ev as Dictionary
			# Bifurcação (1.45): a m2 é conferida no lado calmo (a Funda tem a Muralha extra; tests/fork_tests.gd).
			if not SimFork.runs(e, SimFork.CALM):
				continue
			var t := float(e["t"])
			match String(e["op"]):
				"section":
					sections.append(e)
				"checkpoint":
					checkpoints.append(t)
				"wall":
					walls.append(e)
				"wall_warn":
					warns.append(t)
			times[t] = int(times.get(t, 0)) + 1
		var b := bounds_of(m)
		var order := sections.size() == 4 and float(sections[0]["t"]) == 0.0
		for k: int in range(sections.size()):
			var s := sections[k]
			var tail := "3c" if s.has("branch") else str(k + 1)
			order = order and int(s["index"]) == k and String(s["name_key"]) == "section.%s.%s" % [id, tail] \
					and (k == 0 or float(s["t"]) > float(sections[k - 1]["t"]))
		if not order:
			bad.append("%s: trechos %s" % [id, sections])
			continue
		for s: Dictionary in sections:
			if int(times[float(s["t"])]) != 1:
				bad.append("%s: trecho %d divide o instante %.2f" % [id, s["index"], s["t"]])
		var at_bounds := checkpoints.size() == 3
		for k: int in range(mini(3, checkpoints.size())):
			at_bounds = at_bounds and absf(checkpoints[k] - b[k + 1]) <= 0.05
		if not at_bounds:
			bad.append("%s: checkpoints %s nas fronteiras %s" % [id, checkpoints, b])
		if walls.size() != 2 or warns.size() != 2:
			bad.append("%s: %d muralhas e %d avisos" % [id, walls.size(), warns.size()])
			continue
		for k: int in range(2):
			bad.append_array(_wall_problems(id, events, walls[k], warns[k], b[2 + k], b[3 + k]))
	check.call(bad.is_empty(), "Trechos: toda missão com 4 trechos em ordem, checkpoints e 2 muralhas com aviso%s"
			% ("" if bad.is_empty() else ": " + "; ".join(bad)))


static func _wall_problems(id: StringName, events: Array, wall: Dictionary, warn: float, start: float,
		end: float) -> Array[String]:
	var out: Array[String] = []
	var t := float(wall["t"])
	var d := float(wall["duration"])
	if t < start or t >= end:
		out.append("%s: muralha em %.1f fora do trecho [%.1f, %.1f)" % [id, t, start, end])
	if absf(t - warn - WALL_WARN) > 0.05 or d < 8.0 or d > 10.0:
		out.append("%s: muralha em %.1f (%.0f s) com aviso em %.1f" % [id, t, d, warn])
	for ev: Variant in events:
		var e := ev as Dictionary
		var at := float(e["t"])
		if String(e["op"]) in PAUSES and at >= warn and at <= t + d:
			out.append("%s: %s em %.1f no meio da muralha" % [id, e["op"], at])
		if bool(e.get("wall", false)) and at >= t and at <= t + 12.0 and at > t + d and _wall_before(events, at) == t:
			out.append("%s: onda da muralha em %.1f fora dela" % [id, at])
	return out


## Começo da muralha que vem antes de `at` (-1 se nenhuma).
static func _wall_before(events: Array, at: float) -> float:
	var found := -1.0
	for ev: Variant in events:
		if String((ev as Dictionary)["op"]) == "wall" and float((ev as Dictionary)["t"]) <= at:
			found = float((ev as Dictionary)["t"])
	return found


## Ondas por segundo de um trecho, do começo dele até a última onda (mais 1 s): o silêncio do fim (fala, chefe e
## saída depois da última muralha) é desenho, não falta de ondas.
static func density(mission: Dictionary, section: int) -> float:
	var b := bounds_of(mission)
	var n := 0
	var last := b[section]
	for ev: Variant in mission.get("events", []):
		var e := ev as Dictionary
		var t := float(e["t"])
		if String(e["op"]) == "wave" and t >= b[section] and t < b[section + 1] \
				and not String(e.get("enemy", "")) in NOT_DENSITY and not bool(e.get("escort", false)):
			n += 1
			last = t
	return n / maxf(1.0, last + 1.0 - b[section])


func _density(check: Callable) -> void:
	var bad: Array[String] = []
	var worst := INF
	for id: StringName in SimTests.mission_ids():
		var m := Sim.load_mission(id)
		var first := density(m, 0)
		var climax := density(m, 3)
		# A s4 abre com a trilogia de Ocean Shifts, sem ondas na Descida.
		var ratio := climax / first if first > 0.0 else INF
		worst = minf(worst, ratio)
		if ratio < DENSITY_RATIO:
			bad.append("%s: %.2f (I %.3f, IV %.3f ondas/s)" % [id, ratio, first, climax])
	check.call(bad.is_empty(), "Trechos: o Rompimento tem ≥ %.1fx as ondas/s da Descida (pior %.2f)%s" % [DENSITY_RATIO,
			worst, "" if bad.is_empty() else ": " + "; ".join(bad)])


## Missão curta montada aqui: formação de 3 e um solitário no trecho I, checkpoint, trecho II com muralha de 2 s.
static func probe_mission() -> Dictionary:
	var skiff := {"op": "wave", "enemy": "skiff", "path": "straight", "params": {"speed": 40}}
	return {"id": "sections_test", "chapter": 1, "backdrop": "ocean", "length_s": 12.0, "events": [
		{"op": "section", "index": 0, "name_key": "section.sections_test.1", "t": 0.0},
		skiff.merged({"formation": "line", "count": 3, "x": 0.5, "spacing": 40, "t": 0.1}),
		skiff.merged({"formation": "single", "count": 1, "x": 0.15, "t": 0.2}),
		{"op": "checkpoint", "t": 4.0},
		{"op": "section", "index": 1, "name_key": "section.sections_test.2", "t": 4.01},
		{"op": "wall_warn", "t": 5.0},
		{"op": "wall", "duration": 2.0, "t": 8.0},
		{"op": "end", "t": 11.0},
	]}


func _probe(rev: int) -> Sim:
	var sim := Sim.new()
	var load := Sim.default_loadout(&"falcon")
	load["rev"] = rev
	sim.setup(probe_mission(), _tables, load, 7)
	sim.player.invuln = 1000000
	return sim


## Passos sem atirar até o passo de fase `stage_frame`; devolve os eventos de trecho vistos.
static func _run_to(sim: Sim, stage_frame: int, seen: Array[Dictionary]) -> void:
	while sim.stage.frame < stage_frame and not sim.finished:
		sim.step(SimInput.new())
		for ev: Dictionary in sim.take_events():
			if ev["type"] in [&"section_start", &"section_clear", &"formation_clear", &"wall_warn", &"wall_start",
					&"wall_clear", &"checkpoint"]:
				seen.append(ev)


static func _of(seen: Array[Dictionary], type: StringName) -> Array[Dictionary]:
	return seen.filter(func(ev: Dictionary) -> bool: return ev["type"] == type)


## Derruba a formação (os 3 da linha) pela API de abate; devolve [pontos do último abate, placar antes dele].
static func _kill_formation(sim: Sim, seen: Array[Dictionary]) -> Array[int]:
	var line := sim.enemies.filter(func(e: SimEnemy) -> bool: return e.alive and e.pos.x > 70.0)
	var before := 0
	var points := 0
	for k: int in range(line.size()):
		if k == line.size() - 1:
			before = sim.scoring.score
		sim.kill_enemy(line[k])
		for ev: Dictionary in sim.take_events():
			if ev["type"] == &"kill":
				points = int(ev["points"])
			elif ev["type"] == &"formation_clear":
				seen.append(ev)
	return [points, before, line.size()]


func _events(check: Callable) -> void:
	var sim := _probe(SimRevision.CURRENT)
	var seen: Array[Dictionary] = []
	_run_to(sim, 14, seen)
	# O solitário fica até o fim do trecho (nada o derruba): 3 de 4 abatidos.
	for e: SimEnemy in sim.enemies:
		if e.pos.x < 70.0:
			e.hp = 1.0e9
	var starts := _of(seen, &"section_start")
	check.call(starts.size() == 1 and int(starts[0]["index"]) == 0 and String(starts[0]["name_key"])
			== "section.sections_test.1", "Trechos: section_start do trecho I com o nome")
	var shot := _kill_formation(sim, seen)
	var formation := _of(seen, &"formation_clear")
	var medals := sim.pickups.filter(func(p: Dictionary) -> bool: return p["kind"] == &"medal").size()
	var bonus := int(formation[0]["bonus"]) if formation.size() == 1 else 0
	check.call(shot[2] == 3 and formation.size() == 1 and bonus > 0 and formation[0]["pos"] is Vector2
			and medals == 1 and sim.scoring.score == shot[1] + shot[0] + bonus,
			"Formação: os 3 abatidos dão formation_clear (+%d), uma medalha e o bônus no placar" % bonus)
	_run_to(sim, 4 * 60 + 2, seen)
	var clear := _of(seen, &"section_clear")
	var pct := float(clear[0]["kills_pct"]) if clear.size() == 1 else -1.0
	check.call(clear.size() == 1 and _of(seen, &"checkpoint").size() == 1 and is_equal_approx(pct, 0.75)
			and String(clear[0]["grade"]) in Grade.LETTERS and int(clear[0]["bonus"]) > 0
			and int(clear[0]["score"]) >= int(clear[0]["bonus"]) and _of(seen, &"section_start").size() == 2,
			"Trechos: checkpoint e section_clear do trecho I (%.0f%% abatidos, nota %s, +%s)" % [pct * 100.0,
			clear[0].get("grade", "?") if clear.size() > 0 else "?", clear[0].get("bonus", 0) if clear.size() > 0 else 0])
	var pearls := sim.pickups.filter(func(p: Dictionary) -> bool: return p["kind"] == &"pearl").size()
	var score := sim.scoring.score
	_run_to(sim, 10 * 60 + 2, seen)
	var warn := _of(seen, &"wall_warn")
	var start := _of(seen, &"wall_start")
	var done := _of(seen, &"wall_clear")
	var rain := sim.pickups.filter(func(p: Dictionary) -> bool: return p["kind"] == &"pearl").size() - pearls
	check.call(warn.size() == 1 and start.size() == 1 and done.size() == 1
			and int(start[0]["frame"]) - int(warn[0]["frame"]) == 180 and float(start[0]["duration"]) == 2.0
			and int(done[0]["frame"]) - int(start[0]["frame"]) == 120,
			"Muralha: aviso 3 s antes, começo e fim 2 s depois (no tempo da fase)")
	check.call(done.size() == 1 and bool(done[0]["perfect"]) and int(done[0]["bonus"]) == SimSections.WALL_PERFECT
			and sim.scoring.score >= score + SimSections.WALL_PERFECT
			and rain == SimSections.WALL_PEARL_COLUMNS * SimSections.WALL_PEARL_ROWS,
			"Muralha: perfeita dá +%d e %d pérolas" % [SimSections.WALL_PERFECT, rain])
	while not sim.finished and sim.frame < 60 * 60:
		_run_to(sim, sim.stage.frame + 1, seen)
	clear = _of(seen, &"section_clear")
	check.call(sim.cleared and clear.size() == 2 and int(clear[1]["index"]) == 1,
			"Trechos: o último trecho fecha uma vez quando a missão é vencida")
	var total := 0
	for ev: Dictionary in seen:
		total += int(ev.get("bonus", 0))
	check.call(total == sim.stage.sections.bonus_total and total > 0,
			"Trechos: bônus de trecho, formação e muralha somados ao placar (%d)" % total)


func _old_revision(check: Callable) -> void:
	var sim := _probe(10)
	var seen: Array[Dictionary] = []
	_run_to(sim, 12, seen)
	var shot := _kill_formation(sim, seen)
	while not sim.finished and sim.frame < 60 * 60:
		sim.step(SimInput.new())
		for ev: Dictionary in sim.take_events():
			if String(ev["type"]).begins_with("section") or String(ev["type"]).begins_with("wall") \
					or ev["type"] in [&"checkpoint", &"formation_clear"]:
				seen.append(ev)
	check.call(seen.is_empty() and not sim.stage.sections.enabled and sim.stage.sections.bonus_total == 0
			and sim.scoring.score >= shot[1] + shot[0],
			"Revisão 10: a missão com trechos roda sem eventos nem bônus de trecho (%d eventos)" % seen.size())


func _fixture(check: Callable) -> void:
	var json := JSON.new()
	var ok := json.parse(FileAccess.get_file_as_string(FIXTURE)) == OK and typeof(json.data) == TYPE_DICTIONARY
	check.call(ok, "Replay da revisão 10: o arquivo de teste abre")
	if not ok:
		return
	var data: Dictionary = json.data
	var rec := Replay.from_dict(data)
	var sim := rec.make_sim()
	SimTests._replay(sim, rec)
	check.call(SimRevision.of(rec.loadout) == 10 and sim.frame == int(data["frames"])
			and sim.state_hash() == String(data["hash"]),
			"Replay da revisão 10 (c1m1 de antes dos trechos): mesmo hash no passo %d" % sim.frame)


func _revive(check: Callable) -> void:
	var early := _probe(SimRevision.CURRENT)
	early.player.invuln = 0
	_kill_ship(early)
	early.revive()
	check.call(early.player.invuln == 180 and early.player.pos == Vector2(60, 200),
			"Reviver antes de um checkpoint: como antes (3 s, no lugar)")
	var sim := _probe(SimRevision.CURRENT)
	var seen: Array[Dictionary] = []
	_run_to(sim, 4 * 60 + 30, seen)
	sim.player.invuln = 0
	for k: int in range(20):
		sim.fire_enemy(Vector2(40 + 10 * k, 100), 90.0, 30.0, 0, 0.0, 0.0)
	_kill_ship(sim)
	var stage_frame := sim.stage.frame
	var frame := sim.frame
	var index := sim.stage.index
	sim.take_events()
	sim.revive()
	var revived := sim.take_events().filter(func(ev: Dictionary) -> bool: return ev["type"] == &"revive")
	var start := SimPlayer.START + Vector2(0.0, sim.field.y - Playfield.FIELD.y)
	check.call(not sim.finished and sim.player.alive and sim.enemy_bullets.count == 0 and sim.player.pos == start
			and sim.player.invuln == SimSections.REVIVE_INVULN and revived.size() == 1
			and int(revived[0]["checkpoint"]) == 1, "Reviver depois do checkpoint: tela limpa, 2 s sem dano, no início")
	sim.step(SimInput.new())
	check.call(sim.stage.frame == stage_frame + 1 and sim.frame == frame + 1 and sim.stage.index >= index,
			"Reviver: o relógio continua (fase %d → %d, nada volta no tempo)" % [stage_frame, sim.stage.frame])


## Derruba a nave fora da tela de jogo (sem casco) e fecha a missão como derrota.
static func _kill_ship(sim: Sim) -> void:
	sim.player.pos = Vector2(60, 200)
	sim.player.alive = false
	sim.step(SimInput.new())


func _coop(check: Callable) -> void:
	var runs: Array[Dictionary] = []
	for k: int in range(2):
		var sim := Sim.new()
		var load := Sim.default_loadout(&"falcon")
		load["coop"] = true
		load["coop_ship"] = "manta"
		sim.setup(Sim.load_mission(&"c2m3"), _tables, load, 7)
		var bot := BotPilot.new()
		var types: Array[String] = []
		while not sim.finished and sim.frame < COOP_FRAMES:
			sim.step(bot.decide(sim), bot.decide_wing(sim))
			for ev: Dictionary in sim.take_events():
				if String(ev["type"]).begins_with("section") or ev["type"] == &"formation_clear":
					types.append("%s@%d" % [ev["type"], ev["frame"]])
		runs.append({"hash": sim.state_hash(), "types": types})
	check.call(runs[0]["hash"] == runs[1]["hash"] and runs[0]["types"] == runs[1]["types"]
			and (runs[0]["types"] as Array).size() >= 3,
			"Co-op: mesmo hash e mesmos eventos de trecho nas duas partidas (%d eventos)" % (runs[0]["types"] as Array).size())


## Modos com roteiro montado na hora (Diário, Sobrevivência, Abismo): nunca sorteiam uma onda de Muralha.
func _remix(check: Callable) -> void:
	var walls := 0
	for ch: int in range(1, 11):
		for e: Dictionary in Modes.chapter_waves(ch):
			walls += 1 if bool(e.get("wall", false)) else 0
	var built: Array[Dictionary] = [Modes.daily("2026-12-19", 10), Modes.survival(7), Modes.abyss(7)]
	for k: int in range(3):
		built.append(Modes.remix("remix", [1, 4, 7, 10], 11 + k, 600.0, 1.5, &""))
	var bad := 0
	for mission: Dictionary in built:
		for ev: Variant in mission.get("events", []):
			var e := ev as Dictionary
			if bool(e.get("wall", false)) or String(e.get("op", "")) in ["wall", "wall_warn", "section", "checkpoint"]:
				bad += 1
	check.call(walls == 0 and bad == 0,
			"Remix: Diário, Sobrevivência, Abismo e remixes sem ondas nem ops de Muralha (%d no sorteio, %d nos roteiros)"
			% [walls, bad])
