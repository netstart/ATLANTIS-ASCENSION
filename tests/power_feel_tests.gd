extends RefCounted
## "Sentir o poder" na vista e no HUD (1.41, plano .ai/09 Pilar D e item J), com eventos e estado da Sim simulados
## (o Game recebe os mesmos dicionários que a Sim emite): regras do holograma da fase, do tom por nível e da bolha
## que pisca; a cerimônia (legenda "NÍVEL 3 · PULSAR", pausa de 60 ms só para a nave deste aparelho, pips que
## estalam, anel de luz), a prioridade no mesmo quadro (Ascensão > Sobrecarga > nível), a parceira sem legenda,
## "reduzir movimento", o rádio da escolta (sem cortar outra fala), o "+BÔNUS", o tiro dourado e o desenho com
## bolhas, escolta, Ascensão e asas atirando, também na qualidade Baixa; e a leitura das balas inimigas sobre todo
## brilho novo que fica por baixo delas. O encaixe da legenda em todas as resoluções e idiomas fica em check_layout
## (chamado por tests/layout_tests.gd run_hud_case). Chamado por tests/integration_tests.gd.

const GAME := preload("res://scenes/game/Game.tscn")
const FlowTests := preload("res://tests/flow_tests.gd")
const PORTRAIT := Vector2(305, 678)


func run_view(host: Node, check: Callable) -> void:
	_rules(check)
	_readability(check)
	await _ceremony(host, check)
	await _squad(host, check)
	await _draw(host, check, 2)
	await _draw(host, check, 0)


func _game(host: Node, mission: Variant = &"c1m1") -> Game:
	var game := GAME.instantiate() as Game
	game.configure(mission, &"falcon", 7, true)
	game.screen = PORTRAIT
	host.add_child(game)
	await host.get_tree().process_frame
	game.relayout_for(PORTRAIT)
	game.hud().size = PORTRAIT / game.hud_scale()
	game.paused = true
	game.sim.take_events()
	return game


static func ceremony_of(game: Game) -> PowerCeremony:
	return game.get("_ceremony") as PowerCeremony


static func _event(game: Game, ev: Dictionary) -> void:
	game.call("_on_event", ev)


func _rules(check: Callable) -> void:
	check.call(PowerFx.holo_level(3, 2, false) == 5, "Holograma: hangar 3 com 2 níveis ganhos mostra até a peça do 5")
	check.call(PowerFx.holo_level(3, 0, false) == 3, "Holograma: sem ganho, nada em holograma")
	check.call(PowerFx.holo_level(1, 0, true) == 3, "Holograma: asas atirando mostram os canhões de asa (nível 3)")
	check.call(PowerFx.holo_level(9, 5, false) == 10 and PowerFx.holo_level(10, 4, true) == 10,
			"Holograma: nunca passa do nível 10")
	check.call(PowerFx.gains(4, 1) == 3 and PowerFx.gains(1, 2) == 0, "Holograma: ganhos contam do nível do começo")
	var semitone := pow(2.0, 1.0 / 12.0)
	var steps := true
	for n: int in range(1, 5):
		steps = steps and is_equal_approx(PowerCeremony.tone_pitch(n + 1) / PowerCeremony.tone_pitch(n), semitone)
	check.call(is_equal_approx(PowerCeremony.tone_pitch(1), 1.0) and steps, "Cerimônia: o tom sobe um semitom por nível")
	for id: String in ["power_level_up", "power_ascend", "power_overdrive", "power_bubble", "power_recapture",
			"power_bubble_lost", "power_drone_join", "power_drone_lost"]:
		var stream := load(AudioManager.SFX_DIR + id + ".ogg") as AudioStream
		check.call(stream != null and stream.get_length() >= 0.25 and stream.get_length() <= 1.4,
				"Áudio: %s carrega e dura de 0,25 a 1,4 s" % id)
	check.call(SquadArt.bubble_alpha(SquadArt.BLINK_FRAMES + 1, 0.0, false) == 1.0,
			"Bolha: inteira até o último segundo")
	check.call(SquadArt.bubble_alpha(30, 0.0, false) != SquadArt.bubble_alpha(30, 0.1, false),
			"Bolha: pisca no último segundo")
	check.call(SquadArt.bubble_alpha(30, 0.0, true) == SquadArt.bubble_alpha(30, 0.1, true)
			and SquadArt.bubble_alpha(10, 0.0, true) < SquadArt.bubble_alpha(50, 0.0, true),
			"Bolha: com \"reduzir flashes\" apaga devagar, sem piscar")
	check.call(load("res://shaders/ship_hologram.gdshader") is Shader, "Holograma: shader carrega")
	# Toda nave HD tem a tira da evolução do tamanho da base (o shader compara quadros da mesma tira com a base).
	for row: Variant in DB.rows("ships"):
		var art := SpriteBank.player(StringName(String((row as Dictionary)["id"])))
		var evo: Texture2D = ShipLivery.evo(art)["evo"]
		if evo == null:
			continue
		check.call(evo.get_height() == int(art["tex_size"]) and evo.get_width() % int(art["tex_size"]) == 0,
				"Holograma: tira de %s em quadros do tamanho da base" % String((row as Dictionary)["id"]))


