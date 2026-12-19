extends RefCounted
## Testes de "Sentir o poder" (1.41; plano 09, Pilar D itens 1, 4 e 5 e item J; SimPower e SimSquad, revisão 12 da Sim):
## - abertura igual: os níveis 1 ao teto atiram com o mesmo dano e as mesmas balas da revisão 11 (Pulsar nível 1:
##   3 tiros de 2,0), em todas as armas;
## - asas de fogo só no teto (e na Ascensão), só na revisão 12;
## - Ascensão: só com o chefe intermediário (o dos núcleos de força) caindo com a arma no teto; nunca com elite, fora
##   do teto, no Boss Rush ou na revisão 11; o núcleo no teto é Sobrecarga; dano 15% acima do teto; o dano a tira;
## - bolha de poder: nasce do nível perdido, sobe, é recapturada (devolve o nível) ou some em 3 s; nível 1 não solta;
##   no co-op só a nave que perdeu a recupera;
## - Sobrecarga: orbe no máximo dá 1 s de tiro 1,3x, uma medalha e Corrente;
## - drones de escolta: entram com as cápsulas (até 3; a quarta vira bônus), seguem a nave, atiram com ela, o último se
##   sacrifica no lugar do nível; no co-op são de quem resgatou; o resultado conta os que chegaram ao fim;
## - determinismo (duas partidas do bot com o mesmo hash) e o replay da revisão 11 (tests/fixtures) com o mesmo hash
##   e sem nenhum evento novo.
## Chamado por tests/run_tests.gd (regras, sem autoloads).

const EMPTY := {"id": "surge_test", "events": []}
## Replay da c4m1 na revisão 11 (bot, semente 7, missão inteira, entrada em múltiplos de 1/8), gravado antes da 12.
const FIXTURE := "res://tests/fixtures/replay_c4m1_rev11.json"
const NEW_EVENTS: Array[StringName] = [&"ascend", &"overdrive", &"power_bubble", &"power_recapture", &"bubble_lost",
		&"drone_join", &"drone_sacrifice", &"pod_bonus"]
const MID_BOSS := &"mid_magma_crab"
const ELITE_BOSS := &"elite_coral_ram_c4"
const BOT_FRAMES := 80 * 60

var _tables: Dictionary = {}


func run_unit(check: Callable) -> void:
	_tables = Sim.load_tables()
	_opening(check)
	_wings(check)
	_ascension(check)
	_bubble(check)
	_overdrive(check)
	_squad(check)
	_coop(check)
	_determinism(check)
	_fixture(check)


func _sim(ship: StringName = &"falcon", rev: int = SimRevision.CURRENT, coop: bool = false,
		mission: Dictionary = EMPTY) -> Sim:
	var load := Sim.default_loadout(ship)
	load["rev"] = rev
	if coop:
		load["coop"] = true
		load["coop_ship"] = "falcon"
	var sim := Sim.new()
	sim.setup(mission, _tables, load, 5)
	return sim


static func _fire() -> SimInput:
	var input := SimInput.new()
	input.fire = true
	return input


## Balas do jogador no campo, por tipo: [tipo, dano] de cada uma, na ordem do pool.
static func _shots(sim: Sim) -> Array:
	var out := []
	for i: int in range(sim.player_bullets.count):
		out.append([sim.player_bullets.kind[i], snappedf(sim.player_bullets.damage[i], 0.0001)])
	return out


static func _kinds(sim: Sim, id: StringName) -> int:
	var n := 0
	for i: int in range(sim.player_bullets.count):
		if sim.player_bullets.kind[i] == BulletKinds.player_index(id):
			n += 1
	return n


## `frames` passos atirando com a arma `weapon` no nível `level`; devolve as balas (sem as das asas), em ordem (as
## das asas mudam a ordem do pool quando as balas somem).
func _volley(rev: int, weapon: StringName, level: int, frames: int) -> Array:
	var sim := _sim(&"falcon", rev)
	sim.player.weapon = weapon
	sim.player.level = level
	for k: int in range(frames):
		sim.step(_fire())
	var main := []
	for shot: Array in _shots(sim):
		if int(shot[0]) != BulletKinds.player_index(&"shot_wing"):
			main.append(shot)
	main.sort()
	return main


