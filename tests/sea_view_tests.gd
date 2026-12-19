extends RefCounted
## O Mar à vista no HUD e no cenário (1.42; plano .ai/09 item L; HudSea e SeaSwell), com o estado da Sim simulado:
## - ícone: forma diferente em cada estado (daltônicos leem pela forma, não só pela cor) e cores diferentes;
## - aviso: só no degrau novo da missão (depois de um dano o mar sobe de novo sem repetir), a Fúria sempre avisa,
##   descer nunca avisa; textos nos 11 idiomas; "reduzir movimento" sem o salto do aviso;
## - cenário: a espuma cresce com o estado, devagar (sem salto), some no Calmo e na qualidade gráfica 0, e a cor dela
##   fica no teto de brilho de cada paleta (o contraste das balas é conferido em tests/flow_tests.gd).
## O encaixe do ícone e do aviso em todas as resoluções e idiomas fica em check_layout (chamado por
## tests/layout_tests.gd run_hud_case). Chamado por tests/integration_tests.gd.

const GAME := preload("res://scenes/game/Game.tscn")
const PORTRAIT := Vector2(305, 678)
const LANGS: Array[String] = ["pt_BR", "en", "es", "de", "fr", "ru", "id", "ja", "ko", "zh_TW", "zh_CN"]


func run_view(host: Node, check: Callable) -> void:
	_shapes(check)
	_texts(check)
	_swell_rules(check)
	await _callouts(host, check)


static func sea_of(game: Game) -> HudSea:
	return game.hud().get("_sea") as HudSea


func _shapes(check: Callable) -> void:
	var seen := {}
	var colors := {}
	for s: int in range(5):
		var key := str(HudSea.shape_lines(s, HudSea.ICON))
		check.call(not seen.has(key), "Mar no HUD: a forma de %s é só dela" % SeaState.IDS[s])
		seen[key] = true
		colors[HudSea.COLORS[s].to_html()] = true
		for line: PackedVector2Array in HudSea.shape_lines(s, HudSea.ICON, 1.0):
			for p: Vector2 in line:
				check.call(Rect2(Vector2(-0.5, -0.5), HudSea.ICON + Vector2.ONE).has_point(p),
						"Mar no HUD: a onda de %s fica no ícone (%s)" % [SeaState.IDS[s], p])
	check.call(colors.size() == 5, "Mar no HUD: cinco cores diferentes")
	# A forma cresce de verdade: a crista de cada estado sobe mais que a do anterior (menor y).
	var tops: Array[float] = []
	for s: int in range(5):
		var top := INF
		for line: PackedVector2Array in HudSea.shape_lines(s, HudSea.ICON):
			for p: Vector2 in line:
				top = minf(top, p.y)
		tops.append(top)
	check.call(tops[0] > tops[1] and tops[1] > tops[2] and tops[2] > tops[3] and tops[3] >= tops[4],
			"Mar no HUD: a crista sobe de Calmo a Fúria (%s)" % [tops])


func _texts(check: Callable) -> void:
	var before := TranslationServer.get_locale()
	for lang: String in LANGS:
		Locale.set_language(lang, false)
		var names := {}
		for s: int in range(5):
			var name := HudSea.state_name(s)
			check.call(not name.is_empty() and not name.begins_with("hud."), "Mar [%s]: nome de %s" % [lang, SeaState.IDS[s]])
			names[name] = true
		check.call(names.size() == 5, "Mar [%s]: cinco nomes diferentes" % lang)
		check.call(HudSea.callout_text(SeaState.CALM).is_empty(), "Mar [%s]: o Calmo não avisa" % lang)
	Locale.set_language("pt_BR", false)
	TranslationServer.set_locale(before)


func _swell_rules(check: Callable) -> void:
	for kind: StringName in OceanBackdrop.PALETTES:
		var palette: Dictionary = OceanBackdrop.PALETTES[kind]
		for c: Color in SeaSwell.colors(palette):
			check.call(OceanBackdrop.luminance(c) <= OceanBackdrop.luminance(palette["lit"]) + 1e-6,
					"Mar no cenário: espuma de %s no teto de brilho" % kind)
	var swell := SeaSwell.new()
	var palette := OceanBackdrop.palette_of(&"ocean")
	swell.apply(SeaState.FURY, 0.0, palette, 2, false, 0.1)
	check.call(swell.strength > 0.0 and swell.strength < 0.1, "Mar no cenário: a espuma cresce devagar (%.2f)"
			% swell.strength)
	var last := 0.0
	var rising := true
	for s: int in range(5):
		var w := SeaSwell.new()
		w.apply(s, 0.0, palette, 2, false, 10.0)
		rising = rising and (w.strength > last or s == 0)
		last = w.strength
		w.free()
	check.call(rising and is_equal_approx(last, 1.0), "Mar no cenário: mais espuma a cada estado")
	var calm := SeaSwell.new()
	calm.apply(SeaState.CALM, 0.0, palette, 2, false, 10.0)
	check.call(not calm.visible, "Mar no cenário: Calmo é o cenário de antes")
	var low := SeaSwell.new()
	low.apply(SeaState.FURY, 0.0, palette, 0, false, 10.0)
	check.call(not low.visible, "Mar no cenário: desligado na qualidade gráfica 0")
	for n: Node in [swell, calm, low]:
		n.free()


func _game(host: Node) -> Game:
	var game := GAME.instantiate() as Game
	game.configure(&"c1m1", &"falcon", 7, true)
	game.screen = PORTRAIT
	host.add_child(game)
	await host.get_tree().process_frame
	game.relayout_for(PORTRAIT)
	game.hud().size = PORTRAIT / game.hud_scale()
	game.paused = true
	return game