## Balas inimigas legíveis sobre o pico de cada brilho novo que fica por baixo delas (aura, coroa, Sobrecarga,
## escolta, bolha), sobre a água mais escura e a mais clara de cada cenário (a mesma régua de 4,5:1 de flow_tests).
func _readability(check: Callable) -> void:
	var waters: Array[Color] = []
	for palette: Dictionary in OceanBackdrop.PALETTES.values():
		for p: float in [0.0, 1.0]:
			var tones := OceanBackdrop.tones(palette, p)
			waters.append_array([tones["deep"], tones["mid"]])
	var worst := 99.0
	var at := ""
	for k: Dictionary in BulletKinds.ENEMY:
		var tex := SpriteBank.texture(String(k["texture"]))
		if tex == null:
			continue
		var img := tex.get_image()
		var c := img.get_pixel(img.get_width() / 2, img.get_height() / 2)
		for light: Array in PowerFx.under_bullets():
			for water: Color in waters:
				var tint: Color = light[0]
				var a := float(light[1])
				var bg := Color(minf(1.0, water.r + tint.r * a), minf(1.0, water.g + tint.g * a),
						minf(1.0, water.b + tint.b * a)) if bool(light[2]) else water.lerp(tint, a)
				var ratio := FlowTests.contrast(c, bg)
				if ratio < worst:
					worst = ratio
					at = "%s sobre %s" % [k["id"], String(light[3])]
	check.call(worst >= 4.5, "Leitura: balas inimigas sobre os brilhos novos com contraste ≥ 4,5:1 (pior %.1f, %s)"
			% [worst, at])


