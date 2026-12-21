class_name Celebrate
extends CanvasLayer
## Comemoração da interface por cima de tudo: explosão de faíscas (burst), chuva de moedas até a carteira
## (coins_to), clarão de tela (flash), raios de luz giratórios (rays), tremida (shake), faixa que corta a
## tela (banner) e o salto do número que muda (count_pop). Uma camada só (95, acima do UiSpark), instalada por
## UiFx.install; desenha em mistura aditiva com as texturas de efeito do projeto, com teto de partículas
## (Android) e só redesenha enquanto há algo vivo (parada, não custa nada).
## Toda a API é estática, em coordenadas globais da tela, e segura sem instância ou com movimento reduzido.
## "Reduzir movimento" e "reduzir flashes" desligam o brilho e o movimento; a faixa (que traz informação)
## continua, só que parada e sem brilho.

const LAYER := 95
const MAX_SPARKS := 160
const MAX_BURSTS := 8
const MAX_RAYS := 3
const MAX_FLASHES := 3
const MAX_COINS := 24
const MAX_POPS := 24
const COIN_STEP := 0.045
const COIN_TIME := 0.7
const COIN_SOUNDS := 3
const POP_TIME := 0.28
const BANNER_IN := 0.28
const BANNER_HOLD := 1.3
const BANNER_OUT := 0.28
const COUNT_POP_TIME := 0.3
const COUNT_POP_SCALE := 0.28
## Faíscas, raio do anel, tempo e raios de luz por tier (índice = tier, 1 a 4).
const TIER_SPARKS: Array[int] = [0, 10, 20, 34, 48]
const TIER_RADIUS: Array[float] = [0.0, 26.0, 40.0, 60.0, 84.0]
const TIER_LINES: Array[int] = [0, 0, 0, 10, 16]

static var instance: Celebrate

## Só para testes: força o modo reduzido.
var debug_quiet: bool = false

var _canvas: Node2D
var _icons: Node2D
var _band: ColorRect
var _edge_top: ColorRect
var _edge_bottom: ColorRect
var _title: Label
var _sub: Label
var _bursts: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _rays: Array[Dictionary] = []
var _flashes: Array[Dictionary] = []
var _coins: Array[Dictionary] = []
var _pops: Array[Dictionary] = []
var _banner: Dictionary = {}
var _sound_i: int = 0
var _ring: Texture2D
var _glow: Texture2D
var _star: Texture2D
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	layer = LAYER
	name = "Celebrate"
	_rng.seed = 0xCE1E


func _ready() -> void:
	instance = self
	_ring = SpriteBank.generated("fx/ring_128")
	_glow = SpriteBank.generated("fx/glow_32")
	_star = SpriteBank.generated("fx/sparkle_9")
	_band = ColorRect.new()
	_band.color = Color(0.02, 0.05, 0.1, 0.86)
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band.visible = false
	add_child(_band)
	_edge_top = _edge()
	_edge_bottom = _edge()
	_title = _label()
	_sub = _label()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_canvas = Node2D.new()
	_canvas.material = add
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_canvas.draw.connect(_draw_fx)
	add_child(_canvas)
	_icons = Node2D.new()
	_icons.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_icons.draw.connect(_draw_icons)
	add_child(_icons)
	set_process(false)
	set_process_input(false)


func _exit_tree() -> void:
	if instance == self:
		instance = null


# ---------------------------------------------------------------------------------------------------
# API estática
# ---------------------------------------------------------------------------------------------------

## Explosão radial de faíscas, anel e brilho. Tier 1 pequeno, 2 médio, 3 épico (raios e onda dupla), 4 supremo.
static func burst(at: Vector2, color: Color, tier: int = 1) -> void:
	if instance == null or instance._quiet():
		return
	instance._add_burst(at, color, clampi(tier, 1, 4))


## Chuva de moedas (ou do ícone dado) em arco, com atraso escalonado, até `to` (a carteira), com giro, rastro e
## um "pop" ao chegar. Toca ui_coin_fly_1..3 a cada chegada, se existirem.
static func coins_to(from: Vector2, to: Vector2, count: int, icon: Texture2D = null,
		color: Color = UiTheme.GOLD) -> void:
	if instance == null or instance._quiet():
		return
	instance._add_coins(from, to, count, icon, color)


