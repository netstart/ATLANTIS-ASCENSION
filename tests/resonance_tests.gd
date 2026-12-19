extends RefCounted
## Testes da Ressonância da fase (1.44; plano 09 item K1; SimResonance, revisão 14 da Sim):
## - essência por abate, anel que cresce, ciclo das melhorias e cada uma aplicada (cadência com resto acumulado, ímã
##   da nave, largura do tiro, janela da Corrente);
## - bênção nos níveis 2, 5, 8..., esperando a hora certa, no lugar do op "blessing" do roteiro; Sobrevivência com as
##   bênçãos fixas e Abismo sem Ressonância;
## - voo da essência: sem coleta, só a nave dona absorve, ponto órfão flutua, a outra nave herda no co-op;
## - ritmo com o bot: níveis por missão dentro da meta e no máximo um intervalo longo;
## - determinismo (mesmo hash nas mesmas entradas), co-op com um anel por nave;
## - revisão 13 intacta: o replay de tests/fixtures (c2m1 inteira pelo bot) reproduz hash, passos e as 2 bênçãos
##   fixas, sem essência nem evento de Ressonância.
## Chamado por tests/run_tests.gd (regras, sem autoloads).

const EMPTY := {"id": "resonance_test", "events": []}
const FIXTURE := "res://tests/fixtures/replay_c2m1_rev13.json"
## Meta do plano: 5 a 8 níveis por fase (o bot joga sem tomar dano e mata quase tudo: aceita até 8).
const PACE_MIN := 5
const PACE_MAX := 8
## Missões do ritmo (curta, longa com chefe comprido, fim de campanha) e o maior intervalo aceito entre níveis.
const PACE_MISSIONS: Array[StringName] = [&"c1m2", &"c5m3s", &"c10m2"]

var _tables: Dictionary = {}


func run_unit(check: Callable) -> void:
	_tables = Sim.load_tables()
	_basics(check)
	_upgrades(check)
	_cadence(check)
	_magnet(check)
	_blessings(check)
	_modes(check)
	_flight(check)
	_determinism(check)
	_coop(check)
	_fixture(check)
	_pacing(check)


func _sim(mission: Dictionary = EMPTY, rev: int = SimRevision.CURRENT, coop: bool = false) -> Sim:
	var load := Sim.default_loadout(&"falcon")
	load["rev"] = rev
	if coop:
		load["coop"] = true
		load["coop_ship"] = "manta"
	var sim := Sim.new()
	sim.setup(mission, _tables, load, 5)
	return sim