func _ceremony(host: Node, check: Callable) -> void:
	var game := await _game(host)
	var cer := ceremony_of(game)
	var hud := game.hud()
	var asked: Array[float] = []
	cer.hitstop = func(seconds: float) -> void: asked.append(seconds)
	cer.reduced = false
	cer.caption.reduced = false
	var pl := game.sim.player
	var rings := game.get("_world").get("rings") as Array
	var before := rings.size()
	_event(game, {"type": "orb", "up": true, "level": 3, "weapon": "pulsar", "pos": pl.pos, "player": 0})
	cer.flush()
	var label := cer.caption.label()
	check.call(cer.caption.showing() and label.text == cer.level_text(3, "pulsar") and label.text.contains("3")
			and label.text.contains(tr("weapon.pulsar").to_upper()), "Cerimônia: legenda \"%s\"" % label.text)
	check.call(asked == [PowerCeremony.PAUSE] and is_equal_approx(PowerCeremony.PAUSE, 0.06),
			"Cerimônia: micro-pausa de 60 ms")
	check.call(rings.size() > before, "Cerimônia: anel de luz saindo da nave")
	var pips := hud.get("_weapon_pips") as Control
	check.call(pips.scale.x > 1.0, "Cerimônia: os pips da arma estalam")
	check.call(label.scale.x > 1.0, "Cerimônia: a legenda entra com salto")
	cer.tick(PowerCeremony.PAUSE + 0.34)
	check.call(cer.caption.showing(), "Cerimônia: a legenda ainda está lá depois dos 0,4 s da cerimônia")
	cer.tick(HudPower.SECONDS)
	check.call(not cer.caption.visible, "Cerimônia: a legenda some em 1 s")
	# Mesmo quadro: orbe até o 5 e a Ascensão; orbe com a Sobrecarga e o evento dela. Fica um só, o mais alto.
	asked.clear()
	_event(game, {"type": "orb", "up": true, "level": 5, "weapon": "pulsar", "pos": pl.pos, "player": 0})
	_event(game, {"type": "ascend", "pos": pl.pos, "level": 5, "player": 0})
	cer.flush()
	check.call(label.text == tr("hud.ascension") and asked.size() == 1, "Ascensão: \"%s\" vence o nível" % label.text)
	asked.clear()
	_event(game, {"type": "orb", "up": false, "overdrive": true, "level": 4, "weapon": "pulsar", "pos": pl.pos,
			"player": 0})
	_event(game, {"type": "overdrive", "pos": pl.pos, "frames": 60, "player": 0})
	cer.flush()
	check.call(label.text == tr("hud.overdrive") and asked.is_empty(), "Sobrecarga: \"%s\", sem pausa" % label.text)
	cer.tick(HudPower.SECONDS + 0.1)
	# A parceira do co-op (sem ala aqui: não é a nave deste aparelho): sem legenda nem pausa.
	_event(game, {"type": "orb", "up": true, "level": 2, "weapon": "laser", "pos": pl.pos, "player": 1})
	cer.flush()
	check.call(not cer.caption.visible and asked.is_empty(), "Cerimônia: a nave da parceira não ganha legenda nem pausa")
	# Reduzir movimento: sem salto, os pips só acendem.
	cer.reduced = true
	cer.caption.reduced = true
	pips.scale = Vector2.ONE
	_event(game, {"type": "orb", "up": true, "level": 4, "weapon": "pulsar", "pos": pl.pos, "player": 0})
	cer.flush()
	check.call(label.scale == Vector2.ONE and pips.scale == Vector2.ONE and cer.caption.showing(),
			"Cerimônia: \"reduzir movimento\" sem salto na legenda nem nos pips")
	# Legenda no campo, na área livre entre a pilha de botões e a borda.
	var field: Rect2 = hud.layout["field"]
	check.call(field.encloses(label.get_global_rect()), "Cerimônia: legenda dentro do campo")
	game.queue_free()
	await host.get_tree().process_frame


func _squad(host: Node, check: Callable) -> void:
	var game := await _game(host)
	var cer := ceremony_of(game)
	var hud := game.hud()
	var world := game.get("_world") as WorldView
	var pl := game.sim.player
	var radio := hud.get("_radio_panel") as Control
	_event(game, {"type": "drone_join", "count": 1, "pos": pl.pos, "player": 0})
	check.call(radio.visible and String((hud.get("_radio") as Label).text) == tr("hud.squad_join"),
			"Escolta: fala no rádio quando um Atlante entra")
	hud.show_radio_text("teste", UiTheme.GOLD, 3.0)
	_event(game, {"type": "drone_sacrifice", "count": 0, "pos": pl.pos, "player": 0})
	check.call(String((hud.get("_radio") as Label).text) == "teste", "Escolta: a fala do sacrifício não corta outra fala")
	hud.refresh(game.sim, 9.0)
	_event(game, {"type": "drone_sacrifice", "count": 0, "pos": pl.pos, "player": 0})
	check.call(String((hud.get("_radio") as Label).text) == tr("hud.squad_sacrifice"),
			"Escolta: fala no rádio no sacrifício")
	_event(game, {"type": "pod_bonus", "pos": pl.pos, "score": 2000, "player": 0})
	var texts: Array[String] = []
	for pop: Dictionary in world.fx.popups:
		texts.append(String(pop["text"]))
	check.call(tr("hud.pod_bonus") in texts and "+2000" in texts, "Escolta: \"+BÔNUS\" e os pontos no campo")
	# Tiro dourado na Ascensão e na Sobrecarga (o modulate da camada dos tiros leva o halo junto).
	var shots := world.get("_player_bullets") as Node2D
	pl.ascended = true
	world.refresh(0.016)
	check.call(shots.modulate == PowerFx.GOLD_SHOTS, "Ascensão: tiro dourado")
	pl.ascended = false
	pl.overdrive = 30
	world.refresh(0.016)
	check.call(shots.modulate == PowerFx.GOLD_SHOTS, "Sobrecarga: tiro dourado enquanto dura")
	pl.overdrive = 0
	world.refresh(0.016)
	check.call(shots.modulate == Color.WHITE, "Sobrecarga: o tiro volta ao normal")
	check.call(PowerFx.wings_firing(pl) == pl.wings_firing(), "Asas de fogo: a vista lê SimPlayer.wings_firing()")
	check.call(cer.caption != null, "Cerimônia: legenda montada no HUD")
	game.queue_free()
	await host.get_tree().process_frame


