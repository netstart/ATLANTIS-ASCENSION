extends RefCounted
## A Carta anda (1.43, plano .ai/09 Pilar G2 e G3): regras do voo (MapFlight: quem voa, de onde, o que acende), a
## migração do save (v3 -> v4, "seen.nodes" com os nós já abertos), a barra do capítulo de todas as missões nos 11
## idiomas (ChapterBar, com a mesma régua do Profundímetro), o voo na tela (uma vez por nó, pular com tecla ou
## toque, "reduzir movimento" sem voo) e os dois cartões com a barra em todas as resoluções, idiomas e mãos.
## Chamado por tests/integration_tests.gd.

const DeviceProfiles := preload("res://tests/device_profiles.gd")
const LayoutTests := preload("res://tests/layout_tests.gd")


func run_unit(check: Callable) -> void:
	_bar_rules(check)
	_flight_rules(check)
	_migration(check)


## Perfil com as missões dadas concluídas.
static func _profile(cleared: Array) -> Dictionary:
	var p := SaveManager.default_profile()
	for id: Variant in cleared:
		p["missions"][String(id)] = {"stars": [true, false, false, false], "best_score": 1, "cleared": true, "route": ""}
	return p


func _bar_rules(check: Callable) -> void:
	Locale.set_language("pt_BR", false)
	var expect := {
		&"c1m1": "Capítulo 1 · 1/3 · −4.440 m até a superfície",
		&"c3m2": "Capítulo 3 · 2/3 · −2.690 m até a superfície",
		&"c3m3s": "Capítulo 3 · 3/3 · −2.440 m até a superfície",
		&"c3m3a": "Capítulo 3 · 3/3 · −2.460 m até a superfície",
		&"s1": "Capítulo 2 · ◎ · −3.560 m até a superfície",
		&"c7m1": "Capítulo 7 · 1/3 · +140 m acima da superfície",
		&"c9m3": "Capítulo 9 · 3/3 · +2.140 m acima da superfície",
		&"c10m1": "Capítulo 10 · 1/3 · −4.680 m até a superfície",
		&"c10m3": "Capítulo 10 · 3/3 · −5.120 m até a superfície",
	}
	for id: StringName in expect:
		check.call(ChapterBar.text(id) == expect[id], "Barra do capítulo: %s (%s)" % [expect[id], ChapterBar.text(id)])
	check.call(ChapterBar.text(&"daily") == "" and AscensionChart.chapter_step(&"daily") == Vector3i.ZERO,
			"Barra do capítulo: vazia fora da Carta")
	check.call(ChapterBar.depth_text(0) == "na superfície", "Barra do capítulo: no nível do mar, \"na superfície\"")
	# Capítulo 10: o nó desce a cada missão, a distância cresce (o Profundímetro cai enquanto o marcador sobe).
	var deep := [&"c10m1", &"c10m2", &"c10m3"].map(func(id: StringName) -> int:
		return AscensionChart.surface_offset(float(Economy.node(id)["y"])))
	check.call(deep[0] > deep[1] and deep[1] > deep[2], "Barra do capítulo: no capítulo 10 a distância cresce")
	# Mesma régua do Profundímetro: o número é a altura da Carta (AscensionChart.altitude) menos a do nível do mar.
	check.call(AscensionChart.surface_offset(2630.0) == AscensionChart.altitude(2630.0) - AscensionChart.altitude(
			AscensionChart.SURFACE_Y), "Barra do capítulo: mesma régua da altura do Profundímetro")
	# Toda missão em todos os idiomas: capítulo, posição e o número no formato do idioma.
	for lang: String in Languages.SUPPORTED:
		Locale.set_language(lang, false)
		var bad: Array[String] = []
		for n: Dictionary in Economy.CAMPAIGN:
			var id: StringName = n["id"]
			var step := AscensionChart.chapter_step(id)
			var off := AscensionChart.surface_offset(float(n["y"]))
			var text := ChapterBar.text(id)
			var where := ChapterBar.SECRET_MARK if n["kind"] == &"secret" else "%d/%d" % [step.y, step.z]
			var number := (ChapterBar.MINUS if off < 0 else "+") + Locale.format_number(absi(off)) + " m"
			if text.is_empty() or not text.contains(where) or not text.contains(number) \
					or not text.contains(str(int(n["chapter"]))) or step.z != 3 \
					or (n["kind"] != &"secret" and (step.y < 1 or step.y > 3)):
				bad.append("%s '%s'" % [id, text])
		check.call(bad.is_empty(), "Barra do capítulo [%s]: todas as missões (%s)" % [lang, ", ".join(bad)])
	Locale.set_language("pt_BR", false)


