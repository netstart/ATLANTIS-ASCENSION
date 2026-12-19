extends RefCounted
## Chegada com contagem (1.43, plano .ai/09 item R; scripts/game/arrival_tally.gd): uma vitória inteira do bot com a
## contagem ligada (as linhas são os bônus que a Sim pagou, o placar mostrado no fim é o da Sim e o resultado não
## atrasa mais que o teto), pular com tecla e toque, a compressão (Turbo e o teto), só na vitória e com linhas,
## desligada no bot e nos replays, e o painel em todos os idiomas na tela mais estreita. O encaixe em todas as
## resoluções, nas duas mãos, fica em check_layout (tests/layout_tests.gd run_hud_case). Chamado por
## tests/integration_tests.gd.

const GAME := preload("res://scenes/game/Game.tscn")
const PORTRAIT := Vector2(305, 678)
const NARROW := Vector2(270, 480)


func run_view(host: Node, check: Callable) -> void:
	await _victory(host, check)
	await _rescue(host, check)
	await _skip(host, check)
	await _compress(host, check)
	await _gates(host, check)
	await _languages(host, check)


static func tally_of(game: Game) -> ArrivalTally:
	return game.get("_tally") as ArrivalTally


func _game(host: Node, mission: StringName = &"c1m1", view: Vector2 = PORTRAIT) -> Game:
	var game := GAME.instantiate() as Game
	game.configure(mission, &"falcon", 7, true)
	game.screen = view
	host.add_child(game)
	await host.get_tree().process_frame
	game.relayout_for(view)
	game.hud().size = view / game.hud_scale()
	game.paused = true
	game.sim.take_events()
	return game


