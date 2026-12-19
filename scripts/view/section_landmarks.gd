class_name SectionLandmarks
extends Node2D
## Marcos de trecho (.ai/09-plano-sensacao-de-progresso.md, Pilar B2): em cada fronteira de trecho (3 por fase) uma
## estrutura grande fica no chão em perspectiva e passa sob a câmera, como as colunas (ParallaxRig.floor_to_screen):
## aparece lá no alto do chão, onde ele anda a ~0,5x, e chega ao meio do campo na hora da fronteira. É a "placa de
## quilometragem" física, que se vê chegando de longe.
## Catálogo procedural por cenário (KINDS: 3 por cenário), só retângulos (caixas de pedra fatiadas como as colunas,
## nada de polígono), nas cores do próprio chão presas ao teto de brilho `lit` (as balas mantêm 4,5:1) e com a
## mesma neblina por distância.
## Posição: enquanto a fronteira está longe, a âncora no chão é estimada pelo tempo que falta (rolagem visual atual);
## quando ela entra na vista, a âncora trava e o marco anda só com a rolagem visual (sem parar se o relógio da fase
## parar num chefe: aí ele chega um pouco antes da fronteira).

## Caixa: [x (do centro), à frente (da âncora), largura, profundidade, altura, elevação, papel].
## Papéis: 0 pedra (lado), 1 escuro (base), 2 claro (tampa e peças altas), 3 enfeite (accent preso ao teto).
const SHAPES := {
	&"gate": [[0, 0, 220, 44, 6, 0, 1], [-84, 0, 28, 24, 112, 6, 0], [84, 0, 28, 24, 112, 6, 0],
			[0, 0, 200, 22, 16, 118, 2], [0, 0, 46, 14, 14, 134, 3], [-84, 0, 34, 28, 6, 112, 3], [84, 0, 34, 28, 6, 112, 3]],
	&"titan": [[0, 0, 96, 64, 14, 0, 1], [-18, 0, 18, 16, 52, 14, 0], [18, 0, 18, 16, 52, 14, 0],
			[0, 0, 58, 26, 48, 66, 0], [-40, 0, 14, 14, 44, 70, 0], [40, 0, 14, 14, 60, 74, 0], [0, 0, 22, 18, 20, 114, 2],
			[0, -10, 12, 2, 3, 122, 3], [52, 0, 4, 4, 150, 14, 3]],
	&"hull": [[-46, 0, 48, 156, 16, 0, 1], [-46, -40, 40, 60, 6, 16, 0], [-46, 50, 40, 52, 6, 16, 0],
			[-46, 34, 26, 34, 22, 22, 2], [-46, -20, 4, 4, 86, 22, 0], [-46, 64, 4, 4, 58, 22, 0], [-26, 0, 6, 156, 4, 14, 3]],
	&"lighthouse": [[40, 0, 46, 46, 22, 0, 1], [40, 0, 32, 30, 72, 22, 0], [40, 0, 24, 22, 40, 94, 0],
			[40, 0, 30, 28, 5, 134, 2], [40, 0, 16, 14, 12, 139, 3], [-20, 10, 60, 40, 10, 0, 1]],
	&"ziggurat": [[0, 0, 156, 120, 16, 0, 1], [0, 0, 118, 90, 16, 16, 0], [0, 0, 82, 62, 16, 32, 0],
			[0, 0, 48, 36, 16, 48, 2], [0, 0, 22, 18, 20, 64, 3]],
	&"rig": [[-62, -34, 8, 8, 72, 0, 1], [62, -34, 8, 8, 72, 0, 1], [-62, 34, 8, 8, 72, 0, 1], [62, 34, 8, 8, 72, 0, 1],
			[0, 0, 156, 86, 10, 72, 0], [-28, 0, 22, 20, 40, 82, 2], [-28, 0, 12, 12, 26, 122, 0],
			[44, 10, 6, 6, 54, 82, 3]],
	&"arch": [[-72, 0, 42, 36, 84, 0, 0], [72, 0, 42, 36, 84, 0, 0], [0, 0, 186, 32, 26, 84, 2],
			[-104, 14, 30, 26, 30, 0, 1], [104, -10, 24, 22, 24, 0, 1]],
	&"vent": [[0, 0, 96, 84, 20, 0, 1], [0, 0, 70, 60, 22, 20, 0], [0, 0, 46, 40, 22, 42, 0], [0, 0, 28, 24, 6, 64, 3],
			[-70, 20, 36, 30, 18, 0, 1], [-70, 20, 14, 12, 4, 18, 3]],
	&"tower": [[-20, 0, 48, 42, 132, 0, 0], [-34, 0, 20, 42, 16, 132, 0], [44, 10, 32, 30, 84, 0, 0],
			[-20, -22, 40, 2, 2, 40, 3], [-20, -22, 40, 2, 2, 80, 3], [44, -6, 24, 2, 2, 50, 3], [0, 0, 150, 70, 6, 0, 1]],
	&"dish": [[0, 0, 40, 40, 40, 0, 1], [0, 0, 14, 14, 22, 40, 0], [0, 0, 118, 84, 8, 62, 2], [0, 0, 4, 4, 34, 70, 3],
			[-60, 20, 26, 22, 26, 0, 0]],
	&"spire": [[0, 0, 40, 36, 64, 0, 0], [0, 0, 28, 24, 52, 64, 0], [0, 0, 14, 12, 40, 116, 2],
			[-40, 10, 22, 20, 60, 0, 0], [-40, 10, 10, 10, 30, 60, 2], [36, -8, 18, 16, 48, 0, 0], [0, 0, 130, 70, 6, 0, 1]],
	&"island": [[0, 0, 148, 96, 24, 44, 0], [0, 0, 96, 64, 18, 26, 1], [0, 0, 52, 36, 14, 12, 1], [0, 0, 20, 16, 10, 2, 1],
			[-30, 0, 30, 26, 34, 68, 2], [-30, 0, 10, 8, 14, 102, 3], [40, 10, 22, 20, 18, 68, 0]],
	&"beacon": [[0, 0, 10, 10, 164, 0, 0], [0, 0, 70, 46, 8, 104, 2], [0, 0, 18, 16, 14, 164, 3],
			[-40, 0, 4, 4, 60, 44, 0], [40, 0, 4, 4, 60, 44, 0]],
	&"airship": [[0, 0, 44, 156, 30, 72, 0], [0, 0, 38, 140, 6, 102, 2], [0, 10, 18, 44, 12, 60, 1],
			[0, -70, 60, 10, 4, 86, 0], [0, -70, 4, 10, 30, 92, 0], [0, 12, 14, 4, 3, 64, 3]],
	&"ring": [],
	&"panels": [[0, 0, 32, 32, 42, 30, 0], [-66, 0, 86, 34, 3, 50, 2], [66, 0, 86, 34, 3, 50, 2],
			[0, 0, 10, 10, 20, 72, 3], [-66, 0, 2, 36, 3, 51, 3], [66, 0, 2, 36, 3, 51, 3]],
	&"spine": [[0, 0, 18, 190, 14, 40, 0], [0, -60, 44, 40, 26, 34, 2], [0, 10, 40, 36, 22, 36, 0],
			[0, 70, 48, 44, 28, 33, 2], [-30, 10, 30, 6, 3, 46, 3], [30, 10, 30, 6, 3, 46, 3]],
	&"monolith": [[0, 0, 64, 16, 142, 0, 0], [0, -9, 64, 2, 2, 30, 3], [0, -9, 64, 2, 2, 66, 3], [0, -9, 64, 2, 2, 102, 3],
			[0, 0, 120, 60, 6, 0, 1], [-56, 10, 20, 14, 60, 0, 0], [56, 10, 20, 14, 46, 0, 0]],
	&"ribs": [],
	&"chimney": [[0, 0, 36, 32, 50, 0, 0], [0, 0, 28, 24, 40, 50, 0], [0, 0, 20, 18, 30, 90, 0], [0, 0, 22, 20, 4, 120, 3],
			[-44, 14, 24, 20, 40, 0, 0], [-44, 14, 16, 14, 3, 40, 3], [40, -10, 20, 18, 30, 0, 1], [0, 0, 140, 80, 6, 0, 1]],
}
## Três marcos por cenário, na ordem das fronteiras (trecho II, III e IV).
const KINDS := {
	&"ocean": [&"hull", &"lighthouse", &"titan"],
	&"atlantis": [&"gate", &"titan", &"ziggurat"],
	&"storm": [&"hull", &"rig", &"lighthouse"],
	&"volcanic": [&"arch", &"vent", &"ziggurat"],
	&"city": [&"tower", &"dish", &"gate"],
	&"ice": [&"spire", &"hull", &"arch"],
	&"stratosphere": [&"island", &"beacon", &"airship"],
	&"orbit": [&"ring", &"panels", &"spine"],
	&"core": [&"monolith", &"ziggurat", &"gate"],
	&"hadal": [&"ribs", &"chimney", &"gate"],
}
const LEAN := 0.0012
const SHADOW := Color(0.0, 0.01, 0.03, 0.3)
## Margem acima do topo da vista (altura dos marcos) para a âncora travar antes de aparecer.
const TOP_MARGIN := 60.0
## Fração da luminância de `lit` que nenhuma cor de marco passa.
const CAP := 0.7

