extends RefCounted
## Fluxo de ponta a ponta no Godot (docs/policies/testes.md, E2E): título → hub → prólogo → mapa →
## missão jogada pelo bot até o fim → resultado gravado no save → Tentar de novo → sair pela pausa →
## oficina do hangar (subir nível) → naves → opções → diário. Também confere o contraste das balas
## inimigas contra a água de todos os cenários (≥ 4,5:1), no começo, no meio e no fim da subida da fase.
## Chamado por tests/integration_tests.gd.

const LayoutTests := preload("res://tests/layout_tests.gd")
const DeviceProfiles := preload("res://tests/device_profiles.gd")


func run(host: Node, check: Callable) -> void:
	_contrast(check)
	_ascent(check)
	for i: int in range(HangarStage.FACTORS.size() - 1):
		check.call(HangarStage.FACTORS[i] < HangarStage.FACTORS[i + 1], "Parallax: camadas do hub em ordem de profundidade")
	for i: int in range(MapScreen.FACTORS.size() - 1):
		check.call(MapScreen.FACTORS[i] < MapScreen.FACTORS[i + 1], "Parallax: camadas do mapa em ordem de profundidade")

	SaveManager.reset_profile()
	Locale.set_language("pt_BR", false)
	var app := App.new()
	host.add_child(app)
	await host.get_tree().process_frame
	LayoutTests.fit(app, DeviceProfiles.main_view())
	check.call(app.current == &"boot", "Fluxo: começa no título")
	(app.screen(&"boot").find_child("Play", true, false) as Button).pressed.emit()
	await LayoutTests.settle(host)
	check.call(app.current == &"hub", "Fluxo: Jogar abre o hub")
	(app.screen(&"hub").find_child("Play", true, false) as Button).pressed.emit()
	await LayoutTests.settle(host)
	check.call(app.current == &"story", "Fluxo: JOGAR do hub abre o prólogo na primeira vez")
	var story := app.screen(&"story") as StoryScreen
	var panels := (story.scene.get("panels", []) as Array).size()
	check.call(panels >= 3, "Fluxo: o prólogo tem %d quadros" % panels)
	for i: int in range(panels):
		(story.find_child("Next", true, false) as Button).pressed.emit()
		await LayoutTests.settle(host)
	check.call(app.current == &"map", "Fluxo: o fim do prólogo abre o mapa")
	check.call(StoryScreen.pending(SaveManager.data).is_empty(), "Fluxo: o prólogo não volta a aparecer")
	var map := app.screen(&"map") as MapScreen
	check.call(map.selected == &"c1m1", "Fluxo: o mapa foca a missão 1-1")
	var credits_before := SaveManager.currency("credits")
	app.play(&"c1m1", true, 7, Sim.default_loadout(&"falcon"))
	await host.get_tree().process_frame
	check.call(app.game != null, "Fluxo: a missão começou")
	var bot := BotPilot.new()
	var sim := app.game.sim
	while not sim.finished and sim.frame < 60 * 60 * 10:
		sim.step(bot.decide(sim))
	check.call(sim.cleared, "Fluxo: o bot venceu a missão pela cena")
	# Até 8 s de jogo (contados em quadros de 1/60 s: com --fixed-fps o teste não espera o relógio).
	var frames := 0
	while app.current != &"results" and frames < 8 * 60:
		await host.get_tree().process_frame
		frames += 1
	check.call(app.current == &"results", "Fluxo: o fim da missão abre o resultado")
	var record := SaveManager.mission_record(&"c1m1")
	check.call(bool(record["cleared"]) and int(record["best_score"]) > 0, "Fluxo: resultado gravado no save")
	check.call(SaveManager.currency("credits") > 0, "Fluxo: créditos ganhos (%d)" % SaveManager.currency("credits"))
	var chest: Dictionary = app.last_result.get("chest", {})
	check.call(int(app.last_result.get("credits", 0)) + int(chest.get("credits", 0))
			== SaveManager.currency("credits") - credits_before, "Fluxo: créditos do resultado + Arca da Maré = save")
	check.call(not chest.is_empty() and int(app.last_result.get("grade", -1)) >= Grade.C,
			"Fluxo: a vitória dá nota e abre a Arca da Maré")
	check.call(Grade.best(SaveManager.data, "c1m1") == int(app.last_result["grade"]), "Fluxo: melhor nota gravada")
	(app.screen(&"results").find_child("Retry", true, false) as Button).pressed.emit()
	await host.get_tree().process_frame
	check.call(app.game != null, "Fluxo: Tentar de novo começa outra missão")
	app.game.set_paused(true)
	app.game.hud().quit_pressed.emit()
	await LayoutTests.settle(host)
	check.call(app.game == null and app.current == &"map", "Fluxo: sair pela pausa volta ao mapa")
	check.call(Economy.mission_unlocked(SaveManager.data, &"c1m2"), "Fluxo: a 1-2 abriu no mapa")
	app.go(&"hub")
	await LayoutTests.settle(host)
	app.shell().tab_button(&"hangar").pressed.emit()
	await LayoutTests.settle(host)
	check.call(app.current == &"hangar", "Fluxo: a aba Oficina abre a oficina")
	SaveManager.add_currency("credits", 5000)
	(app.screen(&"hangar") as ListScreen).refill()
	(app.screen(&"hangar").find_child("UpgradeShip", true, false) as Button).pressed.emit()
	check.call(Economy.ship_level(SaveManager.data, &"falcon") == 2, "Fluxo: subir o nível da Falcon na oficina")
	var hangar := app.screen(&"hangar")
	var hero := hangar.find_child("HeroShip", true, false)
	check.call(hero != null and int(hero.get("level")) == 2 and hangar.find_child("NewPart", true, false) != null,
			"Fluxo: a subida monta a peça nova na nave e mostra o selo")
	(hangar as ListScreen).refill()
	check.call(hangar.find_child("NewPart", true, false) == null, "Fluxo: o selo da peça nova aparece uma vez só")
	check.call(hangar.find_child("Ascended", true, false) == null, "Fluxo: subida comum não celebra a Ascendida")
	SaveManager.data["hangar"]["ship_levels"]["falcon"] = Economy.SHIP_MAX_LEVEL - 1
	SaveManager.add_currency("credits", Economy.ship_level_cost(Economy.SHIP_MAX_LEVEL - 1))
	(hangar as ListScreen).refill()
	(hangar.find_child("UpgradeShip", true, false) as Button).pressed.emit()
	check.call(hangar.find_child("Ascended", true, false) != null and hangar.find_child("NewPart", true, false) != null,
			"Fluxo: chegar ao nível máximo celebra a nave Ascendida")
	SaveManager.data["hangar"]["ship_levels"]["falcon"] = 2
	app.back()
	await LayoutTests.settle(host)
	check.call(app.current == &"hub", "Fluxo: voltar da Oficina leva à Campanha")
	app.shell().tab_button(&"ships").pressed.emit()
	await LayoutTests.settle(host)
	check.call(app.current == &"ships", "Fluxo: a aba Naves abre a coleção")
	for screen_name: StringName in [&"options", &"logbook"]:
		app.go(&"hub")
		await LayoutTests.settle(host)
		var owner: Node = app.shell() if screen_name == &"options" else app.screen(&"hub")
		(owner.find_child(String(screen_name).capitalize(), true, false) as Button).pressed.emit()
		await LayoutTests.settle(host)
		check.call(app.current == screen_name, "Fluxo: o hub abre %s" % screen_name)
	app.queue_free()
	await host.get_tree().process_frame
	SaveManager.reset_profile()
	await _boss_rematch(host, check)


