extends RefCounted
## Testes da Corrente Dourada (1.44; plano .ai/09 item P; SimGolden, revisão 14 da Sim):
## - coreografias (data/golden_currents.json): cada uma solta peixes, todos terminam a vida dentro da janela, nadam
##   dentro do campo abaixo da faixa do HUD e o horário sai igual nas mesmas entradas, em todo andamento aceito;
## - condição: trecho II sem perder casco abre o cardume (golden_start); com casco perdido nele, só o respiro
##   (golden_skip, nenhum peixe); revisão 13 ignora o op (nem um nem outro);
## - inofensivo: o peixe não atira, não fere no contato (a nave em cima de cada um a janela inteira) e não solta a
##   bala de vingança; só acende (colide) depois de subir do fundo;
## - recompensa: todos acertados = CORRENTE PERFEITA (bônus, oricalco no resultado e a medalha grande que vale
##   medalhas e pontos); parcial = PER_FISH por peixe, sem oricalco; o peixe não conta no trecho;
## - determinismo (mesmo hash nas mesmas entradas) e o hash da revisão 13 sem a parte da corrente;
## - roteiros (tools/gen_missions.py): toda missão tem uma janela só, 1 s depois do chefe do meio (mid_*), sem onda
##   nela, andamento normalizado e coreografia que existe; os modos (Remix, Abismo, Sobrevivência) não a pegam.
## A vista (música, HUD, desenho) fica em tests/golden_current_view_tests.gd.
## Chamado por tests/run_tests.gd (regras, sem autoloads).

const SECONDS := 6.0
const BPM := 120.0
## Topo do nado: abaixo da faixa de anúncios do HUD (HudSections) em todo aparelho.
const SWIM_TOP := 90.0

var _tables: Dictionary = {}


func run_unit(check: Callable) -> void:
	_tables = Sim.load_tables()
	_choreography(check)
	_condition(check)
	_harmless(check)
	_reward(check)
	_determinism(check)
	_generator(check)
	_modes(check)


static func _mission(pattern: String = "whirl") -> Dictionary:
	return {"id": "golden_test", "length_s": 40.0, "events": [
		{"op": "section", "index": 0, "name_key": "section.c1m1.1", "t": 0.0},
		{"op": "section", "index": 1, "name_key": "section.c1m1.2", "t": 0.2},
		{"op": "golden_current", "duration": SECONDS, "bpm": BPM, "grid": true, "pattern": pattern, "t": 0.5},
		{"op": "section", "index": 2, "name_key": "section.c1m1.3", "t": 30.0},
	]}


func _sim(mission: Dictionary, rev: int = SimRevision.CURRENT) -> Sim:
	var load := Sim.default_loadout(&"falcon")
	load["rev"] = rev
	var sim := Sim.new()
	sim.setup(mission, _tables, load, 5)
	return sim


## Passos até a janela fechar (ou `limit`), chamando `each` a cada passo; devolve os eventos golden_* em ordem.
static func _run(sim: Sim, each: Callable = Callable(), limit: int = 900) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var idle := SimInput.new()
	# Sem tiro: só o teste decide quem acerta (abates pelo _hunter).
	idle.fire = false
	for i: int in range(limit):
		if each.is_valid():
			each.call(sim)
		sim.step(idle)
		for ev: Dictionary in sim.take_events():
			if String(ev["type"]).begins_with("golden") or ev["type"] == &"player_hit":
				out.append(ev)
		if sim.stage.golden.offered and not sim.stage.golden.active() and i > 60:
			break
	return out


static func _types(events: Array[Dictionary]) -> Array[StringName]:
	var out: Array[StringName] = []
	for ev: Dictionary in events:
		if not out.has(ev["type"]):
			out.append(ev["type"])
	return out


