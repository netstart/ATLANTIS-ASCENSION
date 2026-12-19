extends RefCounted
## Trechos com nome no HUD (1.40, plano .ai/09 Pilar C e itens H e I), com eventos da Sim simulados (o Game recebe
## os mesmos dicionários que a Sim emite): anúncio de trecho com o carimbo da altura, trecho vencido com nota, bônus
## e parcial (contra o Fantasma, o Fantasma atrasado, o Fantasma sem trechos e as parciais do save), a fila (o fim
## de um trecho e o começo do próximo no mesmo quadro), a Muralha (aviso que fura a fila e "rompida"), o
## "+FORMAÇÃO" dentro do campo, os tiques, bandeiras, a janela da Corrente Dourada e o traço do Fantasma no
## Profundímetro, a faixa e o contador da Corrente Dourada no encaixe, e as parciais no
## save (regras, gravação no fim da partida e releitura). O encaixe em todas as resoluções e idiomas fica em
## check_layout (chamado por tests/layout_tests.gd run_hud_case). Chamado por tests/integration_tests.gd.

const GAME := preload("res://scenes/game/Game.tscn")
const PORTRAIT := Vector2(305, 678)


func run_view(host: Node, check: Callable) -> void:
	_rules(check)
	await _gauge(host, check)
	await _strip(host, check)
	await _splits(host, check)
	await _persist(host, check)


func _game(host: Node, memory: Dictionary = {}, mission: Variant = &"c1m1") -> Game:
	var game := GAME.instantiate() as Game
	game.configure(mission, &"falcon", 7, true)
	game.screen = PORTRAIT
	game.ascent_memory = memory
	host.add_child(game)
	await host.get_tree().process_frame
	game.relayout_for(PORTRAIT)
	game.hud().size = PORTRAIT / game.hud_scale()
	# A partida para aqui: só os eventos que o teste manda chegam ao HUD (o anúncio do trecho I da Sim sai da fila).
	game.paused = true
	game.sim.take_events()
	for i: int in range(4):
		game.hud().refresh(game.sim, 2.0)
	return game


static func _event(game: Game, ev: Dictionary) -> void:
	game.call("_on_event", ev)


static func _clear(index: int, score: int) -> Dictionary:
	return {"type": "section_clear", "index": index, "name_key": "section.c1m1.%d" % (index + 1), "kills_pct": 0.92,
			"grade": "A", "bonus": 5000, "score": score}


static func _start(index: int) -> Dictionary:
	return {"type": "section_start", "index": index, "name_key": "section.c1m1.%d" % (index + 1)}


func _rules(check: Callable) -> void:
	var p := {}
	var k := AscentRecord.key("c3m2", "")
	check.call(AscentRecord.splits(p, k) == [-1, -1, -1, -1], "Parciais: perfil novo sem parciais")
	check.call(AscentRecord.record_splits(p, k, [1000, 3000, -1, -1]), "Parciais: a primeira tentativa grava")
	check.call(not AscentRecord.record_splits(p, k, [9000, -1, -1, -1]),
			"Parciais: tentativa que fechou menos trechos não troca a régua")
	check.call(not AscentRecord.record_splits(p, k, [2000, 2500, -1, -1]),
			"Parciais: mesmos trechos com menos pontos no último não troca")
	check.call(AscentRecord.record_splits(p, k, [900, 3500, -1, -1]) and AscentRecord.splits(p, k) == [900, 3500, -1, -1],
			"Parciais: mesmos trechos com mais pontos troca (a tentativa inteira)")
	AscentRecord.record(p, k, 0.4, false)
	check.call(AscentRecord.splits(p, k) == [900, 3500, -1, -1] and AscentRecord.read(p, k) == {"best": 0.4,
			"last_death": 0.4}, "Parciais: o \"Quase lá\" grava sem apagar as parciais")
	check.call(AscentRecord.record_splits(p, k, [800, 2000, 4000, 7000]) and AscentRecord.splits(p, k)[3] == 7000,
			"Parciais: ir mais longe troca a régua")
	check.call(not AscentRecord.record_splits(p, "", [1, 2, 3, 4]) and not AscentRecord.record_splits(p, k,
			[-1, -1, -1, -1]), "Parciais: sem chave ou sem trecho fechado não grava")
	check.call(AscentRecord.split_delta(5000, 3000) == 2000 and AscentRecord.split_delta(5000, -1) == null,
			"Parciais: diferença, e null sem referência")
	check.call(HudSections.delta_text(12400) == "+" + Locale.format_number(12400)
			and HudSections.delta_text(-3100).ends_with(Locale.format_number(3100))
			and HudSections.delta_text(-3100).unicode_at(0) == 0x2212, "Parciais: \"+12.400\" e \"−3.100\"")


