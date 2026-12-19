extends RefCounted
## Subida do hangar com cerimônia (1.43, plano .ai/09 Pilar G4; scripts/app/ui/hangar_rise.gd). Chamado por
## tests/integration_tests.gd:
##   - run_view: uma cerimônia por subida (nem a remontagem nem a troca de idioma começam outra); a peça é holograma
##     antes e pintura depois; o fim natural deixa o palco igual ao de uma Oficina aberta agora (mesmos nós, textos,
##     escalas e cores); o toque e o A pulam sem comprar outro nível; a compra e o débito são os da Economy; a
##     Ascendida em ouro com o título; "reduzir movimento" (estado final na hora) e "reduzir flashes" (calma);
##   - run_layout_case: a legenda "NÍVEL N · <peça>" (e o título da Ascendida) no tamanho cheio cabe na área segura,
##     no palco e entre as colunas de encaixes, em todas as resoluções, idiomas e nas duas mãos.
##   - run_badge_bounce: em 270x480, todos os idiomas, o salto do selo "Nível N" não encosta no nome nem nos encaixes.

const LayoutTests := preload("res://tests/layout_tests.gd")
const DeviceProfiles := preload("res://tests/device_profiles.gd")
const HangarTests := preload("res://tests/hangar_tests.gd")
const STEP := 1.0 / 60.0


func run_view(host: Node, check: Callable) -> void:
	SaveManager.reset_profile()
	Locale.set_language("pt_BR", false)
	var app := App.new()
	host.add_child(app)
	await host.get_tree().process_frame
	LayoutTests.fit(app, DeviceProfiles.main_view())
	app.go(&"hangar")
	await LayoutTests.settle(host)
	var hangar := app.screen(&"hangar") as HangarScreen
	await _natural(host, hangar, check)
	await _skips(host, hangar, check)
	await _crown(host, hangar, check)
	await _accessibility(host, hangar, check)
	app.queue_free()
	await host.get_tree().process_frame
	Settings.set_value("reduce_motion", false)
	Settings.set_value("reduce_flashes", false)
	SaveManager.reset_profile()


## Compra comum, do holograma ao fim natural.
func _natural(host: Node, hangar: HangarScreen, check: Callable) -> void:
	var p := SaveManager.data
	SaveManager.add_currency("credits", 20_000)
	hangar.refill()
	var expected := p.duplicate(true)
	Economy.upgrade_ship(expected, &"falcon")
	var before := HangarRise.started
	_press(hangar, "UpgradeShip")
	check.call(HangarRise.started == before + 1, "Subida: a compra começa uma cerimônia")
	check.call(Economy.ship_level(p, &"falcon") == 2 and p["wallet"] == expected["wallet"],
			"Subida: compra e débito iguais aos da Economy (%s)" % [p["wallet"]])
	await LayoutTests.settle(host)
	var rise := _rise(hangar)
	check.call(rise != null and rise.running(), "Subida: a cerimônia sobrevive aos quadros depois da compra")
	if rise == null:
		return
	var hero := _hero(hangar)
	check.call(int(hero.get("level")) == 1 and not rise.solid(), "Subida: no começo a peça é holograma (casco do 1)")
	var caption := hangar.find_child("NewPart", true, false) as Control
	check.call(caption != null and caption.modulate.a < 0.01, "Subida: a legenda espera a peça virar pintura")
	check.call(_badge_text(hangar) == tr("hangar.level") % 1, "Subida: o selo mostra o nível antigo até estalar")
	var label := caption.find_children("*", "Label", true, false)[0] as Label
	check.call(label.text == tr("hangar.rise_caption") % [2, tr("livery." + String(ShipLivery.part_at(2)))],
			"Subida: legenda \"%s\"" % label.text)
	var frames := 0
	while is_instance_valid(rise) and not rise.solid() and frames < 120:
		await host.get_tree().process_frame
		frames += 1
	check.call(int(hero.get("level")) == 2 and absf(frames * STEP - HangarRise.SOLID) < 0.1,
			"Subida: a peça vira pintura em %.2f s" % (frames * STEP))
	while is_instance_valid(rise) and rise.elapsed() < HangarRise.SOLID + HangarRise.CAPTION_DELAY + 0.4:
		await host.get_tree().process_frame
	check.call(caption.modulate.a > 0.99 and _badge_text(hangar) == tr("hangar.level") % 2,
			"Subida: o número estala e a legenda aparece")
	await _until_done(host, hangar)
	check.call(not is_instance_valid(rise) and hangar.find_child("NewPart", true, false) == null,
			"Subida: no fim a cerimônia e a legenda saem")
	var after := _signature(hangar)
	hangar.refill()
	await LayoutTests.settle(host)
	check.call(HangarRise.started == before + 1, "Subida: remontar a Oficina não repete a cerimônia")
	var fresh := _signature(hangar)
	check.call(after == fresh, "Subida: o palco no fim é o de uma Oficina aberta no nível 2")
	Locale.set_language("en", false)
	await LayoutTests.settle(host)
	Locale.set_language("pt_BR", false)
	await LayoutTests.settle(host)
	check.call(HangarRise.started == before + 1, "Subida: trocar de idioma não repete a cerimônia")


