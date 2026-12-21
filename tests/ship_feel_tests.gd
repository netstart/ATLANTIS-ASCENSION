extends RefCounted
## Emoção ao escolher e ganhar nave (1.46; ShipsScreen, ShipReveal, ShipStageFx):
## - save v7: "seen.reveals" (migração com todas as naves já abertas, idempotente, perfil novo só com a inicial);
## - textos novos nos 11 idiomas e a cerimônia curta (até 2,5 s);
## - tela de Naves: cerimônia uma vez por nave nova (e pulada ao tocar), selo EM USO com brilho depois de escolher,
##   vida do palco, recusa e "Quase lá" na nave fechada, tudo também em "reduzir movimento".
## Chamado por tests/integration_tests.gd.

const LayoutTests := preload("res://tests/layout_tests.gd")
const KEYS: Array[String] = ["ships.in_use", "ships.new_ship", "ships.almost"]


func run_view(host: Node, check: Callable) -> void:
	_save(check)
	_texts(check)
	await _screen(host, check)


func _save(check: Callable) -> void:
	var migrated := SaveManager.migrate({"version": 6, "unlocked": {"ships": ["falcon", "manta"]},
			"seen": {"ships": ["falcon"], "nodes": []}})
	check.call(int(migrated["version"]) == SaveManager.VERSION and SaveManager.VERSION >= 7
			and (migrated["seen"]["reveals"] as Array) == ["falcon", "manta"],
			"Save v7: naves já abertas contam como reveladas")
	check.call(SaveManager.migrate(migrated.duplicate(true))["seen"]["reveals"] == migrated["seen"]["reveals"],
			"Save v7: migração idempotente")
	check.call(SaveManager.default_profile()["seen"]["reveals"] == ["falcon"], "Save v7: perfil novo só com a inicial")
	var fresh := SaveManager.migrate({"version": 7, "unlocked": {"ships": ["falcon", "manta"]},
			"seen": {"ships": [], "nodes": [], "reveals": ["falcon"]}})
	check.call(ShipReveal.pending(fresh) == "manta", "Reveal: nave aberta e não vista está pendente")
	check.call(ShipReveal.mark_done(fresh) and ShipReveal.pending(fresh).is_empty() and not ShipReveal.mark_done(fresh),
			"Reveal: marcar feita limpa a fila, uma vez só")
	check.call(ShipReveal.DURATION <= 2.5, "Reveal: cerimônia de até 2,5 s")
	var tiers := ShipReveal.tier_of(CommandKit.RARE) == 3 and ShipReveal.tier_of(CommandKit.LEGENDARY) == 4
	check.call(tiers, "Reveal: raios no nível 3, lendária no 4")


func _texts(check: Callable) -> void:
	for lang: String in TranslationServer.get_loaded_locales():
		TranslationServer.set_locale(lang)
		for key: String in KEYS:
			var text := TranslationServer.translate(key)
			check.call(text != key and not text.strip_edges().is_empty(), "Naves [%s]: %s" % [lang, key])
	TranslationServer.set_locale("pt_BR")


func _screen(host: Node, check: Callable) -> void:
	SaveManager.reset_profile()
	Locale.set_language("pt_BR", false)
	var reduce: Variant = Settings.get_value("reduce_motion")
	Settings.set_value("reduce_motion", false)
	var app := App.new()
	host.add_child(app)
	await host.get_tree().process_frame
	LayoutTests.fit(app, Vector2(270, 480))
	SaveManager.unlock("ships", &"manta")
	app.go(&"ships")
	await LayoutTests.settle(host)
	var ships := app.screen(&"ships") as ShipsScreen
	var reveal := ships.find_child("ShipReveal", true, false) as ShipReveal
	check.call(reveal != null and reveal.ship_id == "manta", "Naves: nave nova abre a cerimônia")
	check.call(SaveManager.data["seen"]["reveals"].has("manta"), "Naves: cerimônia marcada como feita ao começar")
	var power := reveal.find_child("Power_1", true, false) if reveal != null else null
	check.call(power != null, "Naves: cerimônia lista os poderes da nave")
	if reveal != null:
		var ev := InputEventMouseButton.new()
		ev.pressed = true
		ev.button_index = MOUSE_BUTTON_LEFT
		reveal._gui_input(ev)
		check.call(reveal._done, "Naves: tocar pula a cerimônia")
	for i: int in range(20):
		await host.get_tree().process_frame
	check.call(ships.find_child("ShipReveal", true, false) == null, "Naves: cerimônia some depois do toque")
	# Segunda abertura: nada de cerimônia.
	app.go(&"ships")
	await LayoutTests.settle(host)
	check.call(ships.find_child("ShipReveal", true, false) == null, "Naves: a cerimônia só toca uma vez")
	# Escolher: selo EM USO com brilho, palco vivo, decolagem.
	(ships.find_child("Ship_manta", true, false) as Button).pressed.emit()
	await LayoutTests.settle(host)
	var stage := ships.find_child("Stage", true, false)
	check.call(stage != null and stage.find_child("StageFx", true, false) != null, "Naves: palco com aura e vida")
	var pick := ships.find_child("Select_manta", true, false) as Button
	check.call(pick != null, "Naves: Select_manta continua no palco")
	if pick != null:
		pick.pressed.emit()
		await LayoutTests.settle(host)
	stage = ships.find_child("Stage", true, false)
	var seal := stage.find_child("InUse", true, false) as Control
	check.call(seal != null and seal.material == UiGlint.material(), "Naves: selo EM USO com brilho")
	var fx := stage.find_child("StageFx", true, false) as ShipStageFx
	check.call(fx != null and fx.launching(), "Naves: nave escolhida decola")
	var chips := stage.find_child("Stats", true, false)
	check.call(chips != null and chips.find_child("Fill", true, false) != null, "Naves: atributos com barra")
	# Fechada com poucos fragmentos: Requirement, barra e Quase lá.
	var need := 30
	for row: Variant in DB.rows("ships"):
		var d := row as Dictionary
		if String(d["id"]) == "tempest":
			need = int(d["fragments"])
	SaveManager.data["hangar"]["fragments"]["tempest"] = need - 2
	(ships.find_child("Ship_tempest", true, false) as Button).pressed.emit()
	await LayoutTests.settle(host)
	stage = ships.find_child("Stage", true, false)
	check.call(stage.find_child("Requirement", true, false) != null and stage.find_child("Almost", true, false) != null
			and stage.find_child("FragmentBar", true, false) != null, "Naves: fechada perto mostra Quase lá")
	SaveManager.data["hangar"]["fragments"]["tempest"] = 0
	(ships.find_child("Ship_tempest", true, false) as Button).pressed.emit()
	await LayoutTests.settle(host)
	stage = ships.find_child("Stage", true, false)
	check.call(stage.find_child("Almost", true, false) == null, "Naves: fechada longe não mostra Quase lá")
	# Reduzir movimento: ainda funciona, sem efeitos.
	Settings.set_value("reduce_motion", true)
	SaveManager.unlock("ships", &"hydra")
	app.go(&"ships")
	await LayoutTests.settle(host)
	var calm := ships.find_child("ShipReveal", true, false) as ShipReveal
	check.call(calm != null and ships.find_child("Select_hydra", true, false) != null,
			"Naves (reduzir movimento): cerimônia estática e Escolher no lugar")
	if calm != null:
		calm._finish()
	Settings.set_value("reduce_motion", reduce)
	SaveManager.data["selected"]["ship"] = "falcon"
	app.queue_free()
