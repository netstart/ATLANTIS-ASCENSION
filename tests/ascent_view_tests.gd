extends RefCounted
## Profundímetro na partida (1.39, plano .ai/09 Pilar A): trilho fino do lado oposto aos botões (mão esquerda
## espelha), marcador que só sobe com o progresso, marcos conquistados (o chefe só depois de vencido), traços "Quase
## lá" e o "Novo trecho!", o contador sem teto do Abismo Infinito, o painel do PC, a dica do tutorial pequena e
## baixa, a gravação no save (e a migração) e o portão do App (replay e bot não gravam). O encaixe em todas as
## resoluções fica em tests/layout_tests.gd (run_hud_case). Chamado por tests/integration_tests.gd.

const GAME := preload("res://scenes/game/Game.tscn")
const PORTRAIT := Vector2(305, 678)
const DESKTOP := Vector2(960, 540)


func run_view(host: Node, check: Callable) -> void:
	await _portrait(host, check)
	await _ghost_marks(host, check)
	await _abyss(host, check)
	await _desktop(host, check)
	await _hint(host, check)
	_persist(check)
	await _app_gate(host, check)


func _game(host: Node, mission: Variant, view: Vector2, memory: Dictionary = {}) -> Game:
	var game := GAME.instantiate() as Game
	game.configure(mission, &"falcon", 7, true)
	game.screen = view
	game.ascent_memory = memory
	host.add_child(game)
	await host.get_tree().process_frame
	game.relayout_for(view)
	game.hud().size = view / game.hud_scale()
	return game


## Leva a fase até `p` (relógio do roteiro) e atualiza o HUD.
static func _at(game: Game, p: float) -> void:
	game.sim.stage.frame = floori(p * float(game.sim.mission["length_s"]) * 60.0)
	game.hud().refresh(game.sim, 0.016)


func _portrait(host: Node, check: Callable) -> void:
	var game := await _game(host, &"c1m1", PORTRAIT)
	var hud := game.hud()
	var gauge := hud.depth_gauge()
	var field: Rect2 = hud.layout["field"]
	var rail := gauge.rail_rect()
	check.call(not gauge.in_panel() and rail.size.x <= 3.0, "Profundímetro: trilho de até 3 unidades do HUD em retrato")
	check.call(field.encloses(rail) and gauge.on_right() and rail.position.x > field.get_center().x,
			"Profundímetro: destro, na borda direita do campo (oposta aos botões)")
	check.call(rail.position.y >= (hud.layout["hud"] as Rect2).end.y and not rail.intersects(hud.layout_controls()[0]
			.get_global_rect()), "Profundímetro: começa abaixo do placar, sem cobri-lo")
	check.call(is_equal_approx(gauge.modulate.a, HudDepthGauge.REST_ALPHA), "Profundímetro: ~70% de opacidade em repouso")
	check.call(gauge.milestone_count() >= 4, "Profundímetro: marcos da 1-1 (elites, clima e o fim)")
	var last := 1 << 30
	var monotonic := true
	var label_y := []
	for k: int in range(21):
		_at(game, k / 20.0)
		monotonic = monotonic and gauge.marker_y() <= last
		last = gauge.marker_y()
		label_y.append(gauge.label.text)
	check.call(monotonic and last <= int(rail.position.y) + 1, "Profundímetro: o marcador só sobe e chega ao topo")
	check.call(String(label_y[0]).ends_with("880 m") and String(label_y[-1]).ends_with("110 m"),
			"Profundímetro: altura da Carta do nó da 1-1 (880) ao da 1-2 (1.110) (%s → %s)" % [label_y[0], label_y[-1]])
	check.call(String(label_y[0]).begins_with(AscensionChart.short_name(tr("map.chapter1"))),
			"Profundímetro: nome do estrato traduzido no rótulo")
	# Voltar a fase (revive, replay) nunca desce o marcador.
	_at(game, 0.1)
	check.call(gauge.marker_y() == last, "Profundímetro: o marcador não desce")
	# O chefe intermediário só vira conquistado depois de vencido (o relógio da fase volta a andar).
	game.queue_free()
	await host.get_tree().process_frame
	game = await _game(host, &"c1m1", PORTRAIT)
	gauge = game.hud().depth_gauge()
	var boss_frame := 0
	for ev: Variant in game.sim.mission["events"]:
		if String((ev as Dictionary)["op"]) == "miniboss":
			boss_frame = ceili(float((ev as Dictionary)["t"]) * 60.0)
			break
	game.sim.stage.frame = boss_frame
	game.hud().refresh(game.sim, 0.016)
	var before := gauge.milestones_done()
	game.sim.stage.frame = boss_frame + 1
	game.hud().refresh(game.sim, 0.016)
	check.call(gauge.milestones_done() == before + 1, "Profundímetro: a elite conta só quando o relógio volta a andar")
	Settings.set_value("handedness", "left")
	game.relayout_for(PORTRAIT)
	rail = gauge.rail_rect()
	check.call(not gauge.on_right() and rail.end.x < field.get_center().x and field.encloses(rail),
			"Profundímetro: canhoto, na borda esquerda (botões à direita)")
	Settings.set_value("handedness", "right")
	game.queue_free()
	await host.get_tree().process_frame