func _flight_rules(check: Callable) -> void:
	# Duração pelo tamanho do salto: 0,9 s no curto, 2,0 s no longo (3-3 Abismo -> 4-1), crescendo com a distância.
	var short := MapFlight.fly_seconds(&"c1m1", &"c1m2")
	var long := MapFlight.fly_seconds(&"c3m3a", &"c4m1")
	check.call(short >= MapFlight.FLY_MIN_S and short < 1.0, "Voo: salto curto 1-1 -> 1-2 em ~0,9 s (%.2f)" % short)
	check.call(is_equal_approx(long, MapFlight.FLY_MAX_S), "Voo: salto longo 3-3 A -> 4-1 em 2,0 s (%.2f)" % long)
	check.call(MapFlight.fly_seconds(&"c3m3s", &"c4m1") < long and MapFlight.fly_seconds(&"c3m3s", &"c4m1") > short,
			"Voo: salto médio fica entre os dois")
	var out: Array[String] = []
	for n: Dictionary in Economy.CAMPAIGN:
		for prev: Variant in [] if bool(n.get("bridge", false)) else n["after"]:
			var sec := MapFlight.fly_seconds(StringName(prev), n["id"])
			if sec < MapFlight.FLY_MIN_S or sec > MapFlight.FLY_MAX_S:
				out.append("%s->%s %.2f" % [prev, n["id"], sec])
	check.call(out.is_empty(), "Voo: todo salto da Carta entre 0,9 e 2,0 s (%s)" % ", ".join(out))
	var fresh := SaveManager.default_profile()
	check.call(MapFlight.pending(fresh) == [&"c1m1"], "Voo: perfil novo só tem a 1-1 por ver")
	var first := MapFlight.plan(fresh, MapFlight.pending(fresh))
	check.call(first["to"] == &"c1m1" and first["from"] == &"", "Voo: a 1-1 só acende (sem nó vencido)")
	var p := _profile([&"c1m1"])
	MapFlight.mark_seen(p, [&"c1m1"])
	var plan := MapFlight.plan(p, MapFlight.pending(p))
	check.call(MapFlight.pending(p) == [&"c1m2"] and plan["from"] == &"c1m1" and plan["to"] == &"c1m2"
			and is_equal_approx(float(plan["seconds"]), short), "Voo: vencer a 1-1 voa da 1-1 até a 1-2 (com a duração)")
	MapFlight.mark_seen(p, MapFlight.pending(p))
	MapFlight.mark_seen(p, [&"c1m2"])
	check.call(MapFlight.pending(p).is_empty() and (p["seen"]["nodes"] as Array).count("c1m2") == 1,
			"Voo: nó visto não voa de novo (e não repete na lista)")
	# Rotas: a 3-2 vencida abre Superfície e Abismo; voa até a Superfície e acende as duas.
	p = _profile([&"c1m1", &"c1m2", &"c1m3", &"c2m1", &"c2m2", &"c2m3", &"c3m1", &"c3m2"])
	MapFlight.mark_seen(p, [&"c1m1", &"c1m2", &"c1m3", &"c2m1", &"c2m2", &"c2m3", &"c3m1", &"c3m2"])
	plan = MapFlight.plan(p, MapFlight.pending(p))
	check.call(plan["to"] == &"c3m3s" and plan["from"] == &"c3m2" and (plan["light"] as Array).size() == 2,
			"Voo: rotas abertas juntas, voa até a Superfície e acende as duas (%s)" % [plan])
	# A 4-1 depois das duas rotas: parte da que o jogador acabou de vencer.
	p["missions"]["c3m3s"] = {"cleared": true}
	p["missions"]["c3m3a"] = {"cleared": true}
	MapFlight.mark_seen(p, [&"c3m3s", &"c3m3a"])
	check.call(MapFlight.plan(p, MapFlight.pending(p), &"c3m3a")["from"] == &"c3m3a"
			and MapFlight.plan(p, MapFlight.pending(p), &"c3m3s")["from"] == &"c3m3s",
			"Voo: com as duas rotas vencidas, parte da última jogada")
	# Várias de uma vez (vitórias pela aba Campanha): voa só até a mais nova.
	p = _profile([&"c1m1", &"c1m2", &"c1m3"])
	MapFlight.mark_seen(p, [&"c1m1"])
	plan = MapFlight.plan(p, MapFlight.pending(p))
	check.call(MapFlight.pending(p).size() == 3 and plan["to"] == &"c2m1" and plan["from"] == &"c1m3",
			"Voo: vários nós novos, voa até o mais novo")
	# Ponte 9-3 -> 10-1 (sem rota desenhada) e secreta (aberta por glifos): só acendem.
	var all: Array = []
	for n: Dictionary in Economy.CAMPAIGN:
		if n["chapter"] != 10 and n["kind"] != &"secret":
			all.append(n["id"])
	p = _profile(all)
	MapFlight.mark_seen(p, Array(all, TYPE_STRING_NAME, &"", null))
	plan = MapFlight.plan(p, MapFlight.pending(p))
	check.call(plan["to"] == &"c10m1" and plan["from"] == &"", "Voo: a ponte para o capítulo 10 só acende")
	p = _profile([])
	MapFlight.mark_seen(p, [&"c1m1"])
	(p["unlocked"]["missions"] as Array).append("s1")
	plan = MapFlight.plan(p, MapFlight.pending(p))
	check.call(plan["to"] == &"s1" and plan["from"] == &"", "Voo: a secreta aberta por glifos só acende")


