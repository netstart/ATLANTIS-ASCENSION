class_name ArrivalTally
extends Control
## Chegada com contagem (1.43, plano .ai/09 item R, fechando com o rompimento do Pilar B3): enquanto a nave sobe no
## pós-combustor da saída (SimOutro, &"outro_rise"), um painel de vidro sobre o cenário, ainda no mundo do jogo e antes
## de qualquer menu, mostra o que a subida rendeu, linha por linha, somando no placar com um tique e um tom que sobe:
##   Trechos (o bônus de cada trecho vencido e as notas), Muralhas (atravessadas, quantas perfeitas), Formações (o
##   "+FORMAÇÃO" inteiro) e Resgate (cápsulas e o bônus de cápsula com a escolta cheia; Atlantes e drones na escolta),
##   e por fim as estrelas da missão ("Sem dano" quando o casco não foi tocado).
## Só apresentação: tudo já foi pago pela Sim no seu passo (SimSections, Hazards, SimSquad). A contagem lê os eventos
## que o Game repassa e mostra o placar como `placar da Sim - o que ainda falta contar`; no fim ele é o placar da Sim
## (coletáveis que chegam durante a subida entram na base). Nenhuma regra de pontos é nova.
## Tempo: começa na arrancada e cabe na saída (subida mais Game.OUTRO_DELAY), comprimindo as linhas (tique mais
## rápido) até ROW_MIN; só o que passar disso atrasa o resultado, no máximo MAX_EXTRA. Na última missão do capítulo a
## soma fecha junto com o rompimento (AscentPace.BREACH_S) e o resultado vem logo depois. Toque, clique ou tecla pula
## para os valores finais, mas só depois que a primeira linha apareceu (quem ainda martela o tiro do chefe não pula).
## Só nas vitórias com saída; o Game desliga no bot e nos replays. No co-op LAN cada aparelho conta sozinho (é só
## visão, nada aqui volta para a Sim). "Reduzir movimento" troca o deslize e os saltos por fade.

enum Row { SECTIONS, WALLS, FORMATIONS, RESCUE }

const LEAD := 0.2
const ROW_S := 0.4
## Mais rápido que isto a linha não se lê: daí em diante a contagem atrasa o resultado em vez de comprimir.
const ROW_MIN := 0.22
## A conta de uma linha ocupa esta parte do tempo dela; o resto é respiro antes da próxima.
const COUNT_PART := 0.8
const HOLD := 0.4
const MAX_EXTRA := 0.8
const TICK_GAP := 0.055
const MAX_WIDTH := 220.0
## Topo do painel no campo (fração da altura).
const TOP := 0.36
const SLIDE := 6.0
## Opacidade do fundo do painel.
const ALPHA := 0.72
const MAJOR: Array[int] = [0, 2, 4, 5, 7, 9, 11, 12]
const TICK := "fx_tally_tick"
const TONE := "fx_tally_tone"

## Liga a contagem (o Game liga fora do bot e dos replays; testes e capturas ligam à mão).
var enabled: bool = false
var reduced: bool = false

var _game: Game
var _points: Array[int] = [0, 0, 0, 0]
var _grades: Array[String] = []
var _walls: int = 0
var _perfect: int = 0
var _formations: int = 0
## Linhas mostradas (Row), o valor já contado de cada uma e se o tom do fim dela já soou (a das estrelas é a última).
var _rows: Array[int] = []
var _counted: Array[int] = []
var _toned: Array[bool] = []
var _stars: Array[bool] = []
var _t: float = -1.0
var _row_s: float = ROW_S
var _length: float = 0.0
var _speed: float = 1.0
var _tick_left: float = 0.0
var _total_popped: bool = false
var _place_key := Rect2()

var _panel: PanelContainer
var _box: VBoxContainer
var _title: Label
var _lines: Array[HBoxContainer] = []
var _values: Array[Label] = []
var _pips: StarPips
var _total: Label
var _total_row: HBoxContainer
var _pop: Tween


## O Game cria e pendura na camada dos Ecos (sobre o campo, por baixo dos painéis do HUD).
func attach(game: Game, parent: Control) -> void:
	_game = game
	enabled = not game.use_bot and game.playback == null
	reduced = UiFx.reduced()
	theme = game.hud().theme
	parent.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


# --- Eventos da Sim (o Game repassa) ---------------------------------------------------------