func _choreography(check: Callable) -> void:
	var choreos: Dictionary = _tables.get("golden_currents", {})
	check.call(choreos.size() >= 4, "Corrente Dourada: ao menos 4 coreografias")
	for id: StringName in choreos:
		for bpm: float in [96.0, 120.0, 143.5]:
			var plan := SimGolden.schedule(choreos[id], bpm, 12.0, 100)
			var again := SimGolden.schedule(choreos[id], bpm, 12.0, 100)
			var inside := true
			var in_window := true
			var ordered := true
			for k: int in range(plan.size()):
				var item := plan[k]
				var life := int(item["params"]["life"])
				in_window = in_window and int(item["at"]) + life <= 100 + 12 * 60
				ordered = ordered and (k == 0 or int(plan[k - 1]["at"]) <= int(item["at"]))
				for f: int in range(0, life + 1, 6):
					var p := Paths.position(&"swirl", item["origin"], f * Sim.STEP, item["params"])
					inside = inside and p.x >= 0.0 and p.x <= Playfield.FIELD.x and p.y >= SWIM_TOP and p.y <= 440.0
			var tag := "Corrente Dourada: %s a %.0f bpm" % [id, bpm]
			check.call(plan.size() >= 10, "%s solta um cardume (%d peixes)" % [tag, plan.size()])
			check.call(in_window and ordered, "%s: cada peixe termina a vida dentro da janela, em ordem" % tag)
			check.call(inside, "%s: nada dentro do campo, abaixo da faixa do HUD" % tag)
			check.call(str(plan) == str(again), "%s: mesmo horário nas mesmas entradas" % tag)


func _condition(check: Callable) -> void:
	var clean := _sim(_mission())
	var events := _run(clean)
	var types := _types(events)
	check.call(types.has(&"golden_start") and not types.has(&"golden_skip"),
			"Corrente Dourada: trecho II sem perder casco abre o cardume")
	check.call(clean.stage.golden.total > 0 and types.has(&"golden_end"), "Corrente Dourada: a janela fecha com o placar")
	var start := events.filter(func(ev: Dictionary) -> bool: return ev["type"] == &"golden_start")
	check.call(not start.is_empty() and is_equal_approx(float(start[0]["bpm"]), BPM)
			and String(start[0]["pattern"]) == "whirl", "Corrente Dourada: o andamento e a coreografia vêm do op")
	var hurt := _sim(_mission())
	var lose := func(s: Sim) -> void:
		if s.stage.sections.index == 1 and s.scoring.hull_lost == 0:
			s.scoring.hull_lost = 1
	var skipped := _types(_run(hurt, lose))
	var fish := hurt.enemies.filter(func(e: SimEnemy) -> bool: return e.golden)
	check.call(skipped.has(&"golden_skip") and not skipped.has(&"golden_start") and fish.is_empty()
			and hurt.stage.golden.summary().is_empty(), "Corrente Dourada: casco perdido no trecho II = só o respiro")
	var old := _sim(_mission(), SimGolden.REVISION - 1)
	var old_types := _types(_run(old, Callable(), 600))
	check.call(old_types.is_empty() and not old.stage.golden.enabled, "Corrente Dourada: revisão 13 ignora o op")
	var modes := _sim({"id": "golden_test", "length_s": 20.0, "events": [_mission()["events"][2]]})
	check.call(_types(_run(modes, Callable(), 300)).has(&"golden_skip"), "Corrente Dourada: missão sem trechos = respiro")


func _harmless(check: Callable) -> void:
	var def: Dictionary = (_tables["enemies"] as Dictionary).get(SimGolden.FISH, {})
	check.call(not bool(def.get("contact", true)) and bool(def.get("golden", false)) and not def.has("pattern"),
			"Corrente Dourada: o peixe não fere no contato e não tem padrão de tiro")
	var sim := _sim(_mission("cascade"))
	var hull := sim.player.hull
	var state := {"bullets": 0, "rising": true, "touched": 0}
	var hug := func(s: Sim) -> void:
		for e: SimEnemy in s.enemies:
			if e.golden and e.alive:
				s.player.pos = e.pos
				state["touched"] = int(state["touched"]) + 1
				if e.frames < 10:
					state["rising"] = bool(state["rising"]) and not e.active()
		state["bullets"] = maxi(int(state["bullets"]), s.enemy_bullets.count)
	var events := _run(sim, hug)
	var hits := events.filter(func(ev: Dictionary) -> bool: return ev["type"] == &"player_hit")
	check.call(int(state["touched"]) > 100 and hits.is_empty() and sim.player.hull == hull,
			"Corrente Dourada: a nave em cima do cardume a janela inteira não perde casco")
	check.call(int(state["bullets"]) == 0, "Corrente Dourada: o cardume não atira")
	check.call(bool(state["rising"]), "Corrente Dourada: o peixe só colide depois de subir do fundo")
	var revenge := _sim(_mission())
	revenge.second_tide = true
	var shot := func(s: Sim) -> void:
		for e: SimEnemy in s.enemies.duplicate():
			if e.golden and e.active():
				s.player.pos = Vector2(e.pos.x, 430.0)
				s.call("_kill_enemy", e)
	_run(revenge, shot)
	check.call(revenge.enemy_bullets.count == 0, "Corrente Dourada: o peixe abatido não solta bala de vingança")


