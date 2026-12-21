class_name ShipStageFx
extends Control
## Vida do palco da coleção de Naves (ShipsScreen): por cima da aeronave em foco, a aura da cor da raridade (comum azul,
## rara ciano, épica violeta, lendária dourada, mais forte quanto mais rara), bolhas subindo, uma varredura de luz
## que passa de tempos em tempos e a "respiração" lenta do holograma (escala suave da nave). `launch()` é a decolagem
## de quem acabou de ser escolhida: compressão, jato aceso (chama pulsante), salto e anel de trava.
## Só enfeite, a 30 Hz e parado enquanto a lista rola; em "reduzir movimento" só a aura, estática.

const HZ := 30.0
const SWEEP_EVERY := 4.5
const SWEEP_TIME := 0.9
const LAUNCH_TIME := 1.0
const AURA_COLORS: Array[Color] = [Color("4d8dff"), Color("2fe3d6"), Color("a97bff"), Color("ffc94a")]
const AURA_POWER: Array[float] = [0.55, 0.85, 1.15, 1.5]

var rarity: int = CommandKit.COMMON
var view: Control

var _time: float = 0.0
var _wait: float = 0.0
var _launch: float = -1.0
var _glow: Texture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = SpriteBank.HD_FILTER
	_glow = SpriteBank.generated("fx/glow_32")
	_time = randf() * 3.0
	queue_redraw()


func aura_color() -> Color:
	return AURA_COLORS[clampi(rarity, 0, 3)]


## Decolagem: compressão, jato, salto, anel de trava e pouso (a nave só se mexe de verdade fora de "reduzir movimento").
func launch() -> void:
	if UiFx.reduced():
		return
	_launch = 0.0
	if view == null:
		return
	view.pivot_offset = view.size * 0.5
	var tw := create_tween()
	tw.tween_property(view, "scale", Vector2(1.08, 0.86), 0.1).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(view, "scale", Vector2(0.94, 1.12), 0.14).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(view, "position:y", -view.size.y * 0.16, 0.2).set_trans(Tween.TRANS_QUAD) \
			.set_ease(Tween.EASE_OUT)
	tw.tween_property(view, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(view, "position:y", 0.0, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func launching() -> bool:
	return _launch >= 0.0


func _process(delta: float) -> void:
	if UiFx.reduced() or not is_visible_in_tree():
		return
	_time += delta
	if _launch >= 0.0:
		_launch += delta
		if _launch > LAUNCH_TIME:
			_launch = -1.0
	elif view != null:
		# Respiração do holograma: a nave cresce e encolhe uns 1,5 % devagar.
		view.pivot_offset = view.size * 0.5
		var s := 1.0 + 0.015 * sin(_time * 1.3)
		view.scale = Vector2(s, s)
	_wait -= delta
	if _wait <= 0.0 and not TouchScroll.busy():
		_wait = 1.0 / HZ
		queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.62
	var color := aura_color()
	var power := AURA_POWER[clampi(rarity, 0, 3)]
	var calm := UiFx.reduced()
	var breathe := 1.0 if calm else 0.8 + 0.2 * sin(_time * 1.7)
	for i: int in range(10):
		var r := radius * (1.15 - 0.09 * i)
		draw_circle(center, r, Color(color, 0.028 * power * breathe), true, -1.0, true)
	if calm:
		return
	_bubbles(center, radius, color)
	# Varredura de luz: uma faixa diagonal que cruza a nave a cada SWEEP_EVERY s.
	var phase := fmod(_time, SWEEP_EVERY)
	if phase < SWEEP_TIME:
		var u := phase / SWEEP_TIME
		var x := lerpf(center.x - radius, center.x + radius, u)
		var a := sin(u * PI) * 0.22
		var band := PackedVector2Array([Vector2(x - 6.0, center.y - radius * 0.7), Vector2(x + 6.0, center.y - radius * 0.7),
				Vector2(x - 6.0 - radius * 0.35, center.y + radius * 0.7),
				Vector2(x - 18.0 - radius * 0.35, center.y + radius * 0.7)])
		draw_colored_polygon(band, Color(1, 1, 1, a))
	if _launch >= 0.0:
		_draw_launch(center, radius)


func _bubbles(center: Vector2, radius: float, color: Color) -> void:
	for i: int in range(8):
		var u := fmod(_time * (0.12 + 0.02 * (i % 3)) + i * 0.127, 1.0)
		var x := center.x + (float(absi(hash(i * 17)) % 200) / 100.0 - 1.0) * radius * 0.8 + sin(_time + i) * 3.0
		var y := center.y + radius * 0.9 - u * radius * 1.8
		var r := 2.0 + float(i % 3)
		draw_texture_rect(_glow, Rect2(x - r, y - r, r * 2.0, r * 2.0), false,
				Color(color.lightened(0.4), 0.45 * sin(u * PI)))


func _draw_launch(center: Vector2, radius: float) -> void:
	var u := _launch / LAUNCH_TIME
	# Jato: chama quente que pulsa em baixo da nave e some no fim.
	var flicker := 0.8 + 0.2 * sin(_time * 55.0)
	var len := radius * 0.9 * flicker * sin(clampf(u * 1.4, 0.0, 1.0) * PI * 0.5) * (1.0 - u * 0.5)
	var base := center + Vector2(0.0, radius * 0.38)
	draw_texture_rect(_glow, Rect2(base.x - radius * 0.14, base.y - 4.0, radius * 0.28, len + 8.0), false,
			Color(WorldView.EXHAUST_COLOR, 0.9 * (1.0 - u)))
	draw_texture_rect(_glow, Rect2(base.x - radius * 0.07, base.y - 2.0, radius * 0.14, len * 0.6 + 4.0), false,
			Color(1.0, 0.97, 0.85, 0.9 * (1.0 - u)))
	# Anel de trava: abre em volta da nave e some.
	var ring_u := clampf((u - 0.15) / 0.6, 0.0, 1.0)
	if ring_u > 0.0 and ring_u < 1.0:
		draw_arc(center, radius * (0.7 + 0.5 * ring_u), 0.0, TAU, 48, Color(UiTheme.CYAN, 0.8 * (1.0 - ring_u)), 2.0, true)