## Clarão de tela que cura suave.
static func flash(color: Color, strength: float = 0.5, seconds: float = 0.35) -> void:
	if instance == null or instance._quiet() or seconds <= 0.0:
		return
	if instance._flashes.size() >= MAX_FLASHES:
		instance._flashes.pop_front()
	instance._flashes.append({"color": color, "strength": clampf(strength, 0.0, 1.0), "t": 0.0, "life": seconds})
	instance._wake()


## Raios de luz giratórios atrás de um ponto, para revelações.
static func rays(at: Vector2, color: Color, seconds: float = 1.2, tier: int = 1) -> void:
	if instance == null or instance._quiet() or seconds <= 0.0:
		return
	if instance._rays.size() >= MAX_RAYS:
		instance._rays.pop_front()
	instance._rays.append({"at": at, "color": color, "t": 0.0, "life": seconds, "tier": clampi(tier, 1, 4),
			"phase": instance._rng.randf() * TAU})
	instance._wake()


## O nó treme e volta ao lugar.
static func shake(node: CanvasItem, strength: float = 4.0, seconds: float = 0.25) -> void:
	if node == null or not node.is_inside_tree() or _motion_off() or seconds <= 0.0:
		return
	var rest: Vector2
	if node.has_meta(&"celebrate_rest"):
		rest = node.get_meta(&"celebrate_rest") as Vector2
	else:
		rest = node.get("position") as Vector2
		node.set_meta(&"celebrate_rest", rest)
	_kill_tween(node, &"celebrate_shake")
	var tween := node.create_tween()
	tween.tween_method(func(u: float) -> void:
		node.set("position", rest + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * strength * (1.0 - u)),
			0.0, 1.0, seconds)
	tween.finished.connect(func() -> void:
		node.set("position", rest)
		node.remove_meta(&"celebrate_rest"))
	node.set_meta(&"celebrate_shake", tween)


## Faixa que corta a tela: entra deslizando com brilho, letras surgindo, segura 1,3 s e sai; o toque dispensa.
static func banner(title: String, subtitle: String, color: Color, tier: int = 1) -> void:
	if instance == null:
		return
	instance._show_banner(title, subtitle, color, clampi(tier, 1, 4))


## O rótulo salta de escala com cor mais clara (carteira e moedas que mudam).
static func count_pop(label: Label) -> void:
	if label == null or not label.is_inside_tree() or _motion_off():
		return
	if not label.has_meta(&"celebrate_color"):
		var had := label.has_theme_color_override("font_color")
		label.set_meta(&"celebrate_had", had)
		label.set_meta(&"celebrate_color", label.get_theme_color("font_color"))
	var base := label.get_meta(&"celebrate_color") as Color
	_kill_tween(label, &"celebrate_pop")
	label.pivot_offset = label.size * 0.5
	var tween := label.create_tween()
	tween.tween_method(func(u: float) -> void:
		var k := sin(u * PI)
		label.scale = Vector2.ONE * (1.0 + COUNT_POP_SCALE * k)
		label.add_theme_color_override("font_color", base.lerp(Color.WHITE, 0.7 * k)), 0.0, 1.0, COUNT_POP_TIME)
	tween.finished.connect(func() -> void: _restore_label(label))
	label.set_meta(&"celebrate_pop", tween)


## Centro do controle em coordenadas globais da tela.
static func global_center(control: Control) -> Vector2:
	if control == null or not control.is_inside_tree():
		return Vector2.ZERO
	return control.get_global_transform_with_canvas() * (control.size * 0.5)


## Algo ainda está vivo (testes).
func busy() -> bool:
	return not (_bursts.is_empty() and _sparks.is_empty() and _rays.is_empty() and _flashes.is_empty()
			and _coins.is_empty() and _pops.is_empty() and _banner.is_empty())


# ---------------------------------------------------------------------------------------------------
# Estado
# ---------------------------------------------------------------------------------------------------