func _gauge(host: Node, check: Callable) -> void:
	var game := await _game(host)
	var gauge := game.hud().depth_gauge()
	var sections := 0
	var walls := 0
	for ev: Variant in game.sim.mission["events"]:
		var op := String((ev as Dictionary).get("op", ""))
		if op == "section" and float((ev as Dictionary).get("t", 0.0)) > 0.5:
			sections += 1
		elif op == "wall":
			walls += 1
	check.call(gauge.section_ticks() == sections, "Profundímetro: um tique por fronteira de trecho (%d)" % sections)
	check.call(gauge.wall_count() == walls, "Profundímetro: uma bandeira por Muralha desde o começo (%d)" % walls)
	check.call(gauge.ghost_y() < 0, "Profundímetro: sem Fantasma, sem traço")
	# Corrente Dourada (1.44): a janela em ouro no trilho; apagada quando o cardume não vem, acesa quando nada.
	check.call(gauge.golden_count() == 1 and gauge.golden_state() == 0, "Profundímetro: a janela da Corrente Dourada")
	game.sim.stage.golden.offered = true
	game.hud().refresh(game.sim, 0.016)
	check.call(gauge.golden_state() == -1, "Profundímetro: Corrente Dourada pulada apaga o ouro")
	game.sim.stage.golden.opened = true
	game.hud().refresh(game.sim, 0.016)
	check.call(gauge.golden_state() == 1, "Profundímetro: Corrente Dourada nadando acende o ouro")
	game.sim.stage.golden.offered = false
	game.sim.stage.golden.opened = false
	var ghost := Sim.new()
	ghost.setup(Sim.load_mission(&"c1m1"), Sim.load_tables(), Sim.default_loadout(&"falcon"), 7, 1.0)
	gauge.set_ghost(ghost)
	ghost.stage.frame = floori(0.5 * float(ghost.mission["length_s"]) * 60.0)
	game.hud().refresh(game.sim, 0.016)
	var rail := gauge.rail_rect()
	var mid := rail.position.y + rail.size.y * 0.5
	check.call(gauge.ghost_y() >= 0 and absf(gauge.ghost_y() - mid) <= 2.0,
			"Profundímetro: traço do Fantasma no meio do trilho com o Fantasma no meio (%d ~ %.0f)" % [gauge.ghost_y(), mid])
	ghost.finished = true
	game.hud().refresh(game.sim, 0.016)
	check.call(gauge.ghost_y() < 0, "Profundímetro: o Fantasma que caiu some")
	check.call(gauge.altitude_text().ends_with(" m"), "Profundímetro: altura para o carimbo (%s)" % gauge.altitude_text())
	game.queue_free()
	await host.get_tree().process_frame


