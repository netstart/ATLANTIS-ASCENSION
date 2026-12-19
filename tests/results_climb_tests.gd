extends RefCounted
## A tela de resultado abre com a subida (1.43, plano .ai/09 Pilar G item 1; ResultsClimb):
## - regras (run_unit): metros iguais à conta da Carta (AscensionChart), subida e descida (capítulo 10), marcos e notas
##   dos trechos, chefes vencidos pela contagem da Sim, os traços de antes da partida, o Abismo com o recorde, e o
##   painel oculto onde não há subida (modos de corrida, chefe sozinho, derrota sem sair do lugar);
## - tela (run_view): a subida entra antes do placar e termina sozinha em ≤ 2 s a mais, um toque ou tecla pula na
##   hora (sem prender o jogador), o marcador para no progresso, reduzir movimento mostra o estado final;
## - leiaute (run_layout_case): vitória, derrota, descida e Abismo, nas duas mãos, em cada caso de
##   tests/device_profiles.gd: textos do painel inteiros, na área segura, sem corte e sem encostar.
## Chamado por tests/integration_tests.gd.

const LayoutTests := preload("res://tests/layout_tests.gd")
const DeviceProfiles := preload("res://tests/device_profiles.gd")
const VIEW := Vector2(305, 678)


## Resultados de exemplo (os mesmos nas capturas do tests/screens_runner.gd, `--result=`).
static func sample(kind: String) -> Dictionary:
	var base := {"score": 48210, "kills": 120, "grazes": 33, "max_chain": 24, "medals": 9, "credits": 90, "seed": 7,
			"stars": [true, false, true, false], "mode": ""}
	match kind:
		"fail":
			base.merge({"mission": "c3m2", "cleared": false, "progress": 0.55, "bosses": 1, "boss_left": -1.0,
					"section_grades": [Grade.A], "stars": [false, false, false, false], "drones": 0,
					"ascent_before": {"best": 0.48, "last_death": 0.41}}, true)
		"down":
			base.merge({"mission": "c10m2", "cleared": true, "progress": 1.0, "bosses": 3,
					"section_grades": [Grade.B, Grade.A, Grade.S, Grade.SS], "drones": 1,
					"ascent_before": {"best": 1.0, "last_death": -1.0}}, true)
		"abyss":
			base.merge({"mission": "abyss", "mode": "abyss", "cleared": false, "progress": 0.0, "depth": 12,
					"abyss_before": 9, "stars": [false, false, false, false]}, true)
		_:
			base.merge({"mission": "c1m1", "cleared": true, "progress": 1.0, "bosses": 3,
					"section_grades": [Grade.S, Grade.A, Grade.SS, Grade.B], "drones": 2,
					"ascent_before": {"best": 0.62, "last_death": 0.62}}, true)
	return base


# --- Regras ---------------------------------------------------------------------------------------