func on_event(ev: Dictionary) -> void:
	match StringName(ev["type"]):
		&"section_clear":
			_points[Row.SECTIONS] += int(ev.get("bonus", 0))
			_grades.append(String(ev.get("grade", "")))
		&"wall_clear":
			_points[Row.WALLS] += int(ev.get("bonus", 0))
			_walls += 1
			_perfect += 1 if bool(ev.get("perfect", false)) else 0
		&"formation_clear":
			_points[Row.FORMATIONS] += int(ev.get("bonus", 0))
			_formations += 1
		&"capsule":
			# O mesmo valor que Hazards.collect_capsule somou no passo (o evento não traz os pontos).
			_points[Row.RESCUE] += int(Hazards.CAPSULE_POINTS * int(ev.get("combo", 1)) * _game.sim.scoring.point_mult)
		&"pod_bonus":
			_points[Row.RESCUE] += int(ev.get("score", 0))
		&"outro_rise":
			if enabled and _t < 0.0:
				_start()


## Pontos de cada linha (Row) vistos até agora (testes).
func points() -> Array[int]:
	return _points.duplicate()


## A contagem está na tela (começou e o resultado ainda não veio).
func active() -> bool:
	return _t >= 0.0


## Toda linha já contada (o placar mostrado é o da Sim).
func counted() -> bool:
	return _t >= 0.0 and _t >= _count_end()


## Placar mostrado agora: o da Sim menos o que ainda falta contar.
func shown_total() -> int:
	var left := 0
	for i: int in range(_rows.size()):
		left += _points[_rows[i]] - _counted[i]
	return _game.sim.scoring.score - left


## Segundos de contagem que ainda faltam (tempo real).
func remaining() -> float:
	return maxf(0.0, (_length - _t) / _speed) if _t >= 0.0 else 0.0


## A Sim terminou: quanto esperar antes do resultado (Game.OUTRO_DELAY sem contagem). Se a contagem ainda passaria do
## teto, ela acelera para terminar nele.
func finish_delay(base: float) -> float:
	if _t < 0.0:
		return base
	var left := _length - _t
	if left / _speed > base + MAX_EXTRA:
		_speed = left / (base + MAX_EXTRA)
	return maxf(base, remaining())


## Toque ou tecla: tudo contado de uma vez (o tom final soa uma vez).
func skip() -> void:
	if _t < 0.0 or counted():
		return
	_t = _count_end()
	_tick_left = 0.0
	_update(true)


## Toque e tecla só pulam depois que a primeira linha apareceu.
func armed() -> bool:
	return _t >= LEAD + _row_s


func _unhandled_input(event: InputEvent) -> void:
	if not armed() or counted() or event.is_echo() or event.is_action_pressed("pause"):
		return
	var press := event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed \
			or event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			or event is InputEventKey and (event as InputEventKey).pressed \
			or event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed
	if press:
		skip()
		get_viewport().set_input_as_handled()


# --- Contagem --------------------------------------------------------------------------------

func _start() -> void:
	var sim := _game.sim
	_rows.clear()
	for r: int in range(_points.size()):
		if _points[r] > 0 or r == Row.WALLS and _walls > 0:
			_rows.append(r)
	if _rows.is_empty():
		return
	_counted.clear()
	_toned.clear()
	_counted.resize(_rows.size())
	_counted.fill(0)
	_toned.resize(_rows.size() + 1)
	_toned.fill(false)
	var live := LiveGain.stars(sim)
	_stars = [true, live[LiveGain.Star.FLAWLESS], live[LiveGain.Star.MARKED], live[LiveGain.Star.OBJECTIVE]]
	# Orçamento em tempo real: o resto da subida (no Turbo e em 2x/3x anda mais rápido), o respiro do Game e o teto.
	var rate := maxf(1.0, GameClock.speed * GameClock.turbo)
	var rise_left := float(SimOutro.RISE_FRAMES - maxi(0, sim.outro.rise)) / 60.0 / rate
	var budget := rise_left + Game.OUTRO_DELAY
	var n := _rows.size() + 1
	var breach := AscentPace.breach_target(sim.mission) != &""
	# A soma fecha no rompimento (tempo real, não anda mais rápido no Turbo) ou a tempo do respiro final.
	var close := AscentPace.BREACH_S if breach else budget - HOLD
	_row_s = clampf((close - LEAD) / n, ROW_MIN, ROW_S)
	_length = (maxf(_count_end_for(n), AscentPace.BREACH_S) if breach else _count_end_for(n)) + HOLD
	_speed = 1.0
	_t = 0.0
	_tick_left = 0.0
	_build()
	visible = true
	var score := _game.hud().score_label()
	create_tween().tween_property(score, "self_modulate:a", 0.0, 0.2)
	_update(false)


