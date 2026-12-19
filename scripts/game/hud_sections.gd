class_name HudSections
extends Control
## Faixa dos trechos da fase (plano .ai/09, Pilar C e itens H e I), na altura do HUD e nunca no centro: uma legenda
## de filme fina logo abaixo do placar (e da pausa, da barra do chefe, do rádio e do selo do poder, quando à vista),
## da largura da faixa livre do campo (sem o Profundímetro). Mostra, um de cada vez e nesta ordem de chegada:
##   - anúncio de trecho (1,2 s): o nome em versalete e, como carimbo, a altura atual do Profundímetro;
##   - trecho vencido (1,5 s): o nome, "92% abatidos · A" com a nota na cor da régua (Grade), o bônus em ouro e a
##     parcial contra o recorde (H): "+12.400" ciano à frente, "−3.100" coral atrás;
##     Embaixo, o resumo dos Ecos de Estilo do trecho (1.42, Pilar F4: "Ecos ×3 · Dança das balas", na cor do mais
##     alto), que saíram do meio das balas para cá;
##   - Muralha (I): "MURALHA À FRENTE" em coral 3 s antes e "MURALHA ROMPIDA" com o bônus quando passa sem perder
##     vida. O aviso fura a fila (é perigo); o resto espera a vez, então o fim de um trecho e o começo do seguinte,
##     no mesmo quadro, saem um depois do outro.
##   - Corrente Dourada (1.44, item P): "CORRENTE DOURADA" em ouro com a dica ao abrir e, no fim, "CORRENTE
##     PERFEITA" (ou "CORRENTE DOURADA" com a contagem) com os peixes, o bônus e o oricalco; enquanto ela nada, o
##     contador "CARDUME 12/20" logo abaixo da faixa (ou no lugar dela).
## E os "+FORMAÇÃO" pequenos no ponto onde a última nave da formação caiu (no máximo POPUPS ao mesmo tempo).
## Só visão: o Game repassa os eventos da Sim e toca os sons. A cada quadro anda só alfa e posição; texto e tamanho
## mudam na troca de mensagem. "Reduzir movimento" tira o deslize e a subida (fica o fade).

enum Kind { ANNOUNCE, CLEAR, WALL_WARN, WALL_CLEAR, GOLDEN_START, GOLDEN_END }

const ANNOUNCE_SECONDS := 1.2
const CLEAR_SECONDS := 1.5
const WALL_SECONDS := 1.6
const GOLDEN_SECONDS := 1.8
const GOLDEN_END_SECONDS := 2.2
## Fundo da faixa da Corrente Dourada (âmbar escuro).
const GOLDEN_BAND := Color(0.2, 0.13, 0.0, 0.64)
const FADE_IN := 0.15
const FADE_OUT := 0.3
## Fila: mensagens além disto são descartadas (as mais novas ficam).
const QUEUE_MAX := 3
const POPUPS := 3
const POPUP_SECONDS := 0.9
const POPUP_RISE := 12.0
## Margem lateral do texto dentro da faixa e espaço entre a faixa e o que está acima dela.
const PAD := 6.0
const GAP := 3.0
## Sinal de menos tipográfico (U+2212); sem ele na fonte, o hífen.
const MINUS := "\u2212"

## Por Kind: segundos na tela e a cor de destaque (fios da faixa e brilho do título).
const SECONDS: Array[float] = [ANNOUNCE_SECONDS, CLEAR_SECONDS, WALL_SECONDS, CLEAR_SECONDS, GOLDEN_SECONDS,
		GOLDEN_END_SECONDS]
const ACCENTS: Array[Color] = [UiTheme.CYAN, UiTheme.GOLD, UiTheme.CORAL, UiTheme.MINT, UiTheme.GOLD, UiTheme.GOLD]

var reduced := false
## Ecos de Estilo do trecho que fechou (HudGain.take_echoes): a faixa de trecho vencido pede na hora.
var echo_source := Callable()

