extends RefCounted
## Fluxo de ponta a ponta no Godot (docs/policies/testes.md, E2E): título → hub → prólogo → mapa →
## missão jogada pelo bot até o fim → resultado gravado no save → Tentar de novo → sair pela pausa →
## oficina do hangar (subir nível) → naves → opções → diário. Também confere o contraste das balas
## inimigas contra a água de todos os cenários (≥ 4,5:1), no começo, no meio e no fim da subida da fase.
## Chamado por tests/integration_tests.gd.

const LayoutTests := preload("res://tests/layout_tests.gd")
const DeviceProfiles := preload("res://tests/device_profiles.gd")
const GAME := preload("res://scenes/game/Game.tscn")
const MasteryTests := preload("res://tests/mastery_tests.gd")


func run(host: Node, check: Callable) -> void:
	_contrast(check)
	MasteryTests.new().run_contrast(check, waters_all())
	_ascent(check)
	_essence(check)
	_pace(check)
	await _pace_view(host, check)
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
	# A peça nova se monta em câmera lenta (HangarRise): a cerimônia é do nível 2 e o selo já está no palco.
	var rise := hangar.find_child("HangarRise", true, false) as HangarRise
	check.call(hero != null and rise != null and rise.level == 2 and hangar.find_child("NewPart", true, false) != null,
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
		var waters := waters_all()
		for palette: String in ["off"] + BulletRenderer.COLORBLIND.keys():
			var tint: Color = (BulletRenderer.COLORBLIND.get(palette, {}) as Dictionary).get(k["id"], Color(1, 1, 1))
			for water: Color in waters:
				var ratio := contrast(c * tint, water)
				check.call(ratio >= 4.5, "Leitura: %s (%s) sobre a água %s com contraste %.1f:1" % [k["id"], palette,
						water.to_html(false), ratio])


## Todas as cores da água por onde uma bala passa: cada cenário no começo, no meio e no fim da subida, os marcos de
## trecho, a espuma do Mar e o rompimento das m3 (usado também pela leitura da Maestria, tests/mastery_tests.gd).
static func waters_all() -> Array[Color]:
	var waters: Array[Color] = []
	# A subida da fase (OceanBackdrop.tones) clareia o abismo e a neblina: confere o começo, o meio e o fim.
	for palette: Dictionary in OceanBackdrop.PALETTES.values():
		for p: float in [0.0, 0.5, 1.0]:
			var tones := OceanBackdrop.tones(palette, p)
			waters.append_array([tones["deep"], tones["mid"]])
		waters.append_array([palette["shoal"], palette["lit"]])
		# Marcos de trecho (1.40): todas as cores dos papéis, antes da neblina (a mais clara).
		waters.append_array(SectionLandmarks.colors(palette))
		# Espuma do Mar (1.42, SeaSwell): a cor cheia, antes do alfa (a mais clara que ela chega a pintar).
		waters.append_array(SeaSwell.colors(palette))
	# Rompimento das m3 (1.40): a paleta misturada com a do capítulo seguinte, no começo, no meio e no fim.
	for pair: Array in _breach_pairs():
		for u: float in [0.0, 0.5, 1.0]:
			var mixed := AscentPace.blend(OceanBackdrop.palette_of(pair[0]), OceanBackdrop.palette_of(pair[1]), u)
			var tones := OceanBackdrop.tones(mixed, 1.0)
			waters.append_array([tones["deep"], tones["mid"], mixed["shoal"], mixed["lit"]])
			waters.append_array(SectionLandmarks.colors(mixed))
	return waters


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


## Ritmo na partida: sprint no trecho IV, deriva depois do chefe intermediário e rompimento só na vitória da m3.
func _pace_view(host: Node, check: Callable) -> void:
	for id: StringName in [&"c1m3", &"c1m1"]:
		var game := GAME.instantiate() as Game
		game.configure(id, &"falcon", 7, true)
		game.screen = Vector2(305, 678)
		host.add_child(game)
		await host.get_tree().process_frame
		var bd := game.get("_backdrop") as OceanBackdrop
		var length := float(game.sim.mission["length_s"])
		game.sim.stage.frame = floori(0.9 * length * 60.0)
		# O ritmo anda pelo tempo real (1,6x em ~1,2 s): espera por tempo, não por quadros.
		var warm := 0.0
		while bd.scroll_mult() <= 1.15 and warm < 3.0:
			await host.get_tree().create_timer(0.1).timeout
			warm += 0.1
		check.call(bd.scroll_mult() > 1.15, "Sprint: %s acelera a rolagem visual no trecho IV (%.2fx)" % [id,
				bd.scroll_mult()])
		game.sim.boss = null
		game.sim.bosses_killed += 1
		# A deriva dura 2 s: confere dentro dela, assim que a rolagem passar abaixo de 1x (até 1,8 s).
		var waited := 0.0
		while bd.scroll_mult() >= 1.0 and waited < 1.8:
			await host.get_tree().create_timer(0.1).timeout
			waited += 0.1
		check.call(bd.scroll_mult() < 1.0, "Deriva: %s desacelera depois do chefe intermediário (%.2fx)" % [id,
				bd.scroll_mult()])
		check.call(bd.breach_progress() < 0.0, "Rompimento: %s não rompe antes da vitória" % id)
		game.sim.boss = null
		game.sim.outro.frames = 0
		await host.get_tree().create_timer(0.2).timeout
		check.call((bd.breach_progress() > 0.0) == (id == &"c1m3"),
				"Rompimento: %s %s na vitória" % [id, "rompe" if id == &"c1m3" else "não rompe (só clareia)"])
		game.queue_free()
		await host.get_tree().process_frame


## Cenário de cada última missão de capítulo e o do rompimento (todas as de data/stages com alvo).
static func _breach_pairs() -> Array:
	var out: Array = []
	for file: String in DirAccess.get_files_at("res://data/stages"):
		if file.ends_with(".json"):
			var mission := Sim.load_mission(StringName(file.get_basename()))
			var target := AscentPace.breach_target(mission)
			if target != &"":
				out.append([StringName(String(mission.get("backdrop", "ocean"))), target])
	return out


## Ritmo da subida (1.40, Pilar B2 e B3 e item M): rompimento só nas últimas missões de capítulo, trechos pelas ops
## `section` (ou 20/50/80%), sprint só no trecho IV, deriva depois do chefe intermediário, marcos para todo cenário.
func _pace(check: Callable) -> void:
	for file: String in DirAccess.get_files_at("res://data/stages"):
		if not file.ends_with(".json"):
			continue
		var id := file.get_basename()
		var mission := Sim.load_mission(StringName(id))
		var target := AscentPace.breach_target(mission)
		var is_end := RegEx.create_from_string("^c\\d+m3[as]?$").search(id) != null
		check.call((target != &"") == is_end, "Rompimento: %s %s" % [id, "rompe para " + String(target) if is_end
				else "não rompe (só a última missão do capítulo)"])
		if is_end:
			var chapter := AscentPace.chapter_end(id)
			var next := Sim.load_mission(StringName("c%dm1" % (chapter + 1)))
			check.call(target == StringName(String(next.get("backdrop", "ocean"))),
					"Rompimento: %s vai para o cenário do capítulo %d" % [id, chapter + 1])
		var bounds := AscentPace.section_bounds(mission)
		check.call(bounds.size() == 3 and bounds[0] > 0.0 and bounds[0] < bounds[1] and bounds[1] < bounds[2]
				and bounds[2] < 1.0, "Trechos: %s tem 3 fronteiras crescentes %s" % [id, str(bounds)])
	check.call(AscentPace.breach_target(Modes.boss_only(&"kraken_engine", 0)) == &"",
			"Rompimento: luta avulsa (revanche) não rompe")
	var synthetic := {"id": "c1m3", "length_s": 100.0, "events": [{"op": "section", "index": 0, "t": 0.0},
			{"op": "section", "index": 2, "t": 50.0}, {"op": "section", "index": 1, "t": 25.0},
			{"op": "section", "index": 3, "t": 75.0}]}
	check.call(AscentPace.section_bounds(synthetic) == ([0.25, 0.5, 0.75] as Array[float]),
			"Trechos: as ops section viram fronteiras t / length_s")
	check.call(AscentPace.section_bounds({"length_s": 100.0, "events": []}) == AscentPace.FALLBACK,
			"Trechos: sem ops, 20/50/80%")
	var b := AscentPace.FALLBACK
	check.call(AscentPace.target_mult(0.5, b, 0.0, false) == 1.0, "Sprint: antes do trecho IV a rolagem é 1x")
	check.call(AscentPace.target_mult(0.85, b, 0.0, false) == AscentPace.SPRINT, "Sprint: trecho IV a 1,6x")
	check.call(AscentPace.target_mult(0.85, b, 0.0, true) < AscentPace.SPRINT, "Sprint: menor com movimento reduzido")
	check.call(AscentPace.target_mult(0.85, b, 1.0, false) < 1.0, "Deriva: depois do chefe intermediário desacelera")
	check.call(AscentPace.target_mult(1.0, b, 0.0, false) == 1.0, "Sprint: acaba no fim da fase")
	check.call(not AscentPace.has_ascent({"abyss": true, "length_s": 300.0}), "Trechos: o Abismo Infinito não tem arco")
	for kind: StringName in OceanBackdrop.PALETTES:
		var names := SectionLandmarks.catalog(kind)
		check.call(names.size() == 3, "Marcos: %s tem 3 marcos" % kind)
		for n: StringName in names:
			check.call(not SectionLandmarks.shape(n).is_empty(), "Marcos: %s tem caixas" % n)
	for id: String in ["fx_breach_surface", "fx_breach_cloud"]:
		var stream := load(AudioManager.SFX_DIR + id + ".ogg") as AudioStream
		check.call(stream != null and stream.get_length() > 0.5 and stream.get_length() <= 1.5,
				"Áudio: %s carrega e dura até 1,5 s" % id)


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


## Essência da Ressonância (1.44, EssenceView): jade longe do matiz de toda bala inimiga, miolo menor que a menor
## bala e desenhada por baixo das balas inimigas: um ponto voando na nave não pode ler como tiro.
func _essence(check: Callable) -> void:
	var jade := EssenceView.COLOR
	var smallest := INF
	for k: Dictionary in BulletKinds.ENEMY:
		var glow: Color = k["glow"]
		var gap := absf(jade.h - glow.h)
		gap = minf(gap, 1.0 - gap)
		check.call(gap >= 0.1, "Essência: matiz %.2f longe de %s (%.2f)" % [jade.h, k["id"], glow.h])
		smallest = minf(smallest, float(k["radius"]))
	check.call(EssenceView.CORE * 1.3 <= smallest, "Essência: miolo menor que a menor bala inimiga")
	var sim := Sim.new()
	sim.setup({"id": "essence_view", "events": []}, Sim.load_tables(), &"falcon", 3)
	var world := WorldView.new()
	world.setup(sim)
	var view := EssenceView.new()
	view.attach(sim, world)
	var bullets := world.get("_enemy_bullets") as Node
	check.call(view.get_index() < bullets.get_index() and view.visible,
			"Essência: por baixo das balas inimigas (%d < %d)" % [view.get_index(), bullets.get_index()])
	world.free()