func _callouts(host: Node, check: Callable) -> void:
	var game: Game = await _game(host)
	var hud := game.hud()
	var sea := sea_of(game)
	var sim := game.sim
	check.call(sea != null and sea.shown_state() == SeaState.CALM and not sea.callout.visible,
			"Mar no HUD: começa Calmo, sem aviso")
	var shown: Array[int] = []
	hud.refresh(sim, 0.05)
	for s: int in [1, 2, 3, 2, 3, 4, 2, 4, 0]:
		sim.sea.state = s
		sea.callout.visible = false
		hud.refresh(sim, 0.05)
		shown.append(s if sea.callout.visible else -1)
	check.call(shown == [1, 2, 3, -1, -1, 4, -1, 4, -1],
			"Mar no HUD: avisa só o degrau novo e a Fúria; descer não avisa (%s)" % [shown])
	sim.sea.state = SeaState.ROUGH
	hud.refresh(sim, 0.05)
	check.call(sea.shown_state() == SeaState.ROUGH, "Mar no HUD: o ícone segue o estado")
	sim.sea.state = SeaState.FURY
	sea.callout.visible = true
	hud.refresh(sim, HudSea.CALLOUT_SECONDS + 0.1)
	check.call(not sea.callout.visible, "Mar no HUD: o aviso sai sozinho")
	# Movimento reduzido: o aviso aparece sem o salto (escala 1).
	sea.reduced = true
	sim.sea.state = SeaState.CALM
	hud.refresh(sim, 0.05)
	sim.sea.state = SeaState.FURY
	hud.refresh(sim, 0.0)
	check.call(sea.callout.visible and sea.callout.scale == Vector2.ONE, "Mar no HUD: sem salto com movimento reduzido")
	# O cenário acompanha (OceanBackdrop lê sim.sea_state()).
	var bd := game.get("_backdrop") as OceanBackdrop
	var swell := bd.get("_swell") as SeaSwell
	# A Sim recalcula o estado a cada passo: o rank no teto há 90 s dá a Fúria de verdade.
	sim.rank = 1.0
	sim.sea.at_max = SeaState.FURY_FRAMES
	sim.player.invuln = 999999
	game.paused = false
	var waited := 0.0
	while swell.strength < 0.3 and waited < 3.0:
		await host.get_tree().create_timer(0.1).timeout
		waited += 0.1
	check.call(swell.strength >= 0.3 and swell.visible, "Mar no cenário: a Fúria levanta espuma (%.2f)" % swell.strength)
	game.queue_free()
	await host.get_tree().process_frame


## Ícone e aviso em cada degrau, com placar longo, a pílula à vista e a faixa de trecho aberta: cabem na área segura e
## não encostam em nada do HUD.
static func check_layout(game: Game, hsafe: Rect2, check: Callable, tag: String, fit: Callable) -> void:
	var hud := game.hud()
	var sea := sea_of(game)
	var sim := game.sim
	var keep_score := sim.scoring.score
	var keep_chain := sim.scoring.chain
	sim.scoring.score = 99999999
	sim.scoring.chain = Scoring.CHAIN_PER_MULT * Scoring.MAX_MULT
	sim.scoring.chain_timer = sim.scoring.window
	var pill := hud.get("_mult_pill") as Control
	var lives := hud.get("_lives_box") as Control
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
	for band: bool in [false, true]:
		sim.sea.state = SeaState.CALM
		hud.refresh(sim, 2.0)
		# O pulso do placar (salto para 99.999.999) não é deste teste: o rótulo fica no tamanho de repouso.
		var score_pop := hud.get("_score_tween") as Tween
		if score_pop != null:
			score_pop.kill()
		(hud.get("_score") as Label).scale = Vector2.ONE
		# Cada passada começa uma missão nova para o aviso (todos os degraus avisam de novo).
		sea.set("_announced", SeaState.CALM)
		if band:
			hud.set("_objective_left", 0.0)
			hud.sections().announce(longest, "88.888 m")
		for s: int in range(1, 5):
			sim.sea.state = s
			sea.reduced = true
			hud.refresh(sim, 0.4)
			# O placar conta até o alvo e o rótulo cresce no quadro seguinte: aqui, já no tamanho final.
			(hud.get("_score") as Label).reset_size()
			sea.callout.scale = Vector2.ONE
			check.call(sea.callout.visible,
					"%s: aviso do Mar %s à vista" % [tag, SeaState.IDS[s]])
			var controls := hud.layout_controls()
			# As vidas encostam no alvo de toque da pausa por desenho: aqui só contra o ícone e o aviso do Mar.
			controls.append(pill)
			controls.append_array(sea.controls())
			for c: Control in sea.controls():
				check.call(not lives.is_visible_in_tree() or not lives.get_global_rect().intersects(c.get_global_rect()),
						"%s: %s do Mar %s longe das vidas" % [tag, c.name, SeaState.IDS[s]])
			if band:
				controls.append_array(hud.sections().visible_labels())
			fit.call(controls, hsafe, check, "%s Mar %s%s" % [tag, SeaState.IDS[s], " com faixa" if band else ""])
			check.call(pill.visible, "%s: pílula do multiplicador à vista com o Mar" % tag)
			check.call((hud.layout["field"] as Rect2).grow(0.5).encloses(sea.callout.get_global_rect())
					or hud.size.x > hud.size.y or not sea.callout.visible,
					"%s: aviso do Mar %s dentro do campo" % [tag, SeaState.IDS[s]])
		sea.callout.visible = false
		sea.reduced = false
	sim.sea.state = SeaState.CALM
	hud.refresh(sim, 2.0)
	sea.callout.visible = false
	sim.scoring.score = keep_score
	sim.scoring.chain = keep_chain
	hud.refresh(sim, 0.0)