func _ghost_marks(host: Node, check: Callable) -> void:
	var game := await _game(host, &"c1m1", PORTRAIT, {"last_death": 0.3, "best": 0.5})
	var gauge := game.hud().depth_gauge()
	_at(game, 0.29)
	check.call(not gauge.stamped(), "Quase lá: antes do traço coral, nada")
	_at(game, 0.31)
	check.call(gauge.stamped(), "Quase lá: passar do coral carimba \"Novo trecho!\"")
	game.queue_free()
	await host.get_tree().process_frame
	game = await _game(host, &"c1m1", PORTRAIT)
	_at(game, 0.9)
	check.call(not game.hud().depth_gauge().stamped(), "Quase lá: sem derrota guardada, sem carimbo")
	game.queue_free()
	await host.get_tree().process_frame


func _abyss(host: Node, check: Callable) -> void:
	SaveManager.data["abyss_depth"] = 5
	var game := await _game(host, Modes.abyss(7), PORTRAIT)
	var gauge := game.hud().depth_gauge()
	game.hud().refresh(game.sim, 0.016)
	check.call(gauge.counter_mode() and gauge.milestone_count() == 0, "Abismo: contador no lugar da barra, sem marcos")
	check.call(not (gauge.get_child(0) as CanvasItem).visible, "Abismo: sem trilho")
	game.sim.abyss_depth = 4
	game.hud().refresh(game.sim, 0.016)
	check.call(gauge.label.visible and gauge.label.text.contains("4") and not gauge.stamped(),
			"Abismo: mostra a profundidade (%s)" % gauge.label.text.replace("\n", " | "))
	game.sim.abyss_depth = 37
	game.hud().refresh(game.sim, 0.016)
	check.call(gauge.label.text.contains("37") and gauge.stamped(), "Abismo: sem teto, e passar do recorde carimba")
	SaveManager.data["abyss_depth"] = 0
	game.queue_free()
	await host.get_tree().process_frame
	# Luta de um chefe só (Boss Rush, revanche): uma porta, não um caminho; o medidor some.
	game = await _game(host, Modes.boss_only(&"kraken_engine", 0), PORTRAIT)
	gauge = game.hud().depth_gauge()
	game.hud().refresh(game.sim, 0.016)
	check.call(not gauge.active() and not gauge.label.visible and gauge.gutter() == 0.0,
			"Profundímetro: some na luta de um chefe só")
	game.queue_free()
	await host.get_tree().process_frame


