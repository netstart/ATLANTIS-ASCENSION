extends SceneTree
## Testes das regras puras (docs/policies/testes.md). Sem cena e sem autoloads.
## Rodar: godot --headless --path . --script res://tests/run_tests.gd [-- --verbose]

const DeviceProfiles := preload("res://tests/device_profiles.gd")
const PixelScalerScript := preload("res://scripts/autoload/pixel_scaler.gd")
const SimTests := preload("res://tests/sim_tests.gd")
const TestShard := preload("res://tests/test_shard.gd")
const ParallaxTests := preload("res://tests/parallax_tests.gd")
const VfxTests := preload("res://tests/vfx_tests.gd")
const WeatherTests := preload("res://tests/weather_tests.gd")
const PowerTests := preload("res://tests/power_tests.gd")
const ObjectiveTests := preload("res://tests/objective_tests.gd")
const HitboxTests := preload("res://tests/hitbox_tests.gd")
const BeamTests := preload("res://tests/beam_tests.gd")
const SeaTests := preload("res://tests/sea_tests.gd")
const RankingTests := preload("res://tests/ranking_tests.gd")
const LanTests := preload("res://tests/lan_tests.gd")
const SecondaryTests := preload("res://tests/secondary_tests.gd")
const EscortTests := preload("res://tests/escort_tests.gd")
const AscentTests := preload("res://tests/ascent_tests.gd")
const SectionTests := preload("res://tests/section_tests.gd")
const SurgeTests := preload("res://tests/surge_tests.gd")
const MusicTests := preload("res://tests/music_tests.gd")
const SeaStateTests := preload("res://tests/sea_state_tests.gd")
const ResonanceTests := preload("res://tests/resonance_tests.gd")
const GoldenCurrentTests := preload("res://tests/golden_current_tests.gd")
const BestMomentTests := preload("res://tests/best_moment_tests.gd")
const ForkTests := preload("res://tests/fork_tests.gd")
const UiAudioTests := preload("res://tests/ui_audio_tests.gd")
const CelebrateTests := preload("res://tests/celebrate_tests.gd")
const ScriptGate :=preload("res://tests/script_gate.gd")
const SEMVER := "^(0|[1-9]\\d*)\\.(0|[1-9]\\d*)\\.(0|[1-9]\\d*)$"

var _count: int = 0
var _failures: int = 0


func _initialize() -> void:
	var gate := ScriptGate.new()
	gate.install()
	var shard := TestShard.parse(OS.get_cmdline_user_args())
	if shard.y == 0:
		printerr("FALHOU: argumento --shard malformado (use --shard=I/N, com 0 <= I < N)")
		quit(1)
		return
	# Carregar todos os scripts (~1 s) basta numa fatia: são os mesmos arquivos em todas. Nas outras, o portão
	# (install/take) ainda pega qualquer erro de script dos testes que elas rodam.
	if shard.x == 0:
		for bad: String in ScriptGate.check_all():
			_check(false, "script quebrado: " + bad)
	var sim := SimTests.new()
	# Guardado aqui: as unidades só seguram o método, e o RefCounted sumiria antes de rodar.
	var powers := PowerTests.new()
	var lan := LanTests.new()
	# Unidades (tests/test_shard.gd): as regras rápidas, uma por arquivo; cada missão inteira pelo bot numa
	# unidade própria, porque são elas que custam (de 2 a 8 s cada). Peso em segundos.
	var units := _rule_units(sim)
	units.append_array(sim.mission_units())
	units.append_array(powers.units())
	units.append_array(lan.units())
	var mine := TestShard.mine(units, shard)
	for unit: Dictionary in mine:
		var start := Time.get_ticks_msec()
		var before := _count
		(unit["run"] as Callable).call(_check)
		if TestShard.timing_enabled():
			print("tempo %6d ms  %5d verificações  %s" % [Time.get_ticks_msec() - start, _count - before, unit["name"]])
	for error: String in gate.take():
		_check(false, "erro de script durante os testes: " + error)
	print(TestShard.summary("regras", shard, mine.size(), units.size()))
	print("%d verificações, %d falhas" % [_count, _failures])
	quit(1 if _failures > 0 else 0)


