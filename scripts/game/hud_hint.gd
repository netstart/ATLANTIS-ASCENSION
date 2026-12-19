class_name HudHint
extends PanelContainer
## Dica do tutorial em jogo (plano mestre 7.5; tamanho revisto no plano .ai/09, 1.39): uma faixa de vidro pequena
## e baixa, abaixo da faixa por onde os inimigos entram, entre a pilha de botões e o Profundímetro, em letra
## pequena e no máximo duas linhas (≤ MAX_COVER do campo). O rádio fica só para as falas da história.
## Some sozinha depois de SECONDS, com um esmaecer curto.

## Dicas da primeira missão: passo da Sim e chave do texto.
const HINTS: Array[Array] = [[60, "hint.move"], [420, "hint.graze"], [900, "hint.orbs"], [1500, "hint.special"],
		[2100, "hint.tide"], [2700, "hint.marked"], [3300, "hint.capture"]]
const SECONDS := 5.0
## Topo da faixa (fração do campo): abaixo da entrada dos inimigos e do marcador do objetivo.
const TOP := 0.3
## Parte do campo que a dica pode cobrir.
const MAX_COVER := 0.08

var label: Label
var _queue: Array = []
var _left: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var box := UiTheme.panel_box(UiTheme.CYAN, 0.62)
	box.content_margin_left = 6
	box.content_margin_right = 6
	box.content_margin_top = 2
	box.content_margin_bottom = 2
	add_theme_stylebox_override("panel", box)
	label = UiTheme.label("", UiTheme.SMALL_SIZE, UiTheme.TEXT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.max_lines_visible = 2
	add_child(label)


## Começo da missão: as dicas só rodam no tutorial.
func start(tutorial: bool) -> void:
	_queue = HINTS.duplicate() if tutorial else []
	_left = 0.0
	visible = false


## Faixa entre `from_x` e `to_x` (a pilha de botões de um lado, o Profundímetro do outro), em TOP do campo.
func place(field: Rect2, from_x: float, to_x: float) -> void:
	var width := floorf(to_x - from_x)
	label.custom_minimum_size.x = width - 12.0
	size = Vector2(width, 0)
	reset_size()
	size.x = width
	position = Vector2(floorf(from_x), field.position.y + floorf(field.size.y * TOP))


func show_text(text: String) -> void:
	label.text = text
	var width := size.x
	# A largura do texto já vale agora (o contêiner só a daria no quadro seguinte): a altura sai certa de saída.
	label.size.x = label.custom_minimum_size.x
	reset_size()
	size.x = width
	_left = SECONDS
	modulate.a = 1.0
	visible = true


## Uma vez por quadro: a próxima dica do roteiro entra no passo dela; a atual some no fim.
func tick(frame: int, delta: float) -> void:
	if not _queue.is_empty() and frame >= int(_queue[0][0]):
		show_text(tr(String(_queue[0][1])))
		_queue.pop_front()
	if not visible:
		return
	_left -= delta
	visible = _left > 0.0
	modulate.a = clampf(_left / 0.4, 0.0, 1.0)
