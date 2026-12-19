extends RefCounted
## Bifurcação na vista (1.45; plano .ai/09 item S; ForkFx, ForkGates, HudFork, HudDepthGauge, MapScreen, ForkRecord):
## - sons e textos: os dois sons da escolha abrem e são curtos; placas, dica, descrições, a linha da Carta e os nomes
##   do trecho III de cada ramo (section.<m2>.3c e .3d) nos 11 idiomas, sem chave crua;
## - save v6 (ForkRecord, migração da v5), aqui porque precisa do SaveManager;
## - partida (c3m2): os portões logo abaixo dos itens no WorldView, escondidos fora da janela; fork_open abre as placas
##   (título do ramo na cor dele, contagem na dica) e liga os portões; a placa da metade da nave acende; fork_chosen
##   apaga as duas; o Profundímetro marca o garfo e, depois da escolha, só desenha a Muralha do ramo escolhido; o
##   desenho acontece nas qualidades e com "reduzir flashes" e "reduzir movimento"; contraste das placas;
## - Carta: losangos dos lados feitos embaixo de cada m2 e a linha "Bifurcação" no cartão (só nas m2).
## O encaixe das placas na partida (check_layout, de tests/layout_tests.gd) e o da linha da Carta (run_layout_case)
## em todas as resoluções, idiomas e mãos também ficam aqui. Chamado por tests/integration_tests.gd.

const SectionViewTests := preload("res://tests/section_view_tests.gd")
const FlowTests := preload("res://tests/flow_tests.gd")
## tests/layout_tests.gd chama check_layout daqui: carregado na hora (sem preload nos dois sentidos).
const LAYOUT_TESTS := "res://tests/layout_tests.gd"
const DeviceProfiles := preload("res://tests/device_profiles.gd")
const SOUNDS: Array[String] = ["fx_fork_calm", "fx_fork_deep"]
const KEYS: Array[String] = ["hud.fork_calm", "hud.fork_deep", "hud.fork_gate_calm", "hud.fork_gate_deep",
		"hud.fork_calm_desc", "hud.fork_deep_desc", "hud.fork_hint", "map.fork"]
## Contraste mínimo do texto das placas sobre o fundo delas (WCAG AA para texto grande e o corpo da descrição).
const TITLE_CONTRAST := 3.0
const BODY_CONTRAST := 4.5


func run_view(host: Node, check: Callable) -> void:
	_texts(check)
	_save(check)
	await _game(host, check)
	await _map(host, check)


func _texts(check: Callable) -> void:
	for id: String in SOUNDS:
		var stream := load(AudioManager.SFX_DIR + id + ".ogg") as AudioStream
		check.call(stream != null and stream.get_length() > 0.4 and stream.get_length() <= 1.5,
				"Bifurcação: som %s curto" % id)
	var m2: Array[String] = []
	for path: String in DirAccess.get_files_at("res://data/stages"):
		if path.ends_with(".json") and ForkRecord.forked(path.get_basename()):
			m2.append(path.get_basename())
	check.call(m2.size() == 10, "Bifurcação: dez m2 (%d)" % m2.size())
	for lang: String in TranslationServer.get_loaded_locales():
		TranslationServer.set_locale(lang)
		for key: String in KEYS:
			var text := TranslationServer.translate(key)
			check.call(text != key and not text.contains("%") and not text.strip_edges().is_empty(),
					"Bifurcação [%s]: %s" % [lang, key])
		for id: String in m2:
			for tail: String in ["3c", "3d"]:
				var key := "section.%s.%s" % [id, tail]
				var text := TranslationServer.translate(key)
				check.call(text != key and text != TranslationServer.translate("section.%s.3" % id),
						"Bifurcação [%s]: %s com nome próprio" % [lang, key])
	TranslationServer.set_locale("pt_BR")