var vscroll: float = 0.0
var cam_x: float = 0.0
var field := Rect2(17, 114, 270, 450)
var view_size := Vector2(305, 678)
## Menos fatias no nível gráfico mais baixo.
var detail: int = 2
var fog_color := Color()
var lift: float = 0.0
var kind: StringName = &"ocean"
var _bounds: Array[float] = []
## Âncora de cada marco no chão (unidades da rolagem visual) e se já travou.
var _anchor: Array[float] = []
var _locked: Array[bool] = []
var _done: Array[bool] = []
var _shadows: bool = true
var _colors: Array[Color] = []


## Cores dos papéis (pedra, escuro, claro, enfeite) para a paleta, abaixo de CAP do teto de brilho `lit`: o marco
## é grande e fica sob muitas balas, então fica mais escuro que o chão claro (as balas de cor escura, como a violeta
## no filtro de daltonismo, perdem contraste perto do teto).
static func colors(palette: Dictionary) -> Array[Color]:
	var cap := OceanBackdrop.luminance(palette["lit"]) * CAP
	var lit: Color = palette["lit"]
	var shoal: Color = palette["shoal"]
	return [OceanBackdrop.capped(shoal.lerp(lit, 0.45), cap), OceanBackdrop.capped(shoal.lerp(palette["deep"], 0.45), cap),
			OceanBackdrop.capped(lit.lightened(0.1), cap), OceanBackdrop.capped(palette["accent"], cap)]


