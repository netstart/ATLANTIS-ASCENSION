extends RefCounted
## Testes do Mar à vista (1.42; plano 09 item L; SeaState, revisão 13 da Sim):
## - limiares: Calmo < 0,5 ≤ Agitado < 0,75 ≤ Revolto < teto ≤ Tempestade; Fúria com 90 s seguidos no teto;
## - multiplicador das pérolas ×1 a ×1,5 em décimos inteiros, arredondado para baixo só no total;
## - evento sea_state {state, prev} a cada troca, subindo e descendo (o dano no teto cai para Revolto);
## - Brisa (sem rank) fica Calma; revisão 12 sem eventos, pérolas cruas e o hash de antes;
## - o replay da revisão 12 (tests/fixtures, c1m2 inteira pelo bot) reproduz o mesmo hash, as mesmas 306 pérolas e
##   nenhum evento do Mar.
## Chamado por tests/run_tests.gd (regras, sem autoloads).

const EMPTY := {"id": "sea_state_test", "events": []}
const FIXTURE := "res://tests/fixtures/replay_c1m2_rev12.json"
const FIXTURE_PEARLS := 306

var _tables: Dictionary = {}


func run_unit(check: Callable) -> void:
	_tables = Sim.load_tables()
	_thresholds(check)
	_climb(check)
	_pearls(check)
	_old_rules(check)
	_fixture(check)


func _sim(rev: int = SimRevision.CURRENT, difficulty: String = "normal") -> Sim:
	var load := Sim.default_loadout(&"falcon")
	load["rev"] = rev
	load["difficulty"] = difficulty
	var sim := Sim.new()
	sim.setup(EMPTY, _tables, load, 5)
	return sim