func _strip(host: Node, check: Callable) -> void:
	var game := await _game(host)
	var hud := game.hud()
	var s := hud.sections()
	# Com o título da missão à vista (5 s do começo) o anúncio espera; a dica do tutorial não espera nada.
	hud.set("_objective_left", 5.0)
	_event(game, _start(0))
	hud.refresh(game.sim, 0.016)
	check.call(s.showing() < 0 and not s.band().visible and s.queued() == 1,
			"Trecho: o anúncio do trecho I espera o título da missão sair")
	_event(game, {"type": "wall_warn"})
	hud.refresh(game.sim, 0.016)
	check.call(s.showing() == HudSections.Kind.WALL_WARN, "Muralha: o aviso não espera o título")
	hud.refresh(game.sim, HudSections.WALL_SECONDS + 0.05)
	check.call(s.showing() < 0, "Trecho: depois do aviso, a fila volta a esperar o título")
	hud.set("_objective_left", 0.0)
	hud.refresh(game.sim, 0.016)
	check.call(s.showing() == HudSections.Kind.ANNOUNCE and s.title_text() == tr("section.c1m1.1").to_upper()
			and s.stamp_text().ends_with(" m"), "Trecho: anúncio com o nome em versalete e a altura (%s · %s)"
			% [s.title_text(), s.stamp_text()])
	var band := s.band().get_global_rect()
	var field: Rect2 = hud.layout["field"]
	check.call(band.position.y >= (hud.layout["hud"] as Rect2).end.y and band.end.y < field.get_center().y,
			"Trecho: a faixa fica no alto, abaixo do placar, longe do centro (%s)" % band)
	hud.refresh(game.sim, HudSections.ANNOUNCE_SECONDS + 0.05)
	check.call(s.showing() < 0 and not s.band().visible, "Trecho: o anúncio some em 1,2 s")
	# Fim de um trecho e começo do próximo no mesmo quadro: um depois do outro.
	_event(game, _clear(0, 3000))
	_event(game, _start(1))
	hud.refresh(game.sim, 0.016)
	check.call(s.showing() == HudSections.Kind.CLEAR and s.queued() == 1, "Trecho: o vencido primeiro, o anúncio na fila")
	hud.refresh(game.sim, HudSections.CLEAR_SECONDS)
	check.call(s.showing() == HudSections.Kind.ANNOUNCE and s.title_text() == tr("section.c1m1.2").to_upper(),
			"Trecho: depois de 1,5 s, o anúncio do seguinte")
	_event(game, {"type": "wall_warn"})
	hud.refresh(game.sim, 0.016)
	check.call(s.showing() == HudSections.Kind.WALL_WARN and s.title_text() == tr("hud.wall_warn").to_upper(),
			"Muralha: o aviso fura a fila")
	_event(game, {"type": "wall_clear", "perfect": false, "bonus": 0})
	check.call(s.queued() == 0, "Muralha: passar perdendo vida não comemora")
	_event(game, {"type": "wall_clear", "perfect": true, "bonus": 8000})
	hud.refresh(game.sim, HudSections.WALL_SECONDS)
	check.call(s.showing() == HudSections.Kind.WALL_CLEAR and s.title_text() == tr("hud.wall_clear").to_upper(),
			"Muralha: \"MURALHA ROMPIDA\" sem perder vida")
	# Com a faixa à vista, o "+FORMAÇÃO" que cairia nela desce para baixo dela (a parcial nunca some).
	var strip_rect := s.band().get_global_rect()
	var under: Label = s.formation(Vector2(strip_rect.get_center().x, strip_rect.end.y))
	check.call(not under.get_global_rect().intersects(strip_rect), "Formação: o popup não cobre a faixa à vista")
	# Reviver: o banner diz em que trecho a nave voltou e dura o escudo que a Sim deu.
	var banner := hud.get("_banner") as HudBanner
	game.sim.stage.sections.name_key = "section.c1m1.2"
	game.sim.player.invuln = 120
	_event(game, {"type": "revive", "pos": Vector2.ZERO, "checkpoint": 1})
	var said := String((banner.get("_text") as Label).text)
	check.call(banner.visible and said.contains(tr("hud.revived")) and said.contains(tr("section.c1m1.2").to_upper())
			and is_equal_approx(float(banner.get("_left")), 2.0), "Reviver: no checkpoint, o trecho e 2 s (%s)" % said)
	game.sim.player.invuln = 180
	_event(game, {"type": "revive", "pos": Vector2.ZERO, "checkpoint": 0})
	check.call(String((banner.get("_text") as Label).text) == tr("hud.revived")
			and is_equal_approx(float(banner.get("_left")), 3.0), "Reviver: sem checkpoint, só \"de volta\" e 3 s")
	# Formação: o "+FORMAÇÃO" no ponto, mesmo na borda do campo, fica dentro dele.
	for at: Vector2 in [Vector2(135, 200), Vector2(0, 0), Vector2(270, game.sim.field.y)]:
		var pop: Label = s.formation(field.position + at)
		check.call(pop.visible and field.encloses(pop.get_global_rect()) and pop.text == tr("hud.formation"),
				"Formação: \"+FORMAÇÃO\" dentro do campo em %s (%s)" % [at, pop.get_global_rect()])
	_event(game, {"type": "formation_clear", "pos": Vector2(60, 120), "bonus": 500})
	hud.refresh(game.sim, HudSections.POPUP_SECONDS + 0.05)
	check.call(s.popups_live() == 0, "Formação: os popups somem em %.1f s" % HudSections.POPUP_SECONDS)
	game.queue_free()
	await host.get_tree().process_frame