static func _motion_off() -> bool:
	return UiFx.reduced() or (instance != null and instance.debug_quiet)


static func _kill_tween(node: Node, key: StringName) -> void:
	if node.has_meta(key):
		var old: Variant = node.get_meta(key)
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
		node.remove_meta(key)


static func _restore_label(label: Label) -> void:
	if not is_instance_valid(label):
		return
	label.scale = Vector2.ONE
	if label.has_meta(&"celebrate_had") and not bool(label.get_meta(&"celebrate_had")):
		label.remove_theme_color_override("font_color")
	elif label.has_meta(&"celebrate_color"):
		label.add_theme_color_override("font_color", label.get_meta(&"celebrate_color") as Color)
	label.remove_meta(&"celebrate_had")
	label.remove_meta(&"celebrate_color")


func _quiet() -> bool:
	if debug_quiet or UiFx.reduced():
		return true
	var settings := get_tree().root.get_node_or_null(^"Settings") if is_inside_tree() else null
	return settings != null and bool(settings.call("get_value", "reduce_flashes"))


func _wake() -> void:
	set_process(true)
	if _canvas != null:
		_canvas.queue_redraw()
		_icons.queue_redraw()


func _view() -> Vector2:
	if _canvas != null and _canvas.is_inside_tree():
		return _canvas.get_viewport_rect().size
	return Vector2(270.0, 480.0)


func _edge() -> ColorRect:
	var edge := ColorRect.new()
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band.add_child(edge)
	return edge


func _label() -> Label:
	var node := Label.new()
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_color_override("font_outline_color", UiTheme.ABYSS)
	node.add_theme_constant_override("outline_size", 4)
	_band.add_child(node)
	return node


func _sound(id: String) -> void:
	if not is_inside_tree():
		return
	var audio := get_tree().root.get_node_or_null(^"AudioManager")
	if audio != null and not (audio.call("variants", id) as Array).is_empty():
		audio.call("play_ui", id)


# ---------------------------------------------------------------------------------------------------
# Criação
# ---------------------------------------------------------------------------------------------------

func _add_burst(at: Vector2, color: Color, tier: int) -> void:
	if tier >= 4:
		color = color.lerp(UiTheme.GOLD, 0.75)
	if _bursts.size() >= MAX_BURSTS:
		_bursts.pop_front()
	var angles := PackedFloat32Array()
	for k: int in range(TIER_LINES[tier]):
		angles.append(TAU * (k + _rng.randf_range(-0.25, 0.25)) / TIER_LINES[tier])
	_bursts.append({"at": at, "color": color, "tier": tier, "t": 0.0, "life": 0.5 + 0.12 * tier, "angles": angles})
	var radius := TIER_RADIUS[tier]
	for k: int in range(TIER_SPARKS[tier]):
		if _sparks.size() >= MAX_SPARKS:
			break
		var angle := TAU * (k + _rng.randf_range(-0.4, 0.4)) / TIER_SPARKS[tier]
		var speed := radius * _rng.randf_range(2.2, 4.4)
		_sparks.append({"at": at, "vel": Vector2.from_angle(angle) * speed, "t": 0.0,
				"life": _rng.randf_range(0.4, 0.4 + 0.1 * tier), "color": color,
				"size": _rng.randf_range(5.0, 7.0 + 2.0 * tier)})
	_wake()


func _add_coins(from: Vector2, to: Vector2, count: int, icon: Texture2D, color: Color) -> void:
	for k: int in range(clampi(count, 0, MAX_COINS)):
		if _coins.size() >= MAX_COINS:
			break
		var mid := (from + to) * 0.5
		var ctrl := mid + Vector2(_rng.randf_range(-70.0, 70.0), -_rng.randf_range(40.0, 110.0))
		_coins.append({"from": from + Vector2(_rng.randf_range(-10.0, 10.0), _rng.randf_range(-6.0, 6.0)),
				"to": to, "ctrl": ctrl, "t": -COIN_STEP * k, "life": COIN_TIME * _rng.randf_range(0.9, 1.1),
				"rot": _rng.randf() * TAU, "spin": _rng.randf_range(-9.0, 9.0), "icon": icon, "color": color})
	_wake()