func _desktop(host: Node, check: Callable) -> void:
	var game := await _game(host, &"c4m2", DESKTOP)
	var hud := game.hud()
	var gauge := hud.depth_gauge()
	var field: Rect2 = hud.layout["field"]
	_at(game, 0.5)
	var rail := gauge.rail_rect()
	check.call(gauge.in_panel() and rail.end.x < field.position.x and rail.size.x > 3.0,
			"Profundímetro PC: grande, no painel da esquerda")
	check.call(gauge.title.visible and gauge.title.text == tr("map.chapter4").to_upper() and gauge.label.visible,
			"Profundímetro PC: nome do estrato escrito e a altura ao lado da nave")
	check.call(gauge.label.get_global_rect().end.x <= field.position.x and gauge.title.get_global_rect().position.x >= 0.0,
			"Profundímetro PC: textos no painel, fora do campo")
	game.queue_free()
	await host.get_tree().process_frame


## Dica do tutorial: pequena (≤ 8% do campo nos idiomas mais longos), abaixo da entrada dos inimigos, fora do rádio.
func _hint(host: Node, check: Callable) -> void:
	var game := await _game(host, &"c1m1", PORTRAIT)
	var hud := game.hud()
	var field: Rect2 = hud.layout["field"]
	var hint := hud.get("_hint") as HudHint
	game.sim.frame = 60
	hud.refresh(game.sim, 0.016)
	check.call(hint.visible and not (hud.get("_radio_panel") as Control).visible,
			"Dica: a primeira dica entra na faixa própria, não no rádio")
	for lang: String in ["de", "fr", "es", "ru", "pt_BR"]:
		Locale.set_language(lang, false)
		for row: Array in HudHint.HINTS + [[0, "hint.power"]]:
			hint.show_text(tr(String(row[1])))
			var r := hint.get_global_rect()
			check.call(hint.label.get_line_count() <= 2, "Dica %s [%s]: cabe em 2 linhas" % [row[1], lang])
			check.call(r.get_area() <= field.get_area() * HudHint.MAX_COVER and field.encloses(r)
					and r.position.y >= field.position.y + field.size.y * 0.25,
					"Dica %s [%s]: ≤ 8%% do campo, abaixo da entrada dos inimigos (%s)" % [row[1], lang, r])
	Locale.set_language("pt_BR", false)
	hud.refresh(game.sim, HudHint.SECONDS + 0.1)
	check.call(not hint.visible, "Dica: some sozinha")
	game.queue_free()
	await host.get_tree().process_frame


func _persist(check: Callable) -> void:
	var k := AscentRecord.key("c2m1", "")
	AscentRecord.record(SaveManager.data, k, 0.42, false)
	SaveManager.save_profile()
	SaveManager.load_profile()
	check.call(AscentRecord.read(SaveManager.data, k) == {"best": 0.42, "last_death": 0.42},
			"Quase lá: grava e relê do save")
	var old := SaveManager.default_profile()
	old.erase("ascent")
	old["version"] = 2
	var migrated := SaveManager.migrate(old)
	check.call(int(migrated["version"]) == SaveManager.VERSION and migrated["ascent"] == {},
			"Quase lá: save antigo ganha \"ascent\" vazio")
	(SaveManager.data["ascent"] as Dictionary).erase(k)
	SaveManager.save_profile()


## O App liga a chave só na partida que grava (nem replay, nem bot).
func _app_gate(host: Node, check: Callable) -> void:
	var app := App.new()
	host.add_child(app)
	await host.get_tree().process_frame
	app.play_mission(Sim.load_mission(&"c1m1"), false)
	check.call(app.game.ascent_key == "c1m1", "Quase lá: a partida da campanha grava em c1m1")
	app.play_mission(Sim.load_mission(&"c1m1"), true)
	check.call(app.game.ascent_key.is_empty(), "Quase lá: o bot não grava")
	app.play_mission(Modes.boss_only(&"kraken_engine", 0), false)
	check.call(app.game.ascent_key.is_empty(), "Quase lá: a luta de um chefe só não grava")
	app.game.queue_free()
	app.game = null
	app.queue_free()
	await host.get_tree().process_frame