static func _events(sim: Sim, type: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ev: Dictionary in sim.take_events():
		if ev["type"] == type:
			out.append(ev)
	return out


# --- Abertura e asas -------------------------------------------------------------------------------

func _opening(check: Callable) -> void:
	var first := _volley(SimRevision.CURRENT, &"pulsar", 1, 1)
	var same := first.size() == 3
	for shot: Array in first:
		same = same and is_equal_approx(float(shot[1]), 2.0)
	check.call(same, "Poder: Pulsar nível 1 segue com 3 tiros de 2,0 (%s)" % [first])
	for weapon: StringName in [&"pulsar", &"plasma", &"railgun"]:
		var sim := _sim()
		sim.player.weapon = weapon
		for level: int in range(1, sim.player.max_level() + 1):
			var old := _volley(11, weapon, level, 30)
			var now := _volley(SimRevision.CURRENT, weapon, level, 30)
			check.call(old == now and not now.is_empty(),
					"Poder: %s nível %d atira igual à revisão 11 (%d balas)" % [weapon, level, now.size()])
	# Laser: o mesmo dano no alvo em 1 s, nível 1, nas duas revisões.
	var hp: Array[float] = []
	for rev: int in [11, SimRevision.CURRENT]:
		var sim := _sim(&"manta", rev)
		var e := _dummy(sim, sim.player.pos + Vector2(0, -120))
		for k: int in range(60):
			sim.step(_fire())
		hp.append(e.hp)
	check.call(hp[0] == hp[1] and hp[0] < 5000.0, "Poder: Laser nível 1 tira o mesmo dano da revisão 11 (%s)" % [hp])


func _wings(check: Callable) -> void:
	var sim := _sim()
	var cap := sim.player.max_level()
	sim.player.level = cap - 1
	for k: int in range(SimPower.WING_INTERVAL * 2):
		sim.step(_fire())
	check.call(_kinds(sim, &"shot_wing") == 0 and not sim.player.wings_firing(),
			"Asas de fogo: abaixo do teto não atiram")
	sim.player.level = cap
	for k: int in range(SimPower.WING_INTERVAL * 2):
		sim.step(_fire())
	check.call(_kinds(sim, &"shot_wing") >= 2 and sim.player.wings_firing(), "Asas de fogo: no teto atiram aos pares")
	var idle := _sim()
	idle.player.level = cap
	var hold := SimInput.new()
	hold.fire = false
	for k: int in range(SimPower.WING_INTERVAL * 2):
		idle.step(hold)
	check.call(_kinds(idle, &"shot_wing") == 0, "Asas de fogo: só atiram com o tiro apertado")
	var old := _sim(&"falcon", 11)
	old.player.level = cap
	for k: int in range(SimPower.WING_INTERVAL * 2):
		old.step(_fire())
	check.call(_kinds(old, &"shot_wing") == 0 and not old.player.wings_firing(), "Asas de fogo: nada na revisão 11")


# --- Ascensão ----------------------------------------------------------------------------------------

func _boss(id: StringName) -> SimBoss:
	var b := SimBoss.new()
	b.setup((_tables["bosses"] as Dictionary)[id], _tables["patterns"])
	return b


func _ascension(check: Callable) -> void:
	var sim := _sim()
	var cap := sim.player.max_level()
	sim.player.level = cap - 1
	sim.on_boss_defeated(_boss(MID_BOSS))
	check.call(not sim.player.ascended and sim.player.level == cap - 1 and _events(sim, &"ascend").is_empty(),
			"Ascensão: o chefe intermediário fora do teto não a dá")
	var at_cap := _sim()
	at_cap.player.level = cap
	at_cap.on_boss_defeated(_boss(ELITE_BOSS))
	check.call(not at_cap.player.ascended, "Ascensão: elite no teto não a dá")
	at_cap.on_boss_defeated(_boss(MID_BOSS))
	var up := _events(at_cap, &"ascend")
	check.call(at_cap.player.ascended and at_cap.player.level == cap + 1 and up.size() == 1
			and int(up[0]["level"]) == cap + 1 and int(up[0]["player"]) == 0,
			"Ascensão: o chefe intermediário no teto sobe para o nível %d" % (cap + 1))
	# Dano: 15% acima do teto (a Ascensão usa a tabela do teto).
	var base := _volley(SimRevision.CURRENT, &"pulsar", cap, 1)
	var risen := _sim()
	risen.player.level = cap
	SimPower.ascend(risen, risen.player)
	risen.step(_fire())
	var gold := []
	for shot: Array in _shots(risen):
		if int(shot[0]) == BulletKinds.player_index(&"shot_pulsar"):
			gold.append(shot)
	check.call(not gold.is_empty() and absf(float(gold[0][1]) - float(base[0][1]) * SimPower.ASCEND_MULT) < 0.001,
			"Ascensão: tiro 15%% mais forte que o teto (%s contra %s)" % [gold[0][1] if not gold.is_empty() else 0.0,
			base[0][1]])
	# Orbe de outra cor mantém a Ascensão; um dano a tira e a bolha leva o nível dela.
	at_cap.player.collect_orb(&"plasma")
	check.call(at_cap.player.ascended and at_cap.player.level == at_cap.player.max_level() + 1,
			"Ascensão: trocar de arma não a perde")
	at_cap.player.weapon = &"pulsar"
	at_cap.player.level = cap + 1
	at_cap.player.invuln = 0
	at_cap._player_hit(&"bullet")
	check.call(not at_cap.player.ascended and at_cap.player.level == cap and at_cap.power_bubbles.size() == 1
			and int(at_cap.power_bubbles[0]["level"]) == cap + 1, "Ascensão: o dano volta ao teto e a bolha a guarda")
	# O núcleo de força (do intermediário ou do elite) no teto é Sobrecarga, não Ascensão; no Boss Rush e na revisão
	# 11, nada.
	var core := _sim()
	core.player.level = cap
	core.collect(&"power", 0, core.player)
	check.call(not core.player.ascended and core.player.overdrive > 0, "Ascensão: o núcleo no teto é Sobrecarga")
	var rush := _sim(&"falcon", SimRevision.CURRENT, false, {"id": "boss_rush:0", "events": []})
	rush.player.level = cap
	rush.on_boss_defeated(_boss(MID_BOSS))
	rush.collect(&"power", 0, rush.player)
	check.call(not rush.player.ascended and rush.player.level == cap, "Ascensão: nada no Boss Rush")
	var old := _sim(&"falcon", 11)
	old.player.level = cap
	old.on_boss_defeated(_boss(MID_BOSS))
	old.collect(&"power", 0, old.player)
	check.call(not old.player.ascended and old.player.level == cap, "Ascensão: nada na revisão 11")


# --- Bolha de poder ----------------------------------------------------------------------------------

func _bubble(check: Callable) -> void:
	var sim := _sim()
	sim.player.level = 3
	sim._player_hit(&"bullet")
	var made := _events(sim, &"power_bubble")
	check.call(sim.player.level == 2 and sim.power_bubbles.size() == 1 and made.size() == 1
			and int(made[0]["level"]) == 3 and int(made[0]["player"]) == 0, "Bolha de poder: o nível perdido vira bolha")
	var start: Vector2 = sim.power_bubbles[0]["pos"]
	for k: int in range(SimPower.BUBBLE_ARM + 10):
		sim.step(SimInput.new())
		sim.player.pos = Vector2(30, 400)
	var risen: Vector2 = sim.power_bubbles[0]["pos"]
	check.call(risen.y < start.y and is_equal_approx(risen.x, start.x), "Bolha de poder: sobe devagar")
	sim.player.pos = risen
	sim.step(SimInput.new())
	var back := _events(sim, &"power_recapture")
	check.call(sim.player.level == 3 and sim.power_bubbles.is_empty() and back.size() == 1
			and int(back[0]["level"]) == 3, "Bolha de poder: tocar nela devolve o nível")
	var lost := _sim()
	lost.player.level = 2
	lost._player_hit(&"bullet")
	lost.player.pos = Vector2(30, 420)
	var gone := 0
	# Mais uns passos: a pausa de impacto do dano não conta.
	for k: int in range(SimPower.BUBBLE_FRAMES + 12):
		lost.step(SimInput.new())
		gone += _events(lost, &"bubble_lost").size()
	check.call(lost.player.level == 1 and lost.power_bubbles.is_empty() and gone == 1,
			"Bolha de poder: some em 3 s sem ser tocada")
	var low := _sim()
	low._player_hit(&"bullet")
	check.call(low.power_bubbles.is_empty(), "Bolha de poder: nível 1 não solta bolha")
	var old := _sim(&"falcon", 11)
	old.player.level = 3
	old._player_hit(&"bullet")
	check.call(old.power_bubbles.is_empty() and old.player.level == 2, "Bolha de poder: nada na revisão 11")


# --- Sobrecarga --------------------------------------------------------------------------------------

func _overdrive(check: Callable) -> void:
	var sim := _sim()
	sim.player.level = sim.player.max_level()
	var medals := sim.scoring.medals
	var charge := sim.player.power_charge
	sim.collect(&"orb", 0, sim.player)
	var events := sim.take_events()
	var orb := false
	var over := 0
	for ev: Dictionary in events:
		if ev["type"] == &"orb":
			orb = bool(ev["overdrive"])
		elif ev["type"] == &"overdrive":
			over = int(ev["frames"])
	check.call(orb and over == SimPower.OVERDRIVE_FRAMES and sim.player.overdrive == SimPower.OVERDRIVE_FRAMES,
			"Sobrecarga: orbe no teto liga 1 s de tiro forte")
	check.call(sim.scoring.medals == medals + 1 and is_equal_approx(sim.player.power_charge,
			charge + SimPower.OVERDRIVE_CHARGE), "Sobrecarga: uma medalha e mais Corrente")
	check.call(is_equal_approx(sim.player.shot_mult(), SimPower.OVERDRIVE_MULT), "Sobrecarga: tiro 1,3x")
	for k: int in range(SimPower.OVERDRIVE_FRAMES):
		sim.step(SimInput.new())
	check.call(sim.player.overdrive == 0 and sim.player.shot_mult() == 1.0, "Sobrecarga: acaba em 1 s")
	var below := _sim()
	below.collect(&"orb", 0, below.player)
	check.call(below.player.overdrive == 0 and below.player.level == 2, "Sobrecarga: abaixo do máximo o orbe sobe o nível")
	var old := _sim(&"falcon", 11)
	old.player.level = old.player.max_level()
	old.collect(&"orb", 0, old.player)
	check.call(old.player.overdrive == 0 and old.scoring.medals == 0, "Sobrecarga: nada na revisão 11")


# --- Drones de escolta -------------------------------------------------------------------------------

func _squad(check: Callable) -> void:
	var sim := _sim()
	for k: int in range(SimSquad.MAX):
		sim.collect(&"capsule", 0, sim.player)
	var joined := _events(sim, &"drone_join")
	check.call(sim.player.drones.size() == SimSquad.MAX and joined.size() == SimSquad.MAX
			and int(joined[-1]["count"]) == SimSquad.MAX, "Escolta: cada cápsula vira um drone, até 3")
	var score := sim.scoring.score
	sim.collect(&"capsule", 0, sim.player)
	var bonus := _events(sim, &"pod_bonus")
	check.call(sim.player.drones.size() == SimSquad.MAX and bonus.size() == 1
			and sim.scoring.score >= score + int(bonus[0]["score"]) and int(bonus[0]["score"]) > 0,
			"Escolta: a quarta cápsula vira bônus de pontos")
	# Fila: a nave anda para a direita e os drones vêm atrás, em ordem, sem encostar nela.
	var right := SimInput.new()
	right.axis = Vector2(1, 0)
	for k: int in range(40):
		sim.step(right)
	var trail := true
	for k: int in range(sim.player.drones.size()):
		var d: Vector2 = sim.player.drones[k]
		var ahead: Vector2 = sim.player.pos if k == 0 else sim.player.drones[k - 1]
		trail = trail and d.x < ahead.x - 4.0
	check.call(trail, "Escolta: os drones seguem a nave em fila (%s, nave %s)" % [sim.player.drones, sim.player.pos])
	for k: int in range(SimSquad.INTERVAL * 2):
		sim.step(_fire())
	check.call(_kinds(sim, &"shot_escort") >= SimSquad.MAX, "Escolta: os drones atiram com a nave")
	# Dano: o último drone se sacrifica no lugar do nível; sem drone, o nível cai.
	sim.take_events()
	sim.player.level = 3
	var hull := sim.player.hull
	sim._player_hit(&"bullet")
	var gone := _events(sim, &"drone_sacrifice")
	check.call(sim.player.drones.size() == SimSquad.MAX - 1 and sim.player.level == 3 and sim.player.hull == hull - 1
			and gone.size() == 1 and sim.power_bubbles.is_empty(), "Escolta: o último drone se sacrifica no lugar do nível")
	var bare := _sim()
	bare.player.level = 3
	bare.collect(&"capsule", 0, bare.player)
	bare._player_hit(&"bullet")
	bare._player_hit(&"bullet")
	check.call(bare.player.drones.is_empty() and bare.player.level == 2 and bare.power_bubbles.size() == 1,
			"Escolta: primeiro o drone, depois o nível")
	check.call(int(sim.result()["drones"]) == SimSquad.MAX - 1, "Escolta: o resultado conta os drones no fim")
	var old := _sim(&"falcon", 11)
	old.collect(&"capsule", 0, old.player)
	check.call(old.player.drones.is_empty() and old.rescued == 1 and int(old.result()["drones"]) == 0,
			"Escolta: na revisão 11 a cápsula só conta o resgate")


# --- Co-op -------------------------------------------------------------------------------------------

func _coop(check: Callable) -> void:
	var sim := _sim(&"falcon", SimRevision.CURRENT, true)
	sim.collect(&"capsule", 0, sim.wing)
	var join := _events(sim, &"drone_join")
	check.call(sim.wing.drones.size() == 1 and sim.player.drones.is_empty() and join.size() == 1
			and int(join[0]["player"]) == 1, "Escolta co-op: o drone é de quem resgatou")
	sim._player_hit(&"bullet", sim.wing)
	check.call(sim.wing.drones.is_empty() and sim.wing.level == 1 and sim.player.drones.is_empty(),
			"Escolta co-op: o drone da ala se sacrifica por ela")
	var bub := _sim(&"falcon", SimRevision.CURRENT, true)
	bub.wing.level = 3
	bub.player.level = 3
	bub._player_hit(&"bullet", bub.wing)
	check.call(bub.wing.level == 2 and bub.player.level == 3 and bub.power_bubbles.size() == 1
			and int(bub.power_bubbles[0]["player"]) == 1, "Bolha co-op: a bolha é da nave atingida")
	while int(bub.power_bubbles[0]["age"]) < SimPower.BUBBLE_ARM:
		bub.step(SimInput.new())
	var at: Vector2 = bub.power_bubbles[0]["pos"]
	bub.player.pos = at
	bub.wing.pos = Vector2(240, 420)
	bub.step(SimInput.new())
	check.call(bub.power_bubbles.size() == 1 and bub.player.level == 3, "Bolha co-op: a outra nave não a pega")
	bub.wing.pos = bub.power_bubbles[0]["pos"]
	bub.player.pos = Vector2(30, 420)
	bub.step(SimInput.new())
	check.call(bub.power_bubbles.is_empty() and bub.wing.level == 3, "Bolha co-op: a dona recupera o nível")


# --- Determinismo e replay ---------------------------------------------------------------------------

func _bot_run(rev: int) -> Array:
	var sim := _sim(&"falcon", rev, false, Sim.load_mission(&"c4m1"))
	var bot := BotPilot.new()
	var seen := {}
	while not sim.finished and sim.frame < BOT_FRAMES:
		sim.step(bot.decide(sim))
		for ev: Dictionary in sim.take_events():
			if ev["type"] in NEW_EVENTS:
				seen[ev["type"]] = int(seen.get(ev["type"], 0)) + 1
	return [sim.state_hash(), seen, sim.frame]


func _determinism(check: Callable) -> void:
	var a := _bot_run(SimRevision.CURRENT)
	var b := _bot_run(SimRevision.CURRENT)
	check.call(a[0] == b[0] and a[1] == b[1], "Poder: duas partidas iguais do bot dão o mesmo hash (%s)" % [a[1]])
	var old := _bot_run(11)
	check.call((old[1] as Dictionary).is_empty(), "Poder: na revisão 11 nenhum evento novo (%s)" % [old[1]])


func _fixture(check: Callable) -> void:
	var json := JSON.new()
	var ok := json.parse(FileAccess.get_file_as_string(FIXTURE)) == OK and typeof(json.data) == TYPE_DICTIONARY
	check.call(ok, "Replay da revisão 11: o arquivo de teste abre")
	if not ok:
		return
	var data: Dictionary = json.data
	var rec := Replay.from_dict(data)
	var sim := rec.make_sim()
	var fresh := 0
	rec.rewind()
	var input := rec.next_input()
	while input != null:
		sim.step(input)
		for ev: Dictionary in sim.take_events():
			if ev["type"] in NEW_EVENTS:
				fresh += 1
		input = rec.next_input()
	check.call(SimRevision.of(rec.loadout) == 11 and sim.frame == int(data["frames"])
			and sim.state_hash() == String(data["hash"]) and fresh == 0,
			"Replay da revisão 11 (c4m1, com cápsulas e chefe intermediário): mesmo hash no passo %d" % sim.frame)


## Inimigo parado, ativo e com muita vida, em `at`.
func _dummy(sim: Sim, at: Vector2, hp: float = 5000.0) -> SimEnemy:
	sim.spawn_enemy({"enemy": "skiff", "x": 0.5, "y": 0.0}, 0)
	var e: SimEnemy = sim.enemies[-1]
	e.pos = at
	e.origin = at
	e.params = {"speed": 0.0}
	e.depth = 1.0
	e.entered = true
	e.runner = null
	e.hp = hp
	e.max_hp = hp
	return e
