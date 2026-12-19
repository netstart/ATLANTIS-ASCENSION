extends Node
## Capturas das telas para revisão visual (não é teste de aprovação). Sem --headless:
##   godot --path . res://tests/screens_runner.tscn -- --shots=<pasta> [--res=305x678,960x540] [--langs=pt_BR,ja]
##   [--screens=hub,map] [--zoom=4] [--showcase]
## Grava <pasta>/<tela>_<resolução>_<idioma>.png em 2x da tela lógica (k = 2, ou --zoom; a janela
## mostra o quadro reduzido para caber no monitor, tests/device_window.gd).
## Save e opções usam os arquivos dos testes. --showcase troca o perfil novo por um jogador no meio da
## campanha (capturas da ficha da loja, tools/build_store_art.ps1). --paint=<id> equipa a pintura; na Loja,
## --shop-tab=support abre a sub-aba Extras e --sheet=<id> abre o painel da pintura. --ship=<id> abre e escolhe a
## nave (Hangar e Naves com uma premium, por exemplo). --result=win,fail,down,abyss troca o resultado de exemplo pelas
## variantes da subida (tests/results_climb_tests.gd) e grava, de cada uma, o meio da subida e o estado final
## (results-<variante>-mid e results-<variante>). As variantes mastery-up e mastery-max (tests/mastery_tests.gd) mostram
## a barra da Maestria da arma subindo de nível (o meio é a barra a meio caminho). As variantes moment-<tipo>
## (chain, final_blow, flawless, graze, golden, wall, boss; tests/best_moment_view_tests.gd) mostram o cartão do
## melhor momento com o clipe de verdade da 1-1 do bot: no auge em câmera lenta (-mid), parado no fim e o recorte só
## do cartão (-card).

const DeviceProfiles := preload("res://tests/device_profiles.gd")
const DeviceWindow := preload("res://tests/device_window.gd")
const LayoutTests := preload("res://tests/layout_tests.gd")
const RankingViewTests := preload("res://tests/ranking_view_tests.gd")
const ResultsClimbTests := preload("res://tests/results_climb_tests.gd")
const MasteryTests := preload("res://tests/mastery_tests.gd")
const BestMomentViewTests := preload("res://tests/best_moment_view_tests.gd")
const SCREENS: Array[StringName] = [&"boot", &"hub", &"map", &"results", &"credits", &"story", &"hangar",
		&"ships", &"options", &"shop", &"events", &"logbook", &"records", &"ranking", &"season", &"city", &"practice",
		&"lan"]


func _ready() -> void:
	SaveManager.use_test_files()
	Settings.use_test_file()
	var out := ""
	var wanted := PackedStringArray()
	var langs := PackedStringArray(["pt_BR", "ja"])
	var only := PackedStringArray()
	var zoom := 2
	var showcase := false
	var paint := ""
	var sheet := ""
	var shop_tab := ""
	var ship := ""
	var results := PackedStringArray()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			out = arg.trim_prefix("--shots=")
		elif arg.begins_with("--res="):
			wanted = arg.trim_prefix("--res=").split(",", false)
		elif arg.begins_with("--screens="):
			only = arg.trim_prefix("--screens=").split(",", false)
		elif arg == "--showcase":
			showcase = true
		elif arg.begins_with("--paint="):
			paint = arg.trim_prefix("--paint=")
		elif arg.begins_with("--sheet="):
			sheet = arg.trim_prefix("--sheet=")
		elif arg.begins_with("--ship="):
			ship = arg.trim_prefix("--ship=")
		elif arg.begins_with("--shop-tab="):
			shop_tab = arg.trim_prefix("--shop-tab=")
		elif arg.begins_with("--zoom="):
			zoom = int(arg.trim_prefix("--zoom="))
		elif arg.begins_with("--result="):
			results = arg.trim_prefix("--result=").split(",", false)
		elif arg.begins_with("--langs="):
			langs = arg.trim_prefix("--langs=").split(",", false)
	if out.is_empty():
		Log.error("screens_runner: falta -- --shots=<pasta>")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	if showcase:
		_fill_showcase(SaveManager.data)
	if not ship.is_empty():
		(SaveManager.data["unlocked"]["ships"] as Array).append(ship)
		SaveManager.data["hangar"]["ship_levels"][ship] = 4
		SaveManager.data["selected"]["ship"] = ship
	if not paint.is_empty():
		(SaveManager.data["unlocked"]["cosmetics"] as Array).append(paint)
		SaveManager.data["selected"]["cosmetic"] = paint
	# A Carta com o voo da 1.43 já visto: todas as capturas (e a arte da loja) mostram o mapa parado.
	MapFlight.mark_seen(SaveManager.data, MapFlight.pending(SaveManager.data))
	for r: Dictionary in DeviceProfiles.RESOLUTIONS:
		if not wanted.is_empty() and not String(r["label"]) in wanted:
			continue
		var view: Vector2 = r["view"]
		var got := Vector2(await DeviceWindow.fit(self, Vector2i(view) * zoom))
		if got != view:
			Log.warn("screens_runner: %s pedido, %s obtido (o PixelScaler escolhe outra escala para esse zoom)" % [view, got])
		for lang: String in langs:
			Locale.set_language(lang, false)
			var app := App.new()
			add_child(app)
			await get_tree().process_frame
			app.last_result = {"mission": "c1m1", "cleared": true, "score": 123456, "record": true,
					"stars": [true, true, false, true], "kills": 92, "grazes": 41, "max_chain": 33, "medals": 8,
					"credits": 125, "grade": Grade.A, "grade_new": true, "chest": TideChest.roll("c1m1", 3, 9, Grade.A)}
			for screen_name: StringName in SCREENS:
				if not only.is_empty() and not String(screen_name) in only:
					continue
				if screen_name == &"shop" and not shop_tab.is_empty():
					ShopScreen.next_tab = StringName(shop_tab)
				if screen_name == &"results" and not results.is_empty():
					for kind: String in results:
						await _climb_shots(app, kind, "%s/results-%s_%s_%s.png" % [out, "%s", r["label"], lang])
					continue
				if screen_name == &"ranking":
					# No PC o ranking só avisa "só no Android": a captura mostra a lista com pontuações falsas.
					PlayRanking.available = true
					PlayRanking.authenticated = true
					PlayRanking.scores = RankingViewTests.fake_scores(100)
					PlayRanking.player_id = RankingViewTests.ME
				app.go(screen_name)
				if screen_name == &"shop" and not sheet.is_empty():
					await LayoutTests.settle(self)
					app.screen(&"shop").call("_open", sheet)
				if screen_name == &"story":
					# Prólogo no 3º quadro: o primeiro com retrato (o narrador não tem rosto).
					var story := app.find_child("Story", true, false)
					for k: int in range(2):
						story.call("advance")
				await LayoutTests.settle(self)
				if screen_name == &"results":
					# Captura o estado final da revelação (nota carimbada, arca aberta).
					app.screen(&"results").call("_finish_reveal")
				for i: int in range(40):
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var image := get_viewport().get_texture().get_image()
				image.save_png("%s/%s_%s_%s.png" % [out, screen_name, r["label"], lang])
			app.queue_free()
			await get_tree().process_frame
	get_tree().quit(0)