## Revanche do chefe (.ai/07 §3.7 nº4): a derrota num chefe de ato marca o chefe no resultado e a tela
## de derrota oferece cair direto nele (Modes.boss_only), pulando a fase; na derrota sem chefe, não.
func _boss_rematch(host: Node, check: Callable) -> void:
	SaveManager.reset_profile()
	Locale.set_language("pt_BR", false)
	var app := App.new()
	host.add_child(app)
	await host.get_tree().process_frame
	LayoutTests.fit(app, DeviceProfiles.main_view())
	# Cai num chefe de ato (boss_only) como prática e perde: o resultado deve marcar o chefe.
	app.run_mode = &"practice"
	app.play_mission(Modes.boss_only(&"kraken_engine", 0), false, 7, Sim.default_loadout(&"falcon"))
	await host.get_tree().process_frame
	var sim: Sim = app.game.sim
	var bot := BotPilot.new()
	while sim.boss == null and sim.frame < 60 * 20:
		sim.step(bot.decide(sim))
	check.call(sim.boss != null and sim.boss.is_final and sim.boss.id == &"kraken_engine",
			"Revanche: o chefe de ato entrou em cena")
	# Força a derrota no meio da luta do chefe.
	sim.player.alive = false
	sim.player.hull = 0
	sim.step(SimInput.new())
	var frames := 0
	while app.current != &"results" and frames < 8 * 60:
		await host.get_tree().process_frame
		frames += 1
	check.call(app.current == &"results", "Revanche: a derrota abre o resultado")
	check.call(String(app.last_result.get("boss", "")) == "kraken_engine",
			"Revanche: (a) o resultado marca o chefe de ato da derrota")
	var base: Dictionary = app.last_result.duplicate(true)
	var rematch := app.screen(&"results").find_child("Rematch", true, false) as Button
	# (c) Derrota sem chefe de ato (onda comum): não há revanche.
	var no_boss := base.duplicate(true)
	no_boss["mission"] = "c2m3"
	no_boss["mode"] = ""
	no_boss["boss"] = ""
	app.last_result = no_boss
	app.go(&"results")
	await LayoutTests.settle(host)
	check.call(rematch != null and not rematch.visible,
			"Revanche: (c) derrota sem chefe de ato não oferece revanche")
	# (b) Derrota num chefe de ato: o botão aparece e cai direto no chefe certo, pulando a fase.
	var with_boss := base.duplicate(true)
	with_boss["mission"] = "c2m3"
	with_boss["mode"] = ""
	with_boss["boss"] = "kraken_engine"
	app.last_result = with_boss
	app.go(&"results")
	await LayoutTests.settle(host)
	check.call(rematch.visible, "Revanche: (b) a derrota num chefe de ato oferece a revanche")
	rematch.pressed.emit()
	await host.get_tree().process_frame
	check.call(app.game != null, "Revanche: a revanche começa uma partida")
	var events: Array = app.game.sim.mission.get("events", []) if app.game != null else []
	var first: Dictionary = events[0] if not events.is_empty() else {}
	check.call(String(first.get("op", "")) == "boss" and String(first.get("id", "")) == "kraken_engine",
			"Revanche: (b) cai direto no chefe de ato certo (Modes.boss_only)")
	app.queue_free()
	await host.get_tree().process_frame
	SaveManager.reset_profile()