## Regras rápidas, uma unidade por arquivo (cada uma é pura e independente das outras, então a ordem e a
## fatia não mudam nada). Peso: segundos medidos com `-- --timing` num processo sozinho.
## As funções daqui usam o _check deste runner direto; o parâmetro só segue a forma das unidades.
func _rule_units(sim: SimTests) -> Array[Dictionary]:
	var own := func(_unit_check: Callable) -> void:
		_test_scaler()
		_test_playfield()
		_test_spatial_hash()
		_test_frame_stats()
		_test_frame_pacing()
		_test_gfx_quality()
		_test_fps_guard()
		_test_music_intensity()
		_test_languages()
		_test_version()
		_test_shard()
	return [
		{"name": "Regras: escala, campo, fatias e versão", "weight": 0.1, "run": own},
		{"name": "Regras: Sim básica", "weight": 6.7, "run": sim.run_basics},
		{"name": "Regras: parallax", "weight": 0.05, "run": func(c: Callable) -> void: ParallaxTests.new().run_unit(c)},
		{"name": "Regras: efeitos", "weight": 0.3, "run": func(c: Callable) -> void: VfxTests.new().run_unit(c)},
		{"name": "Regras: comemoração", "weight": 0.2, "run": func(c: Callable) -> void: CelebrateTests.new().run_unit(c)},
		{"name": "Regras: clima","weight": 0.4, "run": func(c: Callable) -> void: WeatherTests.new().run_unit(c)},
		{"name": "Regras: poderes", "weight": 6.5, "run": func(c: Callable) -> void: PowerTests.new().run_unit(c)},
		{"name": "Regras: objetivos", "weight": 2.1, "run": func(c: Callable) -> void: ObjectiveTests.new().run_unit(c)},
		{"name": "Regras: colisão", "weight": 1.9, "run": func(c: Callable) -> void: HitboxTests.new().run_unit(c)},
		{"name": "Regras: feixes", "weight": 0.1, "run": func(c: Callable) -> void: BeamTests.new().run_unit(c)},
		{"name": "Regras: mar", "weight": 2.0, "run": func(c: Callable) -> void: SeaTests.new().run_unit(c)},
		{"name": "Regras: ranking", "weight": 0.05, "run": func(c: Callable) -> void: RankingTests.new().run_unit(c)},
		{"name": "Regras: coop LAN", "weight": 0.8, "run": func(c: Callable) -> void: LanTests.new().run_unit(c)},
		{"name": "Regras: secundárias", "weight": 0.05, "run": func(c: Callable) -> void: SecondaryTests.new().run_unit(c)},
		{"name": "Regras: escolta", "weight": 0.1, "run": func(c: Callable) -> void: EscortTests.new().run_unit(c)},
		{"name": "Regras: Profundímetro", "weight": 0.05, "run": func(c: Callable) -> void: AscentTests.new().run_unit(c)},
		{"name": "Regras: trechos", "weight": 3.0, "run": func(c: Callable) -> void: SectionTests.new().run_unit(c)},
		{"name": "Regras: sentir o poder", "weight": 4.0, "run": func(c: Callable) -> void: SurgeTests.new().run_unit(c)},
		{"name": "Regras: música que sobe", "weight": 0.1, "run": func(c: Callable) -> void: MusicTests.new().run_unit(c)},
		{"name": "Regras: mar à vista", "weight": 2.0, "run": func(c: Callable) -> void: SeaStateTests.new().run_unit(c)},
		{"name": "Regras: Ressonância", "weight": 6.0, "run": func(c: Callable) -> void: ResonanceTests.new().run_unit(c)},
		{"name": "Regras: Corrente Dourada", "weight": 2.0,
				"run": func(c: Callable) -> void: GoldenCurrentTests.new().run_unit(c)},
		{"name": "Regras: melhor momento", "weight": 2.0,
				"run": func(c: Callable) -> void: BestMomentTests.new().run_unit(c)},
		{"name": "Regras: Bifurcação", "weight": 3.0, "run": func(c: Callable) -> void: ForkTests.new().run_unit(c)},
		{"name": "Regras: sons dos menus", "weight": 0.1, "run": func(c: Callable) -> void: UiAudioTests.new().run_unit(c)},
	]


func _check(condition: bool, label: String) -> void:
	_count += 1
	if not condition:
		_failures += 1
		printerr("FALHOU: " + label)
	elif "--verbose" in OS.get_cmdline_user_args():
		print("ok: " + label)


