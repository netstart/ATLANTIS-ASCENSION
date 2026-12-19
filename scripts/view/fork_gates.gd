class_name ForkGates
extends Node2D
## Portões da Bifurcação no cenário (1.45, plano .ai/09 item S; SimFork), filho do WorldView no espaço do campo, logo
## abaixo dos itens (as pérolas leem por cima): enquanto a janela está aberta, uma linha de dois portões de pedra desce
## do alto do campo e chega à altura da nave no passo da escolha. Cada portão ocupa uma metade do campo, com o lintel
## na cor do ramo (menta: Corrente Calma; violeta: Corrente Funda) e uma seta para fora no meio dele; o pilar do meio é
## dos dois.
## Abaixo da linha, um tracejado no meio do campo mostra a divisa exata das metades (a regra da escolha) e a metade em
## que a equipe está agora (SimFork.lean) ganha um véu leve na cor do ramo; o portão dela acende e o outro esmaece.
## Na escolha, o portão escolhido brilha e os dois seguem descendo e somem em POST_SECONDS.
##
## Só lê a Sim (nada aqui muda a partida). Só retângulos e polígonos (como os marcos de trecho, SectionLandmarks).
## "Reduzir flashes" tira o brilho da escolha e baixa o véu; "reduzir movimento" tira a correnteza das setas.

## Linha dos portões no começo da janela (acima do campo, unidades do campo) e a altura dos pilares acima dela.
const TOP_Y := -40.0
const PILLAR_H := 30.0
const PILLAR_W := 12.0
const LINTEL_H := 8.0
## Depois da escolha: quanto tempo os portões seguem à vista e a velocidade com que descem (unidades/s).
const POST_SECONDS := 0.9
const POST_SPEED := 140.0
## Véu da metade escolhida agora e o tracejado do meio (alfa).
const VEIL_ALPHA := 0.07
const GUIDE_ALPHA := 0.4
const DASH := 6.0
## Pedra dos portões (escura, para as balas lerem por cima) e o filete claro do topo.
const STONE := Color(0.09, 0.13, 0.19)
const STONE_LIT := Color(0.28, 0.38, 0.48)
const SHADOW := Color(0.0, 0.01, 0.03, 0.45)

var sim: Sim
var reduce_flashes := false
var reduce_motion := false
var time: float = 0.0
## Ramo escolhido (para o brilho da escolha) e o tempo desde a escolha (-1 = ainda aberta ou nada à vista).
var chosen: StringName = &""
var since_choice: float = -1.0
## y da linha na escolha (a partir dali ela segue descendo).
var _choice_y: float = 0.0


func setup(p_sim: Sim) -> void:
	sim = p_sim
	name = "ForkGates"
	chosen = &""
	since_choice = -1.0
	visible = false


## Evento da Sim repassado pelo ForkFx.
func on_event(ev: Dictionary) -> void:
	if StringName(ev["type"]) == &"fork_chosen":
		chosen = StringName(String(ev.get("branch", "")))
		since_choice = 0.0
		_choice_y = sim.player.pos.y if sim != null else 0.0


## Um quadro de desenho.
func tick(delta: float) -> void:
	if sim == null:
		return
	time += delta
	if since_choice >= 0.0:
		since_choice += delta
		if since_choice > POST_SECONDS:
			since_choice = -1.0
	visible = sim.stage.fork.open() or since_choice >= 0.0
	if visible:
		queue_redraw()


## y da linha dos portões agora (unidades do campo).
func line_y() -> float:
	var fork := sim.stage.fork
	if fork.open():
		return lerpf(TOP_Y, sim.player.pos.y, fork.progress(sim))
	return _choice_y + maxf(0.0, since_choice) * POST_SPEED


## Ramo de cada lado (-1 esquerda, 1 direita).
func branch_of(side: int) -> StringName:
	var fork := sim.stage.fork
	return fork.left_branch if side < 0 else fork.right_branch


## Metade em que a equipe está agora (antes da escolha) ou a escolhida (depois).
func lit_side() -> int:
	if since_choice >= 0.0:
		return sim.stage.fork.side
	return sim.stage.fork.lean(sim)


func _draw() -> void:
	if sim == null:
		return
	var w := sim.field.x
	var mid := w * 0.5
	var y := line_y()
	var lit := lit_side()
	var fade := 1.0 if since_choice < 0.0 else clampf(1.0 - since_choice / POST_SECONDS, 0.0, 1.0)
	if since_choice < 0.0:
		_draw_guide(mid, y, lit)
	for side: int in [-1, 1]:
		var branch := branch_of(side)
		var on := lit == side
		var a := fade * (1.0 if on or lit == 0 else 0.55)
		if since_choice >= 0.0 and not on:
			a = fade * 0.35
		var x0 := 0.0 if side < 0 else mid
		_draw_gate(Rect2(x0, y - PILLAR_H, mid, PILLAR_H), side, HudDepthGauge.FORK_COLORS[branch], a, on)
	# Pilar do meio por cima dos dois portões (é dos dois).
	_pillar(Vector2(mid, y), fade)


