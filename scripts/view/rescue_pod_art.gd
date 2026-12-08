class_name RescuePodArt
extends RefCounted
## Cápsula de resgate atlante (coletável "capsule") na camada dos coletáveis do WorldView: o sobrevivente acenando
## (tira HD de tools/gen_rescue_pod.py), o halo ciano de "me pegue" que se abre em ondas, o farol de socorro piscando,
## o jato do bocal e um balanço suave. Só desenho, pelo relógio da vista: a Sim, o raio de coleta e a posição não mudam.
##
## A camada dos coletáveis não filtra (pixel art); a arte HD vai por CanvasTexture com filtro linear com mipmaps.

const TEX := "res://assets/art/hd/pickups/rescue_pod.png"
## Quadro em unidades lógicas (gen_rescue_pod.W x H), quadros na tira e quadros por segundo do aceno.
const SIZE := Vector2(24, 34)
const FRAMES := 4
const WAVE_FPS := 6.0
## Lâmpada do farol e bocal, relativos ao centro da cápsula (gen_rescue_pod.BEACON).
const BEACON := Vector2(0, -14)
const NOZZLE := Vector2(0, 16.5)
const HALO := Color(0.45, 1.0, 0.95)
const BEACON_ON := Color(1.0, 0.28, 0.12)
## Raio do halo (unidades) e período das ondas e do farol (segundos).
const HALO_R := 15.0
const WAVE_PERIOD := 1.4
const BLINK_PERIOD := 0.9
## Pontos do arco de cada onda do halo (redondo mesmo no tablet) e espessura do traço (unidades).
const RING_POINTS := 48
const RING_WIDTH := 1.8

static var _pod: CanvasTexture
static var _glow: CanvasTexture


static func _smooth(tex: Texture2D) -> CanvasTexture:
	var ct := CanvasTexture.new()
	ct.diffuse_texture = tex
	ct.texture_filter = SpriteBank.HD_FILTER
	return ct


static func _load() -> void:
	if _pod != null:
		return
	_pod = _smooth(SpriteBank.texture(TEX))
	_glow = _smooth(SpriteBank.generated("fx/glow_32"))


static func draw(ci: CanvasItem, at: Vector2, time: float) -> void:
	_load()
	if _pod.diffuse_texture == null:
		return
	var phase := at.x * 0.037
	# Halo: brilho suave e duas ondas que se abrem e somem.
	_centered(ci, _glow, at, 2.0 * HALO_R * (1.0 + 0.08 * sin(time * 3.0 + phase)), Color(HALO, 0.4))
	for k: int in 2:
		var u := fposmod(time / WAVE_PERIOD + phase + k * 0.5, 1.0)
		ci.draw_arc(at, HALO_R * (0.75 + 0.55 * u), 0.0, TAU, RING_POINTS,
				Color(HALO, 0.85 * (1.0 - u) * minf(1.0, u * 5.0)), RING_WIDTH, true)
	# Cápsula balançando na água.
	var bob := Vector2(0.0, 1.2 * sin(time * 2.6 + phase))
	ci.draw_set_transform(at + bob, 0.09 * sin(time * 1.9 + phase * 1.7))
	_centered(ci, _glow, NOZZLE, 7.0 * (0.85 + 0.15 * sin(time * 31.0 + phase)), Color(HALO, 0.7))
	var f := int(time * WAVE_FPS + phase * 3.0) % FRAMES
	var tex_size := _pod.get_size() / Vector2(FRAMES, 1)
	ci.draw_texture_rect_region(_pod, Rect2(-SIZE * 0.5, SIZE), Rect2(Vector2(f * tex_size.x, 0), tex_size))
	# Farol de socorro: duas piscadas curtas por ciclo, acesas acima de tudo.
	var b := fposmod(time + phase, BLINK_PERIOD)
	if b < 0.12 or (b > 0.24 and b < 0.36):
		_centered(ci, _glow, BEACON, 12.0, Color(BEACON_ON, 0.85))
		_centered(ci, _glow, BEACON, 4.0, Color(1.0, 0.85, 0.6))
	ci.draw_set_transform(Vector2.ZERO)


static func _centered(ci: CanvasItem, tex: Texture2D, at: Vector2, side: float, color: Color) -> void:
	ci.draw_texture_rect(tex, Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), false, color)


## Solta as texturas (SpriteBank.clear: saída do jogo e testes).
static func clear() -> void:
	_pod = null
	_glow = null