func _test_scaler() -> void:
	for r: Dictionary in DeviceProfiles.RESOLUTIONS:
		var physical: Vector2i = r["physical"]
		_check(PixelScalerScript.factor_for(physical) == int(r["scale"]),
				"PixelScaler: %s dá ×%d" % [physical, r["scale"]])
		_check(Vector2(PixelScalerScript.logical_for(physical)) == r["view"],
				"PixelScaler: %s dá %s" % [physical, r["label"]])
	for e: Array in DeviceProfiles.SCALER_EXTRA:
		_check(PixelScalerScript.factor_for(e[0]) == int(e[1]), "PixelScaler: %s dá ×%d" % [e[0], e[1]])
	_check(PixelScalerScript.factor_for(Vector2i(10, 10)) == 1, "PixelScaler: nunca abaixo de ×1")
	_check(PixelScalerScript.window_size_for("portrait", Vector2i(1920, 1040)) == Vector2i(540, 960),
			"Janela tate: 540x960 num 1080p")
	_check(PixelScalerScript.window_size_for("landscape", Vector2i(1920, 1040)) == Vector2i(1440, 810),
			"Janela deitada: 1440x810 num 1080p")
	_check(PixelScalerScript.window_size_for("portrait", Vector2i(100, 100)) == Vector2i(270, 480),
			"Janela: nunca abaixo de x1")