static func _sea_events(sim: Sim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ev: Dictionary in sim.take_events():
		if ev["type"] == &"sea_state":
			out.append(ev)
	return out


func _thresholds(check: Callable) -> void:
	var cases := [[0.0, 0, SeaState.CALM], [0.3, 0, SeaState.CALM], [0.4999, 0, SeaState.CALM],
			[0.5, 0, SeaState.CHOPPY], [0.7499, 0, SeaState.CHOPPY], [0.75, 0, SeaState.ROUGH],
			[0.998, 0, SeaState.ROUGH], [1.0, 0, SeaState.STORM], [1.0, SeaState.FURY_FRAMES - 1, SeaState.STORM],
			[1.0, SeaState.FURY_FRAMES, SeaState.FURY], [0.75, SeaState.FURY_FRAMES, SeaState.ROUGH]]
	for c: Array in cases:
		check.call(SeaState.state_for(float(c[0]), int(c[1])) == int(c[2]),
				"Mar: rank %.4f com %d passos no teto é %s" % [c[0], c[1], SeaState.IDS[int(c[2])]])
	var mults := [1.0, 1.1, 1.2, 1.3, 1.5]
	for s: int in range(5):
		check.call(is_equal_approx(SeaState.mult(s), mults[s]), "Mar: %s multiplica as pérolas por %.2f" % [
				SeaState.IDS[s], mults[s]])
	check.call(SeaState.FURY_FRAMES == 90 * 60, "Mar: a Fúria pede 90 s no teto")


## A nave no nível 3 faz o rank subir até o teto: Agitado, Revolto e Tempestade, um evento por degrau; 90 s no teto
## dão a Fúria; um dano no teto volta a Revolto e zera a conta.
func _climb(check: Callable) -> void:
	var sim := _sim()
	sim.player.level = 3
	sim.player.invuln = 999999
	var seen: Array[int] = []
	var prevs: Array[int] = []
	var guard := 0
	while sim.sea_state() != SeaState.STORM and guard < 60 * 120:
		sim.step(SimInput.new())
		for ev: Dictionary in _sea_events(sim):
			seen.append(int(ev["state"]))
			prevs.append(int(ev["prev"]))
		guard += 1
	check.call(seen == [SeaState.CHOPPY, SeaState.ROUGH, SeaState.STORM] and prevs == [SeaState.CALM,
			SeaState.CHOPPY, SeaState.ROUGH], "Mar: subindo, um evento por degrau (%s, de %s)" % [seen, prevs])
	check.call(sim.rank >= SeaState.RISE[2] and sim.sea.peak == SeaState.STORM, "Mar: Tempestade no teto do rank")
	for k: int in range(SeaState.FURY_FRAMES - sim.sea.at_max - 1):
		sim.step(SimInput.new())
	check.call(sim.sea_state() == SeaState.STORM and _sea_events(sim).is_empty(), "Mar: ainda Tempestade 1 passo antes")
	sim.step(SimInput.new())
	var fury := _sea_events(sim)
	check.call(sim.sea_state() == SeaState.FURY and fury.size() == 1 and int(fury[0]["prev"]) == SeaState.STORM,
			"Mar: Fúria com 90 s no teto")
	sim.player.invuln = 0
	sim._player_hit(&"bullet")
	# A pausa de impacto do dano (hitstop) segura o passo; o Mar troca no primeiro passo depois dela.
	sim.player.invuln = 999999
	for k: int in range(sim.hitstop + 1):
		sim.step(SimInput.new())
	var calm := _sea_events(sim)
	check.call(sim.sea_state() == SeaState.ROUGH and sim.sea.at_max == 0 and calm.size() == 1
			and int(calm[0]["prev"]) == SeaState.FURY and sim.sea.peak == SeaState.FURY,
			"Mar: um dano na Fúria volta a Revolto e zera o teto (pico guardado)")
	var breeze := _sim(SimRevision.CURRENT, "brisa")
	breeze.player.level = 3
	for k: int in range(60 * 60):
		breeze.step(SimInput.new())
	check.call(breeze.sea_state() == SeaState.CALM and _sea_events(breeze).is_empty(), "Mar: a Brisa (sem rank) é Calma")


## Cada pérola vale os décimos do estado em que foi pega; o resultado arredonda só o total, para baixo.
func _pearls(check: Callable) -> void:
	var sim := _sim()
	var expected := 0
	for s: int in range(5):
		sim.sea.state = s
		for k: int in range(3):
			sim.collect(&"pearl", 0, sim.player)
		expected += 3 * SeaState.TENTHS[s]
	check.call(sim.sea.tenths == expected and sim.scoring.pearls == 15, "Mar: 3 pérolas em cada estado (%d décimos)"
			% sim.sea.tenths)
	var r := sim.result()
	check.call(int(r["pearls"]) == floori(expected / 10.0) and int(r["pearls_raw"]) == 15,
			"Mar: o resultado dá %d pérolas por 15 recolhidas" % int(r["pearls"]))
	var odd := _sim()
	odd.sea.state = SeaState.CHOPPY
	for k: int in range(3):
		odd.collect(&"pearl", 0, odd.player)
	check.call(int(odd.result()["pearls"]) == 3, "Mar: 3 pérolas ×1,1 dão 3 (33 décimos, arredondado para baixo)")
	var fury := _sim()
	fury.sea.state = SeaState.FURY
	for k: int in range(20):
		fury.collect(&"pearl", 0, fury.player)
	check.call(int(fury.result()["pearls"]) == 30, "Mar: 20 pérolas na Fúria dão 30")
	# A economia vê as pérolas multiplicadas (a carteira recebe 1 a cada 10).
	var gain := floori(int(fury.result()["pearls"]) / float(Economy.PEARLS_PER_WALLET))
	check.call(gain == 3, "Mar: as 30 pérolas da Fúria viram 3 na carteira")


func _old_rules(check: Callable) -> void:
	var old := _sim(12)
	old.player.level = 3
	old.player.invuln = 999999
	var events := 0
	for k: int in range(60 * 60):
		old.step(SimInput.new())
		events += _sea_events(old).size()
	check.call(not old.sea.enabled and events == 0 and old.sea_state() == SeaState.CALM and old.rank >= SeaState.RISE[2],
			"Mar: na revisão 12 o rank sobe igual, sem estados nem eventos")
	old.sea.state = SeaState.FURY
	for k: int in range(10):
		old.collect(&"pearl", 0, old.player)
	check.call(int(old.result()["pearls"]) == 10, "Mar: na revisão 12 as pérolas não são multiplicadas")
	# O hash da revisão 12 não ganha as partes do Mar; o da 13 ganha.
	var a := _sim(12)
	var b := _sim(12)
	b.sea.tenths = 999
	var c := _sim()
	var d := _sim()
	d.sea.tenths = 999
	check.call(a.state_hash() == b.state_hash() and c.state_hash() != d.state_hash(),
			"Mar: só a revisão 13 põe o Mar no hash")


func _fixture(check: Callable) -> void:
	var json := JSON.new()
	var ok := json.parse(FileAccess.get_file_as_string(FIXTURE)) == OK and typeof(json.data) == TYPE_DICTIONARY
	check.call(ok, "Replay da revisão 12: o arquivo de teste abre")
	if not ok:
		return
	var data: Dictionary = json.data
	var rec := Replay.from_dict(data)
	var sim := rec.make_sim()
	var events := 0
	rec.rewind()
	var input := rec.next_input()
	while input != null:
		sim.step(input)
		events += _sea_events(sim).size()
		input = rec.next_input()
	check.call(SimRevision.of(rec.loadout) == 12 and sim.frame == int(data["frames"])
			and sim.state_hash() == String(data["hash"]) and events == 0,
			"Replay da revisão 12 (c1m2 inteira, rank no teto): mesmo hash no passo %d e nenhum evento do Mar" % sim.frame)
	check.call(int(sim.result()["pearls"]) == FIXTURE_PEARLS and int(data["pearls"]) == FIXTURE_PEARLS,
			"Replay da revisão 12: as mesmas %d pérolas, sem multiplicador" % FIXTURE_PEARLS)
