class_name HudDepthGauge
extends Control
## Profundímetro da partida (plano .ai/09, Pilar A): "quanto falta?" sem texto. Um trilho fino na borda do campo
## oposta aos botões (no PC deitado, grande, no painel da esquerda, com o nome do estrato), com a nave subindo
## pelo progresso da fase (Sim.progress), os marcos do roteiro (elite, chefe, clima, cápsula e o fim) e os traços
## "Quase lá" da missão: coral onde a última tentativa caiu, dourado no melhor progresso (AscentRecord).
## Na 1.40 (Pilar C e itens H e I): tiques nas fronteiras dos trechos, uma bandeirola coral em cada Muralha desde o
## começo da fase (com o trecho dela tingido no trilho) e o Fantasma do recorde, um traço translúcido violeta que
## sobe junto.
## Na 1.44 (item P): a janela da Corrente Dourada tingida de ouro no trilho, com um brilho de quatro pontas no começo;
## se o cardume não vier (trecho II com dano), o ouro apaga.
## Na 1.45 (item S): a Bifurcação da m2 é um garfo no trilho, na passagem da linha dos portões: um galho menta à
## esquerda (Corrente Calma) e um violeta à direita (Corrente Funda). A Muralha extra da Funda aparece apagada até a
## escolha; depois o galho escolhido acende, o outro apaga, e a muralha some se o lado foi o calmo.
## Ao lado da nave, a altura na Carta da Ascensão (AscensionChart: o mesmo y do mapa). No Abismo Infinito, sem
## fim, vira um contador de profundidade sem teto, com o recorde.
##
## Só lê a Sim (nada aqui muda a partida). Orçamento: a cada quadro anda só a posição do marcador e o tamanho do
## preenchimento, quantizados ao pixel; texto e desenho (marcos, traços) mudam só quando o valor muda. Os nós
## ficam em coordenadas do HUD (este Control cobre o HUD inteiro e não pega toque).

## Trilho em retrato: largura (unidades do HUD; a regra do HUD pede ≤ 3) e distância do centro até a borda.
const RAIL := 3.0
const INSET := 5.0
## Faixa reservada na borda do campo (o marcador do objetivo fica para dentro dela).
const GUTTER := 10.0
## Trilho grande do painel do PC e o espaço mínimo do painel para recebê-lo.
const BIG_RAIL := 6.0
const PANEL_MIN := 90.0
## Opacidade em repouso; ao passar um marco acende por um instante.
const REST_ALPHA := 0.7
## Fim do trilho em retrato (fração do campo): acima da faixa em que a nave mais anda.
const BOTTOM := 0.74
const STAMP_SECONDS := 1.6
## Traço do Fantasma: translúcido (é uma lembrança, não um marco).
const GHOST_ALPHA := 0.55
## Marcos do roteiro que viram ícone (o resto dos eventos é miúdo demais para a régua).
const MILESTONES: Array[StringName] = [&"miniboss", &"boss", &"weather", &"capsule", &"end"]
const COLORS := {&"miniboss": UiTheme.VIOLET, &"boss": UiTheme.CORAL, &"weather": UiTheme.CYAN,
		&"capsule": UiTheme.MINT, &"end": UiTheme.GOLD}
## Cores dos dois ramos da Bifurcação (as mesmas dos portões, ForkGates, e das marcas da Carta).
const FORK_COLORS := {&"calm": UiTheme.MINT, &"deep": UiTheme.VIOLET}

## Altura e estrato ao lado da nave (no Abismo, a profundidade e o recorde).
var label: Label
## Nome do estrato no alto do trilho (só no painel do PC).
var title: Label

