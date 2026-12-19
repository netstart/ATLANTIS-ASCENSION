class_name HudFork
extends Control
## Placas da Bifurcação no HUD (1.45, plano .ai/09 item S; SimFork): enquanto a janela está aberta, uma placa em cima
## de cada portão (ForkGates), cada uma na metade dela da faixa livre do campo (GameHud.free_lane: sem o Profundímetro
## e a pilha de botões), com o nome curto do ramo em caixa alta na cor dele ("CALMA" menta, "FUNDA" violeta) e o que
## ele dá embaixo ("Ondas mais leves"; "Muralha extra · pérolas ×1,5"). Acima das duas, a dica "ESCOLHA UM PORTÃO" com
## a contagem até a linha passar. A placa da metade em que a equipe está agora acende; a outra esmaece o fundo. As
## placas ficam paradas no alto da faixa (abaixo da faixa dos trechos e do contador do cardume, acima do rótulo do
## Profundímetro e das legendas dos botões); quem anda é a linha dos portões no cenário (ForkGates).
## Na escolha, a placa escolhida pulsa e as duas somem em FADE s.
##
## Só visão: o ForkFx repassa a Sim e os eventos. Texto muda só na abertura (idioma) e na contagem; a cada quadro anda
## posição e alfa.

## Alto da dica (fração do campo, abaixo da faixa dos trechos e do contador do cardume).
const TOP := 0.2
## Espaço entre as placas e entre a dica e as placas.
const GAP := 6.0
## Alfa do fundo da placa da outra metade (o texto fica inteiro) e o tempo de sumir depois da escolha (s).
const DIM := 0.55
const FADE := 0.8
const SETTLE_FRAMES := 2

var reduced := false
var _hint: Label
var _panels: Array[PanelContainer] = []
var _titles: Array[Label] = []
var _descs: Array[Label] = []
var _sim: Sim
var _hud: GameHud
var _lane := Rect2()
var _count: int = -1
var _fade: float = -1.0
var _pop: Tween
## Quadros escondidos depois da abertura: o tamanho mínimo do texto quebrado só assenta no quadro seguinte (o contêiner
## guarda o da largura velha), e a placa não pisca alta.
var _settle: int = 0


func _init() -> void:
	name = "HudFork"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_hint = UiTheme.heading("", UiTheme.FONT_SIZE, UiTheme.WHITE)
	_hint.name = "ForkHint"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_color_override("font_outline_color", UiTheme.ABYSS)
	_hint.add_theme_constant_override("outline_size", 4)
	HudKit.ignore(_hint)
	add_child(_hint)
	for i: int in range(2):
		var panel := PanelContainer.new()
		panel.name = "ForkSign%d" % i
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 1)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(box)
		var title := UiTheme.heading("", UiTheme.HEADING_SIZE, UiTheme.WHITE)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		HudKit.ignore(title)
		box.add_child(title)
		var desc := UiTheme.label("", UiTheme.SMALL_SIZE, UiTheme.TEXT, true)
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		HudKit.ignore(desc)
		box.add_child(desc)
		add_child(panel)
		_panels.append(panel)
		_titles.append(title)
		_descs.append(desc)


func setup(sim: Sim, hud: GameHud) -> void:
	_sim = sim
	_hud = hud
	_fade = -1.0
	visible = false


## Janela aberta: textos no idioma de agora (a ordem dos lados vem do op "fork").
func open() -> void:
	_fade = -1.0
	_count = -1
	for i: int in range(2):
		var branch := _sim.stage.fork.left_branch if i == 0 else _sim.stage.fork.right_branch
		var color: Color = HudDepthGauge.FORK_COLORS[branch]
		_titles[i].text = tr("hud.fork_gate_" + String(branch)).to_upper()
		_titles[i].add_theme_color_override("font_color", color)
		_descs[i].text = tr("hud.fork_%s_desc" % String(branch))
		_panels[i].add_theme_stylebox_override("panel", UiTheme.panel_box(color, 0.86))
		_panels[i].modulate.a = 1.0
		_panels[i].self_modulate.a = 1.0
		_panels[i].scale = Vector2.ONE
	_lane = Rect2()
	_settle = SETTLE_FRAMES
	modulate.a = 0.0
	visible = true