## Linhas cheias (as 4 com pontos, as 4 notas SS, Muralhas, formações, Atlantes e drones) e a contagem já começada.
## `full` false: só os Trechos (e as estrelas).
static func fill(game: Game, full: bool = true) -> ArrivalTally:
	var t := tally_of(game)
	t.enabled = true
	for k: int in range(4):
		t.on_event({"type": &"section_clear", "bonus": 123456, "grade": "SS"})
	if not full:
		t.on_event({"type": &"outro_rise"})
		return t
	for k: int in range(3):
		t.on_event({"type": &"wall_clear", "bonus": 99999, "perfect": k > 0})
	for k: int in range(12):
		t.on_event({"type": &"formation_clear", "bonus": 9999})
	t.on_event({"type": &"pod_bonus", "score": 99999})
	game.sim.rescued = 12
	game.sim.player.drones.assign([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	game.sim.scoring.score = 9999999
	t.on_event({"type": &"outro_rise"})
	return t


## Vitória do bot na 1-3 (Muralhas, formações, cápsulas e o rompimento do capítulo): a Sim anda aqui até a arrancada,
## com os eventos indo só para a contagem; daí o Game segue sozinho até o resultado.
func _victory(host: Node, check: Callable) -> void:
	var game := await _game(host, &"c1m3")
	var sim := game.sim
	var t := tally_of(game)
	check.call(not t.enabled, "Chegada: desligada no bot")
	t.enabled = true
	var bot := BotPilot.new()
	var capsules := 0
	var started_at := -1
	while not sim.finished and sim.frame < 60 * 900 and not t.active():
		sim.step(bot.decide(sim))
		for ev: Dictionary in sim.take_events():
			t.on_event(ev)
			capsules += 1 if StringName(ev["type"]) == &"capsule" else 0
		if t.active():
			started_at = sim.frame
	check.call(t.active() and sim.outro.rise >= 0, "Chegada: começa na arrancada da saída (passo %d)" % started_at)
	var p := t.points()
	check.call(p[ArrivalTally.Row.SECTIONS] + p[ArrivalTally.Row.WALLS] + p[ArrivalTally.Row.FORMATIONS]
			== sim.stage.sections.bonus_total and sim.stage.sections.bonus_total > 0,
			"Chegada: Trechos + Muralhas + Formações = bônus que a Sim pagou (%s, %d)" % [p,
			sim.stage.sections.bonus_total])
	check.call(p[ArrivalTally.Row.SECTIONS] > 0, "Chegada: a linha dos Trechos tem pontos")
	check.call((p[ArrivalTally.Row.RESCUE] > 0) == (capsules > 0),
			"Chegada: Resgate só com cápsulas (%d cápsulas, %d pontos)" % [capsules, p[ArrivalTally.Row.RESCUE]])
	var before := t.shown_total()
	var left := 0
	for v: int in p:
		left += v
	check.call(before == sim.scoring.score - left, "Chegada: começa no placar menos o que vai contar (%d)" % before)
	var result: Array = []
	game.finished.connect(func(r: Dictionary) -> void: result.append(r))
	var frames := 0
	var finished_at := -1
	var last := before
	var monotonic := true
	var backdrop := game.get("_backdrop") as OceanBackdrop
	var breach_at_close := -1.0
	game.paused = false
	while result.is_empty() and frames < 60 * 8:
		await host.get_tree().process_frame
		frames += 1
		if sim.finished and finished_at < 0:
			finished_at = frames
		if t.counted() and breach_at_close < 0.0:
			breach_at_close = backdrop.breach_progress()
		monotonic = monotonic and t.shown_total() >= last
		last = t.shown_total()
	check.call(not result.is_empty() and bool(result[0]["cleared"]), "Chegada: a vitória chega ao resultado")
	check.call(monotonic, "Chegada: o placar mostrado só sobe")
	check.call(t.counted(), "Chegada: tudo contado antes do resultado")
	var score := sim.scoring.score
	var label := t.find_children("", "Label", true, false).filter(
			func(n: Node) -> bool: return (n as Label).text == Locale.format_number(score))
	check.call(not result.is_empty() and t.shown_total() == score and int(result[0]["score"]) == score
			and not label.is_empty(), "Chegada: o placar mostrado no fim é o da Sim (%d)" % score)
	# O resultado espera no máximo Game.OUTRO_DELAY + ArrivalTally.MAX_EXTRA depois do fim da Sim.
	var waited := (frames - finished_at) / 60.0
	check.call(finished_at > 0 and waited <= Game.OUTRO_DELAY + ArrivalTally.MAX_EXTRA + 0.05,
			"Chegada: o resultado atrasa no máximo %.1f s (%.2f s)" % [ArrivalTally.MAX_EXTRA, waited - Game.OUTRO_DELAY])
	check.call(game.hud().score_label().self_modulate.a < 0.05, "Chegada: o placar do alto apaga (a soma é no painel)")
	check.call(breach_at_close >= 0.9, "Chegada: a soma fecha com o rompimento do capítulo (%.2f)" % breach_at_close)
	game.queue_free()
	await host.get_tree().process_frame


## Resgate: cada cápsula pega na Sim (Hazards.collect_capsule, com a sequência e, com a escolta cheia, o bônus de
## cápsula do SimSquad) soma na linha exatamente o que somou no placar da Sim.
func _rescue(host: Node, check: Callable) -> void:
	var game := await _game(host, &"c4m1")
	var sim := game.sim
	var t := tally_of(game)
	var paid := 0
	for k: int in range(6):
		var before := sim.scoring.score
		Hazards.collect_capsule(sim)
		paid += sim.scoring.score - before
		for ev: Dictionary in sim.take_events():
			t.on_event(ev)
	check.call(t.points()[ArrivalTally.Row.RESCUE] == paid and SimSquad.count(sim) == SimSquad.MAX,
			"Chegada: Resgate = o que as 6 cápsulas pagaram na Sim (%d de %d)" % [t.points()[ArrivalTally.Row.RESCUE],
			paid])
	game.queue_free()
	await host.get_tree().process_frame


## Tecla e toque pulam para os valores finais; soltar não pula; o tom final soa uma vez.
func _skip(host: Node, check: Callable) -> void:
	for kind: int in range(2):
		var game := await _game(host)
		var t := fill(game)
		check.call(t.active() and not t.counted() and t.shown_total() < game.sim.scoring.score,
				"Chegada: contagem começa abaixo do placar da Sim")
		var release := InputEventScreenTouch.new()
		release.pressed = false
		t._unhandled_input(release)
		check.call(not t.counted(), "Chegada: soltar o dedo não pula")
		var press: InputEvent
		if kind == 0:
			var key := InputEventKey.new()
			key.keycode = KEY_SPACE
			key.pressed = true
			press = key
		else:
			var touch := InputEventScreenTouch.new()
			touch.pressed = true
			press = touch
		t._unhandled_input(press)
		check.call(not t.counted() and not t.armed(), "Chegada: %s logo na arrancada não pula (tiro ainda martelado)"
				% ["tecla", "toque"][kind])
		t.set("_t", ArrivalTally.LEAD + ArrivalTally.ROW_S)
		check.call(t.armed(), "Chegada: a primeira linha à vista arma o pulo")
		t._unhandled_input(press)
		check.call(t.counted() and t.shown_total() == game.sim.scoring.score,
				"Chegada: %s pula para o placar final" % ["tecla", "toque"][kind])
		game.queue_free()
		await host.get_tree().process_frame


## Compressão: no Turbo (3x) a subida é mais curta e as linhas encolhem; e se a Sim acabar antes, a contagem acelera
## para terminar no teto (Game.OUTRO_DELAY + MAX_EXTRA) e termina mesmo nele.
func _compress(host: Node, check: Callable) -> void:
	var rise := SimOutro.RISE_FRAMES / 60.0
	var game := await _game(host)
	var t := fill(game, false)
	var short := t.remaining()
	game.queue_free()
	await host.get_tree().process_frame
	check.call(short <= rise + Game.OUTRO_DELAY + 0.01,
			"Chegada: com poucas linhas cabe na saída, sem atrasar o resultado (%.2f s)" % short)
	game = await _game(host)
	GameClock.turbo = 3.0
	t = fill(game, false)
	var fast := t.remaining()
	GameClock.turbo = 1.0
	check.call(fast < short - 0.1, "Chegada: no Turbo as linhas comprimem (%.2f s < %.2f s)" % [fast, short])
	game.queue_free()
	await host.get_tree().process_frame
	game = await _game(host)
	t = fill(game)
	var natural := t.remaining()
	check.call(natural > short and natural <= rise + Game.OUTRO_DELAY + 0.35,
			"Chegada: com todas as linhas comprime até ROW_MIN e atrasa pouco (%.2f s)" % (natural - rise
			- Game.OUTRO_DELAY))
	var delay := t.finish_delay(0.1)
	check.call(delay <= 0.1 + ArrivalTally.MAX_EXTRA + 0.001,
			"Chegada: o resultado espera no máximo o teto (%.2f s)" % delay)
	game.paused = false
	game.sim.finished = true
	var waited := 0.0
	while not t.counted() and waited < 3.0:
		await host.get_tree().process_frame
		waited += 1.0 / 60.0
	check.call(t.counted() and waited <= delay + 0.05, "Chegada: termina dentro da espera (%.2f s de %.2f s)" % [waited,
			delay])
	game.queue_free()
	await host.get_tree().process_frame


## Só na vitória (a arrancada da saída), só com o que contar, desligada no bot e no replay; pausada não anda.
func _gates(host: Node, check: Callable) -> void:
	var game := await _game(host)
	var t := tally_of(game)
	t.enabled = true
	t.on_event({"type": &"section_clear", "bonus": 500, "grade": "A"})
	t.on_event({"type": &"finished", "cleared": false})
	check.call(not t.active() and not t.visible, "Chegada: na derrota não aparece")
	check.call(is_equal_approx(t.finish_delay(Game.FINISH_DELAY), Game.FINISH_DELAY),
			"Chegada: sem contagem o resultado sai no tempo de sempre")
	game.queue_free()
	await host.get_tree().process_frame
	game = await _game(host)
	t = tally_of(game)
	t.enabled = true
	t.on_event({"type": &"outro_rise"})
	check.call(not t.active(), "Chegada: sem bônus nenhum, sem painel")
	game.queue_free()
	await host.get_tree().process_frame
	game = await _game(host)
	t = tally_of(game)
	t.on_event({"type": &"section_clear", "bonus": 500, "grade": "A"})
	t.on_event({"type": &"outro_rise"})
	check.call(not t.active(), "Chegada: desligada no bot (sem ligar à mão)")
	game.queue_free()
	await host.get_tree().process_frame
	var replay := GAME.instantiate() as Game
	replay.configure(&"c1m1", &"falcon", 7, false)
	replay.playback = Replay.new(Sim.load_mission(&"c1m1"), 7, Sim.default_loadout(&"falcon"))
	var human := GAME.instantiate() as Game
	human.configure(&"c1m1", &"falcon", 7, false)
	host.add_child(replay)
	host.add_child(human)
	await host.get_tree().process_frame
	check.call(not tally_of(replay).enabled and tally_of(human).enabled, "Chegada: desligada no replay, ligada na partida")
	replay.queue_free()
	human.queue_free()
	await host.get_tree().process_frame
	game = await _game(host)
	t = fill(game)
	var at := t.remaining()
	for k: int in range(20):
		await host.get_tree().process_frame
	check.call(is_equal_approx(t.remaining(), at), "Chegada: com a partida pausada a contagem espera")
	game.queue_free()
	await host.get_tree().process_frame


## Os 11 idiomas na tela mais estreita: o painel cabe na faixa livre e nenhum texto de linha é cortado.
func _languages(host: Node, check: Callable) -> void:
	for lang: String in Languages.SUPPORTED:
		Locale.set_language(lang, false)
		var game := await _game(host, &"c1m1", NARROW)
		game.hud().theme = UiTheme.build(Locale.font)
		var t := fill(game)
		t.theme = game.hud().theme
		t.skip()
		await host.get_tree().process_frame
		await host.get_tree().process_frame
		check_panel(game, check, "Chegada %s" % lang)
		game.queue_free()
		await host.get_tree().process_frame
	Locale.set_language("pt_BR", false)


## O painel da contagem: dentro da faixa livre do campo, nenhum rótulo cortado (o detalhe ao lado pode encurtar).
static func check_panel(game: Game, check: Callable, tag: String) -> void:
	var t := tally_of(game)
	var panel := t.get_child(t.get_child_count() - 1) as PanelContainer
	var lane := game.hud().free_lane
	var rect := panel.get_global_rect()
	check.call(panel.is_visible_in_tree() and lane.grow(0.5).encloses(rect),
			"%s: painel na faixa livre do campo (%s em %s)" % [tag, rect, lane])
	check.call(panel.get_combined_minimum_size().x <= rect.size.x + 0.5,
			"%s: o conteúdo cabe na largura (%.0f > %.0f)" % [tag, panel.get_combined_minimum_size().x, rect.size.x])
	for node: Node in panel.find_children("", "Label", true, false):
		var label := node as Label
		if label.clip_text:
			continue
		var need := label.get_minimum_size()
		check.call(need.x <= label.size.x + 0.5, "%s: '%s' sem corte" % [tag, label.text])


## Encaixe em cada resolução (tests/layout_tests.gd run_hud_case), nas duas mãos: o painel na faixa livre, inteiro na
## área segura e sem encostar no placar, na pausa, nos botões (apagados, mas no lugar), no Profundímetro nem no rádio.
static func check_layout(game: Game, hsafe: Rect2, check: Callable, tag: String, fit: Callable) -> void:
	var hud := game.hud()
	var t := ArrivalTally.new()
	t.attach(game, game.callouts())
	var old := tally_of(game)
	game.set("_tally", t)
	fill(game)
	t.skip()
	var tree := game.get_tree()
	# Na saída os botões de ação, a arma e o nome do poder já apagaram (GameHud.fade_actions): ficam fora da conta.
	hud.fade_actions()
	for k: int in range(24):
		await tree.process_frame
	for hand: String in ["right", "left"]:
		Settings.set_value("handedness", hand)
		game.relayout_for(hud.size * game.hud_scale())
		hud.show_radio_text(TranslationServer.translate("mini.sabotage_warn") % 3, UiTheme.GOLD, 3.0)
		hud.refresh(game.sim, 0.2)
		await tree.process_frame
		await tree.process_frame
		var label := "%s chegada (%s)" % [tag, hand]
		check_panel(game, check, label)
		var panel := t.get_child(t.get_child_count() - 1) as Control
		var controls: Array[Control] = []
		for c: Control in hud.layout_controls():
			if c.modulate.a > 0.01:
				controls.append(c)
		controls.append(panel)
		fit.call(controls, hsafe, check, label)
		var radio := hud.get("_radio_panel") as Control
		check.call(not radio.is_visible_in_tree() or not radio.get_global_rect().intersects(panel.get_global_rect()),
				"%s: não cobre o rádio" % label)
		check.call((hud.layout["field"] as Rect2).grow(0.5).encloses(panel.get_global_rect()),
				"%s: dentro do campo" % label)
	Settings.set_value("handedness", "right")
	game.relayout_for(hud.size * game.hud_scale())
	game.set("_tally", old)
	t.queue_free()
	hud.score_label().self_modulate.a = 1.0