## Tracejado da divisa e o véu da metade em que a equipe está, da linha até o fundo do campo.
func _draw_guide(mid: float, y: float, lit: int) -> void:
	var top := maxf(0.0, y)
	var bottom := sim.field.y
	if lit != 0:
		var color: Color = HudDepthGauge.FORK_COLORS[branch_of(lit)]
		var x0 := 0.0 if lit < 0 else mid
		draw_rect(Rect2(x0, top, mid, bottom - top), Color(color, VEIL_ALPHA * (0.6 if reduce_flashes else 1.0)))
	var flow := 0.0 if reduce_motion else fmod(time * 30.0, DASH * 2.0)
	var d := top + flow - DASH * 2.0
	while d < bottom:
		var a := maxf(d, top)
		var b := minf(d + DASH, bottom)
		if b > a:
			draw_rect(Rect2(mid - 1.0, a, 2.0, b - a), Color(UiTheme.ABYSS, GUIDE_ALPHA))
			draw_rect(Rect2(mid - 0.5, a, 1.0, b - a), Color(UiTheme.WHITE, GUIDE_ALPHA))
		d += DASH * 2.0


## Um portão: pilar de fora, lintel com o filete da cor do ramo, o vão translúcido e a seta para fora.
func _draw_gate(r: Rect2, side: int, color: Color, a: float, on: bool) -> void:
	var outer := r.position.x + PILLAR_W * 0.5 if side < 0 else r.end.x - PILLAR_W * 0.5
	_pillar(Vector2(outer, r.end.y), a)
	var inner := Rect2(r.position.x + PILLAR_W, r.end.y - PILLAR_H + LINTEL_H, r.size.x - PILLAR_W * 1.5,
			PILLAR_H - LINTEL_H)
	if side > 0:
		inner.position.x = r.position.x + PILLAR_W * 0.5
	draw_rect(inner, Color(color, (0.3 if on else 0.14) * a))
	var lintel := Rect2(r.position.x, r.position.y, r.size.x, LINTEL_H)
	draw_rect(Rect2(lintel.position + Vector2(2.0, 2.0), lintel.size), Color(SHADOW, SHADOW.a * a))
	draw_rect(lintel, Color(STONE, a))
	draw_rect(Rect2(lintel.position, Vector2(lintel.size.x, 1.0)), Color(STONE_LIT, a))
	draw_rect(Rect2(lintel.position.x, lintel.end.y - 3.0, lintel.size.x, 3.0), Color(color, a))
	if on and since_choice >= 0.0 and since_choice < 0.3 and not reduce_flashes:
		draw_rect(inner.grow(1.0), Color(UiTheme.WHITE, 0.35 * (1.0 - since_choice / 0.3)))
	# Seta para fora no meio do vão (chevron em três passos que corre para o lado do portão).
	var c := Vector2(inner.get_center().x, inner.position.y + inner.size.y * 0.5)
	var run := 0.0 if reduce_motion else fmod(time * 2.0, 1.0)
	for k: int in range(3):
		var off := (float(k) - 1.0 + run) * 9.0 * side
		var tip := c + Vector2(off + 4.0 * side, 0.0)
		var pts := PackedVector2Array([tip, tip + Vector2(-6.0 * side, -6.0), tip + Vector2(-9.0 * side, -6.0),
				tip + Vector2(-3.0 * side, 0.0), tip + Vector2(-9.0 * side, 6.0), tip + Vector2(-6.0 * side, 6.0)])
		var fade_k := (1.0 - absf(float(k) - 1.0 + run - 0.5) / 1.5) if not reduce_motion else 1.0
		draw_colored_polygon(pts, Color(color, a * clampf(fade_k, 0.2, 1.0)))


## Pilar de pedra fatiado (base escura, faces mais claras para cima, tampa clara), com sombra.
func _pillar(base: Vector2, a: float) -> void:
	var r := Rect2(base.x - PILLAR_W * 0.5, base.y - PILLAR_H, PILLAR_W, PILLAR_H + 6.0)
	draw_rect(Rect2(r.position + Vector2(2.0, 2.0), r.size), Color(SHADOW, SHADOW.a * a))
	for i: int in range(4):
		var u := float(i) / 3.0
		var slice := Rect2(r.position.x, r.position.y + r.size.y * (1.0 - (u + 1.0 / 3.0)), r.size.x, r.size.y / 3.0)
		draw_rect(slice.intersection(r), Color(STONE.lerp(STONE_LIT, 0.15 + 0.35 * u), a))
	draw_rect(Rect2(r.position.x + r.size.x * 0.66, r.position.y, r.size.x * 0.34, r.size.y), Color(SHADOW, 0.25 * a))
	draw_rect(Rect2(r.position.x - 1.0, r.position.y - 3.0, r.size.x + 2.0, 3.0), Color(STONE_LIT, a))