func _show_banner(title: String, subtitle: String, color: Color, tier: int) -> void:
	var view := _view()
	var title_px := UiTheme.scaled(22 + 4 * tier)
	var sub_px := UiTheme.scaled(13)
	var has_sub := not subtitle.is_empty()
	var h := float(title_px + 30 + (sub_px + 8 if has_sub else 0))
	var y := view.y * 0.36 - h * 0.5
	_banner = {"t": 0.0, "color": color, "tier": tier, "y": y, "h": h, "chars": title.length()}
	_band.size = Vector2(view.x, h)
	_band.position = Vector2(0.0, y)
	_band.visible = true
	_band.color = Color(color.r * 0.12, color.g * 0.12, color.b * 0.12, 0.88)
	_edge_top.color = Color(color, 0.9)
	_edge_bottom.color = Color(color, 0.9)
	_edge_top.position = Vector2.ZERO
	_edge_top.size = Vector2(view.x, 2.0)
	_edge_bottom.position = Vector2(0.0, h - 2.0)
	_edge_bottom.size = Vector2(view.x, 2.0)
	var font := UiTheme.bold_font()
	for node: Label in [_title, _sub]:
		if font != null:
			node.add_theme_font_override("font", font)
	_title.text = title
	_title.add_theme_font_size_override("font_size", title_px)
	_title.add_theme_color_override("font_color", color.lerp(Color.WHITE, 0.6))
	_title.position = Vector2(12.0, 12.0)
	_title.size = Vector2(view.x - 24.0, title_px + 8.0)
	_sub.visible = has_sub
	_sub.text = subtitle
	_sub.add_theme_font_size_override("font_size", sub_px)
	_sub.add_theme_color_override("font_color", UiTheme.TEXT)
	_sub.position = Vector2(12.0, 16.0 + title_px + 6.0)
	_sub.size = Vector2(view.x - 24.0, sub_px + 6.0)
	_update_banner(0.0)
	set_process_input(true)
	_wake()


func _input(event: InputEvent) -> void:
	if _banner.is_empty():
		return
	var pressed := (event is InputEventMouseButton and (event as InputEventMouseButton).pressed) \
			or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed)
	if pressed and float(_banner["t"]) < BANNER_IN + BANNER_HOLD:
		_banner["t"] = BANNER_IN + BANNER_HOLD


# ---------------------------------------------------------------------------------------------------
# Passo
# ---------------------------------------------------------------------------------------------------

func _advance(list: Array[Dictionary], delta: float) -> void:
	for k: int in range(list.size() - 1, -1, -1):
		var item := list[k]
		item["t"] = float(item["t"]) + delta
		if float(item["t"]) >= float(item["life"]):
			list.remove_at(k)


func _process(delta: float) -> void:
	_advance(_bursts, delta)
	_advance(_rays, delta)
	_advance(_flashes, delta)
	_advance(_pops, delta)
	for s: Dictionary in _sparks:
		var vel := (s["vel"] as Vector2) * exp(-4.0 * delta) + Vector2(0.0, 60.0 * delta)
		s["vel"] = vel
		s["at"] = (s["at"] as Vector2) + vel * delta
	_advance(_sparks, delta)
	_step_coins(delta)
	if not _banner.is_empty():
		_update_banner(delta)
	_canvas.queue_redraw()
	_icons.queue_redraw()
	if not busy():
		set_process(false)


func _step_coins(delta: float) -> void:
	for k: int in range(_coins.size() - 1, -1, -1):
		var c := _coins[k]
		c["t"] = float(c["t"]) + delta
		c["rot"] = float(c["rot"]) + float(c["spin"]) * delta
		if float(c["t"]) < float(c["life"]):
			continue
		if _pops.size() >= MAX_POPS:
			_pops.pop_front()
		_pops.append({"at": c["to"], "color": c["color"], "t": 0.0, "life": POP_TIME})
		_sound_i = _sound_i % COIN_SOUNDS + 1
		_sound("ui_coin_fly_%d" % _sound_i)
		_coins.remove_at(k)


