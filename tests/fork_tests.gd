extends RefCounted
## Testes da Bifurcação no meio da fase (1.45; plano .ai/09 item S; SimFork, revisão 15 da Sim):
## - regra da escolha: a metade do campo em que a nave está no passo em que a linha passa (esquerda Calma, direita
##   Funda), exatamente no meio o padrão (Calma), quem cruza no último passo vale o lado novo; co-op: a nave 1 decide,
##   a ala só quando a nave 1 está no meio, ala morta não vota;
## - só o ramo escolhido roda (ondas, nome do trecho III, a Muralha extra da Funda) e a Funda paga pérolas ×1,5 no
##   trecho III (SeaState.on_pearl, em décimos);
## - revisões antigas: a 14 ignora o op "fork", roda só o lado calmo sem eventos e o hash não ganha a parte do garfo;
##   o replay da revisão 14 (c3m2 de antes da bifurcação, tests/fixtures) reproduz o mesmo hash;
## - determinismo e co-op: mesmas entradas, mesmo ramo e mesmo hash (o enlace em rede fica em tests/lan_tests.gd);
## - roteiros (tools/gen_missions.py): toda m2 tem um op "fork" que fecha no começo do trecho III, sem chefe na janela,
##   os dois ramos com o trecho III do mesmo tamanho, a Funda com a Muralha extra; nenhuma outra missão tem garfo;
## - modos (Remix, Abismo, Sobrevivência) só pegam as ondas do lado calmo; o medidor, o rádio e o resultado leem o
##   roteiro com SimFork.runs;
## - bot: o ramo que ele quer vem da paridade da semente (o boss_timing cobre os dois ramos).
## A vista (portões, placas, Profundímetro e as marcas da Carta) e o save v6 (ForkRecord, migração) ficam em
## tests/fork_view_tests.gd.
## Chamado por tests/run_tests.gd (regras, sem autoloads).

const SimTests := preload("res://tests/sim_tests.gd")
const FIXTURE := "res://tests/fixtures/replay_c3m2_rev14.json"
## Janela do garfo na missão de teste (s) e o passo do roteiro em que a linha passa.
const OPEN_T := 0.5
const SECONDS := 2.0
const DECIDE := 150
const FIELD_W := 270.0
const CALM_ENEMY := &"prism_jelly"
const DEEP_ENEMY := &"tide_wasp"

var _tables: Dictionary = {}


func run_unit(check: Callable) -> void:
	_tables = Sim.load_tables()
	_vote(check)
	_rule(check)
	_coop(check)
	_branch_runs(check)
	_pearls(check)
	_old_revisions(check)
	_fixture(check)
	_determinism(check)
	_generator(check)
	_modes(check)
	_bot(check)


## Missão mínima: trechos I e II, o garfo e o trecho III de cada ramo (uma onda de inimigo diferente em cada e a Muralha
## só na Funda), e o trecho IV fixo.
static func mission() -> Dictionary:
	return {"id": "fork_test", "length_s": 30.0, "events": [
		{"op": "section", "index": 0, "name_key": "section.c1m2.1", "t": 0.0},
		{"op": "section", "index": 1, "name_key": "section.c1m2.2", "t": 0.1},
		{"op": "fork", "duration": SECONDS, "left": "calm", "right": "deep", "t": OPEN_T},
		{"op": "section", "index": 2, "name_key": "section.c1m2.3c", "t": 2.55, "branch": "calm"},
		{"op": "section", "index": 2, "name_key": "section.c1m2.3d", "t": 2.55, "branch": "deep"},
		_wave(CALM_ENEMY, 3.0, "calm"),
		_wave(DEEP_ENEMY, 3.0, "deep"),
		{"op": "wall_warn", "t": 3.5, "branch": "deep"},
		{"op": "wall", "duration": 2.0, "t": 4.5, "branch": "deep"},
		{"op": "section", "index": 3, "name_key": "section.c1m2.4", "t": 8.0},
	]}


static func _wave(enemy: StringName, t: float, branch: String) -> Dictionary:
	return {"op": "wave", "enemy": String(enemy), "formation": "line", "count": 2, "x": 0.5, "path": "straight",
			"params": {"speed": 40}, "spacing": 60, "t": t, "branch": branch}


