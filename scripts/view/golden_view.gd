class_name GoldenView
extends Node2D
## Desenho da Corrente Dourada (1.44, plano .ai/09 item P; SimGolden) por cima das camadas do WorldView (filho dele,
## no mesmo espaço do campo): os peixes-luz dourados virados para onde nadam, com halo que pulsa no tempo da trilha,
## a medalha grande caindo, o brilho de cada peixe acertado, a fuga dos que escaparam e a água que brilha em ouro
## enquanto a corrente dura. O WorldView não desenha os peixes (SimEnemy.golden) nem a explosão deles.
##
## Só lê a Sim (nada aqui muda a partida). Texturas e draw_texture; o halo, o brilho da água e as faíscas vão num filho
## aditivo. "Reduzir flashes" baixa o brilho da água e do pulso; "reduzir movimento" tira o balanço do cardume.

## Quanto o halo cresce no pulso (fração), o alcance do brilho da água e o tempo de entrar e sair dele (s).
const PULSE_GROW := 0.35
const WATER_ALPHA := 0.11
const WATER_FADE := 0.6
## Manchas de luz da água: quantas, o tamanho (unidades) e quanto cada uma vagueia (unidades).
const POOLS := 6
const POOL_SIZE := 150.0
const POOL_DRIFT := Vector2(40.0, 30.0)
## Peixe: escala de desenho, passos de saída (apaga antes de escapar) e o balanço do corpo.
const FISH_SCALE := 1.5
const FISH_OUT := 18.0
const WIGGLE := 0.22
## Faíscas de acerto e de fuga (s).
const BURST_SECONDS := 0.45
const ESCAPE_SECONDS := 0.5
const BURSTS_MAX := 24
const GOLD := Color(1.0, 0.82, 0.32)

var sim: Sim
var reduce_flashes := false
var reduce_motion := false
## Fase do pulso (0..1 dentro do tempo) e o número do pulso: o Game passa o da trilha tocando quando ela tem grade
## (GoldenCurrentFx.update); sem grade, o do cardume na Sim.
var beat_phase: float = 0.0
var beat_index: int = 0
var time: float = 0.0
## Quanto da água dourada está à vista (0..1).
var water: float = 0.0
var _fish: Texture2D
var _medal: Texture2D
var _glow: Texture2D
var _sparkle: Texture2D
var _ring: Texture2D
var _add: Node2D
## {pos, t, kind (&"hit" | &"escape" | &"perfect"), seed}.
var _bursts: Array[Dictionary] = []


func setup(p_sim: Sim) -> void:
	sim = p_sim
	name = "GoldenView"
	_fish = SpriteBank.generated("enemies/golden_fish")
	_medal = SpriteBank.generated("pickups/golden_medal")
	_glow = SpriteBank.generated("fx/glow_32")
	_sparkle = SpriteBank.generated("fx/sparkle_9")
	_ring = SpriteBank.generated("fx/ring_32")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _add == null:
		_add = Node2D.new()
		_add.name = "GoldenGlow"
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_add.material = mat
		_add.draw.connect(_draw_add)
		# O halo e a água por baixo dos peixes (o filho desenha depois do pai sem isto).
		_add.show_behind_parent = true
		add_child(_add)
	_bursts.clear()
	water = 0.0


## Um quadro: anda o relógio, o brilho da água e as faíscas, e redesenha só quando há algo dourado.
func tick(delta: float) -> void:
	if sim == null:
		return
	time += delta
	var on := sim.stage.golden.active()
	water = clampf(water + (delta if on else -delta) / WATER_FADE, 0.0, 1.0)
	var i := _bursts.size() - 1
	while i >= 0:
		_bursts[i]["t"] = float(_bursts[i]["t"]) + delta
		var life := ESCAPE_SECONDS if _bursts[i]["kind"] == &"escape" else BURST_SECONDS
		if float(_bursts[i]["t"]) >= life:
			_bursts.remove_at(i)
		i -= 1
	var busy := on or water > 0.0 or not _bursts.is_empty() or has_medal()
	if busy or visible:
		visible = busy
		queue_redraw()
		_add.queue_redraw()


