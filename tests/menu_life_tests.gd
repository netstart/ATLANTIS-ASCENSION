extends RefCounted
## Vida dos menus (1.46): cor do mar por capítulo e hora (AbyssTint), bolhas e cardumes do fundo (AbyssMotes),
## convite do JOGAR (UiInvite), sentido da troca de tela, som de fundo por tela e a nave do hub que inclina ao
## toque. Chamado por tests/integration_tests.gd (precisa dos autoloads: AudioManager, SaveManager).

const LayoutTests := preload("res://tests/layout_tests.gd")
const DeviceProfiles := preload("res://tests/device_profiles.gd")


func run_unit(check: Callable) -> void:
	_tint(check)
	_motes(check)
	_invite(check)
	_sound(check)
	check.call(App.transition_push(&"shop", &"events", false) > 0.0
				and App.transition_push(&"events", &"hub", false) < 0.0,
			"Troca: entre abas vale a posição na barra")
	check.call(App.transition_push(&"hub", &"map", true) > 0.0 and App.transition_push(&"map", &"hub", false) < 0.0,
			"Troca: tela nova vai para a frente e voltar volta")
	check.call(CampaignParts.Marker.lean_for(Vector2(70, 0)) > 0.3
				and CampaignParts.Marker.lean_for(Vector2(-300, 5)) < -0.3
			and absf(CampaignParts.Marker.lean_for(Vector2.ZERO)) < 0.001,
						"Nave do hub: inclina para o lado do toque, limitada")


func _tint(check: Callable) -> void:
	var base := [Color("0f3d55"), Color("050b1a"), Color("2ff3e0")]
	check.call(AbyssTint.apply(base, 0, 12.0)[0] == base[0], "Tinta: sem capítulo a água fica como o humor")
	var shallow: Color = AbyssTint.apply(base, 1, 12.0)[0]
	var deep: Color = AbyssTint.apply(base, 9, 12.0)[0]
	check.call(shallow != deep and not shallow.is_equal_approx(base[0]), "Tinta: cada capítulo muda a cor da água")
	var day: Color = AbyssTint.apply(base, 4, 12.0)[1]
	var night: Color = AbyssTint.apply(base, 4, 1.0)[1]
	check.call(day.get_luminance() > night.get_luminance(), "Tinta: de noite o abismo fica mais escuro que ao meio-dia")
	check.call(AbyssTint.hour_light(0.0)["color"] == AbyssTint.hour_light(24.0)["color"],
				"Tinta: a hora fecha o ciclo em 24 h")
	for h: float in [0.0, 6.0, 7.5, 12.0, 18.0, 23.9]:
		var light := float(AbyssTint.hour_light(h)["light"])
		check.call(light >= 0.7 and light <= 1.0, "Tinta: brilho da hora %.1f entre 0,7 e 1" % h)
	for c: int in range(1, CampaignTrail.CHAPTERS + 1):
		var col := AbyssTint.chapter_color(c)
		check.call(col.a == 1.0 and col.s > 0.2, "Tinta: capítulo %d tem cor viva" % c)


func _motes(check: Callable) -> void:
	var motes := AbyssMotes.new()
	motes.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	motes.size = Vector2(270, 600)
	var layers := {}
	for i: int in range(AbyssMotes.BUBBLES):
		layers[AbyssMotes.bubble_layer(i)] = true
		var b := motes.bubble(i)
		check.call(b.x > -40.0 and b.x < 320.0 and b.y > -40.0 and b.y < 650.0 and b.z > 0.5 and b.w >= 0.0
					and b.w <= 0.45,
				"Bolhas: %d dentro da tela e com alfa baixo" % i)
	check.call(layers.size() == 3, "Bolhas: três camadas de profundidade")
	var before := motes.bubble(4)
	motes.clock = 1.0
	check.call(motes.bubble(4).y < before.y or motes.bubble(4).y > before.y + 300.0, "Bolhas: sobem com o relógio")
	motes.scroll = 200.0
	var scrolled := motes.bubble(5).y
	motes.scroll = 0.0
	check.call(not is_equal_approx(scrolled, motes.bubble(5).y), "Bolhas: a rolagem da tela empurra as bolhas")
	var near := AbyssMotes.LAYER_PARALLAX[2]
	check.call(near > AbyssMotes.LAYER_PARALLAX[0] * 3.0, "Bolhas: a camada de perto anda bem mais que a de longe")
	var lead := motes.fish(0, 0)
	var other := motes.fish(1, 0)
	check.call(lead.w == 1.0 and other.w == -1.0, "Cardume: cada cardume vai para um lado")
	motes.clock = 20.0
	check.call(absf(motes.fish(0, 0).x - lead.x) > 10.0, "Cardume: nada com o tempo")
	motes.free()