## Save v4/v5 -> v6: "forks" vazio, a maestria da v5 intacta, lados corrompidos limpos; ForkRecord grava cada lado uma
## vez, só com o trecho III vencido, e só nas m2.
func _save(check: Callable) -> void:
	var migrated := SaveManager.migrate({"version": 5, "mastery": {"pulsar": 3}})
	check.call(int(migrated["version"]) == SaveManager.VERSION and SaveManager.VERSION >= 6 and migrated["forks"] == {}
			and int(migrated["mastery"]["pulsar"]) == 3, "Save v6: lados da Bifurcação vazios, maestria da v5 intacta")
	check.call(SaveManager.default_profile().get("forks") == {}, "Save v6: perfil novo já tem os lados")
	var dirty := SaveManager.migrate({"version": 6, "forks": {"c1m2": ["deep", "x", "deep", 4], "c2m2": "calm",
			"c3m2": []}})
	check.call(dirty["forks"] == {"c1m2": ["deep"]}, "Save v6: lados corrompidos são limpos (%s)" % dirty["forks"])
	check.call(SaveManager.migrate({"version": 5, "forks": 3})["forks"] == {}, "Save v6: valor corrompido volta a vazio")
	var profile := SaveManager.default_profile()
	var lost := {"mission": "c3m2", "fork": "deep", "fork_done": false}
	check.call(not ForkRecord.record(profile, lost) and ForkRecord.sides(profile, "c3m2").is_empty(),
			"ForkRecord: cair antes de vencer o trecho III não grava o lado")
	var won := {"mission": "c3m2", "fork": "deep", "fork_done": true}
	var first := ForkRecord.record(profile, won)
	var again := ForkRecord.record(profile, won)
	var calm := ForkRecord.record(profile, {"mission": "c3m2", "fork": "calm", "fork_done": true})
	check.call(first and not again and calm and ForkRecord.sides(profile, "c3m2") == [SimFork.DEEP, SimFork.CALM]
			and profile["forks"]["c3m2"] == ["deep", "calm"], "ForkRecord: cada lado uma vez, na ordem em que foi feito")
	check.call(not ForkRecord.record(profile, {"mission": "c1m1", "fork": "", "fork_done": false}),
			"ForkRecord: missão sem garfo não grava")
	var again_profile := SaveManager.migrate(profile.duplicate(true))
	check.call(again_profile["forks"] == {"c3m2": ["deep", "calm"]}, "Save v6: migrar de novo não apaga os lados")
	check.call(ForkRecord.forked("c1m2") and ForkRecord.forked("c10m2") and not ForkRecord.forked("c1m1")
			and not ForkRecord.forked("c1m2s") and not ForkRecord.forked("c12m3"), "ForkRecord: só as m2 têm garfo")


## Abre a janela de verdade na Sim e manda os eventos ao Game como a partida faz; espera as placas assentarem
## (HudFork.SETTLE_FRAMES: o texto quebrado mede no quadro seguinte).
static func open_fork(game: Game) -> void:
	var sim := game.sim
	sim.stage.fork.on_event(sim, {"duration": 5.0, "left": "calm", "right": "deep"})
	for ev: Dictionary in sim.take_events():
		SectionViewTests._event(game, ev)
	var fx := game.get("_fork") as ForkFx
	for i: int in range(HudFork.SETTLE_FRAMES + 1):
		fx.update(0.016)
		game.hud().refresh(sim, 0.016)
		await game.get_tree().process_frame


## Fecha a janela (garfo novo, sem escolha) e esconde portões e placas.
static func close_fork(game: Game) -> void:
	var sim := game.sim
	sim.stage.fork = SimFork.new()
	sim.stage.fork.setup(sim)
	var fx := game.get("_fork") as ForkFx
	fx.update(0.016)
	fx.signs.visible = false
	fx.gates.visible = false