## Parcial do trecho vencido: com e sem Fantasma.
func _splits(host: Node, check: Callable) -> void:
	# Sem Fantasma nem parciais: sem número.
	var game := await _game(host)
	_event(game, _clear(0, 3000))
	game.hud().refresh(game.sim, 0.016)
	check.call(not game.hud().sections().delta_label().visible, "Parciais: sem referência, sem parcial")
	game.queue_free()
	await host.get_tree().process_frame
	# Sem Fantasma, com as parciais do save: à frente em ciano, atrás em coral.
	game = await _game(host, {"best": 0.5, "last_death": 0.5, "splits": [1000, 9000, -1, -1]})
	var s := game.hud().sections()
	_event(game, _clear(0, 3000))
	game.hud().refresh(game.sim, 0.016)
	var d := s.delta_label()
	check.call(d.visible and d.text == "+" + Locale.format_number(2000)
			and d.get_theme_color(&"font_color") == UiTheme.CYAN, "Parciais: à frente das gravadas, ciano (%s)" % d.text)
	_event(game, _clear(1, 6000))
	game.hud().refresh(game.sim, HudSections.CLEAR_SECONDS)
	check.call(d.visible and d.text.ends_with(Locale.format_number(3000)) and d.text.unicode_at(0) == 0x2212
			and d.get_theme_color(&"font_color") == UiTheme.CORAL, "Parciais: atrás das gravadas, coral (%s)" % d.text)
	# Com Fantasma: a parcial dele no mesmo trecho vale mais que a do save.
	var ghost := Sim.new()
	ghost.setup(Sim.load_mission(&"c1m1"), Sim.load_tables(), Sim.default_loadout(&"falcon"), 7, 1.0)
	game.set("_ghost_sim", ghost)
	(game.get("_ghost_splits") as Array)[2] = 10000
	_event(game, _clear(2, 7500))
	game.hud().refresh(game.sim, HudSections.CLEAR_SECONDS)
	check.call(d.visible and d.text.ends_with(Locale.format_number(2500)) and d.text.unicode_at(0) == 0x2212,
			"Parciais: contra o Fantasma no mesmo trecho (%s)" % d.text)
	# Fantasma que ainda não chegou ao trecho: o placar dele agora.
	ghost.scoring.score = 4000
	_event(game, _clear(3, 9000))
	game.hud().refresh(game.sim, HudSections.CLEAR_SECONDS)
	check.call(d.visible and d.text == "+" + Locale.format_number(5000),
			"Parciais: Fantasma atrasado, o placar dele agora (%s)" % d.text)
	# Fantasma gravado antes dos trechos (missão dele sem "section"): as parciais do save.
	var old := Sim.load_mission(&"c1m1")
	old["events"] = (old["events"] as Array).filter(
			func(e: Variant) -> bool: return String((e as Dictionary)["op"]) != "section")
	var legacy := Sim.new()
	legacy.setup(old, Sim.load_tables(), Sim.default_loadout(&"falcon"), 7, 1.0)
	legacy.scoring.score = 99999
	game.set("_ghost_sim", legacy)
	game.set("_ghost_splits", [-1, -1, -1, -1] as Array[int])
	_event(game, _clear(0, 1500))
	game.hud().refresh(game.sim, HudSections.CLEAR_SECONDS)
	check.call(d.visible and d.text == "+" + Locale.format_number(500), "Parciais: Fantasma sem trechos, as do save (%s)"
			% d.text)
	game.set("_ghost_sim", null)
	game.queue_free()
	await host.get_tree().process_frame


## O fim da partida grava as parciais dela no save (só na partida que grava: chave do App) e elas voltam do disco.
func _persist(host: Node, check: Callable) -> void:
	var k := AscentRecord.key("c1m1", "")
	var game := await _game(host)
	game.ascent_key = k
	_event(game, _clear(0, 2100))
	_event(game, _clear(1, 5200))
	game.call("_finish", false)
	SaveManager.save_profile()
	SaveManager.load_profile()
	check.call(AscentRecord.splits(SaveManager.data, k) == [2100, 5200, -1, -1],
			"Parciais: gravam no fim e relêem do save")
	game.queue_free()
	await host.get_tree().process_frame
	game = await _game(host)
	game.ascent_key = ""
	_event(game, _clear(0, 99000))
	game.call("_finish", false)
	check.call(AscentRecord.splits(SaveManager.data, k)[0] == 2100, "Parciais: partida sem chave (bot, replay) não grava")
	game.queue_free()
	await host.get_tree().process_frame
	(SaveManager.data["ascent"] as Dictionary).erase(k)
	SaveManager.save_profile()