func _sim(rev: int = SimRevision.CURRENT, coop: bool = false, data: Dictionary = {}) -> Sim:
	var load := Sim.default_loadout(&"falcon")
	load["rev"] = rev
	if coop:
		load["coop"] = true
		load["coop_ship"] = "manta"
	var sim := Sim.new()
	sim.setup(data if not data.is_empty() else mission(), _tables, load, 5)
	sim.player.invuln = 1000000
	if sim.wing != null:
		sim.wing.invuln = 1000000
	return sim


## Passos sem atirar até o passo do roteiro `until`; `place` põe as naves antes de cada passo. Devolve os eventos
## fork_*, section_start e wall_*, e os inimigos que apareceram em "seen".
static func _run(sim: Sim, until: int, place: Callable = Callable(), seen: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var idle := SimInput.new()
	idle.fire = false
	var guard := 0
	while sim.stage.frame < until and not sim.finished and guard < until * 3 + 600:
		guard += 1
		if place.is_valid():
			place.call(sim)
		sim.step(idle, SimInput.new() if sim.wing != null else null)
		for e: SimEnemy in sim.enemies:
			seen[e.id] = true
		for ev: Dictionary in sim.take_events():
			var type := String(ev["type"])
			if type.begins_with("fork") or type == "section_start" or type.begins_with("wall"):
				out.append(ev)
	return out


static func _of(events: Array[Dictionary], type: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ev: Dictionary in events:
		if ev["type"] == type:
			out.append(ev)
	return out


## Fixa a nave 1 (e a ala, se houver) em x; `x_late` a partir do passo `switch` do roteiro.
static func _hold(x: float, wing_x: float = -1.0, x_late: float = -1.0, switch: int = 1 << 30) -> Callable:
	return func(s: Sim) -> void:
		s.player.pos.x = x_late if x_late >= 0.0 and s.stage.frame >= switch else x
		if s.wing != null and wing_x >= 0.0:
			s.wing.pos.x = wing_x


func _vote(check: Callable) -> void:
	var mid := FIELD_W * 0.5
	check.call(SimFork.vote(0.0, FIELD_W) == -1 and SimFork.vote(mid - 0.01, FIELD_W) == -1,
			"Bifurcação: a metade esquerda vota -1 (até um centésimo do meio)")
	check.call(SimFork.vote(FIELD_W, FIELD_W) == 1 and SimFork.vote(mid + 0.01, FIELD_W) == 1,
			"Bifurcação: a metade direita vota 1")
	check.call(SimFork.vote(mid, FIELD_W) == 0, "Bifurcação: exatamente no meio não vota (vale o padrão)")
	var fork := SimFork.new()
	check.call(fork.branch_for(-1) == SimFork.CALM and fork.branch_for(1) == SimFork.DEEP
			and fork.branch_for(0) == SimFork.CALM, "Bifurcação: esquerda Calma, direita Funda, padrão Calma")


func _rule(check: Callable) -> void:
	for case: Array in [[40.0, SimFork.CALM, -1], [230.0, SimFork.DEEP, 1], [FIELD_W * 0.5, SimFork.CALM, 0]]:
		var sim := _sim()
		var events := _run(sim, DECIDE + 20, _hold(float(case[0])))
		var opened := _of(events, &"fork_open")
		var chosen := _of(events, &"fork_chosen")
		check.call(opened.size() == 1 and int(opened[0]["decide_frame"]) == DECIDE
				and is_equal_approx(float(opened[0]["duration"]), SECONDS),
				"Bifurcação: a janela abre uma vez e fecha %.0f s depois" % SECONDS)
		check.call(chosen.size() == 1 and StringName(chosen[0]["branch"]) == case[1] and int(chosen[0]["side"]) == case[2]
				and bool(chosen[0]["default"]) == (int(case[2]) == 0) and sim.fork_branch() == case[1],
				"Bifurcação: nave em x=%.0f escolhe %s" % [float(case[0]), case[1]])
	# A janela inteira na esquerda e a nave cruza o meio no último passo: vale onde ela está quando a linha passa.
	var late := _sim()
	_run(late, DECIDE + 5, _hold(40.0, -1.0, 200.0, DECIDE - 1))
	check.call(late.fork_branch() == SimFork.DEEP, "Bifurcação: cruzar o meio no último passo vale o lado novo")
	var early := _sim()
	_run(early, DECIDE + 5, _hold(200.0, -1.0, 40.0, DECIDE + 1))
	check.call(early.fork_branch() == SimFork.DEEP, "Bifurcação: mudar de lado depois da linha não muda o ramo")
	# Contagem e andamento da linha.
	var view := _sim()
	_run(view, int(OPEN_T * 60.0) + 60)
	check.call(view.stage.fork.open() and is_equal_approx(view.stage.fork.seconds_left(view), 1.0)
			and absf(view.stage.fork.progress(view) - 0.5) < 0.02, "Bifurcação: na metade da janela, falta 1 s e metade andada")


func _coop(check: Callable) -> void:
	var cases := [
		[40.0, 230.0, true, SimFork.CALM, "nave 1 na esquerda e ala na direita: vale a nave 1"],
		[230.0, 40.0, true, SimFork.DEEP, "nave 1 na direita e ala na esquerda: vale a nave 1"],
		[FIELD_W * 0.5, 230.0, true, SimFork.DEEP, "nave 1 no meio: vale a ala"],
		[FIELD_W * 0.5, 230.0, false, SimFork.CALM, "nave 1 no meio e ala morta: o padrão"],
		[FIELD_W * 0.5, FIELD_W * 0.5, true, SimFork.CALM, "as duas no meio: o padrão"],
	]
	for case: Array in cases:
		var sim := _sim(SimRevision.CURRENT, true)
		if not bool(case[2]):
			sim.wing.alive = false
		_run(sim, DECIDE + 5, _hold(float(case[0]), float(case[1])))
		check.call(sim.fork_branch() == case[3], "Bifurcação co-op: %s (%s)" % [case[4], sim.fork_branch()])
	var p1_dead := _sim(SimRevision.CURRENT, true)
	p1_dead.player.alive = false
	p1_dead.wing.pos.x = 40.0
	check.call(p1_dead.stage.fork.lean(p1_dead) == -1, "Bifurcação co-op: nave 1 caída, a ala decide")


func _branch_runs(check: Callable) -> void:
	for branch: StringName in [SimFork.CALM, SimFork.DEEP]:
		var sim := _sim()
		var seen := {}
		var x := 40.0 if branch == SimFork.CALM else 230.0
		var events := _run(sim, int(6.0 * 60.0), _hold(x), seen)
		var names: Array[String] = []
		for ev: Dictionary in _of(events, &"section_start"):
			names.append(String(ev["name_key"]))
		var walls := _of(events, &"wall_start").size() + _of(events, &"wall_warn").size()
		var deep := branch == SimFork.DEEP
		check.call(names.has("section.c1m2.3d" if deep else "section.c1m2.3c")
				and not names.has("section.c1m2.3c" if deep else "section.c1m2.3d"),
				"Bifurcação %s: só o nome do trecho III do ramo" % branch)
		check.call(seen.has(DEEP_ENEMY if deep else CALM_ENEMY) and not seen.has(CALM_ENEMY if deep else DEEP_ENEMY),
				"Bifurcação %s: só as ondas do ramo" % branch)
		check.call(walls == (2 if deep else 0), "Bifurcação %s: Muralha extra só na Funda (%d avisos e muralhas)"
				% [branch, walls])


func _pearls(check: Callable) -> void:
	for state: int in range(SeaState.TENTHS.size()):
		var plain := SeaState.new()
		plain.state = state
		plain.on_pearl()
		var deep := SeaState.new()
		deep.state = state
		deep.on_pearl(true)
		check.call(deep.tenths == floori(SeaState.TENTHS[state] * SimFork.DEEP_PEARLS) and plain.tenths
				== SeaState.TENTHS[state] and deep.tenths > plain.tenths,
				"Bifurcação: pérola na Funda vale ×1,5 (estado %d: %d e %d décimos)" % [state, plain.tenths, deep.tenths])
	var sim := _sim()
	_run(sim, DECIDE + 10, _hold(230.0))
	check.call(sim.stage.fork.deep_now(sim), "Bifurcação: no trecho III da Funda a pérola vale mais")
	_run(sim, int(8.2 * 60.0), _hold(230.0))
	check.call(not sim.stage.fork.deep_now(sim) and sim.stage.fork.done(sim),
			"Bifurcação: no trecho IV volta ao normal e o trecho III conta como feito")
	var calm := _sim()
	_run(calm, DECIDE + 10, _hold(40.0))
	check.call(not calm.stage.fork.deep_now(calm), "Bifurcação: na Calma a pérola vale o de sempre")


func _old_revisions(check: Callable) -> void:
	var old := _sim(SimFork.REVISION - 1)
	var seen := {}
	var events := _run(old, int(6.0 * 60.0), _hold(230.0), seen)
	var names: Array[String] = []
	for ev: Dictionary in _of(events, &"section_start"):
		names.append(String(ev["name_key"]))
	check.call(not old.stage.fork.enabled and _of(events, &"fork_open").is_empty()
			and _of(events, &"fork_chosen").is_empty() and old.fork_branch() == &"",
			"Bifurcação: revisão 14 ignora o op (sem janela nem escolha)")
	check.call(names.has("section.c1m2.3c") and not names.has("section.c1m2.3d") and seen.has(CALM_ENEMY)
			and not seen.has(DEEP_ENEMY) and _of(events, &"wall_start").is_empty(),
			"Bifurcação: revisão 14 roda só o lado calmo, mesmo com a nave na direita")
	var parts := PackedStringArray()
	old.stage.fork.hash_parts(parts)
	check.call(parts.is_empty(), "Bifurcação: o hash da revisão 14 não ganha a parte do garfo")
	var c3 := _sim(SimFork.REVISION - 1, false, Sim.load_mission(&"c3m2"))
	check.call(not c3.stage.fork.enabled and c3.result()["fork"] == "" and not bool(c3.result()["fork_done"]),
			"Bifurcação: revisão 14 na c3m2 nova não tem ramo no resultado")


func _fixture(check: Callable) -> void:
	var json := JSON.new()
	var ok := json.parse(FileAccess.get_file_as_string(FIXTURE)) == OK and typeof(json.data) == TYPE_DICTIONARY
	check.call(ok, "Replay da revisão 14: o arquivo de teste abre")
	if not ok:
		return
	var data: Dictionary = json.data
	var rec := Replay.from_dict(data)
	var sim := rec.make_sim()
	SimTests._replay(sim, rec)
	check.call(SimRevision.of(rec.loadout) == 14 and sim.frame == int(data["frames"])
			and sim.state_hash() == String(data["hash"]) and sim.stage.sections.grades.size() == int(data["sections"]),
			"Replay da revisão 14 (c3m2 de antes da Bifurcação): mesmo hash no passo %d" % sim.frame)
	check.call(not SimFork.has_fork(rec.mission), "Replay da revisão 14: o roteiro guardado não tem garfo")


func _determinism(check: Callable) -> void:
	var hashes: Array[String] = []
	for _k: int in range(2):
		var sim := _sim(SimRevision.CURRENT, true)
		_run(sim, int(5.0 * 60.0), _hold(FIELD_W * 0.5, 230.0))
		hashes.append(sim.state_hash() + String(sim.fork_branch()))
	check.call(hashes[0] == hashes[1] and hashes[0].ends_with("deep"),
			"Bifurcação: mesmas entradas, mesmo ramo e mesmo hash (co-op)")
	var a := _sim()
	var b := _sim()
	_run(a, DECIDE + 5, _hold(40.0))
	_run(b, DECIDE + 5, _hold(230.0))
	check.call(a.frame == b.frame and a.state_hash() != b.state_hash(), "Bifurcação: o ramo entra no hash")


func _generator(check: Callable) -> void:
	for id: StringName in SimTests.mission_ids():
		var m := Sim.load_mission(id)
		var events: Array = m.get("events", [])
		var forks := events.filter(func(e: Dictionary) -> bool: return String(e.get("op", "")) == "fork")
		var tagged := events.filter(func(e: Dictionary) -> bool: return e.has("branch"))
		var m2 := ForkRecord.forked(String(id))
		check.call(SimFork.has_fork(m) == m2 and forks.size() == (1 if m2 else 0) and (m2 or tagged.is_empty()),
				"Roteiro %s: %s" % [id, "um garfo" if m2 else "sem garfo nem ramo"])
		if not m2:
			continue
		var fork: Dictionary = forks[0]
		var third := {}
		var fourth := -1.0
		for e: Dictionary in events:
			if String(e.get("op", "")) == "section" and int(e.get("index", -1)) == 2:
				third[String(e.get("branch", ""))] = e
			elif String(e.get("op", "")) == "section" and int(e.get("index", -1)) == 3:
				fourth = float(e["t"])
		var close := float(fork["t"]) + float(fork["duration"])
		check.call(third.size() == 2 and third.has("calm") and third.has("deep")
				and String(third["calm"]["name_key"]) == "section.%s.3c" % id
				and String(third["deep"]["name_key"]) == "section.%s.3d" % id
				and is_equal_approx(float(third["calm"]["t"]), float(third["deep"]["t"]))
				and absf(float(third["calm"]["t"]) - close) <= 0.2 and fork["left"] == "calm" and fork["right"] == "deep",
				"Roteiro %s: o garfo fecha no trecho III (%.2f s), com o nome de cada ramo" % [id, close])
		var in_window := events.filter(func(e: Dictionary) -> bool:
			return (String(e.get("op", "")) in ["boss", "miniboss", "end"] and float(e["t"]) >= float(fork["t"]) - 1.0
					and float(e["t"]) <= close + 1.0))
		check.call(in_window.is_empty(), "Roteiro %s: nenhum chefe na janela do garfo" % id)
		var inside := true
		var walls := 0
		var waves := {"calm": 0, "deep": 0}
		for e: Dictionary in tagged:
			inside = inside and float(e["t"]) >= float(third["calm"]["t"]) - 0.01 and float(e["t"]) < fourth
			if String(e["op"]) == "wall" and e["branch"] == "deep":
				walls += 1
			if String(e["op"]) == "wave":
				waves[e["branch"]] = int(waves[e["branch"]]) + 1
		check.call(inside and fourth > close, "Roteiro %s: todo op de ramo cai dentro do trecho III" % id)
		check.call(walls == 1 and int(waves["calm"]) > 0 and int(waves["deep"]) > 0,
				"Roteiro %s: a Funda tem a Muralha extra e os dois ramos têm ondas (%d e %d)" % [id, waves["calm"],
				waves["deep"]])


func _modes(check: Callable) -> void:
	var waves := Modes.waves_of(Sim.load_mission(&"c3m2"))
	var deep := waves.filter(func(w: Dictionary) -> bool: return w.has("branch"))
	var calm_count := 0
	for e: Variant in Sim.load_mission(&"c3m2")["events"]:
		var d := e as Dictionary
		if String(d.get("op", "")) == "wave" and String(d.get("enemy", "")) != "glyph" and not bool(d.get("wall", false)) \
				and SimFork.runs(d, SimFork.CALM):
			calm_count += 1
	check.call(deep.is_empty() and waves.size() == calm_count,
			"Modos: só as ondas do lado calmo, sem a marca do ramo (%d ondas)" % waves.size())
	check.call(SimFork.runs({"op": "wave"}, &"") and SimFork.runs({"branch": "calm"}, &"")
			and not SimFork.runs({"branch": "deep"}, &"") and SimFork.runs({"branch": "deep"}, SimFork.DEEP)
			and not SimFork.runs({"branch": "calm"}, SimFork.DEEP), "Bifurcação: SimFork.runs para quem lê o roteiro")


func _bot(check: Callable) -> void:
	var wishes: Array[StringName] = []
	for seed: int in [7, 8]:
		var sim := Sim.new()
		sim.setup(mission(), _tables, Sim.default_loadout(&"falcon"), seed)
		wishes.append(BotPilot.new().fork_wish(sim))
	check.call(wishes == [SimFork.DEEP, SimFork.CALM], "Bot: semente ímpar quer a Funda, par a Calma")
	var sim := _sim()
	var bot := BotPilot.new()
	bot.fork_pref = SimFork.DEEP
	var guard := 0
	while sim.stage.frame < DECIDE + 5 and guard < 2000:
		guard += 1
		sim.step(bot.decide(sim))
		sim.take_events()
	check.call(sim.fork_branch() == SimFork.DEEP, "Bot: chega ao portão que quer")