var _band: ColorRect
var _lines: Array[ColorRect] = []
var _box: VBoxContainer
var _row1: HBoxContainer
var _row2: HBoxContainer
var _title: Label
var _stamp: Label
var _detail: Label
var _grade: Label
var _bonus: Label
var _delta: Label
var _echo: Label
var _queue: Array[Dictionary] = []
var _current: Dictionary = {}
var _left: float = 0.0
var _total: float = 1.0
## Faixa livre do campo (x de dentro, x de fora) e o topo mais alto possível (abaixo do placar e da pausa).
var _lane := Vector2.ZERO
var _base_top: float = 0.0
var _field := Rect2()
var _top: float = -1.0
var _popups: Array[Label] = []
var _popup_t: Array[float] = []
var _popup_y: Array[float] = []
## Contador do cardume da Corrente Dourada (vazio fora dela) e o brilho do último acerto (s).
var _count: Label
var _count_flash: float = 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Os "+FORMAÇÃO" por baixo da faixa: nunca escondem a parcial.
	for i: int in range(POPUPS):
		var p := UiTheme.heading("", UiTheme.SMALL_SIZE, UiTheme.MINT)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_theme_color_override("font_outline_color", UiTheme.ABYSS)
		p.add_theme_constant_override("outline_size", 3)
		p.visible = false
		add_child(p)
		_popups.append(p)
		_popup_t.append(0.0)
		_popup_y.append(0.0)
	_band = HudKit.ignore(ColorRect.new()) as ColorRect
	_band.visible = false
	add_child(_band)
	for i: int in range(2):
		var line := HudKit.ignore(ColorRect.new()) as ColorRect
		_band.add_child(line)
		_lines.append(line)
	_box = HudKit.ignore(VBoxContainer.new()) as VBoxContainer
	_box.add_theme_constant_override("separation", 0)
	_box.visible = false
	add_child(_box)
	_row1 = HudKit.ignore(HBoxContainer.new()) as HBoxContainer
	_row1.alignment = BoxContainer.ALIGNMENT_CENTER
	_row1.add_theme_constant_override("separation", 8)
	_box.add_child(_row1)
	_title = _text(_row1, UiTheme.FONT_SIZE, UiTheme.WHITE, true)
	_stamp = _text(_row1, UiTheme.SMALL_SIZE, UiTheme.CYAN, false)
	_row2 = HudKit.ignore(HBoxContainer.new()) as HBoxContainer
	_row2.alignment = BoxContainer.ALIGNMENT_CENTER
	_row2.add_theme_constant_override("separation", 6)
	_box.add_child(_row2)
	_detail = _text(_row2, UiTheme.SMALL_SIZE, UiTheme.TEXT, false)
	_grade = _text(_row2, UiTheme.FONT_SIZE, UiTheme.WHITE, true)
	_bonus = _text(_row2, UiTheme.SMALL_SIZE, UiTheme.GOLD, true)
	_delta = _text(_row2, UiTheme.SMALL_SIZE, UiTheme.CYAN, true)
	_echo = _text(_box, UiTheme.SMALL_SIZE, UiTheme.CYAN, true)
	_echo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_echo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_count = _text(self, UiTheme.SMALL_SIZE, UiTheme.GOLD, true)
	_count.visible = false


func _ready() -> void:
	# Versalete: caixa alta com as letras um pouco abertas (a fonte não tem small caps; no CJK não muda nada).
	var font := _title.get_theme_font(&"font")
	if font != null:
		var spaced := FontVariation.new()
		spaced.base_font = font
		spaced.spacing_glyph = 1
		_title.add_theme_font_override(&"font", spaced)


