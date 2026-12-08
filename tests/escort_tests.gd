extends RefCounted
## Testes da escolta atlante (AllyEscort, op "escort" do capítulo 5): duas naves do hangar entram pelas bordas, voam ao
## lado da nave sem cobri-la, seguram as balas inimigas no casco, deixam passar as do jogador, atiram para cima e saem
## pelo topo; tudo determinístico. Também confere que o roteiro do capítulo 5 não tem mais os prédios ("cover").
## Chamado por tests/run_tests.gd (regras rápidas, sem autoloads).

var _tables: Dictionary = {}


func run_unit(check: Callable) -> void:
	_tables = Sim.load_tables()
	_spawn_and_formation(check)
	_absorb(check)
	_volley(check)
	_exit(check)
	_ships(check)
	_determinism(check)
	_script(check)


func _sim(ship: StringName = &"falcon", seconds: float = 10.0) -> Sim:
	var sim := Sim.new()
	sim.setup({"id": "escort_test", "chapter": 5, "backdrop": "city", "events": []}, _tables,
			Sim.default_loadout(ship), 7)
	sim.player.invuln = 100000
	Hazards.on_event(sim, {"op": "escort", "duration": seconds})
	return sim


func _steps(sim: Sim, n: int, input: SimInput = SimInput.new()) -> void:
	for k: int in range(n):
		sim.step(input)


func _spawn_and_formation(check: Callable) -> void:
	var sim := _sim()
	var got := false
	for ev: Dictionary in sim.take_events():
		got = got or ev["type"] == &"ally_escort"
	var left: Dictionary = sim.allies.ships[0]
	var right: Dictionary = sim.allies.ships[1]
	check.call(got and sim.allies.ships.size() == 2, "Escolta: chegam dois cruzadores com o aviso")
	check.call((left["pos"] as Vector2).x < 0.0 and (right["pos"] as Vector2).x > sim.field.x,
			"Escolta: nascem fora da tela, um em cada borda")
	_steps(sim, AllyEscort.ENTER_FRAMES + 60)
	var p := sim.player.pos
	var lx := (left["pos"] as Vector2).x
	var rx := (right["pos"] as Vector2).x
	check.call(lx < p.x - AllyEscort.MIN_GAP + 0.01 and rx > p.x + AllyEscort.MIN_GAP - 0.01
			and absf(lx - (p.x - AllyEscort.OFFSET_X)) < 2.0 and absf(rx - (p.x + AllyEscort.OFFSET_X)) < 2.0,
			"Escolta: em formação dos dois lados da nave (%.0f | %.0f | %.0f)" % [lx, p.x, rx])
	# A nave dispara para a direita: o cruzador da direita nunca fica a menos de MIN_GAP dela.
	var right_move := SimInput.new()
	right_move.move = Vector2(1, 0)
	var worst := INF
	for k: int in range(90):
		sim.step(right_move)
		worst = minf(worst, (right["pos"] as Vector2).x - sim.player.pos.x)
	check.call(worst >= AllyEscort.MIN_GAP - 0.01, "Escolta: o casco nunca cobre a nave (folga mínima %.1f)" % worst)


func _absorb(check: Callable) -> void:
	var sim := _sim()
	_steps(sim, AllyEscort.ENTER_FRAMES + 30)
	var s: Dictionary = sim.allies.ships[0]
	var at: Vector2 = s["pos"]
	sim.enemy_bullets.clear()
	sim.enemy_bullets.spawn(at + Vector2(0, -AllyEscort.HULL.y - 6.0), Vector2(0, 360), 3.0, 0)
	sim.player_bullets.clear()
	sim.player_bullets.spawn(at + Vector2(0, AllyEscort.HULL.y * 0.5), Vector2(0, -360), 4.0, 0, 1.0)
	_steps(sim, 4)
	check.call(sim.enemy_bullets.count == 0 and int(s["flash"]) > 0, "Escolta: o casco segura a bala inimiga e brilha")
	var through := false
	for i: int in range(sim.player_bullets.count):
		through = through or (sim.player_bullets.pos[i] as Vector2).y < at.y - AllyEscort.HULL.y * 0.5
	check.call(through, "Escolta: a bala do jogador passa pelo casco")


func _volley(check: Callable) -> void:
	var sim := _sim()
	_steps(sim, AllyEscort.ENTER_FRAMES)
	sim.player_bullets.clear()
	var gold := BulletKinds.player_index(&"shot_drone_gold")
	var shots := 0
	for k: int in range(AllyEscort.VOLLEY_FRAMES):
		sim.allies.step(sim)
	for i: int in range(sim.player_bullets.count):
		shots += 1 if sim.player_bullets.kind[i] == gold else 0
	check.call(shots == 2 * AllyEscort.MUZZLES.size(), "Escolta: cada cruzador solta uma rajada (%d tiros)" % shots)


func _exit(check: Callable) -> void:
	var sim := _sim(&"falcon", 4.0)
	_steps(sim, sim.allies.life - AllyEscort.EXIT_FRAMES)
	var before: Vector2 = (sim.allies.ships[1] as Dictionary)["pos"]
	_steps(sim, AllyEscort.EXIT_FRAMES - 2)
	var after: Vector2 = (sim.allies.ships[1] as Dictionary)["pos"]
	check.call(after.y < -AllyEscort.HULL.y and after.x > before.x, "Escolta: sai inclinando para fora e pelo topo")
	_steps(sim, 4)
	check.call(not sim.allies.active(), "Escolta: some da lista no fim")
	var dead := _sim()
	dead.player.alive = false
	_steps(dead, AllyEscort.ENTER_FRAMES + 30)
	check.call(dead.allies.ships.size() == 2, "Escolta: segue com a nave abatida")


func _ships(check: Callable) -> void:
	var a := _sim(&"falcon")
	var b := _sim(&"titan")
	var ids_a := [a.allies.ships[0]["ship"], a.allies.ships[1]["ship"]]
	var ids_b := [b.allies.ships[0]["ship"], b.allies.ships[1]["ship"]]
	check.call(ids_a == [&"titan", &"atlas"] and ids_b == [&"atlas", &"ram"],
			"Escolta: naves do hangar, sem repetir a do jogador (%s, %s)" % [ids_a, ids_b])


func _determinism(check: Callable) -> void:
	var trace: Array[String] = []
	for run: int in range(2):
		var sim := _sim()
		var bot := BotPilot.new()
		for k: int in range(400):
			sim.step(bot.decide(sim))
		var s: Dictionary = sim.allies.ships[0]
		trace.append("%s %d %d" % [s["pos"], sim.player_bullets.count, sim.enemy_bullets.count])
	check.call(trace[0] == trace[1], "Escolta: determinística (%s)" % trace[0])


func _script(check: Callable) -> void:
	var bad: Array[String] = []
	for id: String in ["c5m1", "c5m2", "c5m3s", "c5m3a"]:
		var ops: Array[String] = []
		for ev: Variant in Sim.load_mission(StringName(id)).get("events", []):
			ops.append(String((ev as Dictionary).get("op", "")))
		if ops.has("cover") or ops.count("escort") != 1:
			bad.append(id)
	check.call(bad.is_empty(), "Escolta: capítulo 5 com uma escolta e sem prédios %s" % str(bad))