func _update_banner(delta: float) -> void:
	_banner["t"] = float(_banner["t"]) + delta
	var t := float(_banner["t"])
	var total := BANNER_IN + BANNER_HOLD + BANNER_OUT
	if t >= total:
		_banner.clear()
		_band.visible = false
		set_process_input(false)
		return
	var view := _view()
	var still := _motion_off()
	var x := 0.0
	var alpha := 1.0
	if t < BANNER_IN:
		var u := t / BANNER_IN
		x = -view.x * pow(1.0 - u, 3.0)
		alpha = u
	elif t > BANNER_IN + BANNER_HOLD:
		var u := (t - BANNER_IN - BANNER_HOLD) / BANNER_OUT
		x = view.x * u * u
		alpha = 1.0 - u
	if still:
		x = 0.0
	_band.position.x = x
	_band.modulate.a = alpha
	var shown := 1.0 if still else clampf((t - 0.1) / 0.4, 0.0, 1.0)
	_title.visible_characters = ceili(int(_banner["chars"]) * shown)


# ---------------------------------------------------------------------------------------------------
# Desenho
# ---------------------------------------------------------------------------------------------------

func _draw_fx() -> void:
	var view := _canvas.get_viewport_rect().size
	for f: Dictionary in _flashes:
		var u := float(f["t"]) / float(f["life"])
		_canvas.draw_rect(Rect2(Vector2.ZERO, view), Color(f["color"] as Color, float(f["strength"]) * pow(1.0 - u, 2.0)))
	for r: Dictionary in _rays:
		_draw_rays(r, view)
	for b: Dictionary in _bursts:
		_draw_burst(b)
	for c: Dictionary in _coins:
		if float(c["t"]) >= 0.0:
			_draw_coin(c)
	for p: Dictionary in _pops:
		var u := float(p["t"]) / float(p["life"])
		var size := 22.0 * (1.0 - pow(1.0 - u, 3.0)) + 6.0
		var at: Vector2 = p["at"]
		var color: Color = p["color"]
		_canvas.draw_texture_rect(_ring, Rect2(at - Vector2(size, size), Vector2(size, size) * 2.0), false,
				Color(color, 0.8 * (1.0 - u)))
		_canvas.draw_texture_rect(_glow, Rect2(at - Vector2(size, size) * 0.7, Vector2(size, size) * 1.4), false,
				Color(color, 0.7 * (1.0 - u) * (1.0 - u)))
	for s: Dictionary in _sparks:
		var u := float(s["t"]) / float(s["life"])
		var size := float(s["size"]) * (1.0 - u * 0.6)
		_canvas.draw_texture_rect(_star, Rect2((s["at"] as Vector2) - Vector2(size, size) * 0.5, Vector2(size, size)),
				false, Color(s["color"] as Color, 1.0 - u))
	if not _banner.is_empty():
		_draw_sheen(view)


func _draw_burst(b: Dictionary) -> void:
	var u := float(b["t"]) / float(b["life"])
	var at: Vector2 = b["at"]
	var color: Color = b["color"]
	var tier := int(b["tier"])
	var radius := TIER_RADIUS[tier]
	var grow := 1.0 - pow(1.0 - u, 3.0)
	_canvas.draw_texture_rect(_ring, Rect2(at - Vector2(radius, radius) * grow, Vector2(radius, radius) * 2.0 * grow),
			false, Color(color, 0.9 * (1.0 - u)))
	if tier >= 3 and float(b["t"]) > 0.12:
		var u2 := clampf((float(b["t"]) - 0.12) / float(b["life"]), 0.0, 1.0)
		var g2 := radius * 1.5 * (1.0 - pow(1.0 - u2, 3.0))
		_canvas.draw_texture_rect(_ring, Rect2(at - Vector2(g2, g2), Vector2(g2, g2) * 2.0), false,
				Color(color, 0.6 * (1.0 - u2)))
	var core := radius * (1.1 - u * 0.5)
	_canvas.draw_texture_rect(_glow, Rect2(at - Vector2(core, core), Vector2(core, core) * 2.0), false,
			Color(color.lerp(Color.WHITE, 0.5), 0.85 * pow(1.0 - u, 2.0)))
	var angles: PackedFloat32Array = b["angles"]
	for a: float in angles:
		var dir := Vector2.from_angle(a)
		_canvas.draw_line(at + dir * radius * 0.3 * grow, at + dir * radius * 1.7 * grow,
				Color(color, 0.8 * (1.0 - u)), 1.5 + 0.5 * (tier - 3))