var _reduced := false
var _active := false
var _abyss := false
var _abyss_best: int = 0
var _depth_shown: int = -1
var _mission: StringName = &""
var _span := Vector2.ZERO
## Marcos: {"at": 0..1, "frame": passo de fase, "kind", "boss": bool, "done": bool}.
var _marks: Array[Dictionary] = []
## Fronteiras dos trechos (0..1, sem a do começo) e Muralhas ({"at", "end"}: começo e fim, 0..1).
var _ticks: Array[float] = []
var _walls: Array[Dictionary] = []
## Corrente Dourada ({"at", "end"}, 0..1) e o estado dela na partida (0 à frente, 1 nadando ou nadou, -1 pulada).
var _goldens: Array[Dictionary] = []
var _golden_state: int = 0
## Bifurcação: lugar do garfo (0..1; -1 sem garfo) e o ramo escolhido (&"" antes da escolha).
var _fork_at: float = -1.0
var _fork_branch: StringName = &""
var _fork_left: StringName = &"calm"
## Fantasma do recorde (Game._ghost_sim; null = sem Fantasma) e o y do traço dele.
var _ghost: Sim
var _ghost_y: int = -1
var _ghost_line: ColorRect
var _best: float = -1.0
var _last_death: float = -1.0
var _passed_coral := false
var _p: float = 0.0
var _py: int = -1
var _alt_shown: int = -2147483648
var _stratum_shown := "?"
## Geometria: centro x do trilho, topo e base, retrato (trilho fino no campo) ou painel, e o lado de dentro (+1: o
## texto vai para a direita do trilho; -1: para a esquerda).
var _x: float = 0.0
var _top: float = 0.0
var _bottom: float = 0.0
var _rail_w := RAIL
var _panel := false
var _inward: float = -1.0
var _rail: ColorRect
var _fill: ColorRect
var _marker: Control
var _pulse: Control
var _stamp: Label
var _stamp_tween: Tween
var _glow_tween: Tween
var _pulse_tween: Tween
## Controles do HUD que têm a vez sobre o rótulo e o carimbo (os do último refresh).
var _blockers: Array[Control] = []


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = REST_ALPHA
	_rail = HudKit.ignore(ColorRect.new()) as ColorRect
	_rail.color = Color(UiTheme.CYAN, 0.2)
	add_child(_rail)
	_fill = HudKit.ignore(ColorRect.new()) as ColorRect
	_fill.color = Color(UiTheme.CYAN, 0.85)
	add_child(_fill)
	_ghost_line = HudKit.ignore(ColorRect.new()) as ColorRect
	_ghost_line.color = Color(UiTheme.VIOLET, GHOST_ALPHA)
	_ghost_line.visible = false
	add_child(_ghost_line)
	_marker = HudKit.ignore(Control.new())
	_marker.draw.connect(_draw_marker)
	add_child(_marker)
	_pulse = HudKit.ignore(Control.new())
	_pulse.visible = false
	_pulse.draw.connect(func() -> void: _pulse.draw_arc(Vector2.ZERO, 5.0, 0.0, TAU, 18, UiTheme.WHITE, 1.0, true))
	add_child(_pulse)
	label = _text(UiTheme.SMALL_SIZE, UiTheme.TEXT)
	title = _text(UiTheme.FONT_SIZE, UiTheme.CYAN)
	_stamp = _text(UiTheme.FONT_SIZE, UiTheme.CORAL)
	_stamp.visible = false


func _ready() -> void:
	_reduced = UiFx.reduced()