func _migration(check: Callable) -> void:
	var old := _profile([&"c1m1", &"c1m2", &"c1m3", &"c2m1"])
	(old["seen"] as Dictionary).erase("nodes")
	old["version"] = 3
	var migrated := SaveManager.migrate(old)
	var seen: Array = migrated["seen"]["nodes"]
	check.call(int(migrated["version"]) == SaveManager.VERSION and SaveManager.VERSION >= 4,
			"Save v4: versão sobe na migração")
	check.call(seen.has("c1m1") and seen.has("c2m2") and not seen.has("c2m3"),
			"Save v4: nós já abertos entram como vistos (%s)" % [seen])
	check.call(MapFlight.pending(migrated).is_empty(), "Save v4: quem já jogava não vê voo de nó antigo")
	var again := SaveManager.migrate(migrated.duplicate(true))
	check.call(again["seen"]["nodes"] == seen, "Save v4: migração idempotente")
	var older := SaveManager.default_profile()
	older.erase("seen")
	older["version"] = 1
	check.call(SaveManager.migrate(older)["seen"]["nodes"] == ["c1m1"] and SaveManager.migrate(older)["seen"]["ships"]
			== ["falcon"], "Save v4: save sem \"seen\" ganha as naves e os nós abertos")
	check.call(SaveManager.default_profile()["seen"]["nodes"] == [], "Save v4: perfil novo começa sem nós vistos")