func _game(host: Node, check: Callable) -> void:
	var game := await SectionViewTests.new()._game(host, {}, &"c3m2")
	var world := game.get("_world") as WorldView
	var fx := game.get("_fork") as ForkFx
	var items := world.get("_items") as Node
	check.call(fx != null and fx.gates.get_parent() == world and fx.gates.get_index() == items.get_index() - 1,
			"Bifurcação: os portões logo abaixo dos itens no campo")
	fx.update(0.016)
	check.call(not fx.gates.visible and not fx.signs.visible, "Bifurcação: fora da janela nada aparece")
	var gauge := game.hud().depth_gauge()
	check.call(gauge.fork_at() > 0.0 and gauge.fork_at() < 1.0, "Bifurcação: o Profundímetro marca o garfo (%.2f)"
			% gauge.fork_at())
	var all_walls := gauge.walls_drawn()
	var sim := game.sim
	sim.player.pos.x = 220.0
	await open_fork(game)
	check.call(fx.gates.visible and fx.signs.visible and fx.signs.hint().visible
			and fx.signs.hint().text.contains("5"), "Bifurcação: a janela abre portões, placas e a contagem (%s)"
			% fx.signs.hint().text)
	var titles := fx.signs.titles()
	check.call(titles[0].text == tr("hud.fork_gate_calm").to_upper()
			and titles[1].text == tr("hud.fork_gate_deep").to_upper()
			and titles[0].get_theme_color("font_color") == UiTheme.MINT and titles[1].get_theme_color("font_color")
			== UiTheme.VIOLET, "Bifurcação: Calma menta à esquerda e Funda violeta à direita")
	var signs := fx.signs.signs()
	check.call(signs[1].self_modulate.a > signs[0].self_modulate.a and signs[0].modulate.a == 1.0,
			"Bifurcação: a placa da metade da nave acende (a outra só esmaece o fundo, o texto segue legível)")
	_contrast(check, fx.signs)
	for quality: bool in [false, true]:
		fx.gates.reduce_flashes = quality
		fx.gates.reduce_motion = quality
		fx.gates.tick(0.1)
		await host.get_tree().process_frame
	check.call(fx.gates.lit_side() == 1 and fx.gates.line_y() < sim.player.pos.y,
			"Bifurcação: a linha dos portões desce do alto até a nave")
	# A linha passa: escolha da Funda (a nave está na direita).
	for i: int in range(5 * 60 + 2):
		sim.stage.frame += 1
		sim.stage.fork.step(sim)
	for ev: Dictionary in sim.take_events():
		SectionViewTests._event(game, ev)
	game.hud().refresh(sim, 0.1)
	check.call(sim.fork_branch() == SimFork.DEEP and gauge.fork_shown() == SimFork.DEEP,
			"Bifurcação: o Profundímetro mostra o ramo escolhido")
	check.call(gauge.walls_drawn() == all_walls, "Bifurcação: na Funda o Profundímetro fica com a Muralha extra (%d)"
			% gauge.walls_drawn())
	sim.stage.fork.branch = SimFork.CALM
	game.hud().refresh(sim, 0.1)
	check.call(gauge.fork_shown() == SimFork.CALM and gauge.walls_drawn() == all_walls - 1,
			"Bifurcação: na Calma a Muralha extra some do Profundímetro (%d de %d)" % [gauge.walls_drawn(), all_walls])
	sim.stage.fork.branch = SimFork.DEEP
	for i: int in range(60):
		fx.update(1.0 / 60.0)
	check.call(not fx.signs.visible and not fx.gates.visible, "Bifurcação: placas e portões somem depois da escolha")
	game.queue_free()
	await host.get_tree().process_frame


## Título de cada placa sobre o fundo dela (o azul fundo do painel, ainda mais escuro sobre o campo) e a descrição.
func _contrast(check: Callable, hud_fork: HudFork) -> void:
	var back := Color(UiTheme.DEEP_BLUE, 1.0)
	for i: int in range(2):
		var title := hud_fork.titles()[i]
		var desc := hud_fork.descs()[i]
		var ratio := FlowTests.contrast(title.get_theme_color("font_color"), back)
		var body := FlowTests.contrast(desc.get_theme_color("font_color"), back)
		check.call(ratio >= TITLE_CONTRAST and body >= BODY_CONTRAST,
				"Bifurcação: contraste da placa %d (título %.1f, texto %.1f)" % [i, ratio, body])


