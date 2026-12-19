class_name HudDrops
extends Control
## O ganho cai na tela (plano .ai/09, item Q): o que só aparecia no resultado sai fisicamente de onde nasceu, com um
## feixe de luz da cor da raridade, e voa até a bandeja do saque (HudGain):
##   - &"fragment": cristal com feixe dourado (fragmentos de aeronave, do chefe final);
##   - &"core": núcleo de oricalco com feixe ciano (os outros chefes);
##   - &"page" e &"glyph": página do diário e glifo atlante com feixe violeta.
## Fases de cada item: espera (o estouro do chefe vem antes), surge (0,15 s), paira com o feixe (0,75 s) e voa em arco
## até o alvo (0,5 s); ao chegar chama `landed`. Só visão: a Sim já deu o item.
## Leitura das balas: o feixe é fino, aditivo (nunca escurece nem cobre uma bala, só clareia) e de alfa baixo; vive
## menos de 1,5 s. "Reduzir lampejos" tira o pulso e baixa o feixe; "Reduzir movimento" troca o voo por um fade no
## lugar; no nível gráfico 0 só o ícone, sem o feixe.

const APPEAR := 0.15
const HOVER := 0.75
const FLY := 0.5
const FADE := 0.25
const BEAM_H := 64.0
const ICON := 7.0
## Itens vivos ao mesmo tempo (o mais velho chega antes).
const MAX_LIVE := 6
const COLORS := {&"fragment": UiTheme.GOLD, &"core": UiTheme.CYAN, &"page": UiTheme.VIOLET, &"glyph": UiTheme.VIOLET}

var reduced_motion := false
var reduced_flashes := false
## Sem o feixe (nível gráfico 0).
var plain := false

var _items: Array[Dictionary] = []
var _beams: Control
var _t: float = 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_beams = HudKit.ignore(Control.new())
	_beams.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_beams.show_behind_parent = true
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_beams.material = add
	_beams.draw.connect(_draw_beams)
	add_child(_beams)


## Solta `kind` em `at` (coordenadas do HUD) depois de `delay` s; `target` devolve o ponto de chegada (a bandeja anda
## com o layout) e `landed` é chamado ao chegar.
func drop(kind: StringName, at: Vector2, target: Callable, landed: Callable, delay: float = 0.0) -> void:
	if _items.size() >= MAX_LIVE:
		var old: Dictionary = _items.pop_front()
		(old["landed"] as Callable).call()
	_items.append({"kind": kind, "at": at, "target": target, "landed": landed, "t": -delay, "seed": randf() * TAU})
	set_process(true)


func live() -> int:
	return _items.size()


func kinds() -> Array[StringName]:
	var out: Array[StringName] = []
	for it: Dictionary in _items:
		out.append(it["kind"])
	return out


func _process(delta: float) -> void:
	_t += delta
	var i := 0
	while i < _items.size():
		var it := _items[i]
		it["t"] = float(it["t"]) + delta
		if float(it["t"]) >= _life():
			_items.remove_at(i)
			(it["landed"] as Callable).call()
			continue
		i += 1
	queue_redraw()
	_beams.queue_redraw()
	if _items.is_empty():
		set_process(false)


func _life() -> float:
	return APPEAR + HOVER + (FADE if reduced_motion else FLY)


## Posição, escala e alfa do item agora.
func _pose(it: Dictionary) -> Array:
	var t := float(it["t"])
	var at: Vector2 = it["at"]
	if t < 0.0:
		return [at, 0.0, 0.0]
	if t < APPEAR:
		var u := t / APPEAR
		return [at, 1.0 if reduced_motion else 0.4 + 0.6 * u, u]
	var bob := 0.0 if reduced_motion else sin(_t * 5.0 + float(it["seed"])) * 1.5
	t -= APPEAR
	if t < HOVER:
		return [at + Vector2(0, bob), 1.0, 1.0]
	t -= HOVER
	if reduced_motion:
		return [at, 1.0, 1.0 - t / FADE]
	var u := clampf(t / FLY, 0.0, 1.0)
	u = u * u * (3.0 - 2.0 * u)
	var end: Vector2 = (it["target"] as Callable).call()
	# Arco: sobe um pouco antes de cair na bandeja.
	var mid := (at + end) * 0.5 + Vector2(0, -minf(40.0, at.distance_to(end) * 0.25))
	var p := at.lerp(mid, u).lerp(mid.lerp(end, u), u)
	return [p, lerpf(1.0, 0.6, u), 1.0]