## O voo na tela: uma vez por nó, pular, "reduzir movimento" e o save.
func run_view(host: Node, check: Callable) -> void:
	SaveManager.reset_profile()
	var reduce: Variant = Settings.get_value("reduce_motion")
	Settings.set_value("reduce_motion", false)
	var app := App.new()
	host.add_child(app)
	await host.get_tree().process_frame
	LayoutTests.fit(app, Vector2(305, 678))
	app.go(&"map")
	await LayoutTests.settle(host)
	var map := app.screen(&"map") as MapScreen
	check.call(not map.flying() and map.lit_nodes() == [&"c1m1"], "Voo na tela: a 1-1 do perfil novo só acende")
	app.go(&"hub")
	await LayoutTests.settle(host)
	SaveManager.mission_record(&"c1m1")["cleared"] = true
	var saves := [0]
	var count_save := func() -> void: saves[0] += 1
	SaveManager.saved.connect(count_save)
	app.go(&"map")
	await host.get_tree().process_frame
	SaveManager.saved.disconnect(count_save)
	var node := map.find_child("Node_c1m2", false, false) as Button
	check.call(map.flying() and map.flight_target() == &"c1m2" and node.disabled,
			"Voo na tela: vencer a 1-1 voa até a 1-2, trancada até o pouso")
	var ship := map.find_child("FlightShip", false, false) as Control
	await _frames(host, 40)
	check.call(ship.visible, "Voo na tela: a nave aparece no voo")
	var start := ship.position
	await _frames(host, 20)
	check.call(ship.position.distance_to(start) > 4.0, "Voo na tela: a nave anda do nó vencido ao novo")
	await _frames(host, 120)
	check.call(not map.flying() and not node.disabled and not ship.visible and map.selected == &"c1m2",
			"Voo na tela: depois de ~2 s a nave pousou, o nó abriu e ficou escolhido")
	# Gravado ao começar o voo (sair no meio não repete). Sem reler o arquivo: outros processos de teste podem
	# estar usando os mesmos arquivos de teste do user://.
	check.call(saves[0] >= 1 and (SaveManager.data["seen"]["nodes"] as Array).has("c1m2"),
			"Voo na tela: o nó visto é gravado no save ao começar o voo")
	app.go(&"hub")
	await LayoutTests.settle(host)
	app.go(&"map")
	await LayoutTests.settle(host)
	check.call(not map.flying() and map.lit_nodes().is_empty(), "Voo na tela: voltar à Carta não repete o voo")
	# Pular: tecla e toque levam ao fim na hora, sem tocar no nó nem no Jogar.
	app.go(&"hub")
	await LayoutTests.settle(host)
	SaveManager.mission_record(&"c1m2")["cleared"] = true
	app.go(&"map")
	await _frames(host, 5)
	check.call(map.flying(), "Voo na tela: 1-2 vencida, voo até a 1-3")
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(host, 2)
	key.pressed = false
	Input.parse_input_event(key)
	check.call(not map.flying() and map.lit_nodes() == [&"c1m3"] and app.current == &"map",
			"Voo na tela: tecla pula para o nó aceso (sem jogar)")
	app.go(&"hub")
	await LayoutTests.settle(host)
	SaveManager.mission_record(&"c1m3")["cleared"] = true
	app.go(&"map")
	await _frames(host, 5)
	var catcher := map.find_child("FlightCatch", false, false) as Control
	var c1m3 := map.find_child("Node_c1m3", false, false) as Button
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.position = c1m3.get_global_transform_with_canvas() * (c1m3.size * 0.5)
	tap.global_position = tap.position
	tap.pressed = true
	Input.parse_input_event(tap)
	await _frames(host, 2)
	tap.pressed = false
	Input.parse_input_event(tap)
	await _frames(host, 2)
	check.call(not map.flying() and not catcher.visible and app.current == &"map" and map.selected == &"c2m1",
			"Voo na tela: toque pula para o fim e não escolhe o nó de baixo (%s)" % map.selected)
	# Reduzir movimento: sem voo, o nó só brilha.
	app.go(&"hub")
	await LayoutTests.settle(host)
	Settings.set_value("reduce_motion", true)
	SaveManager.mission_record(&"c2m1")["cleared"] = true
	app.go(&"map")
	await _frames(host, 3)
	var c2m2 := map.find_child("Node_c2m2", false, false) as Button
	check.call(not map.flying() and map.lit_nodes() == [&"c2m2"] and c2m2.scale == Vector2.ONE and not c2m2.disabled,
			"Voo na tela: reduzir movimento corta para o nó, sem voo nem pulso")
	Settings.set_value("reduce_motion", false)
	# Salto longo (3-3 Abismo -> 4-1): ainda no ar depois de 1,6 s de voo, pousado depois dos 2,0 s.
	app.go(&"hub")
	await LayoutTests.settle(host)
	for id: StringName in [&"c2m2", &"c2m3", &"c3m1", &"c3m2", &"c3m3a"]:
		SaveManager.mission_record(id)["cleared"] = true
	MapFlight.mark_seen(SaveManager.data, MapFlight.pending(SaveManager.data))
	(SaveManager.data["seen"]["nodes"] as Array).erase("c4m1")
	app.last_result = {"mission": "c3m3a"}
	app.go(&"map")
	await host.get_tree().process_frame
	check.call(map.flying() and map.flight_target() == &"c4m1", "Voo na tela: 3-3 A vencida, voo longo até a 4-1")
	await _frames(host, roundi(MapFlight.HOLD_S * 60.0) + 96)
	check.call(map.flying(), "Voo na tela: o salto longo ainda está no ar aos 1,6 s")
	await _frames(host, 30)
	check.call(not map.flying() and map.lit_nodes() == [&"c4m1"], "Voo na tela: o salto longo pousa logo depois dos 2,0 s")
	Settings.set_value("reduce_motion", reduce)
	for id: String in ["fx_map_flight", "fx_map_light"]:
		var stream := load(AudioManager.SFX_DIR + id + ".ogg") as AudioStream
		check.call(stream != null and stream.get_length() > 0.3 and stream.get_length() <= 1.3,
				"Voo na tela: %s carrega e dura até 1,3 s" % id)
	app.queue_free()
	await host.get_tree().process_frame
	SaveManager.reset_profile()