func _invite(check: Callable) -> void:
	var p := SaveManager.default_profile()
	var today := "2026-12-21"
	var s := UiInvite.play_strength(p, today, 0)
	check.call(s >= 0.55 and s <= 1.0, "Convite: perfil novo convida a jogar (%.2f)" % s)
	p["live"] = {"chest_at": 4102444800}
	var quiet := UiInvite.play_strength(p, today, 0)
	check.call(quiet <= s, "Convite: sem baú pronto o convite não cresce")
	check.call(is_equal_approx(UiInvite.breath(0.0), 0.0)
				and is_equal_approx(UiInvite.breath(UiInvite.PERIOD * 0.5), 1.0),
			"Convite: o brilho respira de 0 a 1 no período")
	var host := Button.new()
	var invite := UiInvite.attach(host, 0.8)
	check.call(invite != null and invite.visible and host.get_node_or_null(NodePath(UiInvite.NAME)) == invite,
			"Convite: liga como filho 'Invite' do botão")
	check.call(UiInvite.attach(host, 0.3) == invite and is_equal_approx(invite.strength, 0.3),
				"Convite: reaproveita o mesmo nó")
	UiInvite.attach(host, 0.0)
	check.call(not invite.visible and invite.mouse_filter == Control.MOUSE_FILTER_IGNORE,
				"Convite: força 0 apaga e não pega toque")
	check.call(UiInvite.attach(Button.new(), 0.0) == null, "Convite: sem força não cria nó")
	host.free()


func _sound(check: Callable) -> void:
	var hub := MenuSound.profile(&"hub", false)
	var map := MenuSound.profile(&"map", false)
	var open := MenuSound.profile(&"hub", true)
	check.call(float(hub["water"]) > 0.0 and String(hub["layer"]).is_empty(),
				"Som: o hub tem água baixa e sem camada funda")
	check.call(String(map["layer"]) == MenuSound.PAD, "Som: o mapa entra com o pad de água funda")
	check.call(float(open["filter"]) < float(hub["filter"]) and float(open["gain"]) < 0.0,
			"Som: com painel aberto a música abafa e baixa")
	check.call(float(hub["filter"]) == AudioManager.MUFFLE_OPEN_HZ and float(hub["gain"]) == 0.0,
				"Som: fechado volta a abrir")
	check.call(MenuSound.resolve(["nao_existe_xyz", "kenney_ui_click"] as Array[String]) == "kenney_ui_click",
			"Som: id inexistente cai no seguinte")
	check.call(MenuSound.resolve(["nao_existe_xyz"] as Array[String]).is_empty()
			and not MenuSound.play(["nao_existe_xyz"] as Array[String]), "Som: nenhum id existe, não toca nem acusa")
	check.call(not AudioManager.missing.has("nao_existe_xyz"),
				"Som: id inexistente não entra na lista de faltas do AudioManager")
	for id: String in [MenuSound.WATER, MenuSound.PAD, "kenney_ui_tab", "kenney_ui_click", "kenney_ui_back",
			"kenney_ui_confirm", "kenney_ocean_shift", "kenney_pearl"]:
		check.call(not AudioManager.variants(id).is_empty(), "Som: o arquivo '%s' existe" % id)


func run_view(host: Node, check: Callable) -> void:
	run_unit(check)
	var app := App.new()
	host.add_child(app)
	await host.get_tree().process_frame
	LayoutTests.fit(app, DeviceProfiles.main_view())
	app.go(&"hub")
	await LayoutTests.settle(host)
	var hub := app.screen(&"hub") as HubScreen
	var play := hub.find_child("Play", true, false) as Button
	var invite := play.get_node_or_null(NodePath(UiInvite.NAME)) as UiInvite
	check.call(invite != null and invite.visible, "Hub: o JOGAR tem o convite aceso")
	check.call(MenuSound.active and not app.backdrop().reduce_motion, "Hub: o som de fundo dos menus está ligado")
	app.go(&"shop")
	await LayoutTests.settle(host)
	app.backdrop().nudge(Vector2(1.0, 0.0))
	await host.get_tree().create_timer(0.3).timeout
	check.call(app.backdrop().parallax().x > 0.0, "Troca: o empurrão desloca o parallax do fundo")
	Settings.set_value("reduce_motion", true)
	app.backdrop().nudge(Vector2(-1.0, 0.0))
	check.call(app.backdrop().parallax().x > -0.5, "Reduzir movimento: o empurrão da troca não age")
	Settings.set_value("reduce_motion", false)
	app.play(&"c1m1", true, 7)
	check.call(not MenuSound.active, "Missão: o som dos menus sai ao começar")
	app.queue_free()
	await host.get_tree().process_frame