## Força do feixe (0 a 1): acende ao surgir, some no voo.
func _beam(it: Dictionary) -> float:
	var t := float(it["t"])
	if t < 0.0:
		return 0.0
	if t < APPEAR + HOVER:
		return minf(1.0, t / APPEAR)
	return maxf(0.0, 1.0 - (t - APPEAR - HOVER) / 0.2)


func _draw_beams() -> void:
	if plain:
		return
	for it: Dictionary in _items:
		var k := _beam(it)
		if k <= 0.0:
			continue
		var at: Vector2 = it["at"]
		var color: Color = COLORS.get(it["kind"], UiTheme.WHITE)
		var pulse := 1.0 if reduced_flashes else 0.8 + 0.2 * sin(_t * 9.0 + float(it["seed"]))
		var a := k * pulse * (0.22 if reduced_flashes else 0.32)
		var top := at.y - BEAM_H
		_beams.draw_rect(Rect2(at.x - 4.5, top, 9.0, BEAM_H), Color(color, a * 0.35))
		_beams.draw_rect(Rect2(at.x - 1.0, top, 2.0, BEAM_H), Color(color.lerp(Color.WHITE, 0.4), a))
		_beams.draw_circle(at, 6.0, Color(color, a * 0.6))


func _draw() -> void:
	for it: Dictionary in _items:
		var pose := _pose(it)
		if float(pose[2]) <= 0.0:
			continue
		paint(self, it["kind"], pose[0], ICON * float(pose[1]), float(pose[2]))


## Ícone de um item (também na bandeja do HudGain): cristal (losango), núcleo (disco com aro), página e glifo
## (hexágono), com contorno escuro para ler sobre qualquer fundo.
static func paint(ci: CanvasItem, kind: StringName, c: Vector2, r: float, alpha: float = 1.0) -> void:
	var color: Color = COLORS.get(kind, UiTheme.WHITE)
	var dark := Color(UiTheme.ABYSS, 0.85 * alpha)
	var fill := Color(color, alpha)
	var shine := Color(color.lerp(Color.WHITE, 0.6), alpha)
	match kind:
		&"fragment":
			var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.62, 0), c + Vector2(0, r),
					c + Vector2(-r * 0.62, 0)])
			ci.draw_colored_polygon(pts, fill)
			ci.draw_polyline(pts + PackedVector2Array([pts[0]]), dark, 1.0)
			ci.draw_line(c + Vector2(0, -r * 0.7), c + Vector2(-r * 0.3, 0), shine, 1.0)
		&"core":
			ci.draw_circle(c, r * 0.8, dark)
			ci.draw_circle(c, r * 0.65, fill)
			ci.draw_circle(c + Vector2(-r * 0.2, -r * 0.2), r * 0.22, shine)
		&"page":
			var rect := Rect2(c - Vector2(r * 0.55, r * 0.75), Vector2(r * 1.1, r * 1.5))
			ci.draw_rect(rect.grow(1.0), dark)
			ci.draw_rect(rect, fill)
			for k: int in range(3):
				var y := rect.position.y + r * (0.4 + 0.35 * k)
				ci.draw_line(Vector2(rect.position.x + 2.0, y), Vector2(rect.end.x - 2.0, y), Color(UiTheme.ABYSS,
						0.6 * alpha), 1.0)
		_:
			var hexagon := PackedVector2Array()
			for k: int in range(6):
				hexagon.append(c + Vector2.from_angle(TAU * k / 6.0 + PI / 6.0) * r * 0.85)
			ci.draw_colored_polygon(hexagon, fill)
			ci.draw_polyline(hexagon + PackedVector2Array([hexagon[0]]), dark, 1.0)
			ci.draw_circle(c, r * 0.25, shine)