## Contraste WCAG da cor clara de cada bala inimiga contra cada cor da água (≥ 4,5:1).
func _contrast(check: Callable) -> void:
	for k: Dictionary in BulletKinds.ENEMY:
		var tex := SpriteBank.texture(String(k["texture"]))
		check.call(tex != null, "Leitura: textura de %s existe" % k["id"])
		if tex == null:
			continue
		var img := tex.get_image()
		var c := img.get_pixel(img.get_width() / 2, img.get_height() / 2)
		var waters: Array[Color] = []
		# A subida da fase (OceanBackdrop.tones) clareia o abismo e a neblina: confere o começo, o meio e o fim.
		for palette: Dictionary in OceanBackdrop.PALETTES.values():
			for p: float in [0.0, 0.5, 1.0]:
				var tones := OceanBackdrop.tones(palette, p)
				waters.append_array([tones["deep"], tones["mid"]])
			waters.append_array([palette["shoal"], palette["lit"]])
		for palette: String in ["off"] + BulletRenderer.COLORBLIND.keys():
			var tint: Color = (BulletRenderer.COLORBLIND.get(palette, {}) as Dictionary).get(k["id"], Color(1, 1, 1))
			for water: Color in waters:
				var ratio := contrast(c * tint, water)
				check.call(ratio >= 4.5, "Leitura: %s (%s) sobre a água %s com contraste %.1f:1" % [k["id"], palette,
						water.to_html(false), ratio])


## Subida da fase: em qualquer progresso o abismo e a neblina ficam abaixo do teto `lit` (a regra dura do
## contraste) e o fim da fase é mesmo mais claro que o começo.
func _ascent(check: Callable) -> void:
	for kind: StringName in OceanBackdrop.PALETTES:
		var palette: Dictionary = OceanBackdrop.PALETTES[kind]
		var cap := _luminance(palette["lit"])
		for p: float in [0.0, 0.5, 1.0]:
			var tones := OceanBackdrop.tones(palette, p)
			for key: String in ["deep", "mid"]:
				var l := _luminance(tones[key])
				check.call(l <= cap + 1e-6, "Subida: %s de %s em %.1f com luminância %.4f até o teto %.4f" % [key, kind,
						p, l, cap])
		var start := OceanBackdrop.tones(palette, 0.0)
		var end := OceanBackdrop.tones(palette, 1.0)
		check.call(start["deep"] == palette["deep"] and start["mid"] == palette["mid"],
				"Subida: %s em 0 é a paleta de antes" % kind)
		check.call(_luminance(end["mid"]) > _luminance(start["mid"]) and _luminance(end["deep"]) > _luminance(start["deep"]),
				"Subida: %s clareia no fim da fase" % kind)


static func contrast(a: Color, b: Color) -> float:
	var la := _luminance(a)
	var lb := _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _luminance(c: Color) -> float:
	var ch := [c.r, c.g, c.b]
	var lin: Array[float] = []
	for v: float in ch:
		lin.append(v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4))
	return 0.2126 * lin[0] + 0.7152 * lin[1] + 0.0722 * lin[2]