static func _frames(host: Node, n: int) -> void:
	for i: int in range(n):
		await host.get_tree().process_frame


## Os dois cartões com a barra mais longa (capítulo 10, 5.120 m) num caso de tests/device_profiles.gd, em cada
## idioma do caso e nas duas mãos: inteiros na área segura e a barra sem corte.
func run_layout_case(host: Node, check: Callable, c: Dictionary) -> void:
	var view: Vector2 = c["view"]
	var safe := DeviceProfiles.safe_rect(view, c["insets"])
	DeviceProfiles.simulate_insets(c["insets"])
	var hand: Variant = Settings.get_value("handedness")
	var all: Array = []
	for n: Dictionary in Economy.CAMPAIGN:
		if n["kind"] != &"secret":
			all.append(n["id"])
	SaveManager.data["missions"] = _profile(all)["missions"]
	MapFlight.mark_seen(SaveManager.data, MapFlight.pending(SaveManager.data))
	var langs: Array = c["langs"]
	for i: int in range(langs.size()):
		var lang: String = langs[i]
		Settings.set_value("handedness", "left" if i % 2 == 1 else "right")
		Locale.set_language(lang, false)
		var app := App.new()
		host.add_child(app)
		await host.get_tree().process_frame
		LayoutTests.fit(app, view)
		var tag := "Barra do capítulo %s [%s, %s]" % [lang, c["label"], Settings.get_value("handedness")]
		app.go(&"hub")
		await LayoutTests.settle(host)
		var hub := app.screen(&"hub") as HubScreen
		# Reaberto: o selo do Poder do cartão anterior não pode alargar este.
		hub.open_card(&"c7m1")
		await LayoutTests.settle(host)
		hub.close_card()
		hub.open_card(&"c10m3")
		await LayoutTests.settle(host)
		var card := hub.card()
		_check_bar(card, card.find_child("ChapterBar", true, false) as Label, safe, check, tag + " cartão")
		app.go(&"map")
		await LayoutTests.settle(host)
		var map := app.screen(&"map") as MapScreen
		map.call("_select", &"c10m3")
		await LayoutTests.settle(host)
		var map_card := map.find_child("ChapterBar", true, false) as Label
		_check_bar(map_card.get_parent().get_parent() as Control, map_card, safe, check, tag + " Carta")
		app.queue_free()
		await host.get_tree().process_frame
	Settings.set_value("handedness", hand)
	DeviceProfiles.clear_insets()
	Locale.set_language("pt_BR", false)
	SaveManager.reset_profile()


static func _check_bar(card: Control, bar: Label, safe: Rect2, check: Callable, tag: String) -> void:
	check.call(card != null and card.is_visible_in_tree() and bar != null and bar.is_visible_in_tree(),
			"%s: cartão e barra à vista" % tag)
	if card == null or bar == null:
		return
	var rect := card.get_global_rect()
	check.call(safe.grow(0.5).encloses(rect), "%s: cartão inteiro na área segura (%s em %s)" % [tag, rect, safe])
	var need := bar.get_minimum_size()
	var got := bar.get_global_rect()
	var inside := card.get_global_rect().grow(0.5).encloses(got)
	check.call(need.x <= got.size.x + 0.5 and need.y <= got.size.y + 0.5 and inside,
			"%s: '%s' sem corte (%s > %s)" % [tag, bar.text, need, got.size])
	check.call(bar.text.contains("5") and bar.text.contains("120"), "%s: número da barra à vista" % tag)