## Caixas do marco `name` (o anel orbital e as costelas da fossa são gerados).
static func shape(name: StringName) -> Array:
	match name:
		&"ring":
			var out: Array = [[0, 0, 30, 30, 14, 8, 3]]
			for i: int in range(12):
				var a := TAU * float(i) / 12.0
				out.append([roundf(cos(a) * 92.0), roundf(sin(a) * 70.0), 24, 22, 10, 24, 0 if i % 3 else 2])
			for i: int in range(4):
				var a := TAU * (float(i) + 0.5) / 4.0
				out.append([roundf(cos(a) * 46.0), roundf(sin(a) * 35.0), 6, 6, 4, 26, 1])
			return out
		&"ribs":
			var out: Array = [[0, 0, 12, 176, 8, 0, 1], [0, -96, 42, 36, 24, 0, 2]]
			for i: int in range(6):
				var y := -60.0 + i * 26.0
				var half := 44.0 - absf(float(i) - 2.0) * 6.0
				out.append([-half, y, 6, 6, 52 - i * 4, 0, 0])
				out.append([half, y, 6, 6, 52 - i * 4, 0, 0])
				out.append([0, y, half * 2.0 + 6.0, 6, 5, 52 - i * 4, 2])
			return out
	return SHAPES.get(name, [])


## Marcos do cenário (3 nomes, um por fronteira).
static func catalog(p_kind: StringName) -> Array:
	return KINDS.get(p_kind, KINDS[&"ocean"])


func setup(palette: Dictionary, p_kind: StringName, bounds: Array[float], progress: float) -> void:
	kind = p_kind
	_colors = colors(palette)
	_shadows = bool(palette.get("shadows", true)) and String(palette.get("floor", "water")) != "none"
	fog_color = palette["mid"]
	_bounds = bounds
	_anchor.clear()
	_locked.clear()
	_done.clear()
	for b: float in bounds:
		_anchor.append(0.0)
		_locked.append(false)
		# Já passou (partida retomada no meio): não aparece.
		_done.append(progress >= b)