## Medalha grande ainda no campo.
func has_medal() -> bool:
	for pk: Dictionary in sim.pickups:
		if pk["kind"] == &"golden_medal":
			return true
	return false


## Eventos da Sim (GoldenCurrentFx): faíscas no ponto do peixe acertado, a fuga e a coroa da corrente perfeita.
func on_event(ev: Dictionary) -> void:
	match StringName(ev["type"]):
		&"golden_hit":
			_burst(ev.get("pos", Vector2.ZERO), &"hit")
		&"golden_escape":
			_burst(ev.get("pos", Vector2.ZERO), &"escape")
		&"golden_end":
			if bool(ev.get("perfect", false)):
				_burst(Vector2(sim.field.x * 0.5, sim.field.y * 0.3), &"perfect")
		&"golden_medal":
			_burst(ev.get("pos", Vector2.ZERO), &"perfect")


func _burst(at: Vector2, kind: StringName) -> void:
	if _bursts.size() >= BURSTS_MAX:
		_bursts.pop_front()
	_bursts.append({"pos": at, "t": 0.0, "kind": kind, "seed": _bursts.size() + int(at.x * 7.0 + at.y * 3.0)})


## Pulso do tempo (0..1, mais forte logo depois da batida).
func pulse() -> float:
	var u := 1.0 - beat_phase
	return u * u * (0.5 if reduce_flashes else 1.0)


## Direção de nado de um peixe: a derivada da trajetória (a Sim não guarda velocidade).
static func heading(e: SimEnemy) -> Vector2:
	var t := e.frames * Sim.STEP
	var d := Paths.position(e.path, e.origin, t + Sim.STEP, e.params) - Paths.position(e.path, e.origin, t, e.params)
	return d.normalized() if d.length_squared() > 0.0001 else Vector2.DOWN


## Quanto do peixe está à vista: acende enquanto sobe do fundo (sem colisão, SimEnemy.depth) e apaga antes de escapar.
static func presence(e: SimEnemy) -> float:
	var life := float(e.params.get("life", 600))
	var rise := (e.depth - SimEnemy.DEPTH_START) / (1.0 - SimEnemy.DEPTH_START)
	return clampf(minf(lerpf(0.25, 1.0, rise), (life - e.frames) / FISH_OUT), 0.0, 1.0)


func _draw() -> void:
	if sim == null:
		return
	var size := _fish.get_size() * FISH_SCALE if _fish != null else Vector2(16, 16)
	for e: SimEnemy in sim.enemies:
		if not e.golden or not e.alive:
			continue
		var p := presence(e)
		var dir := heading(e)
		var wiggle := 0.0 if reduce_motion else WIGGLE * sin(time * 14.0 + e.frames * 0.05 + float(e.origin.x))
		draw_set_transform(e.pos, dir.angle() + PI * 0.5 + wiggle, Vector2.ONE * lerpf(0.4, 1.0, p))
		if _fish != null:
			draw_texture_rect(_fish, Rect2(-size * 0.5, size), false, Color(1, 1, 1, p))
	draw_set_transform(Vector2.ZERO)
	for pk: Dictionary in sim.pickups:
		if pk["kind"] != &"golden_medal" or _medal == null:
			continue
		var bob := 1.0 + (0.0 if reduce_motion else 0.06 * sin(time * 6.0))
		var ms := _medal.get_size() * bob
		draw_set_transform(pk["pos"], 0.0 if reduce_motion else sin(time * 2.5) * 0.25, Vector2.ONE)
		draw_texture_rect(_medal, Rect2(-ms * 0.5, ms), false)
	draw_set_transform(Vector2.ZERO)