## Toque e botão A pulam para o fim sem chegar aos botões.
func _skips(host: Node, hangar: HangarScreen, check: Callable) -> void:
	for kind: String in ["tap", "accept"]:
		SaveManager.add_currency("credits", 20_000)
		hangar.refill()
		var level := Economy.ship_level(SaveManager.data, &"falcon")
		var credits := int(SaveManager.data["wallet"]["credits"])
		_press(hangar, "UpgradeShip")
		await LayoutTests.settle(host)
		var rise := _rise(hangar)
		check.call(rise != null and rise.running() and not rise.solid(), "Subida (%s): começou" % kind)
		var ev: InputEvent
		if kind == "tap":
			var touch := InputEventMouseButton.new()
			touch.button_index = MOUSE_BUTTON_LEFT
			touch.pressed = true
			touch.position = (hangar.find_child("UpgradeShip", true, false) as Control).get_global_rect().get_center()
			ev = touch
		else:
			var action := InputEventAction.new()
			action.action = &"ui_accept"
			action.pressed = true
			ev = action
		hangar.get_viewport().push_input(ev)
		await host.get_tree().process_frame
		check.call(not is_instance_valid(rise) or not rise.running(), "Subida (%s): pulou" % kind)
		check.call(int(_hero(hangar).get("level")) == level + 1 and hangar.find_child("NewPart", true, false) == null,
				"Subida (%s): a nave no nível novo, sem legenda" % kind)
		check.call(Economy.ship_level(SaveManager.data, &"falcon") == level + 1 and int(SaveManager.data["wallet"][
				"credits"]) == credits - Economy.ship_level_cost(level, SaveManager.data),
				"Subida (%s): pular não compra outro nível" % kind)
		await _until_done(host, hangar)
	# Segunda compra no meio da cerimônia: a primeira some com a remontagem e a nova começa.
	var started := HangarRise.started
	SaveManager.add_currency("credits", 20_000)
	hangar.refill()
	_press(hangar, "UpgradeShip")
	await LayoutTests.settle(host)
	_press(hangar, "UpgradeShip")
	await LayoutTests.settle(host)
	var live := hangar.find_children("HangarRise", "", true, false).filter(func(n: Node) -> bool:
		return not n.is_queued_for_deletion())
	check.call(HangarRise.started == started + 2 and live.size() == 1,
			"Subida: compra no meio da cerimônia começa a próxima, uma de cada vez")
	await _until_done(host, hangar)


func _crown(host: Node, hangar: HangarScreen, check: Callable) -> void:
	SaveManager.data["hangar"]["ship_levels"]["falcon"] = Economy.SHIP_MAX_LEVEL - 1
	SaveManager.add_currency("credits", Economy.ship_level_cost(Economy.SHIP_MAX_LEVEL - 1, SaveManager.data))
	hangar.refill()
	_press(hangar, "UpgradeShip")
	await LayoutTests.settle(host)
	var rise := _rise(hangar)
	check.call(rise != null and hangar.find_child("Ascended", true, false) != null
			and hangar.find_child("NewPart", true, false) != null, "Subida: o nível 10 traz o título da Ascendida")
	check.call(rise != null and int(_hero(hangar).get("level")) == Economy.SHIP_MAX_LEVEL - 1,
			"Subida: a coroa começa em holograma")
	await _until_done(host, hangar)
	var after := _signature(hangar)
	hangar.refill()
	await LayoutTests.settle(host)
	check.call(hangar.find_child("Ascended", true, false) == null and after == _signature(hangar),
			"Subida: a Ascendida termina no palco do nível máximo")
	SaveManager.data["hangar"]["ship_levels"]["falcon"] = 2
	hangar.refill()


func _accessibility(host: Node, hangar: HangarScreen, check: Callable) -> void:
	Settings.set_value("reduce_motion", true)
	SaveManager.add_currency("credits", 20_000)
	hangar.refill()
	_press(hangar, "UpgradeShip")
	var rise := _rise(hangar)
	var caption := hangar.find_child("NewPart", true, false) as Control
	check.call(rise != null and rise.solid() and int(_hero(hangar).get("level")) == 3 and caption.modulate.a > 0.99
			and _badge_text(hangar) == tr("hangar.level") % 3,
			"Subida: reduzir movimento mostra o estado final na hora, com a legenda")
	await _until_done(host, hangar)
	check.call(hangar.find_child("NewPart", true, false) == null, "Subida: reduzir movimento tira a legenda no fim")
	Settings.set_value("reduce_motion", false)
	Settings.set_value("reduce_flashes", true)
	_press(hangar, "UpgradeShip")
	rise = _rise(hangar)
	check.call(rise != null and rise.calm and not rise.solid(), "Subida: reduzir flashes deixa a cerimônia calma")
	await _until_done(host, hangar)
	Settings.set_value("reduce_flashes", false)