## Abate os peixes acesos: `every` = 1 todos, 2 um sim um não.
static func _hunter(every: int) -> Callable:
	var seen := {}
	return func(s: Sim) -> void:
		for e: SimEnemy in s.enemies.duplicate():
			if e.golden and e.active() and not seen.has(e):
				seen[e] = true
				if seen.size() % every == 0:
					s.call("_kill_enemy", e)


func _reward(check: Callable) -> void:
	var none := _sim(_mission())
	_run(none)
	var perfect := _sim(_mission())
	var killed := perfect.stage.sections.killed
	var spawned := perfect.stage.sections.spawned
	var events := _run(perfect, _hunter(1))
	var g := perfect.stage.golden
	var end := events.filter(func(ev: Dictionary) -> bool: return ev["type"] == &"golden_end")
	check.call(g.perfect and g.hit == g.total and g.total > 0 and not end.is_empty() and bool(end[0]["perfect"]),
			"Corrente Dourada: todos acertados = CORRENTE PERFEITA (%d/%d)" % [g.hit, g.total])
	var with_gold := int(perfect.result()["orichalcum"])
	g.orichalcum = 0
	var without := int(perfect.result()["orichalcum"])
	g.orichalcum = SimGolden.PERFECT_ORICHALCUM
	check.call(with_gold - without == SimGolden.PERFECT_ORICHALCUM and none.stage.golden.orichalcum == 0,
			"Corrente Dourada: a perfeita põe o oricalco no resultado")
	check.call(g.bonus == int((SimGolden.PER_FISH * g.hit + SimGolden.PERFECT) * perfect.scoring.point_mult),
			"Corrente Dourada: bônus da perfeita (por peixe + perfeita)")
	check.call(perfect.stage.sections.killed == killed and perfect.stage.sections.spawned == spawned,
			"Corrente Dourada: o peixe não conta no trecho")
	var medal := perfect.pickups.filter(func(pk: Dictionary) -> bool: return pk["kind"] == &"golden_medal")
	check.call(medal.size() == 1, "Corrente Dourada: a perfeita solta a medalha grande")
	var medals := perfect.scoring.medals
	var score := perfect.scoring.score
	perfect.collect(&"golden_medal", 0, perfect.player)
	var got := perfect.take_events().filter(func(ev: Dictionary) -> bool: return ev["type"] == &"golden_medal")
	check.call(perfect.scoring.medals == medals + SimGolden.BIG_MEDAL_COUNT and perfect.scoring.score > score
			and got.size() == 1, "Corrente Dourada: a medalha grande vale medalhas e pontos")
	# Pela coleta de verdade (Sim._pickups_step): a medalha cai até a nave parada no meio, embaixo.
	var falls := _sim(_mission())
	_run(falls, _hunter(1))
	var before := falls.scoring.medals
	var caught := 0
	var idle := SimInput.new()
	idle.fire = false
	for i: int in range(900):
		falls.player.pos = Vector2(falls.field.x * 0.5, 400.0)
		falls.step(idle)
		caught += falls.take_events().filter(func(ev: Dictionary) -> bool: return ev["type"] == &"golden_medal").size()
		if caught > 0:
			break
	check.call(caught == 1 and falls.scoring.medals >= before + SimGolden.BIG_MEDAL_COUNT,
			"Corrente Dourada: a medalha grande cai até a nave e é coletada")
	var partial := _sim(_mission())
	_run(partial, _hunter(2))
	var p := partial.stage.golden
	check.call(p.hit > 0 and p.hit < p.total and not p.perfect and p.orichalcum == 0
			and p.bonus == int(SimGolden.PER_FISH * p.hit * partial.scoring.point_mult)
			and not partial.pickups.any(func(pk: Dictionary) -> bool: return pk["kind"] == &"golden_medal"),
			"Corrente Dourada: parcial dá pontos proporcionais, sem oricalco nem medalha (%d/%d)" % [p.hit, p.total])
	check.call((partial.result()["golden"] as Dictionary).get("hit", -1) == p.hit,
			"Corrente Dourada: o resultado traz o resumo, sem oricalco na parcial")


