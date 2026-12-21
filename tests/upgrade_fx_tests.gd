extends RefCounted
## Sensação de upgrade na Oficina (scripts/app/ui/upgrade_fx.gd). Chamado por tests/integration_tests.gd:
##   - run: regras puras (tier por nível, combo, som tolerante a id que não existe, durações dentro do limite);
##   - run_view: a faixa de atributos conta do valor antigo ao novo, a barra de PODER enche, o botão com saldo respira
##     e carrega ao segurar, sem saldo o toque recusa (nada é comprado e o aviso aparece), compras em sequência
##     encadeiam e "reduzir movimento" entrega o estado final na hora.

const LayoutTests := preload("res://tests/layout_tests.gd")
const DeviceProfiles := preload("res://tests/device_profiles.gd")
const HangarRiseTests := preload("res://tests/hangar_rise_tests.gd")


func run(check: Callable) -> void:
	check.call(UpgradeFx.tier_for_level(2) == 1 and UpgradeFx.tier_for_level(4) == 1, "Upgrade: níveis 1 a 4, tier 1")
	check.call(UpgradeFx.tier_for_level(5) == 2 and UpgradeFx.tier_for_level(7) == 2, "Upgrade: níveis 5 a 7, tier 2")
	check.call(UpgradeFx.tier_for_level(8) == 3 and UpgradeFx.tier_for_level(9) == 3, "Upgrade: níveis 8 e 9, tier 3")
	check.call(UpgradeFx.tier_for_level(10) == 4, "Upgrade: nível 10, tier 4 (dourado)")
	check.call(UpgradeFx.tier_with_combo(1, 1) == 1 and UpgradeFx.tier_with_combo(1, 4) == 2
			and UpgradeFx.tier_with_combo(4, 6) == 4, "Upgrade: o combo sobe um tier e para no 4")
	check.call(UpgradeFx.is_milestone(5) and UpgradeFx.is_milestone(10) and not UpgradeFx.is_milestone(6),
			"Upgrade: marcos 5 e 10")
	var first := UpgradeFx.combo_step()
	var second := UpgradeFx.combo_step()
	check.call(second == first + 1 or second == UpgradeFx.COMBO_MAX, "Upgrade: toques seguidos sobem o combo")
	check.call(UpgradeFx.combo_pitch(second) > UpgradeFx.combo_pitch(1) and UpgradeFx.combo_pitch(1) == 1.0
			and UpgradeFx.combo_pitch(99) <= 1.0 + UpgradeFx.COMBO_PITCH * float(UpgradeFx.COMBO_MAX),
			"Upgrade: o tom sobe um pouco por degrau e tem teto")
	var before := AudioManager.missing.duplicate()
	check.call(not UpgradeFx.sound("ui_id_que_nao_existe_xyz") and AudioManager.missing == before,
			"Upgrade: id de som que não existe é ignorado sem entrar na lista de ausentes")
	for level: int in range(2, Economy.SHIP_MAX_LEVEL + 1):
		var limit := 2.6 if UpgradeFx.is_milestone(level) else 1.6
		check.call(HangarRise.duration(level) <= limit, "Upgrade: nível %d dura %.1f s (limite %.1f)" % [level,
				HangarRise.duration(level), limit])
	for id: String in ["ui_upgrade", "ui_upgrade_max", "ui_deny", "ui_hover"]:
		check.call(not AudioManager.variants(id).is_empty(), "Upgrade: som %s existe" % id)