func _text(font_size: int, color: Color) -> Label:
	var l := UiTheme.heading("", font_size, color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_outline_color", UiTheme.ABYSS)
	l.add_theme_constant_override("outline_size", 3)
	l.visible = false
	add_child(l)
	return l


## Missão carregada: régua, marcos e traços. `memory` vem de AscentRecord.read (vazio = sem traços); `abyss_best` é
## a maior profundidade do perfil. Sem subida para medir (AscentRecord.tracks: sem duração ou só um chefe) o medidor
## some, sem erro.
func setup(sim: Sim, memory: Dictionary, abyss_best: int) -> void:
	_mission = StringName(String(sim.mission.get("id", "")))
	_abyss = bool(sim.mission.get("abyss", false))
	_abyss_best = abyss_best
	var length := float(sim.mission.get("length_s", 0.0))
	_active = _abyss or AscentRecord.tracks(sim.mission)
	_span = AscensionChart.span(_mission)
	_best = float(memory.get("best", -1.0))
	_last_death = float(memory.get("last_death", -1.0))
	_passed_coral = false
	_p = 0.0
	_py = -1
	_depth_shown = -1
	_alt_shown = -2147483648
	_stratum_shown = "?"
	_marks.clear()
	_ticks.clear()
	_walls.clear()
	_goldens.clear()
	_golden_state = 0
	_fork_at = -1.0
	_fork_branch = sim.stage.fork.branch
	_fork_left = sim.stage.fork.left_branch
	_ghost_y = -1
	if _active and not _abyss:
		for ev: Variant in sim.mission.get("events", []):
			var e := ev as Dictionary
			var kind := StringName(String(e.get("op", "")))
			var at := clampf(float(e.get("t", 0.0)) / length, 0.0, 1.0)
			var branch := StringName(String(e.get("branch", "")))
			if kind == &"section" and at > 0.01 and branch != &"deep":
				_ticks.append(at)
			elif kind == &"wall":
				_walls.append({"at": at, "end": clampf(at + float(e.get("duration", 0.0)) / length, at, 1.0),
						"branch": branch})
			elif kind == &"fork" and sim.stage.fork.enabled:
				_fork_at = clampf((float(e.get("t", 0.0)) + float(e.get("duration", 0.0))) / length, 0.0, 1.0)
				_fork_left = StringName(String(e.get("left", "calm")))
			elif kind == &"golden_current" and sim.stage.golden.enabled:
				_goldens.append({"at": at, "end": clampf(at + float(e.get("duration", 0.0)) / length, at, 1.0)})
			elif kind in MILESTONES:
				var t := float(e.get("t", 0.0))
				_marks.append({"at": clampf(t / length, 0.0, 1.0), "frame": ceili(t * 60.0), "kind": kind,
						"boss": kind in [&"miniboss", &"boss"], "done": false})
	for node: CanvasItem in [_rail, _fill, _marker]:
		node.visible = _active and not _abyss
	_ghost_line.visible = false
	label.visible = _label_wanted()
	title.visible = _panel and _active and not _abyss and _span != Vector2.ZERO
	queue_redraw()


## Lugar do medidor. Retrato: trilho fino na borda do campo oposta aos botões (`left_handed` põe os botões à
## direita), de `top` (abaixo do placar, da pausa e da barra do chefe) até acima da nave. PC deitado: no painel da
## esquerda, grande, com o nome do estrato; sem painel que caiba, como no retrato.
func place(field: Rect2, top: float, portrait: bool, left_handed: bool, safe: Rect2) -> void:
	var room := field.position.x - safe.position.x
	_panel = not portrait and room >= PANEL_MIN
	if _panel:
		_rail_w = BIG_RAIL
		_x = field.position.x - 22.0
		_inward = -1.0
		_top = field.position.y + 34.0
		_bottom = field.position.y + floorf(field.size.y * 0.48)
	else:
		_rail_w = RAIL
		var right := not left_handed or not portrait
		_x = field.end.x - INSET if right else field.position.x + INSET
		_inward = -1.0 if right else 1.0
		_top = ceilf(top) + 6.0
		_bottom = field.position.y + floorf(field.size.y * BOTTOM)
	_rail.position = Vector2(roundf(_x - _rail_w * 0.5), _top)
	_rail.size = Vector2(_rail_w, _bottom - _top)
	_fill.position.x = _rail.position.x
	_fill.size.x = _rail_w
	var big := 1.5 if _panel else 1.0
	_marker.scale = Vector2(big, big)
	label.add_theme_font_size_override("font_size", UiTheme.scaled(UiTheme.FONT_SIZE if _panel else UiTheme.SMALL_SIZE))
	title.visible = _panel and _active and not _abyss and _span != Vector2.ZERO
	if _panel:
		var w := minf(240.0, room - 24.0)
		title.position = Vector2(_x + 3.0 - w, field.position.y + 10.0)
		title.size = Vector2(w, 0)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		title.autowrap_mode = TextServer.AUTOWRAP_OFF
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if _inward < 0.0 else HORIZONTAL_ALIGNMENT_LEFT
	_stamp.horizontal_alignment = label.horizontal_alignment
	_py = -1
	_ghost_y = -1
	_ghost_line.size = Vector2(_rail_w + 8.0 * big, 2.0 * big)
	_ghost_line.position.x = roundf(_x - _ghost_line.size.x * 0.5)
	_stratum_shown = "?"
	_alt_shown = -2147483648
	_depth_shown = -1
	queue_redraw()


## Fantasma do recorde voando junto (Game._ghost_sim): o traço dele no trilho. null tira o traço.
func set_ghost(ghost: Sim) -> void:
	_ghost = ghost
	_ghost_y = -1
	_ghost_line.visible = false


## Altura atual na Carta ("1.020 m"), o carimbo do anúncio de trecho; vazio sem Carta (modos) ou no Abismo.
func altitude_text() -> String:
	return "" if not _active or _abyss or _span == Vector2.ZERO \
			else "%s m" % Locale.format_number(AscensionChart.altitude(lerpf(_span.x, _span.y, _p)))


## Largura que o medidor ocupa na borda do campo (o marcador do objetivo fica para dentro); 0 no painel do PC.
func gutter() -> float:
	return 0.0 if _panel or not _active else GUTTER


## Uma vez por quadro: marcador, marcos passados, "Novo trecho!" e o texto (só na mudança). O rótulo some enquanto
## encostar num dos `blockers` à vista (marcador do objetivo, nome do poder): eles têm a vez.
func refresh(sim: Sim, blockers: Array[Control] = []) -> void:
	if not _active:
		return
	_blockers = blockers
	if _abyss:
		_refresh_abyss(sim)
	else:
		_refresh_climb(sim)
	var rect := label.get_global_rect()
	label.visible = _label_wanted() and not _blocked(rect) and not (_stamp.visible and _stamp.get_rect().intersects(rect))


func _label_wanted() -> bool:
	return _active and (_abyss or _span != Vector2.ZERO)


func _blocked(rect: Rect2) -> bool:
	for b: Control in _blockers:
		if b != null and b.is_visible_in_tree() and b.get_global_rect().grow(2.0).intersects(rect):
			return true
	return false


func _refresh_climb(sim: Sim) -> void:
	var golden := sim.stage.golden
	var state := 1 if golden.opened else (-1 if golden.offered else 0)
	if state != _golden_state:
		_golden_state = state
		queue_redraw()
	if sim.stage.fork.branch != _fork_branch:
		_fork_branch = sim.stage.fork.branch
		queue_redraw()
	_p = maxf(_p, sim.progress())
	var y := roundi(_bottom - _p * (_bottom - _top))
	if y != _py:
		_py = y
		_marker.position = Vector2(roundf(_x), y)
		_fill.position.y = y
		_fill.size.y = _bottom - y
		_place_label()
	var passed: Array[Dictionary] = []
	for m: Dictionary in _marks:
		if bool(m["done"]):
			continue
		var frame := sim.stage.frame
		if sim.cleared or frame > int(m["frame"]) or (not bool(m["boss"]) and frame >= int(m["frame"])):
			m["done"] = true
			passed.append(m)
	if not passed.is_empty():
		_on_milestone(passed[-1])
	if not _passed_coral and _last_death >= AscentRecord.MIN_MARK and _p > _last_death:
		_passed_coral = true
		_show_stamp()
	if _span != Vector2.ZERO:
		_refresh_altitude()
	if _ghost != null:
		_refresh_ghost()


## Traço do Fantasma: anda só quando muda de pixel; some quando o Fantasma termina (caiu ou venceu).
func _refresh_ghost() -> void:
	var y: int = -1 if _ghost.finished and not _ghost.cleared else int(_mark_y(_ghost.progress()))
	if y == _ghost_y:
		return
	_ghost_y = y
	_ghost_line.visible = y >= 0
	_ghost_line.position.y = y - roundf(_ghost_line.size.y * 0.5)


func _refresh_altitude() -> void:
	var cy := lerpf(_span.x, _span.y, _p)
	var alt := AscensionChart.altitude(cy)
	var key := AscensionChart.stratum_key(cy)
	if alt == _alt_shown and key == _stratum_shown:
		return
	_alt_shown = alt
	var number := "%s m" % Locale.format_number(alt)
	if key != _stratum_shown:
		_stratum_shown = key
		title.text = tr(key).to_upper() if not key.is_empty() else ""
	if _panel or key.is_empty():
		label.text = number
	else:
		label.text = "%s\n%s" % [AscensionChart.short_name(tr(key)), number]
	_place_label()


## Rótulo ao lado do marcador, para dentro do campo, sem sair do trilho.
func _place_label() -> void:
	label.reset_size()
	var s := label.get_combined_minimum_size()
	var y := clampf(float(_py) - s.y * 0.5, _top - 4.0, _bottom - s.y + 4.0)
	var gap := 8.0 * (1.5 if _panel else 1.0)
	label.position = Vector2(_x - gap - s.x if _inward < 0.0 else _x + gap, y).floor()
	label.size = s


func _refresh_abyss(sim: Sim) -> void:
	var depth := sim.abyss_depth
	if depth == _depth_shown:
		return
	var first := _depth_shown < 0
	_depth_shown = depth
	var lines := PackedStringArray([tr("hud.depth") % depth])
	if _abyss_best > 0:
		lines.append(tr("hud.depth_best") % maxi(_abyss_best, depth))
	label.text = "\n".join(lines)
	label.reset_size()
	var s := label.get_combined_minimum_size()
	label.size = s
	label.position = Vector2(_x - 8.0 - s.x if _inward < 0.0 else _x + 8.0, _top).floor()
	if not first and _abyss_best > 0 and depth > _abyss_best and not _passed_coral:
		_passed_coral = true
		_show_stamp()


## Marco passado: o ícone fica cheio, um anel abre em volta dele e o medidor acende, com o sonar subindo.
func _on_milestone(m: Dictionary) -> void:
	queue_redraw()
	AudioManager.play("fx_sonar", 1.35, 0.0, -9.0)
	if _reduced:
		return
	_pulse.position = Vector2(roundf(_x), _mark_y(float(m["at"])))
	_pulse.scale = Vector2.ONE
	_pulse.modulate = Color(COLORS.get(m["kind"], UiTheme.WHITE), 1.0)
	_pulse.visible = true
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
	_pulse_tween = create_tween().set_parallel()
	_pulse_tween.tween_property(_pulse, "scale", Vector2(2.6, 2.6), 0.45).set_trans(Tween.TRANS_CUBIC) \
			.set_ease(Tween.EASE_OUT)
	_pulse_tween.tween_property(_pulse, "modulate:a", 0.0, 0.45)
	_flash()


func _flash() -> void:
	if _glow_tween != null and _glow_tween.is_valid():
		_glow_tween.kill()
	modulate.a = 1.0
	_glow_tween = create_tween()
	_glow_tween.tween_property(self, "modulate:a", REST_ALPHA, 0.7).set_delay(0.3)


## "Novo trecho!": passou de onde caiu da última vez (no Abismo, do recorde de profundidade). Fica para dentro do
## trilho, acima da nave (abaixo dela, ou nas pontas do trilho, quando outro controle do HUD já está ali).
func _show_stamp() -> void:
	AudioManager.play("fx_sonar", 1.6, 0.0, -6.0)
	_stamp.text = tr("hud.new_stretch")
	_stamp.reset_size()
	var s := _stamp.get_combined_minimum_size()
	_stamp.size = s
	var anchor_y := float(_py) if not _abyss else _top + label.size.y + s.y + 14.0
	var x := _x - 10.0 - s.x if _inward < 0.0 else _x + 10.0
	var spots: Array[float] = [anchor_y - s.y - 14.0, anchor_y + 14.0, _top, _bottom - s.y]
	var pick := Vector2(x, clampf(spots[0], _top - 4.0, _bottom - s.y)).floor()
	for y: float in spots:
		var at := Vector2(x, clampf(y, _top - 4.0, _bottom - s.y)).floor()
		var rect := Rect2(at, s)
		if not _blocked(rect) and not (label.visible and label.get_global_rect().intersects(rect)):
			pick = at
			break
	_stamp.position = pick
	_stamp.pivot_offset = s * 0.5
	_stamp.visible = true
	_stamp.modulate.a = 1.0
	if _stamp_tween != null and _stamp_tween.is_valid():
		_stamp_tween.kill()
	_stamp_tween = create_tween()
	if not _reduced:
		# Carimbo que bate: cresce de 70% até passar um pouco do tamanho e assenta.
		_stamp.scale = Vector2(0.7, 0.7)
		_stamp_tween.tween_property(_stamp, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK) \
				.set_ease(Tween.EASE_OUT)
		_flash()
	_stamp_tween.tween_property(_stamp, "modulate:a", 0.0, 0.4).set_delay(STAMP_SECONDS - 0.4)
	_stamp_tween.tween_callback(func() -> void: _stamp.visible = false)


func _mark_y(at: float) -> float:
	return roundf(_bottom - at * (_bottom - _top))


## Traços "Quase lá" e os ícones dos marcos (vazio por fora, cheio depois de passar). Refeito só na mudança.
func _draw() -> void:
	if not _active or _abyss:
		return
	var k := 1.5 if _panel else 1.0
	var half := _rail_w * 0.5 + 4.0 * k
	if _best >= AscentRecord.MIN_MARK and _best < 1.0:
		var gy := _mark_y(_best)
		draw_line(Vector2(_x - half, gy), Vector2(_x + half, gy), UiTheme.GOLD, 2.0 * k)
	if _last_death >= AscentRecord.MIN_MARK:
		var cy := _mark_y(_last_death)
		draw_line(Vector2(_x - half, cy), Vector2(_x + half, cy), UiTheme.CORAL, 2.0 * k)
	for at: float in _ticks:
		var ty := _mark_y(at)
		draw_line(Vector2(_x - half + 1.0, ty), Vector2(_x + half - 1.0, ty), Color(UiTheme.WHITE, 0.55), 1.0)
	for w: Dictionary in _walls:
		var branch := StringName(w["branch"])
		if branch == &"" or _fork_at < 0.0:
			_draw_wall(_mark_y(float(w["at"])), _mark_y(float(w["end"])), k)
		elif _fork_branch == &"" or _fork_branch == branch:
			_draw_wall(_mark_y(float(w["at"])), _mark_y(float(w["end"])), k, 1.0 if _fork_branch == branch else 0.35)
	if _fork_at >= 0.0:
		_draw_fork(_mark_y(_fork_at), k)
	for g: Dictionary in _goldens:
		_draw_golden(_mark_y(float(g["at"])), _mark_y(float(g["end"])), k)
	for m: Dictionary in _marks:
		_draw_mark(Vector2(_x, _mark_y(float(m["at"]))), StringName(m["kind"]), bool(m["done"]), 3.5 * k)


## Muralha: o trecho dela tingido de coral no trilho e uma bandeirola no começo, para dentro do campo (a coroa do
## chefe e o traço da última queda também são coral, mas nenhum tem mastro).
func _draw_wall(y0: float, y1: float, k: float, a: float = 1.0) -> void:
	var w := _rail_w + 2.0 * k
	draw_rect(Rect2(_x - w * 0.5, y1, w, maxf(1.0, y0 - y1)), Color(UiTheme.CORAL, 0.45 * a))
	var pole := _x + _inward * (_rail_w * 0.5 + 1.0)
	var tip := pole + _inward * 7.0 * k
	draw_line(Vector2(pole, y0 + 1.0), Vector2(pole, y0 - 8.0 * k), Color(UiTheme.ABYSS, 0.85), 2.5 * k)
	var flag := PackedVector2Array([Vector2(pole, y0 - 8.0 * k), Vector2(tip, y0 - 5.5 * k), Vector2(pole, y0 - 3.0 * k)])
	var shadow := PackedVector2Array([flag[0] + Vector2(0, -1), flag[1] + Vector2(_inward, 0), flag[2] + Vector2(0, 1)])
	draw_colored_polygon(shadow, Color(UiTheme.ABYSS, 0.8 * a))
	draw_colored_polygon(flag, Color(UiTheme.CORAL, a))
	draw_line(Vector2(pole, y0 + 1.0), Vector2(pole, y0 - 8.0 * k), Color(UiTheme.WHITE, a), 1.0)


## Bifurcação: dois galhos curtos que saem do trilho para cima, um de cada lado (o da esquerda é o ramo da esquerda
## dos portões), com um ponto na ponta. Antes da escolha os dois acesos; depois, o escolhido aceso e o outro apagado.
func _draw_fork(y: float, k: float) -> void:
	var right := &"deep" if _fork_left == &"calm" else &"calm"
	for side: int in [-1, 1]:
		var branch := _fork_left if side < 0 else right
		var a := 1.0 if _fork_branch == &"" or _fork_branch == branch else 0.25
		var color := Color(FORK_COLORS.get(branch, UiTheme.WHITE) as Color, a)
		var base := Vector2(_x + side * _rail_w * 0.5, y)
		var tip := base + Vector2(side * 4.0 * k, -6.0 * k)
		draw_line(base, tip, Color(UiTheme.ABYSS, 0.8 * a), 3.0 * k)
		draw_line(base, tip, color, 1.5 * k, true)
		draw_circle(tip, 1.6 * k, color)


## Corrente Dourada: o trecho dela em ouro no trilho e um brilho de quatro pontas no começo, para dentro do campo
## (sem mastro: não é perigo). Pulada, o ouro fica apagado.
func _draw_golden(y0: float, y1: float, k: float) -> void:
	var a := 0.2 if _golden_state < 0 else 1.0
	var w := _rail_w + 2.0 * k
	draw_rect(Rect2(_x - w * 0.5, y1, w, maxf(1.0, y0 - y1)), Color(UiTheme.GOLD, 0.6 * a))
	var c := Vector2(_x + _inward * (_rail_w * 0.5 + 5.0 * k), roundf((y0 + y1) * 0.5))
	var r := 4.0 * k
	var star := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.3, -r * 0.3), c + Vector2(r, 0),
			c + Vector2(r * 0.3, r * 0.3), c + Vector2(0, r), c + Vector2(-r * 0.3, r * 0.3), c + Vector2(-r, 0),
			c + Vector2(-r * 0.3, -r * 0.3)])
	var shadow := PackedVector2Array()
	for p: Vector2 in star:
		shadow.append(c + (p - c) * 1.4)
	draw_colored_polygon(shadow, Color(UiTheme.ABYSS, 0.8 * a))
	draw_colored_polygon(star, Color(UiTheme.GOLD, a))