func run_unit(check: Callable) -> void:
	var c1m1 := Sim.load_mission(&"c1m1")
	var win := ResultsClimb.summary(sample("win"), c1m1)
	var span := AscensionChart.span(&"c1m1")
	check.call(win.get("kind") == "climb" and int(win["meters"]) == absi(AscensionChart.altitude(span.y)
			- AscensionChart.altitude(span.x)) and int(win["meters"]) > 0 and not bool(win["down"]),
			"Subida no resultado: vitória sobe do nó ao fim da fase na Carta (%s m)" % win.get("meters"))
	check.call((win["sections"] as Array).size() == 4 and int(win["sections"][2]["grade"]) == Grade.SS,
			"Subida no resultado: 4 trechos com as notas da partida")
	var all_done := (win["marks"] as Array).all(func(m: Dictionary) -> bool: return bool(m["done"]))
	check.call(all_done and (win["walls"] as Array).size() == 2, "Subida no resultado: vitória acende todos os marcos")
	# Derrota no meio: o marcador para onde a nave caiu, os chefes vencidos são os da contagem da Sim.
	var lost := sample("win")
	lost.merge({"cleared": false, "progress": 0.55, "bosses": 1, "section_grades": [Grade.A, Grade.B]}, true)
	var fail := ResultsClimb.summary(lost, c1m1)
	var here := AscensionChart.altitude(lerpf(span.x, span.y, 0.55))
	check.call(is_equal_approx(float(fail["reach"]), 0.55) and int(fail["here"]) == here
			and int(fail["meters"]) == absi(here - AscensionChart.altitude(span.x)),
			"Subida no resultado: derrota para em 55%% (%s m)" % fail.get("here"))
	var bosses_done := (fail["marks"] as Array).filter(func(m: Dictionary) -> bool:
		return String(m["kind"]) in ["miniboss", "boss"] and bool(m["done"])).size()
	var end_done := (fail["marks"] as Array).any(func(m: Dictionary) -> bool:
		return String(m["kind"]) == "end" and bool(m["done"]))
	check.call(bosses_done == 1 and not end_done, "Subida no resultado: derrota acende só o chefe vencido, não o fim")
	# Chefe final vivo: o progresso passa da marca dele (Sim.progress soma o dano), mas ele não conta como vencido.
	var c1m3 := Sim.load_mission(&"c1m3")
	var fights := (c1m3["events"] as Array).filter(func(e: Dictionary) -> bool:
		return String(e.get("op", "")) in ["miniboss", "boss"]).size()
	var at_boss := {"mission": "c1m3", "mode": "", "cleared": false, "progress": 0.97, "bosses": fights - 1}
	var boss_marks := (ResultsClimb.summary(at_boss, c1m3)["marks"] as Array).filter(func(m: Dictionary) -> bool:
		return String(m["kind"]) in ["miniboss", "boss"])
	check.call(not boss_marks.is_empty() and not bool(boss_marks[-1]["done"]),
			"Subida no resultado: chefe final vivo fica apagado")
	# Capítulo 10 desce: os metros são positivos e a frase é a da descida.
	var down := ResultsClimb.summary(sample("down"), Sim.load_mission(&"c10m2"))
	check.call(bool(down.get("down", false)) and int(down["meters"]) > 0 and int(down["end"]) < int(down["start"]),
			"Subida no resultado: capítulo 10 desce (%s m)" % down.get("meters"))
	# Onde não há subida: modos de corrida, chefe sozinho, derrota sem sair do lugar, resultado vazio.
	var arcade := sample("win")
	arcade["mode"] = "arcade"
	var rematch := {"mission": "boss_rush:0", "mode": "practice", "cleared": false, "progress": 0.5}
	var still := sample("fail")
	still["progress"] = AscentRecord.MIN_MARK * 0.5
	check.call(ResultsClimb.summary(arcade, c1m1).is_empty()
			and ResultsClimb.summary(rematch, Modes.boss_only(&"kraken_engine", 0)).is_empty()
			and ResultsClimb.summary(still, Sim.load_mission(&"c3m2")).is_empty()
			and ResultsClimb.summary({}, {}).is_empty(),
			"Subida no resultado: oculto nos modos de corrida, no chefe sozinho e sem sair do lugar")
	# Fase vencida antes da 1.39 (sem traço gravado): a vitória não diz "nova altura" e a derrota não diz "melhor".
	var veteran := sample("win")
	veteran.erase("ascent_before")
	veteran["cleared_before"] = true
	var vet_lost := sample("fail")
	vet_lost.erase("ascent_before")
	vet_lost["cleared_before"] = true
	check.call(is_equal_approx(float(ResultsClimb.summary(veteran, c1m1)["best"]), 1.0)
			and is_equal_approx(float(ResultsClimb.summary(vet_lost, Sim.load_mission(&"c3m2"))["best"]), 1.0),
			"Subida no resultado: fase já vencida (sem traço) conta como melhor no topo")
	var crossed := (fail["walls"] as Array).filter(func(w: Dictionary) -> bool: return bool(w["done"])).size()
	check.call(crossed == (fail["walls"] as Array).filter(func(w: Dictionary) -> bool:
		return float(w["to"]) <= 0.55).size() and (win["walls"] as Array).all(func(w: Dictionary) -> bool:
		return bool(w["done"])), "Subida no resultado: muralhas abaixo do ponto alcançado acendem")
	var practice := sample("win")
	practice["mode"] = "practice"
	check.call(not ResultsClimb.summary(practice, c1m1).is_empty(), "Subida no resultado: a Prática também sobe")
	# Abismo: contador de profundidade com o recorde de antes.
	var abyss := ResultsClimb.summary(sample("abyss"), {})
	check.call(abyss.get("kind") == "abyss" and int(abyss["depth"]) == 12 and bool(abyss["record"])
			and int(abyss["top"]) % ResultsClimb.ABYSS_STEP == 0 and int(abyss["top"]) >= 12,
			"Subida no resultado: Abismo conta a profundidade e o recorde batido")
	var shallow := sample("abyss")
	shallow["abyss_before"] = 20
	check.call(not bool(ResultsClimb.summary(shallow, {})["record"]), "Subida no resultado: Abismo abaixo do recorde")
	check.call(ResultsClimb.meters_text(1020) == "%s m" % Locale.format_number(1020),
			"Subida no resultado: metros no formato do Profundímetro")