func run_view(host: Node, check: Callable) -> void:
	SaveManager.reset_profile()
	Locale.set_language("pt_BR", false)
	Settings.set_value("reduce_motion", false)
	var app := App.new()
	host.add_child(app)
	await host.get_tree().process_frame
	LayoutTests.fit(app, DeviceProfiles.main_view())
	app.go(&"hangar")
	await LayoutTests.settle(host)
	var hangar := app.screen(&"hangar") as HangarScreen
	# Sem saldo: botão desabilitado, o toque recusa e nada é comprado.
	var level := Economy.ship_level(SaveManager.data, &"falcon")
	var credits := int(SaveManager.data["wallet"]["credits"])
	var short := hangar.find_child("UpgradeShip", true, false) as Button
	check.call(short != null and short.disabled and short.find_child("Breath", true, false) == null
			and short.find_child("Notice", true, false) == null, "Upgrade: sem saldo o botão não respira nem avisa")
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	var labels_before := short.get_children().size()
	short.gui_input.emit(tap)
	var floating := false
	for n: Node in short.get_children():
		floating = floating or (n is Label and (n as Label).text == tr("workshop.short") % _missing(credits))
	check.call(floating or UiFx.reduced(), "Upgrade: sem saldo o toque mostra o que falta (%d filhos antes)" %
			labels_before)
	check.call(Economy.ship_level(SaveManager.data, &"falcon") == level and int(SaveManager.data["wallet"][
			"credits"]) == credits, "Upgrade: a recusa não compra nem debita")
	# Com saldo: o botão respira, tem o aviso e a barra de carga.
	SaveManager.add_currency("credits", 200_000)
	hangar.refill()
	await LayoutTests.settle(host)
	var b := hangar.find_child("UpgradeShip", true, false) as Button
	check.call(b != null and not b.disabled and b.find_child("Breath", true, false) != null
			and b.find_child("Notice", true, false) != null and b.find_child("Charge", true, false) != null,
			"Upgrade: com saldo o botão respira, avisa e carrega")
	var bar := hangar.find_child("PowerBar", true, false) as UpgradeFx.PowerBar
	check.call(bar != null and bar.shown > 0.0 and bar.shown <= 1.0, "Upgrade: a barra de PODER mostra o poder atual")
	var power_before := Economy.power(SaveManager.data)
	b.button_down.emit()
	for i: int in range(8):
		await host.get_tree().process_frame
	var charge := b.find_child("Charge", true, false) as UpgradeFx.ChargeBar
	check.call(charge != null and charge.get("_fill") > 0.0, "Upgrade: segurar enche a barra de carga")
	b.button_up.emit()
	check.call(charge.get("_fill") == 0.0, "Upgrade: soltar zera a carga")
	# O golpe: atributos recomeçam nos valores antigos e contam até os novos; a barra enche.
	var chips := hangar.find_child("Stats", true, false)
	var damage_old := _damage_text(level)
	HangarRiseTests._press(hangar, "UpgradeShip")
	await host.get_tree().process_frame
	chips = hangar.find_child("Stats", true, false)
	var label := UpgradeFx.chip_value(chips.get_child(0))
	check.call(label.text == damage_old, "Upgrade: o dano começa no valor antigo (%s)" % label.text)
	bar = hangar.find_child("PowerBar", true, false) as UpgradeFx.PowerBar
	var power_after := Economy.power(SaveManager.data)
	check.call(absf(bar.shown - float(power_before) / float(bar.cap)) < 0.001 and power_after > power_before,
			"Upgrade: a barra de PODER recomeça no valor antigo")
	await HangarRiseTests._until_done(host, hangar)
	await LayoutTests.settle(host)
	chips = hangar.find_child("Stats", true, false)
	label = UpgradeFx.chip_value(chips.get_child(0))
	bar = hangar.find_child("PowerBar", true, false) as UpgradeFx.PowerBar
	check.call(label.text == _damage_text(level + 1), "Upgrade: no fim o dano é o novo (%s)" % label.text)
	check.call(absf(bar.shown - float(power_after) / float(bar.cap)) < 0.001, "Upgrade: a barra termina no poder novo")
	# Em sequência: o combo sobe a cada compra seguida.
	var combo := UpgradeFx.combo_step()
	HangarRiseTests._press(hangar, "UpgradeShip")
	await host.get_tree().process_frame
	HangarRiseTests._press(hangar, "UpgradeShip")
	await host.get_tree().process_frame
	check.call(UpgradeFx.combo_step() >= mini(combo + 3, UpgradeFx.COMBO_MAX), "Upgrade: compras seguidas encadeiam")
	check.call(Economy.ship_level(SaveManager.data, &"falcon") == level + 3, "Upgrade: cada toque comprou um nível")
	await HangarRiseTests._until_done(host, hangar)
	# Reduzir movimento: o estado final na hora, sem respiração.
	Settings.set_value("reduce_motion", true)
	hangar.refill()
	await LayoutTests.settle(host)
	HangarRiseTests._press(hangar, "UpgradeShip")
	await host.get_tree().process_frame
	await host.get_tree().process_frame
	chips = hangar.find_child("Stats", true, false)
	label = UpgradeFx.chip_value(chips.get_child(0))
	check.call(label.text == _damage_text(Economy.ship_level(SaveManager.data, &"falcon")),
			"Upgrade (reduzir movimento): o dano já é o novo (%s)" % label.text)
	Settings.set_value("reduce_motion", false)
	app.queue_free()
	await host.get_tree().process_frame
	SaveManager.reset_profile()


static func _damage_text(level: int) -> String:
	return "+%d%%" % roundi(float(Economy.ship_bonus(level)["damage"]) * 100.0)


static func _missing(credits: int) -> String:
	var cost := Economy.ship_level_cost(1, SaveManager.data)
	return "%s %s" % [Locale.format_number(cost - credits), TranslationServer.translate("currency.credits")]