## Área de jogo: 270 x (450 a 640) pela altura da área segura, inteira nela, encostada embaixo (sem faixa
## reservada), em retrato com a largura inteira da área segura, HUD cobrindo no máximo 6%.
func _test_playfield() -> void:
	for c: Dictionary in DeviceProfiles.layout_cases():
		var view: Vector2 = c["view"]
		var safe := DeviceProfiles.safe_rect(view, c["insets"])
		var height := Playfield.height_for(safe, int(DeviceProfiles.scale_for(c.get("physical", Vector2i(view)))))
		var result := Playfield.layout(view, safe, height)
		var field: Rect2 = result["field"]
		var tag := "Campo [%s]" % c["label"]
		_check(height >= Playfield.FIELD.y and height <= Playfield.MAX_HEIGHT and height == floorf(height),
				"%s: altura %.0f entre %.0f e %.0f" % [tag, height, Playfield.FIELD.y, Playfield.MAX_HEIGHT])
		var usable := floorf(safe.end.y) - ceilf(safe.position.y)
		_check(view.x > view.y or height == clampf(floorf(usable * Playfield.FIELD.x / safe.size.x + 0.001),
				Playfield.FIELD.y, Playfield.MAX_HEIGHT), "%s: campo ocupa a altura útil (%.0f)" % [tag, height])
		_check(field.size.is_equal_approx(Vector2(Playfield.FIELD.x, height) * float(result["scale"])),
				"%s: tamanho %s" % [tag, field.size])
		if view.x > view.y:
			_check(is_equal_approx(field.size.y, floorf(safe.end.y) - ceilf(safe.position.y)),
					"%s: no PC deitado o campo ampliado ocupa a altura inteira" % tag)
		_check(Playfield.fits(result, safe), "%s: %s dentro da área segura %s" % [tag, field, safe])
		if view.y >= view.x:
			_check(is_equal_approx(field.end.y, floorf(safe.end.y)),
					"%s: campo vai até a borda de baixo (%.0f)" % [tag, field.end.y])
			_check(is_equal_approx(field.size.x, safe.size.x) or is_equal_approx(field.size.y, usable),
					"%s: campo com a largura inteira da área segura (%.1f de %.0f)" % [tag, field.size.x, safe.size.x])
			_check(is_equal_approx(field.get_center().x, safe.get_center().x), "%s: campo centrado" % tag)
		else:
			_check(field.position == field.position.floor(), "%s: alinhado ao pixel %s" % [tag, field.position])
		_check(Playfield.hud_coverage(result) <= 0.06,
				"%s: HUD cobre %.1f%% do campo" % [tag, Playfield.hud_coverage(result) * 100.0])
		var hud: Rect2 = result["hud"]
		_check(safe.grow(0.01).encloses(hud), "%s: HUD %s na área segura" % [tag, hud])
		if not bool(result["hud_overlay"]):
			_check(not hud.intersects(field), "%s: HUD fora do campo" % tag)
	# Mínimo, teto e onde vai a sobra.
	_check(Playfield.height_for(Rect2(0, 0, 270, 300)) == Playfield.FIELD.y, "Campo: nunca abaixo de 450")
	_check(Playfield.height_for(Rect2(0, 0, 360, 2000)) == Playfield.MAX_HEIGHT, "Campo: teto de 640")
	_check(Playfield.height_for(Rect2(0, 0, 305, 678)) == 600.0, "Campo: 305x678 dá 600 de altura na largura inteira")
	var ref := Playfield.layout(Vector2(305, 678), Rect2(0, 30, 305, 648), Playfield.height_for(Rect2(0, 30, 305, 648)))
	_check(Playfield.height_for(Rect2(0, 30, 305, 648)) == 573.0 and bool(ref["hud_overlay"])
			and (ref["field"] as Rect2).size.x == 305.0,
			"Campo: 305x678 com recorte dá 573 de altura, a largura inteira e o HUD sobre o topo do campo")
	var narrow := Playfield.layout(Vector2(262, 582), Rect2(0, 0, 262, 582), Playfield.height_for(Rect2(0, 0, 262, 582)))
	_check((narrow["field"] as Rect2).size.x == 262.0 and float(narrow["scale"]) < 1.0,
			"Campo: abaixo de 270 de largura o campo é reduzido e não vaza")
	var tall := Playfield.layout(Vector2(300, 800), Rect2(0, 40, 300, 760), Playfield.MAX_HEIGHT)
	var tall_hud: Rect2 = tall["hud"]
	_check(not bool(tall["hud_overlay"]) and is_equal_approx(tall_hud.end.y, (tall["field"] as Rect2).position.y)
			and is_equal_approx(tall_hud.size.y, Playfield.HUD_HEIGHT * float(tall["scale"])),
			"Campo: no teto, a sobra de cima recebe o HUD (ampliado) logo acima do campo")
	var tablet := Playfield.layout(Vector2(600, 800), Rect2(0, 0, 600, 800), Playfield.height_for(Rect2(0, 0, 600, 800)))
	_check((tablet["field"] as Rect2).is_equal_approx(Rect2(60, 0, 480, 800)),
			"Campo: no tablet a altura manda e o campo fica centralizado (%s)" % tablet["field"])
	var short := Playfield.layout(Vector2(270, 480), Rect2(0, 29.5, 270, 450.5))
	_check(bool(short["hud_overlay"]), "Campo: tela 9:16 com recorte põe o HUD sobre o campo")
	# PC deitado: maior altura com pixels físicos inteiros; sem nenhuma, 640 ampliado (filtro nítido).
	_check(Playfield.height_for(Rect2(0, 0, 960, 540), 2) == 540.0, "Campo: 1920x1080 dá 270x540 em 2x")
	_check(Playfield.height_for(Rect2(0, 0, 1280, 720), 2) == 480.0, "Campo: 2560x1440 dá 270x480 em 3x")
	_check(Playfield.height_for(Rect2(0, 0, 1280, 800), 1) == Playfield.MAX_HEIGHT, "Campo: Steam Deck dá 640 ampliado")
	var desk := Playfield.layout(Vector2(960, 540), Rect2(0, 0, 960, 540), 540.0)
	_check((desk["field"] as Rect2) == Rect2(345, 0, 270, 540) and float(desk["scale"]) == 1.0,
			"Campo: 270x540 centralizado em 960x540, sem ampliar")
	var old := Playfield.layout(Vector2(960, 540), Rect2(0, 0, 960, 540))
	_check((old["field"] as Rect2).is_equal_approx(Rect2(318, 0, 324, 540)),
			"Campo: o de 450 (replay antigo) ampliado 1,2x até a altura de 960x540")


func _test_spatial_hash() -> void:
	var grid := SpatialHash.new(24.0)
	grid.insert(1, Vector2(10.0, 10.0))
	grid.insert(2, Vector2(100.0, 100.0))
	grid.insert(3, Vector2(-30.0, 5.0))
	var found: Array[int] = []
	grid.query(Vector2.ZERO, 20.0, found)
	_check(found.has(1), "SpatialHash: acha o vizinho próximo")
	_check(not found.has(2), "SpatialHash: não acha o distante")
	grid.query(Vector2(-25.0, 0.0), 10.0, found)
	_check(found.has(3), "SpatialHash: coordenadas negativas")
	grid.clear()
	grid.query(Vector2.ZERO, 20.0, found)
	_check(found.is_empty(), "SpatialHash: clear esvazia a grade")
	var points := PackedVector2Array([Vector2(1, 1), Vector2(2, 2), Vector2(500, 500)])
	var alive := PackedByteArray([1, 0, 1])
	grid.rebuild(points, alive, 3)
	grid.query(Vector2.ZERO, 10.0, found)
	_check(found == [0], "SpatialHash: rebuild ignora os mortos (%s)" % [found])