# --- Tela ----------------------------------------------------------------------------------------


func run_view(host: Node, check: Callable) -> void:
	var app := App.new()
	host.add_child(app)
	await host.get_tree().process_frame
	LayoutTests.fit(app, VIEW)
	var reduce: Variant = Settings.get_value("reduce_motion")
	Settings.set_value("reduce_motion", false)
	# Vitória: a subida entra antes do placar e acaba sozinha; a revelação inteira cabe no tempo de sempre + 2 s.
	app.last_result = sample("win")
	app.go(&"results")
	await LayoutTests.settle(host)
	var screen := app.screen(&"results")
	var climb := screen.find_child("Climb", true, false) as ResultsClimb
	check.call(climb != null and climb.visible, "Subida no resultado: painel na vitória")
	var score := screen.get("_score") as Label
	check.call(climb.get_index() < score.get_index(), "Subida no resultado: antes do placar")
	var info := climb.info
	check.call(climb.sentence().text == TranslationServer.translate("results.climb_up")
			% ResultsClimb.meters_text(int(info["meters"])), "Subida no resultado: frase 'Você subiu N m'")
	var frames := 0
	while not climb.playing() and frames < 60:
		await host.get_tree().process_frame
		frames += 1
	check.call(climb.playing() and score.modulate.a < 0.01, "Subida no resultado: o medidor sobe antes do placar")
	var climb_frames := 0
	while climb.playing() and climb_frames < 4 * 60:
		await host.get_tree().process_frame
		climb_frames += 1
	check.call(climb_frames <= ceili(ResultsClimb.CLIMB * 60.0) + 4,
			"Subida no resultado: a subida dura %.1f s (%d quadros)" % [ResultsClimb.CLIMB, climb_frames])
	check.call(is_equal_approx(climb.t, 1.0) and climb.lit() >= (info["marks"] as Array).size(),
			"Subida no resultado: os marcos acendem em sequência (%d)" % climb.lit())
	var extra := ResultsClimb.CLIMB + ResultsClimb.SETTLE
	check.call(extra <= 2.0, "Subida no resultado: ≤ 2 s a mais na revelação (%.2f s)" % extra)
	# Pular: um toque (ou tecla) no meio da subida leva ao estado final na hora.
	app.go(&"map")
	await LayoutTests.settle(host)
	var lost := sample("fail")
	app.last_result = lost
	app.go(&"results")
	frames = 0
	while not climb.playing() and frames < 60:
		await host.get_tree().process_frame
		frames += 1
	for k: int in range(20):
		await host.get_tree().process_frame
	var mid := climb.t
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_SPACE
	screen.call("_input", key)
	check.call(mid > 0.0 and mid < 1.0 and not bool(screen.get("_revealing")) and not climb.playing()
			and is_equal_approx(climb.t, 1.0) and is_equal_approx(climb.sentence().modulate.a, 1.0),
			"Subida no resultado: uma tecla no meio da subida (t=%.2f) pula para o fim" % mid)
	var info_fail := climb.info
	var gauge := climb.gauge()
	var expect := roundf(gauge.size.y - ResultsClimb.PAD - 0.55 * (gauge.size.y - 2.0 * ResultsClimb.PAD - 4.0))
	check.call(absf(climb.marker_y() - expect) <= 1.0 and is_equal_approx(float(info_fail["reach"]), 0.55),
			"Subida no resultado: na derrota o marcador para onde caiu (%.0f, esperado %.0f)" % [climb.marker_y(), expect])
	var sub := climb.labels()[2]
	check.call(sub.visible and sub.text.contains(TranslationServer.translate("results.climb_best")),
			"Subida no resultado: derrota mais longe que o melhor anima ('%s')" % sub.text)
	# Abismo: contador de profundidade.
	app.go(&"map")
	await LayoutTests.settle(host)
	app.last_result = sample("abyss")
	app.go(&"results")
	await LayoutTests.settle(host)
	check.call(climb.visible and climb.info.get("kind") == "abyss" and climb.sentence().text
			== TranslationServer.translate("results.abyss_reached") % 12, "Subida no resultado: Abismo com a profundidade")
	# Chefe sozinho (revanche na Prática): sem subida, a revelação segue como antes.
	app.go(&"map")
	await LayoutTests.settle(host)
	app.last_result = {"mission": "boss_rush:0", "mode": "practice", "cleared": false, "progress": 0.5,
			"stars": [false, false, false, false]}
	app.go(&"results")
	await LayoutTests.settle(host)
	check.call(not climb.visible, "Subida no resultado: oculto na revanche do chefe")
	# Reduzir movimento: estado final direto, com o painel cheio.
	Settings.set_value("reduce_motion", true)
	app.go(&"map")
	await LayoutTests.settle(host)
	app.last_result = sample("win")
	app.go(&"results")
	await LayoutTests.settle(host)
	check.call(climb.visible and not bool(screen.get("_revealing")) and not climb.playing()
			and is_equal_approx(climb.t, 1.0) and is_equal_approx(climb.modulate.a, 1.0),
			"Subida no resultado: reduzir movimento mostra a subida já no fim")
	Settings.set_value("reduce_motion", reduce)
	app.queue_free()
	await host.get_tree().process_frame


