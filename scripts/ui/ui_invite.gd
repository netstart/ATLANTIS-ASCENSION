class_name UiInvite
extends Control
## Convite visual (1.46): um brilho dourado que "respira" na borda do botão e centelhas que sobem dela,
## ligado só quando há algo novo para fazer (missão a jogar, baú da maré pronto, melhora possível,
## recompensa diária). Filho do botão, não pega toque e se desenha a 30 Hz; "reduzir movimento" deixa só
## o brilho parado. Quanto mais motivos, mais forte o convite (`strength`, 0..1).

const NAME := &"Invite"
const SPARKS := 7
const REDRAW_HZ := 30.0
const PERIOD := 2.4
const RISE := 22.0

## Força do convite; 0 apaga e desliga o processamento.
var strength: float = 0.0:
	set(value):
		strength = clampf(value, 0.0, 1.0)
		visible = strength > 0.0
		set_process(visible)
		queue_redraw()
var color := UiTheme.GOLD

var _clock: float = 0.0
var _wait: float = 0.0
var _glow: Texture2D


func _init() -> void:
	name = NAME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add
	visible = false
	set_process(false)


func _ready() -> void:
	_glow = SpriteBank.generated("fx/glow_32")


## Liga o convite no botão (cria na primeira vez) com a força pedida; 0 apaga. Devolve o nó.
static func attach(button: Control, level: float, tint: Color = UiTheme.GOLD) -> UiInvite:
	var invite := button.get_node_or_null(NodePath(NAME)) as UiInvite
	if invite == null:
		if level <= 0.0:
			return null
		invite = UiInvite.new()
		button.add_child(invite)
	invite.color = tint
	invite.strength = level
	return invite


## Motivos para convidar a jogar: a próxima missão pede 0,55 e cada coisa nova soma 0,15 (máximo 1).
## Vazio de missão (campanha toda feita) não convida.
static func play_strength(profile: Dictionary, today: String, now: int = -1) -> float:
	if String(Economy.next_mission(profile)).is_empty():
		return 0.0
	var reasons := 0
	for on: bool in [Notices.free_chest_ready(profile, now if now >= 0 else int(Time.get_unix_time_from_system())),
			Notices.can_upgrade_ship(profile), Notices.login_unclaimed(profile, today),
			Notices.daily_event_open(profile, today), Notices.story_pending(profile)]:
		reasons += 1 if on else 0
	return clampf(0.55 + 0.15 * float(reasons), 0.0, 1.0)


## Respiração 0..1 num instante (testes).
static func breath(clock: float) -> float:
	return 0.5 - 0.5 * cos(TAU * clock / PERIOD)


func _process(delta: float) -> void:
	if UiFx.reduced() or not is_visible_in_tree():
		return
	_clock += delta
	_wait -= delta
	if _wait <= 0.0:
		_wait = 1.0 / REDRAW_HZ
		queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ONE, size - Vector2.ONE * 2.0)
	if rect.size.x < 8.0 or rect.size.y < 8.0:
		return
	var b := 0.5 if UiFx.reduced() else breath(_clock)
	var outline := CommandKit.chamfer_points(rect, minf(9.0, rect.size.y * 0.3))
	outline.append(outline[0])
	# Três contornos, do mais largo e fraco ao mais fino e forte: o halo respira.
	draw_polyline(outline, Color(color, (0.07 + 0.10 * b) * strength), 7.0, true)
	draw_polyline(outline, Color(color, (0.16 + 0.22 * b) * strength), 3.5, true)
	draw_polyline(outline, Color(color.lerp(Color.WHITE, 0.35), (0.35 + 0.45 * b) * strength), 1.2, true)
	if UiFx.reduced() or _glow == null:
		return
	# Centelhas que sobem da borda de cima, defasadas.
	for i: int in range(SPARKS):
		var u := fposmod(_clock / PERIOD * 0.8 + float(i) / float(SPARKS), 1.0)
		var x := rect.position.x + rect.size.x * (0.08 + 0.84 * _unit(i))
		var y := rect.position.y + 2.0 - u * RISE
		var a := sin(u * PI) * strength
		var r := 2.2 + 2.0 * _unit(i + 11)
		draw_texture_rect(_glow, Rect2(x - r * 2.0, y - r * 2.0, r * 4.0, r * 4.0), false, Color(color, a * 0.55))
		draw_texture_rect(_glow, Rect2(x - r, y - r, r * 2.0, r * 2.0), false, Color(1.0, 0.96, 0.8, a))


static func _unit(i: int) -> float:
	return float(absi(hash(i * 977 + 31)) % 1000) / 1000.0