func _count_end() -> float:
	return _count_end_for(_rows.size() + 1)


func _count_end_for(n: int) -> float:
	return LEAD + n * _row_s


func _process(delta: float) -> void:
	if _t < 0.0 or _game.paused:
		return
	var before := counted()
	_t = minf(_length, _t + delta * _speed)
	_tick_left -= delta
	_update(not before and counted())


## Linha `i` (as estrelas são a última): começo e parte já contada (0 a 1).
func _row_u(i: int) -> float:
	return clampf((_t - LEAD - i * _row_s) / (_row_s * COUNT_PART), 0.0, 1.0)


func _update(finale: bool) -> void:
	_place()
	var a := clampf(_t / LEAD, 0.0, 1.0)
	_panel.modulate.a = a
	_panel.position.y = _base_y() + (0.0 if reduced else roundf(SLIDE * (1.0 - a)))
	var ticking := false
	var n := _rows.size()
	for i: int in range(n + 1):
		var line := _lines[i]
		var started := _t >= LEAD + i * _row_s
		line.modulate.a = 1.0 if started else 0.0
		var u := _row_u(i)
		if started and u < 1.0:
			ticking = true
		if i < n:
			var e := 1.0 - (1.0 - u) * (1.0 - u)
			_counted[i] = _points[_rows[i]] if u >= 1.0 else roundi(_points[_rows[i]] * e)
			_values[i].text = "+" + Locale.format_number(_counted[i])
		else:
			_pips.lit = int(ceilf(u * 4.0)) if started else 0
		if u >= 1.0 and not _toned[i]:
			_toned[i] = true
			if not finale:
				AudioManager.play(TONE, pow(2.0, MAJOR[mini(i, MAJOR.size() - 1)] / 12.0), 0.0, -8.0)
	if ticking and _tick_left <= 0.0 and not finale:
		_tick_left = TICK_GAP / _speed
		AudioManager.play(TICK, 1.0 + 0.4 * _row_u(mini(n, int((_t - LEAD) / _row_s))), 0.02, -12.0)
	_total.text = Locale.format_number(shown_total())
	if counted() and not _total_popped:
		_total_popped = true
		AudioManager.play(TONE, 2.0, 0.0, -5.0)
		_total.add_theme_color_override("font_color", UiTheme.GOLD)
		if not reduced:
			_total.pivot_offset = _total.size * 0.5
			_pop = HudKit.pop(_total, _pop, 1.15, Color(1, 1, 1, 1), Color(1, 1, 1, 1), 0.3)


func _base_y() -> float:
	return floorf(size.y * TOP)


## Na faixa livre do campo (GameHud.free_lane: sem o Profundímetro e a pilha de botões), centrado, no TOP do campo.
func _place() -> void:
	var hud := _game.hud()
	var lane := hud.free_lane
	if lane == _place_key and _panel.size.x > 0.0:
		return
	_place_key = lane
	var field: Rect2 = hud.layout.get("field", Rect2(Vector2.ZERO, size))
	var width := floorf(minf(MAX_WIDTH, lane.size.x))
	_panel.custom_minimum_size.x = width
	_panel.size = Vector2(width, 0)
	_panel.reset_size()
	_panel.position = Vector2(lane.position.x - field.position.x + floorf((lane.size.x - width) * 0.5), _base_y())


# --- Painel ----------------------------------------------------------------------------------