func _draw_rays(r: Dictionary, view: Vector2) -> void:
	var u := float(r["t"]) / float(r["life"])
	var env := u / 0.2 if u < 0.2 else (1.0 - u) / 0.8
	var at: Vector2 = r["at"]
	var color: Color = r["color"]
	var tier := int(r["tier"])
	var wedges := 6 + 2 * tier
	var sector := TAU / wedges
	var length := maxf(view.x, view.y) * 1.3
	var spin := float(r["phase"]) + float(r["t"]) * 0.45
	var hot := Color(color, (0.3 + 0.04 * tier) * env)
	var cold := Color(color, 0.0)
	for k: int in range(wedges):
		var a := spin + sector * k
		var p1 := at + Vector2.from_angle(a - sector * 0.22) * length
		var p2 := at + Vector2.from_angle(a + sector * 0.22) * length
		_canvas.draw_polygon(PackedVector2Array([at, p1, p2]), PackedColorArray([hot, cold, cold]))


func _draw_coin(c: Dictionary) -> void:
	var u := clampf(float(c["t"]) / float(c["life"]), 0.0, 1.0)
	var p := u * u * 0.6 + u * 0.4
	var color: Color = c["color"]
	for k: int in range(4, 0, -1):
		var back := _coin_pos(c, maxf(p - 0.035 * k, 0.0))
		var g := 11.0 * (1.0 - k * 0.18)
		_canvas.draw_texture_rect(_glow, Rect2(back - Vector2(g, g), Vector2(g, g) * 2.0), false,
				Color(color, 0.32 * (1.0 - k * 0.2)))
	var pos := _coin_pos(c, p)
	_canvas.draw_texture_rect(_glow, Rect2(pos - Vector2(15.0, 15.0), Vector2(30.0, 30.0)), false, Color(color, 0.6))
	if c["icon"] == null:
		_canvas.draw_set_transform(pos, float(c["rot"]), Vector2.ONE)
		_canvas.draw_texture_rect(_star, Rect2(Vector2(-7.0, -7.0), Vector2(14.0, 14.0)), false,
				Color(color.lerp(Color.WHITE, 0.5), 1.0))
		_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_icons() -> void:
	for c: Dictionary in _coins:
		if float(c["t"]) < 0.0 or c["icon"] == null:
			continue
		var u := clampf(float(c["t"]) / float(c["life"]), 0.0, 1.0)
		var p := u * u * 0.6 + u * 0.4
		var size := 16.0 * (1.0 - 0.3 * u)
		_icons.draw_set_transform(_coin_pos(c, p), float(c["rot"]) * 0.25, Vector2.ONE)
		_icons.draw_texture_rect(c["icon"] as Texture2D, Rect2(Vector2(-size, -size) * 0.5, Vector2(size, size)), false)
	_icons.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_sheen(view: Vector2) -> void:
	if _motion_off():
		return
	var t := float(_banner["t"])
	var u := clampf((t - 0.1) / 0.7, 0.0, 1.0)
	var x := lerpf(-60.0, view.x + 60.0, u)
	var color: Color = _banner["color"]
	_canvas.draw_texture_rect(_glow, Rect2(x - 60.0, float(_banner["y"]) - 8.0, 120.0, float(_banner["h"]) + 16.0),
			false, Color(color.lerp(Color.WHITE, 0.4), 0.55 * sin(u * PI)))


static func _coin_pos(c: Dictionary, p: float) -> Vector2:
	var q := 1.0 - p
	return (c["from"] as Vector2) * q * q + (c["ctrl"] as Vector2) * 2.0 * q * p + (c["to"] as Vector2) * p * p
