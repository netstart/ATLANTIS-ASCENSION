class_name EssenceView
extends Node2D
## Essência da Ressonância no campo (1.44; SimResonance, revisão 14): pontos de luz pequenos em jade voando sozinhos
## para a nave. Só lê Sim.essence_points. Fica por baixo das balas inimigas (WorldView: logo antes do weather_slot) e
## em jade, longe de todas as cores de bala inimiga (ciano, ouro, violeta e coral; conferido em tests/flow_tests.gd):
## um ponto voando na nave não pode parecer tiro. Halo aditivo fraco nas qualidades média e alta; na baixa, só o
## miolo. "Reduzir clarões" apaga o halo; "reduzir movimento" tira o rastro.

## Jade da Ressonância (a mesma cor do anel no botão de PODER, HudResonance).
const COLOR := Color(0.5, 1.0, 0.72)
## Raio do miolo (abaixo do da menor bala inimiga, 2 u) e do halo.
const CORE := 1.5
const HALO := 5.0
const HALO_ALPHA := 0.35
## Rastro: o ponto deixa uma linha curta na direção de onde veio (fração da velocidade).
const TRAIL := 0.025

var sim: Sim
var fx_level: int = 2
var reduce_flashes := false
var reduce_motion := false
var _glow: Texture2D


## Entra no `world` por baixo das balas inimigas e lê `p_sim` a cada quadro.
func attach(p_sim: Sim, world: WorldView) -> void:
	sim = p_sim
	fx_level = world.fx_level
	reduce_flashes = world.reduce_flashes
	reduce_motion = world.reduce_motion
	_glow = SpriteBank.generated("fx/glow_32")
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	world.add_child(self)
	world.move_child(self, world.weather_slot.get_index())
	visible = sim.resonance.enabled


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if sim == null:
		return
	var halo := fx_level >= 1 and not reduce_flashes and _glow != null
	for pt: Dictionary in sim.essence_points:
		var p: Vector2 = pt["pos"]
		var big := clampf(float(int(pt["amount"])) / 4.0, 0.0, 1.0)
		if halo:
			var r := HALO * (1.0 + 0.4 * big)
			draw_texture_rect(_glow, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(COLOR, HALO_ALPHA))
		if not reduce_motion:
			var tail := (pt["vel"] as Vector2) * TRAIL
			draw_line(p - tail, p, Color(COLOR, 0.45), 1.0, true)
		draw_circle(p, CORE * (1.0 + 0.3 * big), COLOR.lerp(Color.WHITE, 0.35), true, -1.0, true)