func _draw_mark(c: Vector2, kind: StringName, done: bool, r: float) -> void:
	var color: Color = COLORS.get(kind, UiTheme.WHITE)
	var pts: PackedVector2Array
	match kind:
		&"miniboss":
			pts = PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
		&"boss":
			# Coroa pequena: três pontas em cima, base reta.
			pts = PackedVector2Array([c + Vector2(-r, r * 0.7), c + Vector2(-r, -r * 0.6), c + Vector2(-r * 0.4, 0),
					c + Vector2(0, -r), c + Vector2(r * 0.4, 0), c + Vector2(r, -r * 0.6), c + Vector2(r, r * 0.7)])
		&"weather":
			# Gota: ponta em cima, fundo redondo (aproximado).
			pts = PackedVector2Array([c + Vector2(0, -r * 1.2), c + Vector2(r * 0.8, r * 0.1), c + Vector2(r * 0.5, r * 0.8),
					c + Vector2(-r * 0.5, r * 0.8), c + Vector2(-r * 0.8, r * 0.1)])
		&"capsule":
			draw_circle(c, r + 1.0, Color(UiTheme.ABYSS, 0.8))
			draw_arc(c, r * 0.8, 0.0, TAU, 14, color, 1.0 + (1.0 if done else 0.0), true)
			return
		_:
			# Fim: barra larga (a superfície da fase).
			pts = PackedVector2Array([c + Vector2(-r * 1.3, -r * 0.45), c + Vector2(r * 1.3, -r * 0.45),
					c + Vector2(r * 1.3, r * 0.45), c + Vector2(-r * 1.3, r * 0.45)])
	var shadow := PackedVector2Array()
	for p: Vector2 in pts:
		shadow.append(c + (p - c) * 1.35)
	draw_colored_polygon(shadow, Color(UiTheme.ABYSS, 0.8))
	if done:
		draw_colored_polygon(pts, color)
	else:
		var loop := pts.duplicate()
		loop.append(pts[0])
		draw_polyline(loop, color, 1.0, true)