## Camada aditiva: a água dourada, o halo dos peixes no pulso, a luz da medalha e as faíscas.
func _draw_add() -> void:
	if sim == null:
		return
	var ci := _add
	if water > 0.0 and _glow != null:
		var a := WATER_ALPHA * water * (0.5 if reduce_flashes else 1.0) * (0.75 + 0.25 * pulse())
		ci.draw_rect(Rect2(Vector2.ZERO, sim.field), Color(0.32, 0.22, 0.04, a))
		for k: int in range(POOLS):
			var seed := float(k) * 1.7
			var drift := Vector2(sin(time * 0.2 + seed), cos(time * 0.17 + seed)) * POOL_DRIFT
			var c := Vector2(sim.field.x * (0.15 + 0.7 * fposmod(seed * 0.37, 1.0)),
					sim.field.y * (0.12 + 0.6 * fposmod(seed * 0.61, 1.0))) + drift
			var s := POOL_SIZE * (0.8 + 0.2 * sin(time * 0.9 + seed))
			ci.draw_texture_rect(_glow, Rect2(c - Vector2(s, s * 0.6) * 0.5, Vector2(s, s * 0.6)), false,
					Color(GOLD, a * 1.6))
	if _glow != null:
		var halo := 26.0 * (1.0 + PULSE_GROW * pulse())
		for e: SimEnemy in sim.enemies:
			if e.golden and e.alive:
				var p := presence(e)
				ci.draw_texture_rect(_glow, Rect2(e.pos - Vector2(halo, halo) * 0.5, Vector2(halo, halo)), false,
						Color(GOLD, 0.55 * p))
		for pk: Dictionary in sim.pickups:
			if pk["kind"] == &"golden_medal":
				var m := 44.0 * (1.0 + 0.2 * pulse())
				ci.draw_texture_rect(_glow, Rect2((pk["pos"] as Vector2) - Vector2(m, m) * 0.5, Vector2(m, m)), false,
						Color(GOLD, 0.8))
	for b: Dictionary in _bursts:
		_draw_burst(ci, b)


func _draw_burst(ci: Node2D, b: Dictionary) -> void:
	var at: Vector2 = b["pos"]
	var kind: StringName = b["kind"]
	var u := float(b["t"]) / (ESCAPE_SECONDS if kind == &"escape" else BURST_SECONDS)
	var fade := 1.0 - u
	if kind == &"escape":
		# Escapou: o brilho sobe e apaga, sem faísca (não é recompensa).
		if _glow != null:
			var s := 18.0 * (1.0 + u)
			ci.draw_texture_rect(_glow, Rect2(at + Vector2(0, -10.0 * u) - Vector2(s, s) * 0.5, Vector2(s, s)), false,
					Color(GOLD, 0.35 * fade))
		return
	var big := kind == &"perfect"
	var flash := fade * (0.6 if reduce_flashes else 1.0)
	if big and _glow != null:
		# Perfeita: um clarão macio que abre (o anel em pixel ampliado assim fica serrilhado).
		var g := 190.0 * (0.4 + 0.6 * u)
		ci.draw_texture_rect(_glow, Rect2(at - Vector2(g, g) * 0.5, Vector2(g, g)), false, Color(GOLD, 0.55 * flash))
	elif _ring != null:
		var r := 18.0 * (0.3 + u)
		ci.draw_texture_rect(_ring, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(GOLD, 0.9 * flash))
	if _sparkle != null:
		var n := 6 if not big else 12
		var reach := (16.0 if not big else 70.0) * (1.0 - (1.0 - u) * (1.0 - u))
		for k: int in range(n):
			var ang := TAU * (k + 0.5 * (int(b["seed"]) % 2)) / n
			var p := at + Vector2.from_angle(ang) * reach
			var s := 9.0 * (1.2 - u)
			ci.draw_texture_rect(_sparkle, Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(GOLD, fade))