## Um quadro: `speed` é a rolagem visual atual (unidades por segundo de fase, já com o multiplicador).
func track(progress: float, length_s: float, speed: float) -> void:
	var y_ref := field.end.y
	var far := (ParallaxRig.floor_depth(-TOP_MARGIN, y_ref) - 1.0) / ParallaxRig.FLOOR_PERSP
	var near := (ParallaxRig.floor_depth(view_size.y + 160.0, y_ref) - 1.0) / ParallaxRig.FLOOR_PERSP
	var half := field.size.y * 0.5
	var mid := half / maxf(0.1, 1.0 - half * ParallaxRig.FLOOR_PERSP)
	var any := false
	for i: int in range(_bounds.size()):
		if _done[i]:
			continue
		if not _locked[i]:
			var anchor := vscroll + maxf(0.0, _bounds[i] - progress) * length_s * speed + mid
			_anchor[i] = anchor
			_locked[i] = anchor - vscroll <= far + 90.0
		elif _anchor[i] - vscroll < near - 200.0:
			_done[i] = true
		any = any or _locked[i] and not _done[i]
	visible = any
	if any:
		queue_redraw()


func _draw() -> void:
	var names := catalog(kind)
	for i: int in range(_bounds.size()):
		if _locked[i] and not _done[i]:
			_landmark(shape(names[i % names.size()]), _anchor[i] - vscroll)


func _landmark(boxes: Array, ahead: float) -> void:
	var y_ref := field.end.y
	var cx := field.get_center().x
	var center := field.get_center()
	# Do fundo para a frente: caixas com `à frente` maior primeiro; elevação maior por cima.
	var order := range(boxes.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var ba: Array = boxes[a]
		var bb: Array = boxes[b]
		return float(ba[1]) > float(bb[1]) if ba[1] != bb[1] else float(ba[5]) < float(bb[5]))
	if _shadows:
		for k: int in order:
			var bx: Array = boxes[k]
			if float(bx[5]) <= 0.0:
				var p := ParallaxRig.floor_to_screen(cx + float(bx[0]), ahead + float(bx[1]), cx, y_ref, cam_x)
				if p.z > 0.0:
					var foot := Vector2(float(bx[2]), float(bx[3])) * p.z
					draw_rect(Rect2(Vector2(p.x, p.y) - foot * 0.5 + Vector2(3.0, 2.0) * p.z,
							foot + Vector2(float(bx[4]) * 0.3 * p.z, 4.0 * p.z)), SHADOW)
	for k: int in order:
		_box(boxes[k], ahead, cx, y_ref, center)


func _box(bx: Array, ahead: float, cx: float, y_ref: float, center: Vector2) -> void:
	var p := ParallaxRig.floor_to_screen(cx + float(bx[0]), ahead + float(bx[1]), cx, y_ref, cam_x)
	if p.z <= 0.0:
		return
	var s := p.z
	var base := Vector2(p.x, p.y)
	if base.y < -260.0 or base.y > view_size.y + 200.0:
		return
	var elev := float(bx[5])
	var h := float(bx[4])
	var bottom := base + (base - center) * LEAN * elev - Vector2(0.0, elev * 0.75 * s)
	var top := base + (base - center) * LEAN * (elev + h) - Vector2(0.0, (elev + h) * 0.75 * s)
	var fog := clampf((1.0 / s - 1.0) * 1.5, 0.0, 1.0) * 0.75 * (1.0 - 0.3 * lift)
	var role := int(bx[6])
	var face := _colors[role].lerp(fog_color, fog)
	var dark := _colors[1].lerp(fog_color, fog)
	var foot := (Vector2(float(bx[2]), float(bx[3])) * s).round().max(Vector2.ONE)
	var cap_slices := 3 if detail <= 0 else 8
	var slices := clampi(int(bottom.distance_to(top) / 4.0) + 2, 2, cap_slices)
	for i: int in range(slices):
		var u := float(i) / float(slices - 1)
		var at := bottom.lerp(top, u)
		var r := Rect2((at - foot * 0.5).round(), foot)
		var col := dark.lerp(face, 0.35 + 0.65 * u) if role != 3 else face
		draw_rect(r, col)
		draw_rect(Rect2(r.position + Vector2(r.size.x * 0.68, 0.0), Vector2(ceilf(r.size.x * 0.32), r.size.y)),
				col.darkened(0.3))
	var cap := Rect2((top - foot * 0.5).round(), foot)
	draw_rect(cap, _colors[2].lerp(fog_color, fog) if role != 3 else face)
	draw_rect(Rect2(cap.position, Vector2(cap.size.x, 1.0)), _colors[3].lerp(fog_color, fog))