func _build() -> void:
	if _panel != null:
		_panel.queue_free()
	_lines.clear()
	_values.clear()
	# Vidro mais aberto que o dos painéis do HUD: o cenário (a subida, o rompimento) segue à vista por trás.
	_panel = HudKit.ignore(PanelContainer.new()) as PanelContainer
	var box := UiTheme.panel_box(UiTheme.GOLD, ALPHA)
	box.content_margin_left = 9.0
	box.content_margin_right = 9.0
	box.content_margin_top = 5.0
	box.content_margin_bottom = 6.0
	box.shadow_size = 6
	box.shadow_color = Color(0, 0, 0, 0.35)
	_panel.add_theme_stylebox_override("panel", box)
	add_child(_panel)
	_box = HudKit.ignore(VBoxContainer.new()) as VBoxContainer
	_box.add_theme_constant_override("separation", 1)
	_panel.add_child(_box)
	_title = _text(_box, UiTheme.SMALL_SIZE, UiTheme.CYAN, true)
	_title.text = tr("tally.title").to_upper()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for r: int in _rows:
		var value := _text(_line(_name(r), _detail(r), UiTheme.TEXT_DIM), UiTheme.FONT_SIZE, UiTheme.GOLD, true)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_values.append(value)
	var flawless: bool = _stars[LiveGain.Star.FLAWLESS]
	var stars := _line(tr("tally.stars"), tr("tally.flawless") if flawless else "", UiTheme.MINT)
	_pips = StarPips.new()
	_pips.stars = _stars
	stars.add_child(_pips)
	var rule := HudKit.ignore(ColorRect.new()) as ColorRect
	rule.color = Color(UiTheme.GOLD, 0.45)
	rule.custom_minimum_size = Vector2(0, 1)
	_box.add_child(rule)
	_total_row = HudKit.ignore(HBoxContainer.new()) as HBoxContainer
	_box.add_child(_total_row)
	var caption := _text(_total_row, UiTheme.FONT_SIZE, UiTheme.TEXT, true)
	caption.text = tr("tally.total")
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.clip_text = true
	_total = _text(_total_row, UiTheme.HEADING_SIZE, UiTheme.WHITE, true)
	_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place_key = Rect2()


func _line(title: String, detail: String, accent: Color) -> HBoxContainer:
	var line := HudKit.ignore(HBoxContainer.new()) as HBoxContainer
	line.add_theme_constant_override("separation", 5)
	_box.add_child(line)
	_lines.append(line)
	var name_label := _text(line, UiTheme.FONT_SIZE, UiTheme.WHITE, false)
	name_label.text = title
	var info := _text(line, UiTheme.SMALL_SIZE, accent, false)
	info.text = detail
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	info.clip_text = true
	return line


func _name(r: int) -> String:
	match r:
		Row.SECTIONS:
			return tr("tally.sections")
		Row.WALLS:
			return tr("tally.walls")
		Row.FORMATIONS:
			return tr("tally.formations")
	return tr("tally.rescue")


func _detail(r: int) -> String:
	match r:
		Row.SECTIONS:
			return " ".join(_grades)
		Row.WALLS:
			return tr("tally.perfect") % [_perfect, _walls]
		Row.FORMATIONS:
			return "×%d" % _formations
	var sim := _game.sim
	var text := tr("tally.rescued") % sim.rescued if sim.rescued > 0 else ""
	var drones := SimSquad.count(sim)
	if drones > 0:
		text += (" · " if not text.is_empty() else "") + tr("tally.drones") % drones
	return text


func _text(parent: Control, font_size: int, color: Color, bold: bool) -> Label:
	var l := UiTheme.heading("", font_size, color) if bold else UiTheme.label("", font_size, color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_outline_color", UiTheme.ABYSS)
	l.add_theme_constant_override("outline_size", 3)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


## As 4 estrelas da missão (as do resultado: LiveGain.final_stars), acendendo uma a uma até `lit`.
class StarPips:
	extends Control

	const SIDE := 9.0
	const GAP := 2.0

	var stars: Array[bool] = []
	var lit: int = 0:
		set(value):
			if value != lit:
				lit = value
				queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(4.0 * SIDE + 3.0 * GAP, SIDE + 2.0)

	func _draw() -> void:
		for i: int in range(4):
			var c := Vector2(SIDE * 0.5 + i * (SIDE + GAP), size.y * 0.5)
			var pts := PackedVector2Array()
			for k: int in range(10):
				pts.append(c + Vector2.from_angle(-PI * 0.5 + PI * k / 5.0) * (SIDE * 0.5 if k % 2 == 0 else SIDE * 0.225))
			var on := i < lit and i < stars.size() and stars[i]
			draw_colored_polygon(pts, UiTheme.GOLD if on else Color(UiTheme.ABYSS, 0.55))
			draw_polyline(pts + PackedVector2Array([pts[0]]), Color(UiTheme.ABYSS, 0.9) if on
					else Color(UiTheme.TEXT_DIM, 0.9), 1.0)