func _map(host: Node, check: Callable) -> void:
	SaveManager.reset_profile()
	var all: Array = []
	for n: Dictionary in Economy.CAMPAIGN:
		if n["kind"] != &"secret":
			all.append(n["id"])
	var cleared := {}
	for id: Variant in all:
		cleared[String(id)] = {"stars": [true, false, false, false], "best_score": 1, "cleared": true, "route": ""}
	SaveManager.data["missions"] = cleared
	MapFlight.mark_seen(SaveManager.data, MapFlight.pending(SaveManager.data))
	SaveManager.data["forks"] = {"c2m2": ["deep"], "c3m2": ["calm", "deep"]}
	var app := App.new()
	host.add_child(app)
	await host.get_tree().process_frame
	app.go(&"map")
	await load(LAYOUT_TESTS).settle(host)
	var map := app.screen(&"map") as MapScreen
	var marks := map.fork_marks()
	check.call(marks.size() == 10 and marks["c2m2"] == [SimFork.DEEP] and (marks["c3m2"] as Array).size() == 2
			and (marks["c1m2"] as Array).is_empty() and not marks.has("c1m1"),
			"Carta: losangos dos lados feitos em cada m2 (%s)" % str(marks))
	map.call("_select", &"c3m2")
	await load(LAYOUT_TESTS).settle(host)
	var line := map.find_child("ForkLine", true, false) as Label
	check.call(line != null and line.is_visible_in_tree() and line.text.begins_with(tr("map.fork"))
			and line.text.count("★") == 2 and line.get_theme_color("font_color") == UiTheme.GOLD,
			"Carta: c3m2 com os dois lados feitos, linha dourada (%s)" % (line.text if line != null else ""))
	map.call("_select", &"c2m2")
	await load(LAYOUT_TESTS).settle(host)
	check.call(line.text.count("★") == 1 and line.text.count("☆") == 1, "Carta: c2m2 com um lado feito (%s)" % line.text)
	map.call("_select", &"c2m1")
	await load(LAYOUT_TESTS).settle(host)
	check.call(not line.is_visible_in_tree(), "Carta: fora das m2 não há linha da Bifurcação")
	app.queue_free()
	await host.get_tree().process_frame
	SaveManager.reset_profile()


## Placas da Bifurcação no HUD (de tests/layout_tests.gd, num caso): com a faixa da Corrente Dourada e o contador do
## cardume à vista (a janela abre logo depois dela), as placas e a dica cabem na área segura, dentro do campo, sem
## encostar nos controles do HUD, na faixa dos trechos nem no contador, e os textos sem corte.
static func check_layout(game: Game, hsafe: Rect2, check: Callable, tag: String, fit: Callable) -> void:
	var hud := game.hud()
	var s := hud.sections()
	hud.set("_objective_left", 0.0)
	s.golden_start()
	s.golden_count(18, 25, true)
	await open_fork(game)
	var fx := game.get("_fork") as ForkFx
	var signs := fx.signs
	var controls := hud.layout_controls()
	var own: Array[Control] = [signs.hint()]
	for p: PanelContainer in signs.signs():
		own.append(p)
	controls.append_array(own)
	fit.call(controls, hsafe, check, tag + " Bifurcação")
	var field := (hud.layout["field"] as Rect2).grow(0.5)
	var lane := hud.free_lane.grow(0.5)
	for c: Control in own:
		var r := c.get_global_rect()
		check.call(c.is_visible_in_tree() and field.encloses(r) and lane.encloses(r),
				"%s: %s da Bifurcação na faixa livre do campo" % [tag, c.name])
		for other: Control in [s.band(), s.count_label()]:
			check.call(not other.is_visible_in_tree() or not other.get_global_rect().intersects(r),
					"%s: %s da Bifurcação não cobre %s" % [tag, c.name, other.name])
	for label: Label in signs.titles() + signs.descs():
		var need := label.get_minimum_size()
		var got := label.get_global_rect()
		check.call(need.x <= got.size.x + 0.5 and need.y <= got.size.y + 0.5,
				"%s: '%s' sem corte na placa" % [tag, label.text])
	close_fork(game)
	# Esvazia a fila da faixa e esconde o contador: os casos seguintes começam como antes.
	s.golden_count(0, 0, false)
	for i: int in range(4):
		hud.refresh(game.sim, 30.0)