func _text(parent: Control, font_size: int, color: Color, bold: bool) -> Label:
	var l := UiTheme.heading("", font_size, color) if bold else UiTheme.label("", font_size, color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_outline_color", UiTheme.ABYSS)
	l.add_theme_constant_override("outline_size", 3)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


## Lugar da faixa: `lane_left`..`lane_right` é a largura livre do campo; `top` o mais alto que ela pode ir.
func place(field: Rect2, top: float, lane_left: float, lane_right: float) -> void:
	_field = field
	_base_top = top
	_lane = Vector2(lane_left, lane_right)
	if not _current.is_empty():
		_fit()
		_top = _base_top
		_layout_band()


# --- Mensagens -------------------------------------------------------------------------------

## Começo de trecho: o nome traduzido e a altura atual (vazia nos modos sem Carta).
func announce(name: String, altitude: String) -> void:
	_push({"kind": Kind.ANNOUNCE, "title": name, "stamp": altitude})


## Trecho vencido. `kills` é a fração abatida (0..1; aceita 0..100), `grade` a letra (C a SS) e `delta` a parcial
## contra o recorde (null: sem referência, não aparece).
func cleared(name: String, altitude: String, kills: float, grade: String, bonus: int, delta: Variant) -> void:
	_push({"kind": Kind.CLEAR, "title": name, "stamp": altitude, "kills": kills, "grade": grade, "bonus": bonus,
			"delta": delta, "echoes": echo_source.call() if echo_source.is_valid() else []})


func wall_warn() -> void:
	var msg := {"kind": Kind.WALL_WARN, "title": tr("hud.wall_warn")}
	# Perigo fura a fila e corta o que estiver na tela.
	_queue.push_front(msg)
	_current = {}
	_next()


func wall_clear(bonus: int) -> void:
	_push({"kind": Kind.WALL_CLEAR, "title": tr("hud.wall_clear"), "bonus": bonus})


## Corrente Dourada aberta: o título em ouro e a dica.
func golden_start() -> void:
	_push({"kind": Kind.GOLDEN_START, "title": tr("hud.golden_start"), "detail": tr("hud.golden_hint")})


## Fim da Corrente Dourada: peixes acertados de `total`, o bônus e, na perfeita, o oricalco.
func golden_end(hit: int, total: int, perfect: bool, bonus: int, orichalcum: int) -> void:
	_push({"kind": Kind.GOLDEN_END, "title": tr("hud.golden_perfect") if perfect else tr("hud.golden_start"),
			"detail": tr("hud.golden_count") % [hit, total], "bonus": bonus,
			"stamp": tr("hud.golden_orichalcum") % orichalcum if orichalcum > 0 else ""})


## Contador do cardume (GameHud.refresh): à vista só com `on`; pisca a cada peixe novo.
func golden_count(hit: int, total: int, on: bool) -> void:
	if not on:
		_count.visible = false
		return
	var text := tr("hud.golden_counter") % [hit, total]
	if text != _count.text:
		if _count.visible:
			_count_flash = 0.35
		_count.text = text
		_count.reset_size()
		_count.size = _count.get_combined_minimum_size()
	_count.visible = true


func _push(msg: Dictionary) -> void:
	_queue.append(msg)
	while _queue.size() > QUEUE_MAX:
		_queue.pop_front()
	# Entra no próximo tick (no mesmo quadro: o Game passa os eventos antes do GameHud.refresh), que sabe se a fila
	# espera.


func _next() -> void:
	if _queue.is_empty():
		_current = {}
		_band.visible = false
		_box.visible = false
		return
	_current = _queue.pop_front()
	var kind: int = _current["kind"]
	_total = SECONDS[kind]
	_left = _total
	_fill(kind)
	_band.visible = true
	_box.visible = true
	_fit()
	_top = _base_top
	_layout_band()
	_apply_alpha()


func _fill(kind: int) -> void:
	var accent := ACCENTS[kind]
	_title.text = String(_current["title"]).to_upper()
	var golden := kind == Kind.GOLDEN_START or kind == Kind.GOLDEN_END
	var title_color := UiTheme.GOLD.lerp(UiTheme.WHITE, 0.3) if golden else UiTheme.WHITE
	_title.add_theme_color_override("font_color", UiTheme.CORAL.lerp(UiTheme.WHITE, 0.45) if kind == Kind.WALL_WARN else
			(UiTheme.MINT if kind == Kind.WALL_CLEAR else title_color))
	_title.add_theme_color_override("font_shadow_color", Color(accent, 0.5))
	_stamp.text = String(_current.get("stamp", ""))
	_stamp.visible = not _stamp.text.is_empty()
	_stamp.add_theme_color_override("font_color", UiTheme.GOLD if golden else UiTheme.CYAN)
	_band.color = Color(0.22, 0.02, 0.07, 0.62) if kind == Kind.WALL_WARN else (GOLDEN_BAND if golden else
			Color(UiTheme.ABYSS, 0.6))
	for line: ColorRect in _lines:
		line.color = Color(accent, 0.6)
	var bonus := int(_current.get("bonus", 0))
	_bonus.text = "+%s" % Locale.format_number(bonus) if bonus > 0 else ""
	_bonus.visible = bonus > 0
	_detail.visible = kind == Kind.CLEAR or golden
	if golden:
		_detail.text = String(_current.get("detail", ""))
	_grade.visible = kind == Kind.CLEAR and not String(_current.get("grade", "")).is_empty()
	_delta.visible = false
	if kind == Kind.CLEAR:
		var kills := float(_current.get("kills", 0.0))
		var pct := roundi(kills * 100.0 if kills <= 1.0 else kills)
		var grade := String(_current.get("grade", ""))
		_detail.text = tr("hud.section_kills") % pct + (" ·" if _grade.visible else "")
		_grade.text = grade
		_grade.add_theme_color_override("font_color", Grade.color(maxi(0, Grade.LETTERS.find(grade))))
		var delta: Variant = _current.get("delta")
		if delta != null:
			_delta.visible = true
			_delta.text = delta_text(int(delta), _title.get_theme_font(&"font"))
			_delta.add_theme_color_override("font_color", UiTheme.CYAN if int(delta) >= 0 else UiTheme.CORAL)
	_row2.visible = _detail.visible or _bonus.visible or _delta.visible
	_echo.text = echo_text(_current.get("echoes", []))
	_echo.visible = not _echo.text.is_empty()
	if _echo.visible:
		_echo.add_theme_color_override("font_color", StyleCallouts.COLORS[_best_echo(_current["echoes"])["tier"]])


## Resumo dos Ecos de um trecho: "Ecos ×3 · Dança das balas" (o mais alto; no empate, o último), sem a exclamação da
## frase. Vazio sem Ecos.
static func echo_text(echoes: Array) -> String:
	if echoes.is_empty():
		return ""
	var best := _best_echo(echoes)
	var phrase := TranslationServer.translate(String(best.get("key", "")))
	# Troca o número à mão: uma frase sem "%d" (ou o texto ainda sem tradução) não quebra o resumo.
	phrase = phrase.replace("%d", str(int(best.get("arg", 0))))
	phrase = phrase.trim_prefix("¡").trim_suffix("!").trim_suffix("！").strip_edges()
	var count := TranslationServer.translate("hud.section_echoes").replace("%d", str(echoes.size()))
	return "%s · %s" % [count, phrase]


static func _best_echo(echoes: Array) -> Dictionary:
	var best: Dictionary = echoes[0]
	for e: Variant in echoes:
		if int((e as Dictionary).get("tier", 0)) >= int(best.get("tier", 0)):
			best = e
	return {"key": best.get("key", ""), "arg": best.get("arg", 0), "tier": clampi(int(best.get("tier", 0)), 0, 3)}


## "+12.400" ou "−3.100" (o menos tipográfico quando a fonte tem; senão o hífen).
static func delta_text(delta: int, font: Font = null) -> String:
	var minus := MINUS if font == null or font.has_char(MINUS.unicode_at(0)) else "-"
	return ("+" if delta >= 0 else minus) + Locale.format_number(absi(delta))


## Tamanho e lugar da faixa para o texto atual: o título encolhe e, se ainda não couber, quebra em duas linhas.
func _fit() -> void:
	var room := maxf(40.0, _lane.y - _lane.x - 2.0 * PAD)
	_title.add_theme_font_size_override(&"font_size", UiTheme.scaled(UiTheme.FONT_SIZE))
	_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	_title.custom_minimum_size.x = 0.0
	# O resumo dos Ecos corta com reticências no que não couber (sem ele a faixa ficaria larga demais).
	var font := _echo.get_theme_font(&"font")
	var natural := font.get_string_size(_echo.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			_echo.get_theme_font_size(&"font_size")).x + 2.0 if font != null else 0.0
	_echo.custom_minimum_size.x = minf(natural, room)
	_box.reset_size()
	if _box.get_combined_minimum_size().x > room:
		_title.add_theme_font_size_override(&"font_size", UiTheme.scaled(UiTheme.SMALL_SIZE))
		_box.reset_size()
	if _box.get_combined_minimum_size().x > room:
		var stamp_w := _stamp.get_combined_minimum_size().x + 8.0 if _stamp.visible else 0.0
		_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_title.custom_minimum_size.x = room - stamp_w
	_box.reset_size()
	# Arruma as linhas já (o contêiner só arrumaria no quadro seguinte, com o texto novo no lugar velho).
	for c: Container in [_box, _row1, _row2]:
		c.notification(Container.NOTIFICATION_SORT_CHILDREN)


## Uma vez por quadro (GameHud.refresh): conta o tempo, desce a faixa para baixo do que estiver no alto do campo
## (`above`: barra do chefe, rádio, selo do poder, objetivo) e anda os "+FORMAÇÃO". Com `hold` a fila não anda (a
## mensagem na tela termina; a próxima espera), menos o aviso da Muralha.
func tick(delta: float, above: Array[Control] = [], hold: bool = false) -> void:
	_tick_popups(delta)
	_tick_band(delta, above, hold)
	# Depois da faixa: o contador vai para baixo dela já no lugar deste quadro.
	_tick_count(delta, above)


func _tick_band(delta: float, above: Array[Control], hold: bool) -> void:
	if _current.is_empty() and not hold and not _queue.is_empty():
		_next()
	if _current.is_empty():
		return
	_left -= delta
	if _left <= 0.0:
		_current = {}
		if not hold:
			_next()
		if _current.is_empty():
			_band.visible = false
			_box.visible = false
			return
	var top := _base_top
	var h := _box.size.y + 6.0
	for c: Control in above:
		if c == null or not c.is_visible_in_tree():
			continue
		var r := c.get_global_rect()
		if r.end.x > _lane.x and r.position.x < _lane.y and r.end.y > top and r.position.y < top + h + GAP:
			top = r.end.y + GAP
	if top != _top:
		_top = top
		_layout_band()
	_apply_alpha()


## Contador do cardume: logo abaixo da faixa quando ela está à vista, senão no lugar dela (abaixo do que estiver no
## alto do campo), centrado na faixa livre.
func _tick_count(delta: float, above: Array[Control]) -> void:
	if not _count.visible:
		return
	_count_flash = maxf(0.0, _count_flash - delta)
	_count.add_theme_color_override("font_color", UiTheme.GOLD.lerp(UiTheme.WHITE, _count_flash / 0.35))
	var top := _base_top
	if _band.visible:
		# A faixa ou o texto dela (que pode estar mais alto que ela no quadro em que a mensagem troca).
		top = maxf(_band.position.y + _band.size.y, _box.position.y + _box.size.y + 3.0) + GAP
	else:
		var h := _count.size.y
		for c: Control in above:
			if c == null or not c.is_visible_in_tree():
				continue
			var r := c.get_global_rect()
			if r.end.x > _lane.x and r.position.x < _lane.y and r.end.y > top and r.position.y < top + h + GAP:
				top = r.end.y + GAP
	_count.position = Vector2(floorf((_lane.x + _lane.y - _count.size.x) * 0.5), top).floor()


func _layout_band() -> void:
	var s := _box.size
	var h := s.y + 6.0
	_band.position = Vector2(_lane.x, _top)
	_band.size = Vector2(_lane.y - _lane.x, h)
	_lines[0].position = Vector2.ZERO
	_lines[0].size = Vector2(_band.size.x, 1.0)
	_lines[1].position = Vector2(0.0, h - 1.0)
	_lines[1].size = Vector2(_band.size.x, 1.0)
	_box.position = Vector2(floorf((_lane.x + _lane.y - s.x) * 0.5), _top + 3.0)


## Entra em FADE_IN, apaga em FADE_OUT; sem "reduzir movimento", o texto desliza 4 unidades ao entrar.
func _apply_alpha() -> void:
	var shown := _total - _left
	var a := clampf(minf(shown / FADE_IN, _left / FADE_OUT), 0.0, 1.0)
	_band.modulate.a = a
	_box.modulate.a = a
	if _top >= 0.0:
		_box.position.y = _top + 3.0 + (0.0 if reduced else roundf(4.0 * (1.0 - minf(1.0, shown / FADE_IN))))


# --- Formação --------------------------------------------------------------------------------

## "+FORMAÇÃO" em `at` (coordenadas do HUD), dentro do campo; a mais velha cede a vez.
func formation(at: Vector2) -> Label:
	var pick := 0
	for i: int in range(POPUPS):
		if not _popups[i].visible:
			pick = i
			break
		if _popup_t[i] > _popup_t[pick]:
			pick = i
	var p := _popups[pick]
	p.text = tr("hud.formation")
	p.reset_size()
	var s := p.get_combined_minimum_size()
	p.size = s
	var room := _field if _field.has_area() else get_rect()
	var x := clampf(at.x - s.x * 0.5, room.position.x + 2.0, room.end.x - s.x - 2.0)
	var y := clampf(at.y - s.y - 6.0, room.position.y + POPUP_RISE, room.end.y - s.y - 2.0)
	# Embaixo da faixa quando ela está à vista e o ponto cai nela (a subida não volta para cima dela).
	var band := Rect2(_band.position, _band.size)
	if _band.visible and band.intersects(Rect2(x, y - POPUP_RISE, s.x, s.y + POPUP_RISE)):
		y = band.end.y + POPUP_RISE + 2.0
	p.position = Vector2(x, y).floor()
	p.visible = true
	p.modulate.a = 1.0
	_popup_t[pick] = 0.0
	_popup_y[pick] = p.position.y
	return p


func _tick_popups(delta: float) -> void:
	for i: int in range(POPUPS):
		var p := _popups[i]
		if not p.visible:
			continue
		_popup_t[i] += delta
		var u := _popup_t[i] / POPUP_SECONDS
		if u >= 1.0:
			p.visible = false
			continue
		p.modulate.a = 1.0 if u < 0.6 else 1.0 - (u - 0.6) / 0.4
		if not reduced:
			p.position.y = roundf(_popup_y[i] - POPUP_RISE * (1.0 - (1.0 - u) * (1.0 - u)))


# --- Leitura (testes) ------------------------------------------------------------------------

## Faixa à vista (o Profundímetro esconde o rótulo dele quando encosta nela).
func band() -> Control:
	return _band


## Rótulos à vista da faixa (testes de layout: cabem na área segura e não encostam em nada).
func visible_labels() -> Array[Control]:
	var out: Array[Control] = []
	for l: Label in [_title, _stamp, _detail, _grade, _bonus, _delta, _echo, _count]:
		if l.is_visible_in_tree():
			out.append(l)
	return out


## Tipo da mensagem na tela (-1 sem nenhuma), o texto das partes e quantas esperam.
func showing() -> int:
	return -1 if _current.is_empty() else int(_current["kind"])


func title_text() -> String:
	return _title.text


func stamp_text() -> String:
	return _stamp.text if _stamp.visible else ""


func delta_label() -> Label:
	return _delta


func echo_label() -> Label:
	return _echo


## Contador do cardume (testes).
func count_label() -> Label:
	return _count


func queued() -> int:
	return _queue.size()


func popups_live() -> int:
	return _popups.filter(func(p: Label) -> bool: return p.visible).size()