## Variante da subida no resultado: o meio da subida (o marcador a meio caminho) e o estado final.
func _climb_shots(app: App, kind: String, path: String) -> void:
	if kind.begins_with("moment-"):
		await _moment_shots(app, kind, path)
		return
	app.last_result = MasteryTests.sample(kind) if kind.begins_with("mastery") else ResultsClimbTests.sample(kind)
	app.go(&"map")
	await LayoutTests.settle(self)
	app.go(&"results")
	var climb := app.screen(&"results").find_child("Climb", true, false) as ResultsClimb
	var frames := 0
	if kind.begins_with("mastery"):
		var bars := app.screen(&"results").find_child("Mastery", true, false) as ResultsMastery
		while not bars.playing() and frames < 400:
			await get_tree().process_frame
			frames += 1
		while bars.playing() and bars.t < 0.6 and frames < 600:
			await get_tree().process_frame
			frames += 1
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path % (kind + "-mid"))
		app.screen(&"results").call("_finish_reveal")
		for i: int in range(40):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path % kind)
		return
	while climb.visible and not climb.playing() and frames < 120:
		await get_tree().process_frame
		frames += 1
	while climb.playing() and climb.t < 0.5 and frames < 240:
		await get_tree().process_frame
		frames += 1
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path % (kind + "-mid"))
	app.screen(&"results").call("_finish_reveal")
	for i: int in range(40):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path % kind)


## Jogador no meio da campanha: capítulos 1 e 2 concluídos, três aeronaves, Docas e Jardins reerguidos.
func _fill_showcase(p: Dictionary) -> void:
	var cleared := ["c1m1", "c1m2", "c1m3", "c2m1", "c2m2", "c2m3", "c3m1"]
	for i: int in cleared.size():
		p["missions"][cleared[i]] = {"stars": [true, i % 3 != 1, i % 2 == 0, i < 4], "best_score": 48_000 + i * 21_350,
				"cleared": true, "route": ""}
	p["wallet"] = {"credits": 4_820, "orichalcum": 36, "pearls": 120}
	p["unlocked"]["ships"] = ["falcon", "manta", "hydra"]
	p["unlocked"]["wings"] = ["wing_magnet", "wing_bubble"]
	p["hangar"]["ship_levels"] = {"falcon": 6, "manta": 3, "hydra": 1}
	p["hangar"]["fragments"] = {"tempest": 14}
	p["rescued_total"] = 74
	p["story"]["prologue_seen"] = true
	p["tutorial_done"] = true
	p["stats"]["missions_cleared"] = cleared.size()


## Melhor momento: o clipe no auge (câmera lenta), o cartão parado no fim e o recorte só do cartão.
func _moment_shots(app: App, kind: String, path: String) -> void:
	var clip := BestMomentViewTests.clip_of(kind.trim_prefix("moment-"), true)
	app.last_moment = clip
	app.last_result = BestMomentViewTests.result_for(clip)
	app.go(&"map")
	await LayoutTests.settle(self)
	app.go(&"results")
	await LayoutTests.settle(self)
	var screen := app.screen(&"results")
	var card := screen.find_child("BestMoment", true, false) as MomentCard
	screen.call("_finish_reveal")
	(screen.get("_scroll") as ScrollContainer).ensure_control_visible(card)
	var frames := 0
	while card.playing() and card.view().frame < float(clip.peak) - 4.0 and frames < 600:
		await get_tree().process_frame
		frames += 1
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path % (kind + "-mid"))
	card.stop()
	for i: int in range(20):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png(path % kind)
	var k := float(image.get_width()) / get_viewport().get_visible_rect().size.x
	var box := card.get_global_rect()
	var crop := Rect2i(Vector2i(box.position * k), Vector2i(box.size * k)).intersection(
			Rect2i(Vector2i.ZERO, image.get_size()))
	if crop.has_area():
		image.get_region(crop).save_png(path % (kind + "-card"))