static func _events(sim: Sim, type: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ev: Dictionary in sim.take_events():
		if ev["type"] == type:
			out.append(ev)
	return out


## Soma `units` no anel da nave `who` até subir `levels` níveis.
static func _fill(sim: Sim, levels: int, who: int = 0) -> void:
	var ship := SimPower.ship_of(sim, who)
	var target := ship.resonance + levels
	while ship.resonance < target:
		sim.resonance.add(sim, who, sim.resonance.need(sim, ship.resonance + 1) - sim.resonance.essence[who])


func _basics(check: Callable) -> void:
	check.call(SimRevision.CURRENT >= SimResonance.REVISION, "Ressonância: ligada nas partidas novas")
	check.call(SimResonance.units_for(60) == 1 and SimResonance.units_for(450) == 3
			and SimResonance.units_for(3000) == SimResonance.KILL_MAX, "Ressonância: essência pelos pontos do inimigo")
	var sim := _sim()
	var grows := true
	for n: int in range(1, 10):
		grows = grows and sim.resonance.need(sim, n + 1) > sim.resonance.need(sim, n)
	check.call(grows and sim.resonance.need(sim, 1) == SimResonance.NEED_BASE, "Ressonância: cada anel pede um pouco mais")
	var coop := _sim(EMPTY, SimRevision.CURRENT, true)
	check.call(coop.resonance.need(coop, 1) < sim.resonance.need(sim, 1), "Ressonância: no co-op cada anel pede menos")
	var cycle: Array[StringName] = []
	for n: int in range(1, 9):
		cycle.append(SimResonance.upgrade_for(n))
	check.call(cycle == [&"rate", &"magnet", &"width", &"chain", &"rate", &"magnet", &"width", &"chain"],
			"Ressonância: melhorias em ciclo fixo (cadência, ímã, largura, Corrente)")
	sim.resonance.add(sim, 0, SimResonance.NEED_BASE - 1)
	check.call(sim.player.resonance == 0 and is_equal_approx(sim.player.essence_frac,
			float(SimResonance.NEED_BASE - 1) / SimResonance.NEED_BASE), "Ressonância: anel quase cheio, sem nível")
	sim.resonance.add(sim, 0, 1)
	var ups := _events(sim, &"resonance_level")
	check.call(sim.player.resonance == 1 and sim.player.essence_frac == 0.0 and ups.size() == 1
			and int(ups[0]["level"]) == 1 and ups[0]["upgrade"] == &"rate" and int(ups[0]["player"]) == 0,
			"Ressonância: anel cheio dá o nível 1 com o evento resonance_level")


func _upgrades(check: Callable) -> void:
	var sim := _sim()
	var window := sim.scoring.window
	_fill(sim, 4)
	check.call(is_equal_approx(sim.player.cadence, 1.0 + SimResonance.RATE_STEP)
			and is_equal_approx(sim.player.magnet, SimResonance.MAGNET_STEP)
			and is_equal_approx(sim.player.spread, 1.0 + SimResonance.WIDTH_STEP)
			and sim.scoring.window == window + SimResonance.CHAIN_FRAMES,
			"Ressonância: os 4 primeiros níveis dão cadência, ímã, largura e Corrente")
	# Bênção da Corrente depois: a janela soma as duas (a melhoria fica em mods.chain_window).
	sim.choose_blessing(&"nereus_sailor")
	check.call(sim.scoring.window == window + SimResonance.CHAIN_FRAMES + 12,
			"Ressonância: a bênção da Corrente soma, não apaga a melhoria (janela %d)" % sim.scoring.window)
	# Largura: o leque do Pulsar abre.
	var narrow := _spread_of(_sim())
	var wide := _spread_of(sim)
	check.call(wide > narrow * 1.05, "Ressonância: tiro mais largo (leque de %.1f para %.1f)" % [narrow, wide])


static func _spread_of(sim: Sim) -> float:
	var input := SimInput.new()
	input.fire = true
	sim.player.level = 2
	sim.step(input)
	var lo := INF
	var hi := -INF
	for i: int in range(sim.player_bullets.count):
		var a := rad_to_deg(sim.player_bullets.vel[i].angle())
		lo = minf(lo, a)
		hi = maxf(hi, a)
	return hi - lo


## +RATE_STEP de cadência vale ~+RATE_STEP de disparos na média, com intervalos inteiros; sem ela, o intervalo de antes.
func _cadence(check: Callable) -> void:
	var base := _shots(1.0)
	var faster := _shots(1.0 + SimResonance.RATE_STEP)
	var twice := _shots(1.0 + 2.0 * SimResonance.RATE_STEP)
	var one := roundi(100.0 * (1.0 + SimResonance.RATE_STEP))
	var two := roundi(100.0 * (1.0 + 2.0 * SimResonance.RATE_STEP))
	check.call(base == 100 and absi(faster - one) <= 1 and absi(twice - two) <= 1,
			"Ressonância: cadência com resto (%d, %d e %d disparos em 600 passos)" % [base, faster, twice])


static func _shots(cadence: float) -> int:
	var p := SimPlayer.new()
	p.cadence = cadence
	var pool := BulletPool.new(4096)
	var shots := 0
	for f: int in range(600):
		if WeaponFire.fire(p, pool, {"dps": [60, 90, 130, 175]}, f, 1.0, 1.0) > 0:
			shots += 1
		pool.clear()
	return shots


## Ímã da Ressonância: só a nave dona puxa; sem ímã nenhum, nada muda.
func _magnet(check: Callable) -> void:
	var sim := _sim(EMPTY, SimRevision.CURRENT, true)
	var far := sim.wing.pos + Vector2(0, -20)
	check.call(SimResonance.magnet_ship(sim, far) == null, "Ímã: sem melhoria ninguém puxa")
	sim.wing.magnet = 30.0
	check.call(SimResonance.magnet_ship(sim, far) == sim.wing, "Ímã: a ala puxa com o ímã dela")
	var p1 := sim.player.pos + Vector2(0, -20)
	check.call(SimResonance.magnet_ship(sim, p1) == null, "Ímã: o ímã da ala não vale para a nave 1")
	sim.player.magnet = 30.0
	check.call(SimResonance.magnet_ship(sim, p1) == sim.player, "Ímã: a nave 1 puxa com o dela")


## Bênção nos níveis 2, 5, 8..., depois que o chefe sai; o op "blessing" do roteiro é ignorado na revisão 14.
func _blessings(check: Callable) -> void:
	var sim := _sim()
	_fill(sim, 1)
	sim.step(SimInput.new())
	check.call(sim.offer.is_empty() and sim.resonance.pending == 0, "Bênção: nada antes do nível 2")
	_fill(sim, 1)
	check.call(sim.resonance.pending == 1, "Bênção: o nível 2 pede a oferta")
	sim.spawn_boss(StringName(String((_tables["bosses"] as Dictionary).keys()[0])), false)
	sim.step(SimInput.new())
	check.call(sim.offer.is_empty() and sim.resonance.pending == 1, "Bênção: com chefe na tela a oferta espera")
	sim.boss = null
	sim.step(SimInput.new())
	check.call(sim.offer.size() == 3 and sim.resonance.pending == 0, "Bênção: sem chefe a oferta de 1 entre 3 entra")
	_golden_hold(check)
	var pick := SimInput.new()
	pick.choice = 0
	sim.step(pick)
	_fill(sim, 3)
	sim.step(SimInput.new())
	check.call(sim.offer.size() == 3 and sim.mods.taken.size() == 1, "Bênção: de novo no nível 5")
	var scripted := {"id": "resonance_blessing", "events": [{"op": "blessing", "t": 0.05}, {"op": "end", "t": 30.0}]}
	for rev: int in [SimRevision.CURRENT, SimResonance.REVISION - 1]:
		var s := _sim(scripted, rev)
		for _k: int in range(20):
			s.step(SimInput.new())
		check.call(s.offer.is_empty() == (rev >= SimResonance.REVISION),
				"Bênção: op do roteiro %s na revisão %d" % ["ignorado" if rev >= SimResonance.REVISION else "vale", rev])


## Corrente Dourada no ar: a oferta (que pausa a partida) espera os 12 s do cardume e entra quando ela acaba.
func _golden_hold(check: Callable) -> void:
	var sim := _sim()
	sim.stage.golden.end_frame = sim.frame + 30
	_fill(sim, 2)
	sim.step(SimInput.new())
	check.call(sim.offer.is_empty() and sim.resonance.pending == 1, "Bênção: na Corrente Dourada a oferta espera")
	sim.stage.golden.end_frame = -1
	sim.step(SimInput.new())
	check.call(sim.offer.size() == 3 and sim.resonance.pending == 0, "Bênção: a oferta entra quando a Corrente acaba")


func _modes(check: Callable) -> void:
	var survival := _sim(Modes.survival(3))
	check.call(survival.resonance.enabled and not survival.resonance.owns_blessings,
			"Modos: Sobrevivência sobe de nível e fica com as bênçãos fixas")
	_fill(survival, 3)
	check.call(survival.resonance.pending == 0, "Modos: na Sobrevivência o nível 3 não pede bênção")
	var abyss := _sim(Modes.abyss(3))
	check.call(not abyss.resonance.enabled, "Modos: Abismo Infinito sem Ressonância")
	var old := _sim(EMPTY, SimResonance.REVISION - 1)
	check.call(not old.resonance.enabled and not old.resonance.owns_blessings, "Revisão 13: Ressonância desligada")


## Voo: os pontos saem do abate, voam sozinhos e só a nave dona absorve; morta, o ponto flutua.
func _flight(check: Callable) -> void:
	var sim := _sim()
	sim.resonance.spawn(sim, Vector2(135, 80), 5)
	check.call(sim.essence_points.size() == SimResonance.SPLIT_MAX, "Voo: 5 de essência saem em 3 pontos")
	var total := 0
	for pt: Dictionary in sim.essence_points:
		total += int(pt["amount"])
	check.call(total == 5, "Voo: a essência se divide sem perder nada")
	var arrived := 0
	var frames := 0
	while not sim.essence_points.is_empty() and frames < 300:
		sim.step(SimInput.new())
		frames += 1
		for ev: Dictionary in _events(sim, &"essence"):
			arrived += int(ev["amount"])
	check.call(sim.essence_points.is_empty() and arrived == 5 and sim.resonance.essence[0] == 5 and frames < 120,
			"Voo: tudo chega sozinho na nave em %d passos" % frames)
	sim.resonance.spawn(sim, Vector2(135, 80), 3)
	sim.player.alive = false
	for _k: int in range(120):
		sim.resonance.step(sim)
	check.call(sim.essence_points.size() == 3 and sim.resonance.essence[0] == 5,
			"Voo: nave caída não absorve, a essência flutua")
	var coop := _sim(EMPTY, SimRevision.CURRENT, true)
	coop.resonance.spawn(coop, coop.wing.pos + Vector2(0, -60), 2)
	check.call(int(coop.essence_points[0]["player"]) == 1, "Voo: no co-op a essência vai para a nave mais perto")
	coop.wing.alive = false
	for _k: int in range(150):
		coop.resonance.step(coop)
	check.call(coop.essence_points.is_empty() and coop.resonance.essence[0] == 2 and coop.resonance.essence[1] == 0,
			"Voo: a ala caiu e a nave 1 herda a essência dela")


func _bot_run(mission: Dictionary, load: Dictionary, frames: int) -> Sim:
	var sim := Sim.new()
	sim.setup(mission, _tables, load, 7)
	var bot := BotPilot.new()
	var mate := BotPilot.new()
	while not sim.finished and sim.frame < frames:
		sim.step(bot.decide(sim), mate.decide_wing(sim) if sim.wing != null else null)
		sim.take_events()
	return sim


func _determinism(check: Callable) -> void:
	var mission := Sim.load_mission(&"c3m1")
	var load := Sim.default_loadout(&"falcon")
	var a := _bot_run(mission, load.duplicate(), 3600)
	var b := _bot_run(mission, load.duplicate(), 3600)
	check.call(a.state_hash() == b.state_hash() and a.player.resonance >= 1,
			"Determinismo: mesma entrada, mesmo hash com a Ressonância (nível %d em 60 s)" % a.player.resonance)
	a.resonance.essence[0] += 1
	check.call(a.state_hash() != b.state_hash(), "Determinismo: o anel entra no hash na revisão 14")
	var old := _sim(EMPTY, SimResonance.REVISION - 1)
	var before := old.state_hash()
	old.resonance.essence[0] = 7
	check.call(old.state_hash() == before, "Determinismo: na revisão 13 o anel não entra no hash")


## Co-op: cada nave com o próprio anel e os próprios níveis; mesmas entradas, mesmo hash.
func _coop(check: Callable) -> void:
	var mission := Sim.load_mission(&"c2m1")
	var load := Sim.default_loadout(&"falcon")
	load["coop"] = true
	load["coop_ship"] = "manta"
	var a := _bot_run(mission, load.duplicate(), 4800)
	var b := _bot_run(mission, load.duplicate(), 4800)
	check.call(a.player.resonance >= 1 and a.wing.resonance >= 1 and a.state_hash() == b.state_hash(),
			"Co-op: as duas naves sobem (nave 1 nível %d, ala nível %d) e o hash se repete" % [a.player.resonance,
			a.wing.resonance])
	check.call(is_equal_approx(a.wing.cadence, 1.0 + SimResonance.RATE_STEP * ceili(a.wing.resonance / 4.0)),
			"Co-op: a ala tem as melhorias dela")


func _fixture(check: Callable) -> void:
	var json := JSON.new()
	var ok := json.parse(FileAccess.get_file_as_string(FIXTURE)) == OK and typeof(json.data) == TYPE_DICTIONARY
	check.call(ok, "Replay da revisão 13: o arquivo de teste abre")
	if not ok:
		return
	var data: Dictionary = json.data
	var rec := Replay.from_dict(data)
	var sim := rec.make_sim()
	var blessings := 0
	var resonance := 0
	var essence := 0
	rec.rewind()
	var input := rec.next_input()
	while input != null:
		sim.step(input)
		for ev: Dictionary in sim.take_events():
			match ev["type"]:
				&"blessing":
					blessings += 1
				&"resonance_level":
					resonance += 1
				&"essence":
					essence += 1
		essence += sim.essence_points.size()
		input = rec.next_input()
	check.call(SimRevision.of(rec.loadout) == 13 and sim.frame == int(data["frames"])
			and sim.state_hash() == String(data["hash"]),
			"Replay da revisão 13 (c2m1 inteira): mesmo hash no passo %d" % sim.frame)
	check.call(blessings == 2 and int(data["blessings"]) == 2 and resonance == 0 and essence == 0,
			"Replay da revisão 13: as 2 bênçãos fixas do roteiro, sem essência nem nível")


## Ritmo com o bot: missões inteiras na revisão atual, entre PACE_MIN e PACE_MAX níveis e pelo menos uma bênção.
func _pacing(check: Callable) -> void:
	for id: StringName in PACE_MISSIONS:
		var sim := Sim.new()
		sim.setup(Sim.load_mission(id), _tables, Sim.default_loadout(&"falcon"), 7)
		var bot := BotPilot.new()
		var times: Array[int] = []
		var blessings := 0
		while not sim.finished and sim.frame < 36000:
			sim.step(bot.decide(sim))
			for ev: Dictionary in sim.take_events():
				if ev["type"] == &"resonance_level":
					times.append(int(ev["frame"]))
				elif ev["type"] == &"blessing":
					blessings += 1
		check.call(times.size() >= PACE_MIN and times.size() <= PACE_MAX and blessings >= 1,
				"Ritmo: %s com %d níveis e %d bênçãos em %.0f s" % [id, times.size(), blessings, sim.frame / 60.0])