## A linha da Bifurcação no cartão da Carta (c10m2, os dois lados feitos) num caso de tests/device_profiles.gd, em cada
## idioma do caso e nas duas mãos: cartão inteiro na área segura e a linha sem corte. Os losangos embaixo de cada m2 à
## vista não encostam em outro farol nem no voltar, e ficam dentro da largura da tela.
func run_layout_case(host: Node, check: Callable, c: Dictionary) -> void:
	var view: Vector2 = c["view"]
	var safe := DeviceProfiles.safe_rect(view, c["insets"])
	DeviceProfiles.simulate_insets(c["insets"])
	var hand: Variant = Settings.get_value("handedness")
	var cleared := {}
	for n: Dictionary in Economy.CAMPAIGN:
		if n["kind"] != &"secret":
			cleared[String(n["id"])] = {"stars": [true, false, false, false], "best_score": 1, "cleared": true, "route": ""}
	SaveManager.data["missions"] = cleared
	MapFlight.mark_seen(SaveManager.data, MapFlight.pending(SaveManager.data))
	SaveManager.data["forks"] = {"c10m2": ["calm", "deep"]}
	var langs: Array = c["langs"]
	for i: int in range(langs.size()):
		var lang: String = langs[i]
		Settings.set_value("handedness", "left" if i % 2 == 1 else "right")
		Locale.set_language(lang, false)
		var app := App.new()
		host.add_child(app)
		await host.get_tree().process_frame
		load(LAYOUT_TESTS).fit(app, view)
		var tag := "Bifurcação na Carta %s [%s, %s]" % [lang, c["label"], Settings.get_value("handedness")]
		app.go(&"map")
		await load(LAYOUT_TESTS).settle(host)
		var map := app.screen(&"map") as MapScreen
		map.call("_select", &"c10m2")
		await load(LAYOUT_TESTS).settle(host)
		var line := map.find_child("ForkLine", true, false) as Label
		var card := line.get_parent().get_parent() as Control if line != null else null
		check.call(line != null and line.is_visible_in_tree(), "%s: linha à vista" % tag)
		if line != null and card != null:
			var rect := card.get_global_rect()
			check.call(safe.grow(0.5).encloses(rect), "%s: cartão inteiro na área segura (%s em %s)" % [tag, rect, safe])
			var need := line.get_minimum_size()
			var got := line.get_global_rect()
			check.call(need.y <= got.size.y + 0.5 and rect.grow(0.5).encloses(got),
					"%s: '%s' sem corte (%s > %s)" % [tag, line.text, need, got.size])
		# A câmera vai até a c10m2 (como depois de um voo): os losangos dela à vista.
		map.set("_focus_y", float(Economy.node(&"c10m2")["y"]))
		for k: int in range(3):
			await load(LAYOUT_TESTS).settle(host)
		_check_marks(map, safe, check, tag)
		app.queue_free()
		await host.get_tree().process_frame
	Settings.set_value("handedness", hand)
	DeviceProfiles.clear_insets()
	Locale.set_language("pt_BR", false)
	SaveManager.reset_profile()


## Retângulo (global) dos dois losangos de uma m2, com a sombra, a partir do farol (MapScreen._draw_fork_marks).
static func mark_rect(button: Button) -> Rect2:
	var rect := button.get_global_rect()
	var k := rect.size.x / MapScreen.NODE_SIZE
	var r := MapScreen.FORK_MARK_R * 1.6
	var w := MapScreen.FORK_MARK_STEP + r * 2.0
	var center := rect.get_center() + Vector2(0.0, MapScreen.NODE_SIZE * 0.5 + MapScreen.FORK_MARK_GAP) * k
	return Rect2(center - Vector2(w * 0.5, r) * k, Vector2(w, r * 2.0) * k)


func _check_marks(map: MapScreen, safe: Rect2, check: Callable, tag: String) -> void:
	var buttons: Array[Button] = []
	for n: Dictionary in Economy.CAMPAIGN:
		var b := map.find_child("Node_" + String(n["id"]), true, false) as Button
		if b != null and b.is_visible_in_tree():
			buttons.append(b)
	var back := map.get("_back") as Control
	var seen := 0
	for b: Button in buttons:
		var id := b.name.trim_prefix("Node_")
		if not map.fork_marks().has(StringName(id)):
			continue
		seen += 1
		var marks := mark_rect(b)
		check.call(marks.position.x >= safe.position.x - 0.5 and marks.end.x <= safe.end.x + 0.5,
				"%s: losangos de %s na largura da área segura" % [tag, id])
		for other: Button in buttons:
			check.call(other == b or not other.get_global_rect().intersects(marks),
					"%s: losangos de %s não encostam em %s" % [tag, id, other.name])
		check.call(back == null or not back.is_visible_in_tree() or not back.get_global_rect().intersects(marks),
				"%s: losangos de %s não encostam no voltar" % [tag, id])
	check.call(seen > 0, "%s: alguma m2 com losangos à vista (%d)" % [tag, seen])
