extends Node
## Quadros da subida do hangar com cerimônia (HangarRise, 1.43) para revisão visual, e atalho para rodar só os testes
## dela. Sem --headless para as capturas, com --fixed-fps 60 (os quadros caem nos mesmos instantes):
##   godot --path . --fixed-fps 60 res://tests/hangar_rise_shots_runner.tscn -- --shots=<pasta>
##   [--res=270x480,960x540] [--langs=pt_BR,ru,ja] [--levels=5,10] [--zoom=2]
##   godot --headless --path . --fixed-fps 60 res://tests/hangar_rise_shots_runner.tscn -- --test
## Grava <pasta>/rise_<nível>_<resolução>_<idioma>_<ms>.png: holograma, varredura, encaixe, clarão, número e legenda.

const DeviceProfiles := preload("res://tests/device_profiles.gd")
const DeviceWindow := preload("res://tests/device_window.gd")
const LayoutTests := preload("res://tests/layout_tests.gd")
const HangarTests := preload("res://tests/hangar_tests.gd")
const HangarRiseTests := preload("res://tests/hangar_rise_tests.gd")
## Instantes dos quadros (s): comum e Ascendida.
const TIMES := [0.1, 0.45, 0.8, 0.95, 1.15, 1.4, 2.1]
const CROWN_TIMES := [0.1, 0.6, 1.1, 1.3, 1.5, 1.9, 2.8]

var _count: int = 0
var _failures: int = 0


func _ready() -> void:
	SaveManager.use_test_files()
	Settings.use_test_file()
	var args := OS.get_cmdline_user_args()
	if "--test" in args:
		var tests := HangarRiseTests.new()
		await tests.run_view(self, _check)
		await tests.run_badge_bounce(self, _check)
		if not "--view-only" in args:
			for c: Dictionary in DeviceProfiles.layout_cases():
				await tests.run_layout_case(self, _check, c)
		print("%d verificações, %d falhas" % [_count, _failures])
		get_tree().quit(1 if _failures > 0 else 0)
		return
	var out := ""
	var wanted := PackedStringArray(["270x480", "360x800", "453x544", "960x540"])
	var langs := PackedStringArray(["pt_BR", "ru", "ja"])
	var levels := PackedStringArray(["5", "10"])
	var zoom := 2
	for arg: String in args:
		if arg.begins_with("--shots="):
			out = arg.trim_prefix("--shots=")
		elif arg.begins_with("--res="):
			wanted = arg.trim_prefix("--res=").split(",", false)
		elif arg.begins_with("--langs="):
			langs = arg.trim_prefix("--langs=").split(",", false)
		elif arg.begins_with("--levels="):
			levels = arg.trim_prefix("--levels=").split(",", false)
		elif arg.begins_with("--zoom="):
			zoom = int(arg.trim_prefix("--zoom="))
	if out.is_empty():
		Log.error("hangar_rise_shots_runner: falta -- --shots=<pasta> ou --test")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	for r: Dictionary in DeviceProfiles.RESOLUTIONS:
		if not String(r["label"]) in wanted:
			continue
		var view: Vector2 = r["view"]
		await DeviceWindow.fit(self, Vector2i(view) * zoom)
		for lang: String in langs:
			Locale.set_language(lang, false)
			for level_text: String in levels:
				await _sequence(out, int(level_text), String(r["label"]), lang)
	get_tree().quit(0)


func _sequence(out: String, level: int, res: String, lang: String) -> void:
	SaveManager.reset_profile()
	HangarTests.mid_profile(SaveManager.data)
	SaveManager.data["hangar"]["ship_levels"]["falcon"] = level - 1
	SaveManager.add_currency("credits", Economy.ship_level_cost(level - 1, SaveManager.data))
	var app := App.new()
	add_child(app)
	await get_tree().process_frame
	app.go(&"hangar")
	for i: int in range(30):
		await get_tree().process_frame
	var hangar := app.screen(&"hangar") as HangarScreen
	(hangar.find_child("UpgradeShip", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	var rise := hangar.find_child("HangarRise", true, false) as HangarRise
	for at: float in (CROWN_TIMES if level >= Economy.SHIP_MAX_LEVEL else TIMES):
		while is_instance_valid(rise) and rise.elapsed() < at:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/rise_%02d_%s_%s_%04d.png" % [out, level, res, lang,
				roundi(at * 1000.0)])
	app.queue_free()
	await get_tree().process_frame


func _check(condition: bool, label: String) -> void:
	_count += 1
	if not condition:
		_failures += 1
		printerr("FALHOU: " + label)
