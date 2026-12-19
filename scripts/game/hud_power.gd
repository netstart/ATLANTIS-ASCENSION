class_name HudPower
extends Control
## Legenda da cerimônia de nível no HUD da partida (1.41, plano .ai/09 Pilar D3): "NÍVEL 3 · PULSAR" em ciano,
## "ASCENSÃO" e "SOBRECARGA" em ouro, por 1 s no campo, abaixo da faixa grande (HudBanner) e acima do meio, entre a
## pilha de botões e a borda oposta (nunca encosta neles). Entra com um salto curto e apaga no fim; "reduzir
## movimento" troca o salto por um fade. Também faz os pips da arma "estalarem" (pop_pips).

## Altura do topo da legenda no campo (fração): abaixo da faixa do HudBanner (0,3 + a altura dela).
const AT := 0.46
const SECONDS := 1.0
const FADE := 0.25
## Corpo da letra: começa no de título de seção e encolhe até caber (nunca abaixo de MIN_SIZE).
const MIN_SIZE := 11
## Folga entre a legenda e os botões da pilha.
const GAP := 6.0

var reduced := false

var _label: Label
var _left: float = 0.0
var _tween: Tween
var _field := Rect2()
var _avoid: Array[Rect2] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_label = UiTheme.heading("", UiTheme.HEADING_SIZE, UiTheme.CYAN)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_color_override("font_outline_color", UiTheme.ABYSS)
	_label.add_theme_constant_override("outline_size", 5)
	add_child(_label)


## Campo do HUD e os retângulos (no HUD) que a legenda não pode cobrir (os botões da pilha).
func place(field: Rect2, avoid: Array[Rect2]) -> void:
	_field = field
	_avoid = avoid
	if visible:
		_fit()


func label() -> Label:
	return _label


func showing() -> bool:
	return visible and _left > 0.0


## Mostra `text` por SECONDS na cor `color` (ciano no nível, ouro na Ascensão e na Sobrecarga).
func show_caption(text: String, color: Color) -> void:
	_label.text = text
	_label.add_theme_color_override("font_color", color.lerp(UiTheme.WHITE, 0.15))
	_label.add_theme_color_override("font_shadow_color", Color(color, 0.55))
	_left = SECONDS
	visible = true
	modulate.a = 1.0
	_fit()
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_label.pivot_offset = _label.size * 0.5
	if reduced:
		_label.scale = Vector2.ONE
		_label.modulate.a = 0.0
		_tween = create_tween()
		_tween.tween_property(_label, "modulate:a", 1.0, 0.1)
		return
	_label.modulate.a = 1.0
	_label.scale = Vector2.ONE * 1.45
	_tween = create_tween()
	_tween.tween_property(_label, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func tick(delta: float) -> void:
	if not visible:
		return
	_left -= delta
	modulate.a = clampf(_left / FADE, 0.0, 1.0)
	visible = _left > 0.0


## Largura livre na altura da legenda: o campo menos a pilha de botões dos dois lados (simétrico, centrado), e a
## letra encolhe até caber nela.
func _fit() -> void:
	var size_now := UiTheme.HEADING_SIZE
	_label.add_theme_font_size_override("font_size", size_now)
	var h := _label.get_minimum_size().y
	# Legenda de duas linhas (Ressonância: nível e, embaixo, a melhoria) cresce para cima: a última linha fica onde
	# fica a de uma linha só, longe do que o HUD põe no meio do campo logo abaixo.
	var lines := _label.text.count("\n") + 1
	var top := _field.position.y + _field.size.y * AT - h * (lines - 1) / lines
	var margin := 4.0
	for r: Rect2 in _avoid:
		if r.size == Vector2.ZERO or r.end.y < top - GAP or r.position.y > top + h + GAP:
			continue
		var cut := r.end.x - _field.position.x if r.get_center().x < _field.get_center().x else _field.end.x - r.position.x
		margin = maxf(margin, cut + GAP)
	var width := maxf(40.0, _field.size.x - 2.0 * margin)
	while size_now > MIN_SIZE and _label.get_minimum_size().x > width:
		size_now -= 1
		_label.add_theme_font_size_override("font_size", size_now)
	_label.reset_size()
	h = _label.get_minimum_size().y
	position = Vector2(_field.position.x + margin, top)
	size = Vector2(width, h)
	_label.position = Vector2.ZERO
	_label.size = Vector2(width, h)
	_label.pivot_offset = _label.size * 0.5


## Os pips da arma "estalam": crescem e voltam (com "reduzir movimento", só acendem).
static func pop_pips(pips: Control, p_reduced: bool) -> void:
	if pips == null or not pips.is_inside_tree():
		return
	pips.pivot_offset = pips.size * 0.5
	var t := pips.create_tween()
	if p_reduced:
		pips.modulate = Color(1.8, 1.8, 1.8)
		t.tween_property(pips, "modulate", Color.WHITE, 0.3)
		return
	pips.scale = Vector2.ONE * 1.6
	pips.modulate = Color(1.6, 1.6, 1.6)
	t.set_parallel()
	t.tween_property(pips, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(pips, "modulate", Color.WHITE, 0.3)