## Nave: triângulo que aponta para cima, claro com contorno escuro.
func _draw_marker() -> void:
	var pts := PackedVector2Array([Vector2(0, -4), Vector2(4, 3), Vector2(-4, 3)])
	var outline := PackedVector2Array([Vector2(0, -6), Vector2(6, 4), Vector2(-6, 4)])
	_marker.draw_colored_polygon(outline, Color(UiTheme.ABYSS, 0.85))
	_marker.draw_colored_polygon(pts, UiTheme.WHITE)


# --- Leitura (testes) ------------------------------------------------------------------------

## y do marcador (HUD); -1 antes do primeiro quadro.
func marker_y() -> int:
	return _py


## Trilho na tela (coordenadas do HUD).
func rail_rect() -> Rect2:
	return Rect2(_rail.position, _rail.size)


func on_right() -> bool:
	return _inward < 0.0


func counter_mode() -> bool:
	return _abyss and _active


func in_panel() -> bool:
	return _panel


func stamped() -> bool:
	return _passed_coral


func milestones_done() -> int:
	return _marks.filter(func(m: Dictionary) -> bool: return bool(m["done"])).size()


func milestone_count() -> int:
	return _marks.size()


## Medidor ligado nesta missão (desligado nas lutas de um chefe só e sem roteiro).
func active() -> bool:
	return _active


## Tiques de trecho, Muralhas e o y do traço do Fantasma (-1 sem ele), para os testes.
func section_ticks() -> int:
	return _ticks.size()


func wall_count() -> int:
	return _walls.size()


## Janelas da Corrente Dourada no trilho e o estado delas (0 à frente, 1 nadou, -1 pulada), para os testes.
func golden_count() -> int:
	return _goldens.size()


func golden_state() -> int:
	return _golden_state


## Garfo da Bifurcação no trilho (0..1; -1 sem ele) e o ramo que o medidor mostra escolhido, para os testes.
func fork_at() -> float:
	return _fork_at


func fork_shown() -> StringName:
	return _fork_branch


## Muralhas que o trilho desenha agora (as do outro ramo da Bifurcação somem depois da escolha).
func walls_drawn() -> int:
	return _walls.filter(func(w: Dictionary) -> bool:
		return StringName(w["branch"]) == &"" or _fork_at < 0.0 or _fork_branch == &"" \
				or _fork_branch == StringName(w["branch"])).size()


func ghost_y() -> int:
	return _ghost_y if _ghost_line.visible else -1


## Carimbo "Novo trecho!" (testes de layout).
func stamp_label() -> Label:
	return _stamp
