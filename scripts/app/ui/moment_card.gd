class_name MomentCard
extends PanelContainer
## Melhor momento no resultado (1.45, plano .ai/09 item T; referências: o "play of the game" e o replay do gol): um
## cartão com o clipe de ~4 s do maior feito da partida (MomentClip, gravado pelo MomentRecorder) desenhado com a
## arte da partida (MomentView), a legenda ("Maior corrente ×48", "Golpe final", "Raspão de 3,2 s") e um botão que
## pula o clipe (para no auge) ou o revê do começo. O auge passa em câmera lenta (SLOW).
##
## Toca sozinho uma vez, quando a revelação do resultado chega nele e ele está à vista (`arm`: em tela baixa o cartão
## fica abaixo da dobra; o clipe espera o jogador rolar até ele, sem rolar a tela por conta própria). Reduzir
## movimento mostra só o quadro do auge, sem botão. O leiaute é fixo desde o setup (o clipe tem tamanho fixo; a
## legenda já fica no lugar): a revelação só mexe em `modulate`. Sem clipe ou sem feito notável, fica oculto.

## Quadro do clipe na tela (px): retrato, como a tela do jogo.
const CLIP_SIZE := Vector2(96, 152)
## Câmera lenta em volta do auge (passos antes e depois) e a rampa de entrada e saída.
const SLOW := 0.35
const SLOW_BEFORE := 18
const SLOW_AFTER := 30
const RAMP := 12.0
## Respiro no quadro do auge antes de o clipe começar e depois de acabar (s).
const HOLD := 0.35
const CAPTION_SIZE := 14
## Parte do cartão que precisa estar à vista (na rolagem e na janela) para o clipe armado começar.
const SEEN := 0.6

var clip: MomentClip
var _frame: Control
var _view: MomentView
var _title: Label
var _caption: Label
var _action: Button
var _playing := false
var _played := false
var _hold: float = 0.0
var _f: float = 0.0
var _still := false
var _armed := false