## Desenha um quadro com tudo ligado (bolhas, escolta, Ascensão, Sobrecarga, ganhos em holograma, asas) sem erro, na
## qualidade pedida.
func _draw(host: Node, check: Callable, level: int) -> void:
	var game := await _game(host)
	var world := game.get("_world") as WorldView
	world.fx_level = level
	world.power.fx_level = level
	var pl := game.sim.player
	pl.level = pl.max_level()
	pl.ascended = true
	pl.overdrive = 20
	pl.drones = [pl.pos + Vector2(-14, 18), pl.pos + Vector2(14, 18), pl.pos + Vector2(0, 30)]
	game.sim.power_bubbles = [{"pos": pl.pos + Vector2(30, -40), "frames": 150, "level": 3, "player": 0, "age": 30},
			{"pos": pl.pos + Vector2(-30, -60), "frames": 20, "level": 2, "player": 0, "age": 160}]
	for i: int in range(3):
		world.refresh(0.016)
		await host.get_tree().process_frame
	check.call(PowerFx.bubbles_of(game.sim).size() == 2 and PowerFx.drones_of(pl).size() == 3,
			"Desenho (qualidade %d): bolhas e escolta lidas da Sim" % level)
	check.call(world.get("_wake").size() > 0 or level < 1, "Desenho (qualidade %d): rastro da Ascensão" % level)
	game.queue_free()
	await host.get_tree().process_frame


## Legenda da cerimônia (a mais longa do idioma: nível 5 com o nome de arma mais comprido, "ASCENSÃO",
## "SOBRECARGA") dentro do campo e sem encostar em nenhum controle do HUD, nas duas mãos.
static func check_layout(game: Game, hsafe: Rect2, check: Callable, tag: String, fit: Callable) -> void:
	var cer := ceremony_of(game)
	var hud := game.hud()
	cer.caption.reduced = true
	var font := ThemeDB.fallback_font
	var longest := ""
	var width := -1.0
	for w: String in ["pulsar", "laser", "plasma", "railgun"]:
		var text := cer.level_text(5, w)
		var tw := font.get_string_size(text).x
		if tw > width:
			width = tw
			longest = text
	var texts: Array[String] = [longest, TranslationServer.translate("hud.ascension"),
			TranslationServer.translate("hud.overdrive")]
	# Ressonância (1.44): a legenda leve de cada melhoria no nível de dois dígitos.
	for up: StringName in SimResonance.UPGRADES:
		texts.append(cer.resonance_text(12, up))
	for text: String in texts:
		cer.call("_place")
		cer.caption.show_caption(text, UiTheme.GOLD)
		var label := cer.caption.label()
		label.scale = Vector2.ONE
		var controls := hud.layout_controls()
		controls.append(label)
		fit.call(controls, hsafe, check, "%s legenda '%s'" % [tag, text])
		check.call((hud.layout["field"] as Rect2).grow(0.5).encloses(label.get_global_rect()),
				"%s: legenda '%s' dentro do campo" % [tag, text])
	cer.caption.tick(HudPower.SECONDS + 0.1)