## Legenda no tamanho cheio dentro da área segura, do palco e entre os encaixes (idiomas do caso, duas mãos).
func run_layout_case(host: Node, check: Callable, c: Dictionary) -> void:
	var view: Vector2 = c["view"]
	var safe := DeviceProfiles.safe_rect(view, c["insets"])
	DeviceProfiles.simulate_insets(c["insets"])
	for lang: String in Languages.SUPPORTED:
		if not lang in c["langs"]:
			continue
		Locale.set_language(lang, false)
		# A Oficina não muda com a mão: a canhota só no primeiro idioma do caso.
		var first := lang == String((c["langs"] as Array)[0]) or lang == Languages.SUPPORTED[0]
		for hand: String in (["right", "left"] if first else ["right"]):
			Settings.set_value("handedness", hand)
			for level: int in [5, Economy.SHIP_MAX_LEVEL]:
				SaveManager.reset_profile()
				HangarTests.mid_profile(SaveManager.data)
				SaveManager.data["hangar"]["ship_levels"]["falcon"] = level - 1
				SaveManager.add_currency("credits", Economy.ship_level_cost(level - 1, SaveManager.data))
				var app := App.new()
				host.add_child(app)
				await host.get_tree().process_frame
				LayoutTests.fit(app, view)
				app.go(&"hangar")
				await LayoutTests.settle(host)
				var hangar := app.screen(&"hangar") as HangarScreen
				_press(hangar, "UpgradeShip")
				await LayoutTests.settle(host)
				var rise := _rise(hangar)
				var tag := "Subida %s %s nível %d [%s]" % [lang, hand, level, c["label"]]
				check.call(rise != null, "%s: cerimônia" % tag)
				if rise != null:
					var at := HangarRise.solid_at(level) + HangarRise.CAPTION_DELAY + 0.35
					while rise.elapsed() < at:
						rise.advance(STEP)
					_check_captions(hangar, safe, check, tag)
				app.queue_free()
				await host.get_tree().process_frame
	Settings.set_value("handedness", "right")
	DeviceProfiles.clear_insets()
	SaveManager.reset_profile()
	Locale.set_language("pt_BR", false)


## Salto do selo "Nível N" em 270x480, todos os idiomas, níveis 5 e 10: em cada quadro do salto (inclusive o pico)
## o selo não encosta no nome da nave nem nos encaixes e não sai do palco.
func run_badge_bounce(host: Node, check: Callable) -> void:
	var view := Vector2(270, 480)
	for lang: String in Languages.SUPPORTED:
		Locale.set_language(lang, false)
		for level: int in [5, Economy.SHIP_MAX_LEVEL]:
			SaveManager.reset_profile()
			HangarTests.mid_profile(SaveManager.data)
			SaveManager.data["hangar"]["ship_levels"]["falcon"] = level - 1
			SaveManager.add_currency("credits", Economy.ship_level_cost(level - 1, SaveManager.data))
			var app := App.new()
			host.add_child(app)
			await host.get_tree().process_frame
			LayoutTests.fit(app, view)
			app.go(&"hangar")
			await LayoutTests.settle(host)
			var hangar := app.screen(&"hangar") as HangarScreen
			_press(hangar, "UpgradeShip")
			await LayoutTests.settle(host)
			var rise := _rise(hangar)
			var tag := "Selo da subida %s nível %d [270x480]" % [lang, level]
			check.call(rise != null and rise.level_badge != null, "%s: cerimônia com o selo" % tag)
			if rise != null and rise.level_badge != null:
				_check_bounce(hangar, rise, check, tag)
			app.queue_free()
			await host.get_tree().process_frame
	SaveManager.reset_profile()
	Locale.set_language("pt_BR", false)