## Linha passou: a placa escolhida pulsa e as duas somem.
func chosen(side: int) -> void:
	_fade = 0.0
	_hint.visible = false
	var i := 0 if side < 0 else 1
	if side == 0:
		i = 0 if _sim.stage.fork.left_branch == SimFork.CALM else 1
	if reduced:
		return
	var panel := _panels[i]
	panel.pivot_offset = panel.size * 0.5
	if _pop != null and _pop.is_valid():
		_pop.kill()
	_pop = create_tween()
	_pop.tween_property(panel, "scale", Vector2(1.12, 1.12), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop.tween_property(panel, "scale", Vector2.ONE, 0.2)


func tick(delta: float) -> void:
	if not visible or _sim == null:
		return
	var fork := _sim.stage.fork
	if _fade >= 0.0:
		_fade += delta
		if _fade >= FADE:
			visible = false
			return
	elif not fork.open():
		visible = false
		return
	_place()
	if _settle > 0:
		_settle -= 1
		return
	modulate.a = 1.0
	if _fade >= 0.0:
		for i: int in range(2):
			var on := (i == 0) == (fork.side < 0) if fork.side != 0 else fork.branch == (fork.left_branch if i == 0
					else fork.right_branch)
			_panels[i].self_modulate.a = 1.0 if on else DIM
			_panels[i].modulate.a = (1.0 if on else DIM) * (1.0 - _fade / FADE)
		return
	var lean := fork.lean(_sim)
	for i: int in range(2):
		# Só o fundo da outra placa esmaece: o texto dela continua legível (é ele que o jogador lê para decidir).
		_panels[i].self_modulate.a = 1.0 if lean == 0 or (lean < 0) == (i == 0) else DIM
	var count := ceili(fork.seconds_left(_sim))
	if count != _count:
		_count = count
		_hint.text = "%s  %d" % [tr("hud.fork_hint").to_upper(), maxi(1, count)]
	_hint.visible = true


## Dica no alto da faixa livre (TOP do campo) e as placas embaixo dela, cada uma na metade do portão dela.
func _place() -> void:
	var field: Rect2 = _hud.layout.get("field", Rect2(Vector2.ZERO, size))
	var lane := _hud.free_lane if _hud.free_lane.size.x > 0.0 else field
	var half := floorf((lane.size.x - GAP) * 0.5)
	if lane != _lane:
		_lane = lane
		for i: int in range(2):
			# Margens do painel (UiTheme.panel_box, 12 de cada lado): o texto nunca alarga a placa.
			# A largura já no texto quebrado, antes de medir: a placa nasce na altura certa (sem esperar o contêiner).
			for label: Label in [_titles[i], _descs[i]]:
				label.custom_minimum_size.x = half - 24.0
				label.size = Vector2(half - 24.0, 0.0)
			_panels[i].custom_minimum_size.x = half
			_panels[i].size = Vector2(half, 0)
			_panels[i].reset_size()
		_hint.size = Vector2(lane.size.x, 0)
		_hint.reset_size()
		_hint.size.x = lane.size.x
	# Garantia: se o contêiner ainda guardou uma altura velha (texto novo), encolhe até o mínimo.
	for panel: PanelContainer in _panels:
		if panel.size.y > panel.get_combined_minimum_size().y + 0.5:
			panel.size.y = 0.0
	var top := floorf(field.position.y + field.size.y * TOP)
	_hint.position = Vector2(lane.position.x, top)
	var y := top + _hint.size.y + GAP
	_panels[0].position = Vector2(lane.position.x, y)
	_panels[1].position = Vector2(lane.position.x + half + GAP, y)


# --- Leitura (testes) ------------------------------------------------------------------------

## Placas (esquerda, direita) e a dica, para os testes de layout.
func signs() -> Array[PanelContainer]:
	return _panels


func hint() -> Label:
	return _hint


func titles() -> Array[Label]:
	return _titles


func descs() -> Array[Label]:
	return _descs
