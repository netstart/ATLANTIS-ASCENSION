class_name SquadArt
extends RefCounted
## Desenho dos Atlantes de escolta e das bolhas de poder (1.41, plano .ai/09 Pilar D4 e item J), chamado pela
## PowerFx. Só desenho, pelo relógio da vista: posição, nível e tempo vêm da Sim.
##
## Atlante de escolta: um casulo pequeno nas cores da cápsula de resgate (RescuePodArt: casco escuro, friso e halo
## ciano-menta, farol laranja), um núcleo aceso e a boca que acende quando a nave atira. Lido de
## longe como "a cápsula que você salvou, voando com você", e diferente dos drones da secundária (fx/drone).
## Bolha de poder: esfera translúcida com o número do nível em ouro, um reflexo e o brilho por baixo; no último
## segundo pisca (com "reduzir flashes", apaga devagar em vez de piscar).

const HULL := Color(0.08, 0.2, 0.26)
const RIM := RescuePodArt.HALO
const BEACON := RescuePodArt.BEACON_ON
## Meia largura e meia altura do casulo (unidades).
const DRONE_HALF := Vector2(3.6, 5.0)
## Raio da bolha (unidades) e o último segundo (passos) em que ela pisca.
const BUBBLE_R := 12.0
const BLINK_FRAMES := 60
const BUBBLE_TINT := Color(0.62, 0.95, 1.0)
## Opacidade do miolo da bolha, do brilho por baixo dela e do halo da escolta (PowerFx.under_bullets).
const BUBBLE_FILL := 0.08
const BUBBLE_GLOW := 0.14
const HALO_ALPHA := 0.24
const NUMBER := Color(1.0, 0.86, 0.42)


## Casco do Atlante de escolta (camada normal).
static func drone(ci: CanvasItem, at: Vector2, time: float, calm: bool, index: int = 0) -> void:
	var bob := Vector2(0.0, 0.8 * sin(time * 3.1 + float(index) * 1.9)) if not calm else Vector2.ZERO
	var c := at + bob
	var h := DRONE_HALF
	var body := PackedVector2Array([c + Vector2(0, -h.y), c + Vector2(h.x, -h.y * 0.35), c + Vector2(h.x * 0.8, h.y * 0.6),
			c + Vector2(0, h.y), c + Vector2(-h.x * 0.8, h.y * 0.6), c + Vector2(-h.x, -h.y * 0.35)])
	ci.draw_colored_polygon(body, HULL)
	var rim := body.duplicate()
	rim.append(body[0])
	ci.draw_polyline(rim, Color(RIM, 0.95), 0.9, true)
	# Asinhas e o núcleo: o "sobrevivente" aceso no meio.
	ci.draw_line(c + Vector2(-h.x, 0.4), c + Vector2(-h.x - 2.2, 2.2), Color(RIM, 0.8), 0.8, true)
	ci.draw_line(c + Vector2(h.x, 0.4), c + Vector2(h.x + 2.2, 2.2), Color(RIM, 0.8), 0.8, true)
	ci.draw_circle(c + Vector2(0, -0.6), 1.5, Color(0.85, 1.0, 0.98))
	var blink := fposmod(time + float(index) * 0.3, RescuePodArt.BLINK_PERIOD) < 0.12 or calm
	ci.draw_circle(c + Vector2(0, h.y - 1.2), 0.8, BEACON if blink else BEACON.darkened(0.5))


## Luz do Atlante de escolta (camada aditiva): halo, núcleo e, quando a nave atira, a boca acesa. O feixe fraco em
## si são tiros da Sim (tipo "shot_escort", BulletRenderer): aqui só a luz, nada que pareça dano a mais.
static func drone_light(ci: CanvasItem, at: Vector2, time: float, calm: bool, firing: bool, glow: Texture2D,
		index: int = 0) -> void:
	if glow == null:
		return
	var breathe := 0.85 + 0.15 * sin(time * 4.0 + float(index)) if not calm else 0.9
	_centered(ci, glow, at, 18.0 * breathe, Color(RIM, HALO_ALPHA))
	_centered(ci, glow, at + Vector2(0, -0.6), 6.0, Color(0.85, 1.0, 0.98, 0.7))
	if firing:
		var flick := 1.0 if calm else 0.75 + 0.25 * sin(time * 47.0 + float(index) * 2.0)
		_centered(ci, glow, at + Vector2(0, -DRONE_HALF.y - 1.0), 7.0, Color(RIM, 0.6 * flick))


## Opacidade da bolha pelos passos que faltam: inteira até o último segundo, depois pisca (ou apaga devagar).
static func bubble_alpha(frames_left: int, time: float, calm: bool) -> float:
	if frames_left >= BLINK_FRAMES:
		return 1.0
	if calm:
		return 0.35 + 0.65 * float(maxi(0, frames_left)) / float(BLINK_FRAMES)
	return 1.0 if int(time * 10.0) % 2 == 0 else 0.3


## Bolha de poder (camada normal): esfera translúcida, reflexo e o número do nível.
static func bubble(ci: CanvasItem, at: Vector2, level: int, frames_left: int, time: float, calm: bool,
		ring: Texture2D) -> void:
	var a := bubble_alpha(frames_left, time, calm)
	var wobble := Vector2(1.0 + 0.05 * sin(time * 5.0), 1.0 - 0.05 * sin(time * 5.0)) if not calm else Vector2.ONE
	var r := BUBBLE_R
	ci.draw_set_transform(at, 0.0, wobble)
	ci.draw_circle(Vector2.ZERO, r, Color(BUBBLE_TINT, BUBBLE_FILL * a))
	if ring != null:
		ci.draw_texture_rect(ring, Rect2(Vector2(-r, -r) * 1.12, Vector2(r, r) * 2.24), false,
				Color(BUBBLE_TINT, 0.85 * a))
	else:
		ci.draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(BUBBLE_TINT, 0.85 * a), 1.2, true)
	ci.draw_arc(Vector2.ZERO, r * 0.7, PI * 1.1, PI * 1.45, 8, Color(1, 1, 1, 0.75 * a), 1.2, true)
	ci.draw_set_transform(Vector2.ZERO)
	var text := str(level)
	var font := Locale.font
	if font == null:
		return
	var base := at + Vector2(-r, 4.0)
	ci.draw_string_outline(font, base, text, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 11, 3,
			Color(0.02, 0.04, 0.08, 0.85 * a))
	ci.draw_string(font, base, text, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 11, Color(NUMBER, a))


## Brilho da bolha por baixo (camada aditiva).
static func bubble_light(ci: CanvasItem, at: Vector2, frames_left: int, time: float, calm: bool,
		glow: Texture2D) -> void:
	if glow == null:
		return
	_centered(ci, glow, at, BUBBLE_R * 3.2, Color(BUBBLE_TINT, BUBBLE_GLOW * bubble_alpha(frames_left, time, calm)))


static func _centered(ci: CanvasItem, tex: Texture2D, at: Vector2, side: float, color: Color) -> void:
	ci.draw_texture_rect(tex, Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), false, color)