func _init() -> void:
	name = "BestMoment"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := UiTheme.chamfer(Color(UiTheme.ABYSS, 0.5), Color(UiTheme.GOLD, 0.3), 1, 5)
	box.content_margin_left = 6
	box.content_margin_right = 8
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	add_theme_stylebox_override("panel", box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	var border := PanelContainer.new()
	var edge := UiTheme.chamfer(Color(0, 0, 0, 0.6), Color(UiTheme.GOLD, 0.55), 1, 3)
	for side: String in ["left", "right", "top", "bottom"]:
		edge.set("content_margin_" + side, 1)
	border.add_theme_stylebox_override("panel", edge)
	border.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(border)
	_frame = Control.new()
	_frame.name = "Clip"
	_frame.custom_minimum_size = CLIP_SIZE
	_frame.clip_contents = true
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	border.add_child(_frame)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	_title = _wrap(UiTheme.heading("", UiTheme.SMALL_SIZE, UiTheme.GOLD))
	col.add_child(_title)
	_caption = _wrap(UiTheme.heading("", CAPTION_SIZE, UiTheme.WHITE))
	col.add_child(_caption)
	_action = Button.new()
	_action.name = "MomentAction"
	_action.custom_minimum_size = Vector2(0, UiTheme.TOUCH_MIN)
	_action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_action.pressed.connect(_on_action)
	col.add_child(_action)
	set_process(false)


static func _wrap(node: Label) -> Label:
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


## O clipe da partida (null ou vazio = cartão oculto). `still`: só o quadro do auge (reduzir movimento).
func setup(p_clip: MomentClip, still: bool, fx_level: int = 2, reduce_flashes: bool = false,
		colorblind: String = "off") -> void:
	stop()
	_played = false
	_armed = false
	clip = p_clip if p_clip != null and not p_clip.is_empty() else null
	_still = still
	visible = clip != null
	if _view != null:
		_frame.remove_child(_view)
		_view.queue_free()
		_view = null
	if clip == null:
		return
	_view = MomentView.new()
	_view.fx_level = fx_level
	_view.reduce_flashes = reduce_flashes
	_view.colorblind = colorblind
	_frame.add_child(_view)
	_view.view_size = CLIP_SIZE
	_view.setup(clip)
	_action.visible = not still
	refresh_texts()


func refresh_texts() -> void:
	_title.text = tr("best.title")
	if clip != null:
		_caption.text = caption(clip)
	_bold(_caption)
	_bold(_title)
	_action.text = tr("best.skip") if _playing else tr("best.replay")


## Legenda do feito (as chaves estão por extenso para o tools/i18n_keys.py achar).
static func caption(c: MomentClip) -> String:
	match c.kind:
		&"chain":
			return TranslationServer.translate("best.chain") % c.value
		&"final_blow":
			if bool(c.flags.get("flawless", false)):
				return TranslationServer.translate("best.flawless")
			if bool(c.flags.get("close_call", false)):
				return TranslationServer.translate("best.close_call")
			return TranslationServer.translate("best.final_blow")
		&"boss":
			return TranslationServer.translate("best.boss")
		&"graze":
			return TranslationServer.translate("best.graze") % seconds_text(c.value, TranslationServer.get_locale())
		&"wall":
			return TranslationServer.translate("best.wall")
		&"golden":
			return TranslationServer.translate("best.golden")
	return TranslationServer.translate("best.title")


## Passos em segundos com uma casa, com a vírgula decimal dos idiomas que a usam.
static func seconds_text(frames: int, lang: String) -> String:
	var text := "%.1f" % (frames / 60.0)
	if lang.get_slice("_", 0) in ["pt", "es", "de", "fr", "ru", "id"]:
		text = text.replace(".", ",")
	return text


## Velocidade do clipe no passo `f` (1 longe do auge, SLOW perto dele, com rampa suave).
static func speed_at(peak: int, f: float) -> float:
	var d := f - float(peak)
	var out := 0.0
	if d < -SLOW_BEFORE:
		out = clampf((-SLOW_BEFORE - d) / RAMP, 0.0, 1.0)
	elif d > SLOW_AFTER:
		out = clampf((d - SLOW_AFTER) / RAMP, 0.0, 1.0)
	var u := out * out * (3.0 - 2.0 * out)
	return lerpf(SLOW, 1.0, u)


## Duração do clipe na tela (s), com a câmera lenta.
static func play_seconds(c: MomentClip) -> float:
	var f := float(c.start_frame())
	var t := 0.0
	var step := 1.0 / 60.0
	while f < float(c.end_frame()):
		f += 60.0 * step * speed_at(c.peak, f)
		t += step
	return t


## Toca uma vez assim que o cartão estiver à vista (SEEN); já à vista, toca agora.
func arm() -> void:
	if clip == null or _still or _played:
		return
	_armed = true
	set_process(true)
	if in_view():
		play()


func armed() -> bool:
	return _armed


## Parte do cartão dentro da rolagem que o contém (sem rolagem, da janela), de 0 a 1.
func seen_fraction() -> float:
	var rect := get_global_rect()
	if rect.get_area() <= 0.0 or not is_visible_in_tree():
		return 0.0
	var area := get_viewport_rect()
	var node := get_parent()
	while node != null:
		if node is ScrollContainer:
			area = (node as ScrollContainer).get_global_rect()
			break
		node = node.get_parent()
	return rect.intersection(area).get_area() / rect.get_area()


func in_view() -> bool:
	return seen_fraction() >= SEEN


## Começa do primeiro quadro (a revelação arma; o botão chama de novo). `hold`: respiro antes de andar.
func play(hold: float = HOLD) -> void:
	if clip == null or _still:
		return
	_armed = false
	_played = true
	_playing = true
	_f = float(clip.start_frame())
	_hold = hold
	_view.show_frame(_f)
	set_process(true)
	refresh_texts()


## Para no quadro do auge (pular, sair da tela, reduzir movimento).
func stop() -> void:
	_playing = false
	set_process(_armed)
	if clip != null and _view != null:
		_view.show_frame(float(clip.peak))
	if _action != null:
		refresh_texts()


func playing() -> bool:
	return _playing


func played() -> bool:
	return _played


func view() -> MomentView:
	return _view


func action() -> Button:
	return _action


func caption_label() -> Label:
	return _caption


## Fora da tela (o jogador saiu do resultado) o clipe para no auge: nada anda escondido.
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _playing and not is_visible_in_tree():
		stop()


func _process(delta: float) -> void:
	if _armed:
		if in_view():
			play()
		return
	if not _playing:
		return
	if _hold > 0.0:
		_hold -= delta
		return
	_f += 60.0 * delta * speed_at(clip.peak, _f)
	if _f >= float(clip.end_frame()):
		stop()
		return
	_view.show_frame(_f)


func _on_action() -> void:
	if _playing:
		stop()
	else:
		play()


static func _bold(node: Label) -> void:
	var bold := UiTheme.bold_font()
	if bold != null:
		node.add_theme_font_override("font", bold)