func _determinism(check: Callable) -> void:
	var a := _sim(_mission("infinity"))
	var b := _sim(_mission("infinity"))
	_run(a, _hunter(3))
	_run(b, _hunter(3))
	check.call(a.state_hash() == b.state_hash() and a.stage.golden.hit == b.stage.golden.hit,
			"Corrente Dourada: mesmo hash nas mesmas entradas")
	var c := _sim(_mission("infinity"))
	_run(c, _hunter(1))
	check.call(c.state_hash() != a.state_hash(), "Corrente Dourada: o placar da corrente entra no hash")
	var old := _sim(_mission(), SimGolden.REVISION - 1)
	var parts := PackedStringArray()
	old.stage.golden.hash_parts(parts)
	check.call(parts.is_empty(), "Corrente Dourada: o hash da revisão 13 não ganha parte nova")


func _generator(check: Callable) -> void:
	var choreos: Dictionary = _tables.get("golden_currents", {})
	for path: String in DirAccess.get_files_at("res://data/stages"):
		if not path.ends_with(".json"):
			continue
		var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/stages/" + path))
		var events: Array = m.get("events", [])
		var gold := events.filter(func(e: Dictionary) -> bool: return e.get("op", "") == "golden_current")
		var mid := events.filter(func(e: Dictionary) -> bool:
				return e.get("op", "") == "miniboss" and String(e.get("id", "")).begins_with("mid_"))
		var tag := "Corrente Dourada: %s" % path.get_basename()
		check.call(gold.size() == 1 and mid.size() >= 1, "%s tem uma janela e um chefe do meio" % tag)
		if gold.size() != 1 or mid.is_empty():
			continue
		var g: Dictionary = gold[0]
		var t0 := float(g["t"])
		var t1 := t0 + float(g.get("duration", 0.0))
		check.call(is_equal_approx(t0 - float(mid[0]["t"]), 1.0) and is_equal_approx(float(g["duration"]), 12.0),
				"%s: 12 s, 1 s depois do chefe do meio" % tag)
		var bpm := float(g.get("bpm", 0.0))
		check.call(bpm >= 96.0 and bpm < 144.0 and choreos.has(StringName(String(g.get("pattern", "")))),
				"%s: andamento normalizado (%.1f) e coreografia que existe" % [tag, bpm])
		var busy := events.filter(func(e: Dictionary) -> bool:
				var op := String(e.get("op", ""))
				var t := float(e.get("t", 0.0))
				return op in ["wave", "miniboss", "boss", "wall_warn", "wall", "weather", "sea"] and t >= t0 and t < t1)
		check.call(busy.is_empty(), "%s: nada de onda, chefe, Muralha ou clima na janela" % tag)
		check.call(float(m.get("length_s", 0.0)) >= t1 + 10.0, "%s: a fase continua depois da janela" % tag)


func _modes(check: Callable) -> void:
	var built: Array[Dictionary] = [Modes.remix("remix", [1, 4, 7, 10], 11, 600.0, 1.5, &""), Modes.abyss(3),
			Modes.survival(5), Modes.daily("2026-12-19", 10)]
	for m: Dictionary in built:
		var leaks := (m.get("events", []) as Array).filter(func(e: Dictionary) -> bool:
				return e.get("op", "") == "golden_current" or String(e.get("enemy", "")) == String(SimGolden.FISH))
		check.call(leaks.is_empty(), "Corrente Dourada: o modo %s não pega a janela nem o peixe" % m.get("id", "?"))
	for ch: int in range(1, 11):
		var waves := Modes.chapter_waves(ch)
		check.call(not waves.any(func(e: Dictionary) -> bool: return String(e.get("enemy", "")) == String(SimGolden.FISH)),
				"Corrente Dourada: as ondas do capítulo %d (modos) não trazem o peixe" % ch)

