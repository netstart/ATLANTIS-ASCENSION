class_name AbyssMotes
extends Control
## Plâncton luminoso dos menus (1.9): pontos de luz que sobem devagar pela água do fundo compartilhado,
## balançam com a corrente e piscam, em três profundidades que seguem o parallax do dedo. A cor segue o
## destaque do humor da tela (AbyssBackdrop.MOODS), com alguns brancos e raros dourados.
##
## Desenhado em mistura aditiva com a textura de brilho do projeto, a 30 Hz junto com o fundo (quem
## chama queue_redraw é o AbyssBackdrop). Posições vêm de hash fixo: nada aleatório, nada global.

const COUNT := 42
## Bolhas em 3 camadas de profundidade (longe, meio, perto) e cardumes distantes (1.46).
const BUBBLES := 24
const BUBBLES_MOBILE := 14
const SHOALS := 3
const FISH := 7
## Quanto cada camada de bolhas anda com o parallax e com a rolagem (longe devagar, perto rápido).
const LAYER_PARALLAX: Array[float] = [0.4, 1.0, 1.9]

var clock: float = 0.0
var parallax := Vector2.ZERO
var accent := Color("2ff3e0")
## Rolagem vertical da tela (mapa e listas): as bolhas andam junto, cada camada a seu passo.
var scroll: float = 0.0

var _glow: Texture2D


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add


func _ready() -> void:
	_glow = SpriteBank.generated("fx/glow_32")


## Posição e brilho de um ponto (testes): x, y, raio, alfa.
func mote(i: int) -> Vector4:
	var w := maxf(size.x, 1.0)
	var h := maxf(size.y, 1.0)
	var depth := 0.35 + 0.65 * _unit(i, 3)
	var speed := (6.0 + 10.0 * _unit(i, 5)) * depth
	var y := fposmod(_unit(i, 7) * (h + 40.0) - clock * speed, h + 40.0) - 20.0
	var sway := sin(clock * (0.3 + 0.3 * _unit(i, 11)) + i) * 7.0 * depth
	var x := _unit(i, 13) * w + sway + parallax.x * 14.0 * depth
	var twinkle := 0.6 + 0.4 * sin(clock * (1.2 + 1.6 * _unit(i, 17)) + i * 2.3)
	var radius := (1.2 + 2.2 * _unit(i, 19)) * (0.6 + depth * 0.6)
	return Vector4(x, y + parallax.y * 10.0 * depth, radius, (0.3 + 0.5 * depth) * twinkle)


func _draw_plankton() -> void:
	if _glow == null:
		return
	for i: int in range(COUNT):
		var m := mote(i)
		var color := accent
		if i % 10 == 3:
			color = UiTheme.GOLD
		elif i % 3 == 0:
			color = Color(0.85, 0.97, 1.0)
		var halo := m.z * 3.2
		draw_texture_rect(_glow, Rect2(m.x - halo, m.y - halo, halo * 2.0, halo * 2.0), false,
				Color(color, m.w * 0.45))
		draw_texture_rect(_glow, Rect2(m.x - m.z, m.y - m.z, m.z * 2.0, m.z * 2.0), false, Color(color, m.w))


## Camada (0 longe, 1 meio, 2 perto) de uma bolha.
static func bubble_layer(i: int) -> int:
	return i % 3


func bubble_count() -> int:
	return BUBBLES_MOBILE if OS.has_feature("mobile") else BUBBLES


## Posição e raio de uma bolha (testes): x, y, raio, alfa. Sobe, balança e some perto da superfície.
func bubble(i: int) -> Vector4:
	var w := maxf(size.x, 1.0)
	var h := maxf(size.y, 1.0)
	var layer := bubble_layer(i)
	var k := LAYER_PARALLAX[layer]
	var speed := (9.0 + 14.0 * _unit(i, 23)) * (0.6 + 0.5 * k)
	var span := h + 60.0
	var y := fposmod(_unit(i, 29) * span - clock * speed - scroll * 0.25 * k, span) - 30.0
	var x := _unit(i, 31) * w + sin(clock * (0.7 + 0.5 * _unit(i, 37)) + float(i) * 1.9) * 5.0 * k \
			+ parallax.x * 18.0 * k
	var radius := (1.0 + 1.6 * _unit(i, 41)) * (0.7 + 0.45 * k)
	var fade := clampf(y / (h * 0.25), 0.0, 1.0) * clampf((h + 25.0 - y) / 40.0, 0.0, 1.0)
	return Vector4(x, y + parallax.y * 8.0 * k, radius, (0.18 + 0.12 * k) * fade)


## Peixe `f` do cardume `s` (testes): x, y, tamanho, sentido (+1 vai para a direita).
func fish(s: int, f: int) -> Vector4:
	var w := maxf(size.x, 1.0)
	var h := maxf(size.y, 1.0)
	var dir := 1.0 if s % 2 == 0 else -1.0
	var period := 70.0 + 26.0 * _unit(s, 43)
	var u := fposmod(clock / period + _unit(s, 47), 1.0)
	var lead := (u * (w + 160.0) - 80.0) if dir > 0.0 else (w + 80.0 - u * (w + 160.0))
	var row := float(f)
	var x := lead - dir * (row * 7.0 + _unit(s * 9 + f, 53) * 9.0)
	var y := h * (0.22 + 0.17 * float(s)) + sin(clock * 0.5 + row * 1.3 + float(s)) * 4.0 \
			+ (_unit(s * 9 + f, 59) - 0.5) * 20.0 + parallax.y * 4.0
	return Vector4(x + parallax.x * 6.0, y, 3.0 + 1.6 * _unit(s, 61), dir)


func _draw() -> void:
	_draw_plankton()
	_draw_shoals()
	_draw_bubbles()


func _draw_shoals() -> void:
	var shoals := 2 if OS.has_feature("mobile") else SHOALS
	for s: int in range(shoals):
		for f: int in range(FISH):
			var m := fish(s, f)
			var body := PackedVector2Array([
				Vector2(m.x + m.w * m.z * 1.6, m.y), Vector2(m.x, m.y - m.z * 0.7),
				Vector2(m.x - m.w * m.z * 1.2, m.y), Vector2(m.x, m.y + m.z * 0.7)])
			var tail := PackedVector2Array([
				Vector2(m.x - m.w * m.z * 1.1, m.y), Vector2(m.x - m.w * m.z * 2.0, m.y - m.z * 0.7),
				Vector2(m.x - m.w * m.z * 2.0, m.y + m.z * 0.7)])
			var c := Color(accent.lerp(Color(0.8, 0.95, 1.0), 0.4), 0.14)
			draw_colored_polygon(body, c)
			draw_colored_polygon(tail, c)


func _draw_bubbles() -> void:
	for i: int in range(bubble_count()):
		var b := bubble(i)
		if b.w <= 0.01:
			continue
		var c := Color(0.82, 0.96, 1.0, b.w)
		draw_arc(Vector2(b.x, b.y), b.z, 0.0, TAU, 10, c, 1.0)
		draw_circle(Vector2(b.x - b.z * 0.35, b.y - b.z * 0.35), maxf(0.5, b.z * 0.22), Color(1, 1, 1, b.w * 1.4))


static func _unit(i: int, salt: int) -> float:
	return float(absi(hash(i * 131 + salt * 7919)) % 10000) / 10000.0