static func _check_bounce(hangar: HangarScreen, rise: HangarRise, check: Callable, tag: String) -> void:
	var badge := rise.level_badge
	var head := badge.get_parent()
	var name_label: Control = null
	for child: Node in head.get_children():
		if child != badge and child is Label:
			name_label = child as Control
	var stage := (hangar.find_child("Stage", true, false) as Control).get_global_rect()
	var slots := hangar.find_children("Slot_*", "Button", true, false)
	var start := HangarRise.solid_at(rise.level) + HangarRise.POP_DELAY
	while rise.elapsed() < start:
		rise.advance(STEP)
	var peak := 1.0
	var touches := 0
	var outside := 0
	var worst := Rect2()
	while rise.elapsed() <= start + HangarRise.BADGE_POP_TIME + STEP:
		rise.advance(STEP)
		var rect := badge.get_global_rect()
		peak = maxf(peak, badge.scale.x)
		var hit := name_label != null and name_label.get_global_rect().intersects(rect.grow(-0.25))
		for s: Node in slots:
			hit = hit or (s as Control).get_global_rect().intersects(rect.grow(-0.25))
		if hit:
			touches += 1
			worst = rect
		if not stage.grow(0.5).encloses(rect):
			outside += 1
	check.call(peak >= 1.0 + HangarRise.BADGE_POP * 0.7, "%s: o selo salta (pico %.2f)" % [tag, peak])
	check.call(name_label != null and touches == 0, "%s: o salto não encosta no nome nem nos encaixes (%s, nome %s)"
			% [tag, worst, name_label.get_global_rect() if name_label != null else Rect2()])
	check.call(outside == 0, "%s: o salto fica dentro do palco" % tag)


static func _check_captions(hangar: HangarScreen, safe: Rect2, check: Callable, tag: String) -> void:
	var stage := (hangar.find_child("Stage", true, false) as Control).get_global_rect()
	var slots := hangar.find_children("Slot_*", "Button", true, false)
	for key: String in ["NewPart", "Ascended"]:
		var node := hangar.find_child(key, true, false) as Control
		if node == null:
			continue
		check.call(node.scale.distance_to(Vector2.ONE) < 0.05 and node.modulate.a > 0.99,
				"%s: %s no tamanho cheio" % [tag, key])
		var rect := node.get_global_rect()
		check.call(safe.grow(0.5).encloses(rect), "%s: %s na área segura (%s)" % [tag, key, rect])
		check.call(stage.grow(0.5).encloses(rect), "%s: %s dentro do palco" % [tag, key])
		for s: Node in slots:
			check.call(not (s as Control).get_global_rect().intersects(rect.grow(-0.5)),
					"%s: %s não cobre o encaixe %s" % [tag, key, s.name])
		for l: Node in node.find_children("*", "Label", true, false) + ([node] if node is Label else []):
			var label := l as Label
			var need := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
					label.get_theme_font_size("font_size")).x
			check.call(need <= label.size.x + 1.0, "%s: texto de %s inteiro (%.0f de %.0f)" % [tag, key, need,
					label.size.x])


static func _press(hangar: HangarScreen, button_name: String) -> void:
	var b := hangar.find_child(button_name, true, false) as Button
	if b != null and not b.disabled:
		b.pressed.emit()


static func _rise(hangar: HangarScreen) -> HangarRise:
	for n: Node in hangar.find_children("HangarRise", "", true, false):
		if not n.is_queued_for_deletion():
			return n as HangarRise
	return null


static func _hero(hangar: HangarScreen) -> Control:
	return hangar.find_child("HeroShip", true, false) as Control


static func _badge_text(hangar: HangarScreen) -> String:
	# Cabeça do palco: o nome da nave e, por último, o selo "Nível N".
	var head := _hero(hangar).get_parent().get_parent().get_child(0)
	var labels := head.find_children("*", "Label", true, false)
	return (labels[-1] as Label).text if not labels.is_empty() else ""


## Espera a cerimônia terminar (e a onda da ShipView), no máximo 5 s.
static func _until_done(host: Node, hangar: HangarScreen) -> void:
	for i: int in range(300):
		var rise := _rise(hangar)
		var hero := _hero(hangar)
		if rise == null and (hero == null or not bool(hero.call("revealing"))):
			break
		await host.get_tree().process_frame
	await host.get_tree().process_frame


## O palco como o jogador o vê: cada nó com classe, visível, cor, escala e texto (a ShipView com o nível).
static func _signature(hangar: HangarScreen) -> Array:
	var out := []
	var stage := hangar.find_child("Stage", true, false)
	for n: Node in stage.find_children("*", "", true, false):
		if n.is_queued_for_deletion():
			continue
		var row := [n.get_class()]
		# O aviso pulsa sozinho (CommandKit.NoticeDot): fica de fora.
		if String(n.name).begins_with("Notice"):
			continue
		if n is Control:
			var ctl := n as Control
			# Escala em passos de 0,02: o salto do selo vai a 1,3; o respiro da UiFx nos botões fica abaixo.
			row += [ctl.visible, ctl.modulate, ctl.scale.snapped(Vector2(0.02, 0.02))]
		if n is Label:
			row.append((n as Label).text)
		if n.name == "HeroShip":
			row.append(int(n.get("level")))
		out.append(row)
	return out