func _test_frame_stats() -> void:
	var us := PackedInt64Array([16000, 16000, 17000, 40000])
	var s := FrameStats.summarize(us)
	_check(int(s["frames"]) == 4 and int(s["over_33"]) == 1, "FrameStats: conta quadros longos")
	_check(is_equal_approx(float(s["max_ms"]), 40.0), "FrameStats: pior quadro")
	var sorted := PackedInt64Array([1, 2, 3, 4, 5, 6, 7, 8, 9, 10])
	_check(FrameStats.percentile(sorted, 0.95) == 10.0, "FrameStats: p95 pelo posto mais próximo")
	var stalls := FrameStats.scroll_stalls(PackedInt64Array([16000, 16000, 16000, 16000]),
			PackedFloat32Array([0, 10, 10, 20, 30]))
	_check(stalls == 1, "FrameStats: travada no meio do movimento (%d)" % stalls)


func _test_frame_pacing() -> void:
	_check(FramePacing.max_fps_for(60, 60.0, true) == 0, "FramePacing: 60 em tela de 60 Hz deixa o VSync mandar")
	_check(FramePacing.max_fps_for(60, 120.0, true) == 60, "FramePacing: 60 em tela de 120 Hz limita")
	_check(FramePacing.max_fps_for(60, 60.0, false) == 60, "FramePacing: desktop usa a opção")


func _test_gfx_quality() -> void:
	_check(GfxQuality.resolve("low", GfxQuality.HIGH) == GfxQuality.LOW, "GfxQuality: opção manda")
	_check(GfxQuality.resolve("auto", GfxQuality.HIGH, 1) == GfxQuality.MEDIUM, "GfxQuality: auto rebaixado")
	_check(GfxQuality.classify(false, 4, 0, "") == GfxQuality.HIGH, "GfxQuality: desktop é Alta")
	_check(GfxQuality.classify(true, 8, 2 * 1024 * 1024 * 1024, "Mali-G52") == GfxQuality.MEDIUM,
			"GfxQuality: celular de entrada é Média")
	for key: String in GfxQuality.BUDGETS:
		_check((GfxQuality.BUDGETS[key] as Array).size() == 3, "GfxQuality: %s tem 3 níveis" % key)
	_check(int(GfxQuality.budget_at("parallax_layers", GfxQuality.HIGH)) == 7, "GfxQuality: 7 camadas na Alta")


func _test_fps_guard() -> void:
	var guard := FpsGuard.new()
	# (a) Quadros rápidos (16 ms) nunca sinalizam, mesmo passado o aquecimento e a janela.
	var any_fast := false
	for _i: int in 400:
		if guard.tick(0.016):
			any_fast = true
	_check(not any_fast, "FpsGuard: quadro rápido nunca rebaixa")
	# (d) Quadros lentos (30 ms) durante o aquecimento não disparam.
	guard.reset()
	var in_warmup := false
	for _i: int in FpsGuard.WARMUP:
		if guard.tick(0.030):
			in_warmup = true
	_check(not in_warmup, "FpsGuard: aquecimento não dispara")
	# (b) Lentos sustentados sinalizam exatamente uma vez (depois entra o cooldown).
	guard.reset()
	var fires := 0
	for _i: int in FpsGuard.WARMUP + FpsGuard.WINDOW:
		if guard.tick(0.030):
			fires += 1
	_check(fires == 1, "FpsGuard: lento sustentado sinaliza uma vez (%d)" % fires)
	# (c) Passado o cooldown, lentos sustentados sinalizam de novo.
	for _i: int in FpsGuard.COOLDOWN + FpsGuard.WINDOW:
		if guard.tick(0.030):
			fires += 1
	_check(fires == 2, "FpsGuard: reavalia depois do cooldown (%d)" % fires)


