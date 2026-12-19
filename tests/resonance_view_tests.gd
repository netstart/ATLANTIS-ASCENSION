extends RefCounted
## Ressonância na vista e no HUD (1.44; plano .ai/09 item K1): o anel em jade no botão de PODER (entre o anel da
## Corrente e a borda, enchendo com a essência da nave deste aparelho e brilhando no nível novo), a cerimônia leve
## (legenda "RESSONÂNCIA N" sobre a melhoria, sem pausa e sem os pips; a parceira do co-op só com o som), a prioridade
## (o nível da arma no mesmo quadro fica com a legenda), o som e os textos nos 11 idiomas, e a essência no campo
## desenhada nas qualidades alta e baixa. O encaixe da legenda em todas as resoluções, idiomas e mãos fica em
## tests/power_feel_tests.gd check_layout. Chamado por tests/integration_tests.gd.

const PowerFeelTests := preload("res://tests/power_feel_tests.gd")


func run_view(host: Node, check: Callable) -> void:
	_texts(check)
	await _hud(host, check)
	await _ceremony(host, check)
	await _draw(host, check, 2)
	await _draw(host, check, 0)


func _texts(check: Callable) -> void:
	var stream := load(AudioManager.SFX_DIR + "power_resonance.ogg") as AudioStream
	check.call(stream != null and stream.get_length() < 0.8, "Ressonância: som macio e curto (power_resonance)")
	var cer := PowerCeremony.new()
	var before := TranslationServer.get_locale()
	for lang: String in TranslationServer.get_loaded_locales():
		TranslationServer.set_locale(lang)
		for up: StringName in SimResonance.UPGRADES:
			var text := cer.resonance_text(4, up)
			check.call(text.contains("4") and not text.contains("resonance.") and not text.contains("%d")
					and text.contains("\n"),
					"Ressonância [%s]: legenda \"%s\"" % [lang, text])
	TranslationServer.set_locale("pt_BR")
	var pct := "+%d" % roundi(SimResonance.RATE_STEP * 100.0)
	check.call(cer.resonance_text(2, &"rate").contains(pct), "Ressonância: a cadência diz %s%%" % pct)
	TranslationServer.set_locale(before)


func _hud(host: Node, check: Callable) -> void:
	var game := await PowerFeelTests.new()._game(host)
	var ring := game.get("_resonance") as HudResonance
	var btn := game.hud().power_button()
	check.call(ring != null and ring.get_parent() == btn and ring.visible
			and ring.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Anel: dentro do botão de PODER, sem roubar o toque")
	var r := HudResonance.ring_radius(btn, btn.big)
	check.call(r > HudKit.gauge_radius(btn, btn.big) + 1.0 and r + HudResonance.WIDTH * 0.5 <= minf(btn.size.x,
			btn.size.y) * 0.5 + (4.5 if btn.big else 0.0), "Anel: entre o anel da Corrente e a borda (raio %.1f)" % r)
	ring.reduced = true
	game.sim.player.essence_frac = 0.5
	ring._process(0.016)
	check.call(is_equal_approx(ring.get("_shown"), 0.5), "Anel: enche com a essência da nave")
	ring.reduced = false
	game.sim.player.resonance = 1
	game.sim.player.essence_frac = 0.0
	ring._process(0.016)
	check.call(ring.get("_pulse") > 0.0 and is_zero_approx(ring.get("_shown")), "Anel: nível novo brilha e recomeça")
	var essence: EssenceView = null
	for c: Node in game.get("_world").get_children():
		if c is EssenceView:
			essence = c
	check.call(essence != null and essence.visible, "Essência: no campo da partida")
	game.queue_free()
	await host.get_tree().process_frame


func _ceremony(host: Node, check: Callable) -> void:
	var game := await PowerFeelTests.new()._game(host)
	var cer := PowerFeelTests.ceremony_of(game)
	var asked: Array[float] = []
	cer.hitstop = func(seconds: float) -> void: asked.append(seconds)
	cer.reduced = false
	cer.caption.reduced = false
	var pips := game.hud().get("_weapon_pips") as Control
	var pl := game.sim.player
	game.call("_on_event", {"type": &"resonance_level", "level": 3, "upgrade": &"width", "player": 0, "pos": pl.pos})
	cer.flush()
	var label := cer.caption.label()
	check.call(cer.caption.showing() and label.text == cer.resonance_text(3, &"width") and label.text.contains("3"),
			"Cerimônia leve: legenda \"%s\"" % label.text)
	check.call(asked.is_empty() and is_equal_approx(pips.scale.x, 1.0), "Cerimônia leve: sem pausa e sem os pips")
	cer.tick(HudPower.SECONDS + 0.1)
	game.call("_on_event", {"type": &"resonance_level", "level": 4, "upgrade": &"chain", "player": 0, "pos": pl.pos})
	game.call("_on_event", {"type": &"orb", "up": true, "level": 3, "weapon": "pulsar", "pos": pl.pos, "player": 0})
	cer.flush()
	check.call(cer.caption.label().text == cer.level_text(3, "pulsar"), "Cerimônia leve: o nível da arma vem antes")
	cer.tick(HudPower.SECONDS + 0.1)
	game.call("_on_event", {"type": &"resonance_level", "level": 2, "upgrade": &"magnet", "player": 1, "pos": pl.pos})
	cer.flush()
	check.call(not cer.caption.visible, "Cerimônia leve: a parceira do co-op não ganha legenda")
	game.queue_free()
	await host.get_tree().process_frame


## Desenho com essência no ar, na qualidade `level` (a baixa sem halo) e com "reduzir movimento".
func _draw(host: Node, check: Callable, level: int) -> void:
	var game := await PowerFeelTests.new()._game(host)
	var view: EssenceView = null
	for c: Node in game.get("_world").get_children():
		if c is EssenceView:
			view = c
	view.fx_level = level
	view.reduce_motion = level == 0
	game.sim.resonance.spawn(game.sim, Vector2(135, 120), 9)
	for _k: int in range(3):
		game.sim.resonance.step(game.sim)
		view.queue_redraw()
		await host.get_tree().process_frame
	check.call(game.sim.essence_points.size() == SimResonance.SPLIT_MAX and view.visible,
			"Essência (qualidade %d): pontos no ar desenhados" % level)
	game.queue_free()
	await host.get_tree().process_frame