# --- Leiaute -------------------------------------------------------------------------------------


## Um caso de tests/device_profiles.gd: cada idioma, as quatro variantes e as duas mãos.
func run_layout_case(host: Node, check: Callable, c: Dictionary) -> void:
	var view: Vector2 = c["view"]
	var safe := DeviceProfiles.safe_rect(view, c["insets"])
	DeviceProfiles.simulate_insets(c["insets"])
	var hand: Variant = Settings.get_value("handedness")
	for lang: String in c["langs"]:
		Locale.set_language(lang, false)
		var app := App.new()
		host.add_child(app)
		await host.get_tree().process_frame
		LayoutTests.fit(app, view)
		for kind: String in ["win", "fail", "down", "abyss"]:
			for side: String in ["right", "left"]:
				Settings.set_value("handedness", side)
				app.last_result = sample(kind)
				# A mesma tela de novo também chama on_show (App.go -> present): sem passar pela Carta, que é cara.
				app.go(&"results")
				await LayoutTests.settle(host)
				var screen := app.screen(&"results")
				screen.call("_finish_reveal")
				await host.get_tree().process_frame
				var tag := "Layout subida %s %s %s [%s]" % [kind, side, lang, c["label"]]
				_check_climb(screen, safe, check, tag)
				LayoutTests.check_screen(screen, safe, check, tag, app.shell())
		app.queue_free()
		await host.get_tree().process_frame
	Settings.set_value("handedness", hand)
	LayoutTests.finish()


static func _check_climb(screen: Screen, safe: Rect2, check: Callable, tag: String) -> void:
	var climb := screen.find_child("Climb", true, false) as ResultsClimb
	check.call(climb != null and climb.visible, "%s: painel da subida à vista" % tag)
	if climb == null or not climb.visible:
		return
	var scroll := screen.get("_scroll") as ScrollContainer
	var box := climb.get_global_rect()
	check.call(scroll.get_global_rect().grow(0.5).encloses(box), "%s: painel dentro do cartão (%s)" % [tag, box])
	var controls: Array[Control] = [climb.gauge()]
	for label: Label in climb.labels():
		controls.append(label)
		if label.is_visible_in_tree():
			check.call(box.grow(0.5).encloses(label.get_global_rect()), "%s: '%s' dentro do painel" % [tag, label.text])
	LayoutTests.check_screen_controls(controls, safe, check, tag)