## Mapa puro Corrente→intensidade da música: limiares 7/8 (percussão entra) e 15/16 (pico). O AudioManager
## é carregado em runtime (como o ScriptGate), porque ele depende do autoload Settings na compilação.
func _test_music_intensity() -> void:
	var am: GDScript = load("res://scripts/autoload/audio_manager.gd")
	_check(am.music_intensity_for(0) == 0, "Música: corrente 0 → nível 0")
	_check(am.music_intensity_for(7) == 0, "Música: corrente 7 → nível 0")
	_check(am.music_intensity_for(8) == 1, "Música: corrente 8 → nível 1 (percussão entra)")
	_check(am.music_intensity_for(15) == 1, "Música: corrente 15 → nível 1")
	_check(am.music_intensity_for(16) == 2, "Música: corrente 16 → nível 2 (pico)")
	_check(am.music_intensity_for(99) == 2, "Música: corrente alta → nível 2")


func _test_languages() -> void:
	_check(Languages.SUPPORTED.size() == 11, "Idiomas: 11")
	for lang: String in Languages.INSET_LANGS:
		_check(lang in Languages.SUPPORTED, "Idiomas: %s dos casos com recorte é suportado" % lang)
	for lang: String in Languages.SUPPORTED:
		_check(Languages.NATIVE_NAMES.has(lang), "Idiomas: nome nativo de %s" % lang)


## SemVer (docs/policies/versionamento.md): a mesma versão em todos os lugares.
func _test_version() -> void:
	var version := String(ProjectSettings.get_setting("application/config/version"))
	var semver := RegEx.create_from_string(SEMVER)
	_check(semver.search(version) != null, "Versão: '%s' é SemVer" % version)
	var presets := ConfigFile.new()
	_check(presets.load("res://export_presets.cfg") == OK, "Versão: export_presets.cfg carrega")
	var platforms: Dictionary = {}
	for section: String in presets.get_sections():
		if not section.begins_with("preset.") or section.ends_with(".options"):
			continue
		var platform := String(presets.get_value(section, "platform"))
		platforms[platform] = true
		var options := section + ".options"
		match platform:
			"Android":
				_check(String(presets.get_value(options, "version/name")) == version,
						"Versão: %s version/name = %s" % [section, version])
				_check(int(presets.get_value(options, "version/code", 0)) >= 1, "Versão: %s version/code ≥ 1" % section)
			"Windows Desktop":
				for key: String in ["application/file_version", "application/product_version"]:
					_check(String(presets.get_value(options, key)) == version + ".0",
							"Versão: %s %s = %s.0" % [section, key, version])
			"Linux":
				_check(String(presets.get_value(section, "export_path")).contains(version),
						"Versão: %s export_path leva %s" % [section, version])
	for platform: String in ["Android", "Windows Desktop", "Linux"]:
		_check(platforms.has(platform), "Versão: preset %s existe" % platform)


## Fatias (tests/test_shard.gd): toda unidade em exatamente uma fatia, a divisão não muda de um
## processo para outro e um argumento malformado é recusado (nunca vira "rodar nada").
func _test_shard() -> void:
	var weights := PackedFloat32Array([90.0, 5.0, 20.0, 20.0, 1.0, 7.5, 7.5, 33.0])
	for count: int in [1, 2, 3, 5, 8, 12]:
		var owners := TestShard.assign(weights, count)
		var seen := {}
		var loads := PackedFloat32Array()
		loads.resize(count)
		for i: int in range(owners.size()):
			seen[i] = owners[i] >= 0 and owners[i] < count
			loads[owners[i]] += weights[i]
		_check(owners.size() == weights.size() and not seen.values().has(false),
				"Fatias: cada unidade em uma fatia válida de %d" % count)
		_check(owners == TestShard.assign(weights, count), "Fatias: divisão em %d é determinística" % count)
		var units: Array[Dictionary] = []
		for w: float in weights:
			units.append({"weight": w})
		var total := 0
		for s: int in range(count):
			total += TestShard.mine(units, Vector2i(s, count)).size()
		_check(total == weights.size(), "Fatias: as %d fatias somam todas as unidades (%d)" % [count, total])
		if count == 2:
			_check(loads == PackedFloat32Array([91.0, 93.0]),
					"Fatias: maior peso primeiro, sempre na fatia mais leve (%s)" % loads)
	_check(TestShard.parse(PackedStringArray()) == Vector2i(0, 1), "Fatias: sem --shard roda tudo")
	_check(TestShard.parse(PackedStringArray(["--shard=2/4"])) == Vector2i(2, 4), "Fatias: lê --shard=2/4")
	for bad: String in ["--shard=4/4", "--shard=-1/2", "--shard=1", "--shard=a/b", "--shard=0/0"]:
		_check(TestShard.parse(PackedStringArray([bad])).y == 0, "Fatias: recusa %s" % bad)