## Encaixe (tests/layout_tests.gd, cada resolução, idioma e mão): o trecho vencido com o nome de trecho mais largo do
## idioma, parcial e bônus, o aviso da Muralha e o anúncio do trecho I junto com o objetivo da missão e o rádio:
## tudo na área segura, sem encostar nos controles do HUD, no objetivo nem no rádio.
## `fit` é LayoutTests.check_screen_controls (controls, safe, check, tag).
static func check_layout(game: Game, hsafe: Rect2, check: Callable, tag: String, fit: Callable) -> void:
	var hud := game.hud()
	var s := hud.sections()
	var frame0 := game.sim.frame
	# O título da missão do começo já saiu (com ele à vista a faixa espera; isso é o _strip).
	hud.set("_objective_left", 0.0)
	var longest := ""
	var width := -1.0
	var font := ThemeDB.fallback_font
	for path: String in DirAccess.get_files_at("res://data/stages"):
		for n: int in range(1, 5):
			var name := TranslationServer.translate("section.%s.%d" % [path.get_basename(), n])
			var w := font.get_string_size(name.to_upper()).x
			if w > width:
				width = w
				longest = name
	var above: Array[Control] = [hud.get("_objective_panel") as Control, hud.get("_radio_panel") as Control]
	var cases: Array[Callable] = [
		func() -> void: s.cleared(longest, "88.888 m", 0.92, "SS", 123456, -1234567),
		func() -> void: s.wall_warn(),
		func() -> void:
			# Fala no rádio e a dica do tutorial na faixa dela ao mesmo tempo que o anúncio (o objetivo da missão
			# já saiu: com ele à vista a faixa espera, ver _strip).
			hud.set("_objective_left", 0.0)
			hud.show_radio_text(TranslationServer.translate("mini.sabotage_warn") % 3, UiTheme.GOLD, 3.0)
			(hud.get("_hint") as HudHint).show_text(TranslationServer.translate("hint.move"))
			s.announce(longest, "88.888 m"),
		# Corrente Dourada (1.44): a faixa que abre com o contador do cardume embaixo e o fim perfeito com o oricalco.
		func() -> void:
			s.golden_start()
			s.golden_count(18, 25, true),
		func() -> void:
			s.golden_count(25, 25, true)
			s.golden_end(25, 25, true, 1234567, 2),
		func() -> void:
			# Só o contador (a faixa já saiu), abaixo do que estiver no alto do campo.
			s.golden_count(7, 25, true),
	]
	for k: int in range(cases.size()):
		cases[k].call()
		hud.refresh(game.sim, 0.2)
		var controls := hud.layout_controls()
		controls.append_array(s.visible_labels())
		check.call(not s.visible_labels().is_empty(), "%s: faixa de trecho %d à vista" % [tag, k])
		fit.call(controls, hsafe, check, "%s faixa de trecho %d" % [tag, k])
		var band := s.band().get_global_rect()
		check.call((hud.layout["field"] as Rect2).grow(0.5).encloses(band), "%s: faixa %d dentro do campo" % [tag, k])
		var hint := hud.get("_hint") as HudHint
		check.call(not hint.visible or not hint.get_global_rect().intersects(band),
				"%s: faixa %d não cobre a dica do tutorial" % [tag, k])
		for c: Control in above:
			check.call(not c.is_visible_in_tree() or not c.get_global_rect().intersects(band),
					"%s: faixa %d não cobre %s" % [tag, k, c.name])
		var count := s.count_label()
		if count.is_visible_in_tree():
			var cr := count.get_global_rect()
			check.call((hud.layout["field"] as Rect2).grow(0.5).encloses(cr) and not (s.band().visible
					and s.band().get_global_rect().intersects(cr)), "%s: contador do cardume %d no campo, fora da faixa" % [tag, k])
			for c: Control in above:
				check.call(not c.is_visible_in_tree() or not c.get_global_rect().intersects(cr),
						"%s: contador do cardume %d não cobre %s" % [tag, k, c.name])
		# Esvazia a fila para o próximo caso.
		for i: int in range(6):
			hud.refresh(game.sim, 2.0)
	s.golden_count(0, 0, false)
	(hud.get("_hint") as HudHint).start(false)
	game.sim.frame = frame0
