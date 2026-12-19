class_name PowerFx
extends RefCounted
## "Sentir o poder" no campo (1.41, plano .ai/09 Pilar D e item J), por cima do que o WorldView já desenha. Só
## desenho: lê a Sim e os eventos dela, nunca escreve nela. Camadas próprias, encaixadas na ordem do WorldView:
##   holograma (uma por nave, shaders/ship_hologram.gdshader) e corpo (escolta, bolhas) logo acima da nave;
##   luz aditiva (aura da Ascensão, coroa, boca das asas, luz da escolta e das bolhas) logo acima dos clarões.
## Tudo fica abaixo das balas inimigas (a leitura delas vem antes de qualquer brilho).
##
## - Pintura da fase em holograma: cada nível de arma ganho na fase acende mais uma peça da evolução do hangar
##   (hangar 3 com 2 ganhos mostra até a peça do nível 5), em ciano, pelo shader de diferença entre dois quadros da
##   tira <nave>_evo.png (tools/gen_livery.py): nenhuma arte nova. Com as asas atirando, os canhões de asa (nível 3)
##   aparecem mesmo num hangar abaixo dele. Hangar no 10: em vez de peça, o brilho de ouro da coroa, que cresce com o
##   nível da arma.
## - Asas de fogo: com SimPlayer.wings_firing(), a boca dos canhões de asa lampeja a 12 Hz (aceso fixo em "reduzir
##   flashes").
## - Ascensão: aura de ouro na nave, o rastro de centelhas (o do WorldView) e o tiro dourado (o modulate da camada
##   dos tiros do jogador, que leva o halo junto). Sobrecarga: o mesmo tiro dourado enquanto durar.
## - Bolhas de poder (Sim.power_bubbles), Atlantes de escolta (SimPlayer.drones) e os retornos dos eventos: anel de
##   luz da cerimônia, estouro da bolha, entrada e sacrifício da escolta, "+BÔNUS" da cápsula com a esquadrilha cheia.
## Toda leitura de estado novo da Sim passa por `in`/has_method: a vista roda com a Sim de antes também.

const HOLO_ALPHA := 0.85
## Ciano do anel da cerimônia de nível; ouro da Ascensão e da Sobrecarga.
const LEVEL_RING := Color(0.55, 1.0, 1.0)
const GOLD := ShipLivery.GOLD
## Modulate da camada dos tiros do jogador no ouro: o branco do miolo vira ouro, o ciano vira ouro claro.
const GOLD_SHOTS := Color(2.1, 1.05, 0.42)
## Peça dos canhões de asa (data/livery.json).
const WING_GUNS_LEVEL := 3
## Picos de opacidade dos brilhos que ficam por baixo das balas inimigas (under_bullets: a régua da leitura).
const AURA_GLOW := 0.1
const AURA_RING := 0.16
const OVERDRIVE_GLOW := 0.24
const CROWN_GLOW := 0.26
const TRAIL_GLOW := 0.2

var world: WorldView
var reduce_flashes := false
var fx_level := 2

var _holo: Array[_Layer] = []
var _body: _Layer
var _add: _Layer
## Nível da arma de cada nave no começo da missão: os ganhos contam a partir dele.
var _start: Array[int] = [1, 1]
var _gold_shots := false
var _glow: Texture2D
var _ring: Texture2D


func setup(p_world: WorldView) -> void:
	world = p_world
	reduce_flashes = world.reduce_flashes
	fx_level = world.fx_level
	var sim := world.sim
	_start = [sim.player.level, sim.wing.level if sim.wing != null else 1]
	_glow = SpriteBank.generated("fx/glow_32")
	_ring = SpriteBank.generated("fx/ring_128")
	var at := world._player.get_index() + 1
	for i: int in range(2):
		var layer := _Layer.new(_draw_holo.bind(i))
		layer.texture_filter = SpriteBank.HD_FILTER
		layer.material = holo_material(_art_of(i))
		_holo.append(layer)
		world.add_child(layer)
		world.move_child(layer, at + i)
	_body = _Layer.new(_draw_body)
	_body.texture_filter = SpriteBank.HD_FILTER
	world.add_child(_body)
	world.move_child(_body, at + 2)
	_add = _Layer.new(_draw_add)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_add.material = add
	_add.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	world.add_child(_add)
	world.move_child(_add, world._fx_add.get_index() + 1)


## Material do holograma de uma nave (a base dela entra no shader: no hangar 1 o casco não está na tira).
static func holo_material(art: Dictionary) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ship_hologram.gdshader") as Shader
	var evo: Texture2D = ShipLivery.evo(art)["evo"] if not art.is_empty() else null
	if evo != null:
		mat.set_shader_parameter("frames", float(evo.get_width() / int(art["tex_size"])))
		mat.set_shader_parameter("base_tex", art.get("base"))
	return mat


## Um quadro: o tiro dourado e o redesenho das camadas.
func refresh(_delta: float) -> void:
	var pl := world.sim.player
	var gold := pl.alive and (ascended(pl) or overdrive_left(pl) > 0)
	if gold != _gold_shots:
		_gold_shots = gold
		world._player_bullets.modulate = GOLD_SHOTS if gold else Color.WHITE
	for layer: _Layer in _holo:
		layer.queue_redraw()
	_body.queue_redraw()
	_add.queue_redraw()


func on_event(ev: Dictionary) -> void:
	var at: Vector2 = ev.get("pos", Vector2.ZERO)
	var who := player_of(world.sim, ev)
	match StringName(String(ev.get("type", ""))):
		&"orb":
			if bool(ev.get("up", false)) and who != null:
				# Anel de luz saindo da nave: a cerimônia de nível (o som, a pausa e a legenda são do PowerCeremony).
				world._ring_at(who.pos, 0.4, 64.0, LEVEL_RING)
		&"ascend":
			var p := who.pos if who != null else at
			world._ring_at(p, 0.55, 120.0, GOLD)
			world._ring_at(p, 0.35, 56.0, Color(1, 1, 1))
			world.fx.collect(p, GOLD, true)
		&"overdrive":
			var p := who.pos if who != null else at
			world._ring_at(p, 0.35, 70.0, GOLD)
			world.fx.collect(p, GOLD, false)
		&"power_bubble":
			world._ring_at(at, 0.3, 26.0, SquadArt.BUBBLE_TINT)
		&"power_recapture":
			world._ring_at(at, 0.35, 40.0, SquadArt.BUBBLE_TINT)
			world.fx.collect(at, SquadArt.BUBBLE_TINT, true)
		&"bubble_lost":
			world._ring_at(at, 0.3, 22.0, Color(SquadArt.BUBBLE_TINT, 0.6))
		&"drone_join":
			world._ring_at(at, 0.4, 34.0, SquadArt.RIM)
			world.fx.collect(at, SquadArt.RIM, true)
		&"drone_sacrifice":
			# Estouro em bolha: anel largo, um menor e bolhas de luz na cor da cápsula.
			world._ring_at(at, 0.5, 52.0, SquadArt.RIM)
			world._ring_at(at, 0.3, 24.0, Color(1, 1, 1))
			world.fx.explosion(at, 0.8, Color(SquadArt.RIM, 0.9))
			world.fx.collect(at, SquadArt.RIM, true)
		&"pod_bonus":
			world.fx.popup(at, int(ev.get("score", 0)), UiTheme.GOLD)
			world.fx.popups.append({"pos": at + Vector2(0, -11), "text": tr("hud.pod_bonus"), "t": 0.0,
					"color": UiTheme.GOLD})


# --- Leitura da Sim (com guarda: a Sim de antes da 1.41 não tem estes campos) ---------------------

## A nave do evento (campo "player": 0 a nave 1, 1 a ala do co-op).
static func player_of(sim: Sim, ev: Dictionary) -> SimPlayer:
	return sim.wing if int(ev.get("player", 0)) == 1 and sim.wing != null else sim.player


static func ascended(pl: SimPlayer) -> bool:
	return "ascended" in pl and bool(pl.get("ascended"))


static func overdrive_left(pl: SimPlayer) -> int:
	return int(pl.get("overdrive")) if "overdrive" in pl else 0


static func wings_firing(pl: SimPlayer) -> bool:
	return pl.alive and pl.has_method("wings_firing") and bool(pl.call("wings_firing"))


static func drones_of(pl: SimPlayer) -> Array:
	return pl.get("drones") if "drones" in pl and pl.get("drones") is Array else []


static func bubbles_of(sim: Sim) -> Array:
	return sim.get("power_bubbles") if "power_bubbles" in sim and sim.get("power_bubbles") is Array else []


## Níveis de arma ganhos na fase (a partir do nível do começo), 0 se perdeu mais do que ganhou.
static func gains(level: int, start: int) -> int:
	return maxi(0, level - start)


## Nível da peça mais alta em holograma: o hangar mais os ganhos, até o 10; com as asas atirando, ao menos os
## canhões de asa. Igual ao hangar quando não há nada a mostrar.
static func holo_level(hangar: int, gained: int, wings: bool) -> int:
	var top := mini(Economy.SHIP_MAX_LEVEL, hangar + gained)
	if wings:
		top = maxi(top, WING_GUNS_LEVEL)
	return maxi(hangar, top)


## Picos dos brilhos novos por baixo das balas inimigas: [cor, opacidade, aditivo, nome] (tests/power_feel_tests.gd
## confere o contraste das balas sobre cada um). A boca das asas e a luz da escolta ficam na nave, fora daqui.
static func under_bullets() -> Array:
	return [[GOLD, AURA_GLOW + AURA_RING, true, "aura da Ascensão"], [GOLD, OVERDRIVE_GLOW, true, "Sobrecarga"],
			[GOLD, CROWN_GLOW, true, "coroa"], [GOLD, TRAIL_GLOW, true, "rastro"],
			[SquadArt.RIM, SquadArt.HALO_ALPHA, true, "halo da escolta"],
			[SquadArt.BUBBLE_TINT, SquadArt.BUBBLE_FILL + SquadArt.BUBBLE_GLOW, true, "bolha de poder"]]


# --- Desenho ---------------------------------------------------------------------------------------

func _pilot(i: int) -> SimPlayer:
	var sim := world.sim
	return sim.player if i == 0 else sim.wing


func _art_of(i: int) -> Dictionary:
	return world._art if i == 0 else world._wing()


func _hangar(i: int) -> int:
	return world._livery if i == 0 else world._wing_livery


## Transform da nave como o WorldView a desenha (posição, inclinação e escala da partida).
func _xform(i: int) -> Transform2D:
	var pl := _pilot(i)
	var bank := world._bank if i == 0 else world._wing_bank
	var art := _art_of(i)
	var s := ShipArt.game_scale(art)
	return Transform2D(bank * WorldView.BANK_ROT, Vector2(1.0 - WorldView.BANK_SQUEEZE * absf(bank), 1.0) * s, 0.0,
			pl.pos)


func _ship_alpha(pl: SimPlayer) -> float:
	var blink := pl.invuln > 0 and int(world.time * 20.0) % 2 == 0 and world.sim.power_fx.is_empty()
	return 0.45 if blink else 1.0


func _draw_holo(ci: CanvasItem, i: int) -> void:
	var pl := _pilot(i)
	if pl == null or not pl.alive:
		return
	var hangar := _hangar(i)
	draw_holo(ci, _art_of(i), _xform(i), hangar, holo_level(hangar, gains(pl.level, _start[i]), wings_firing(pl)),
			_ship_alpha(pl), reduce_flashes)


## Peças da fase em holograma, no transform da nave, numa camada com o material do holograma (holo_material da
## mesma nave). `target`: a peça mais alta (holo_level); nada quando não passa do hangar.
static func draw_holo(ci: CanvasItem, art: Dictionary, xf: Transform2D, hangar: int, target: int, alpha: float,
		calm: bool) -> void:
	if art.is_empty() or hangar >= Economy.SHIP_MAX_LEVEL or target <= hangar:
		return
	var evo: Texture2D = ShipLivery.evo(art)["evo"]
	if evo == null:
		return
	var size: float = art["size"]
	var half := Vector2(size, size) * 0.5
	var data := Color(float(target - 2) / 16.0, float(hangar - 1) / 16.0 if hangar >= 2 else 0.0,
			1.0 if calm else 0.0, HOLO_ALPHA * alpha)
	ci.draw_set_transform_matrix(xf)
	ci.draw_texture_rect_region(evo, Rect2(-half, half * 2.0), SpriteBank.frame_rect(target - 2, int(art["tex_size"])),
			data)
	ci.draw_set_transform(Vector2.ZERO)


func _draw_body(ci: CanvasItem) -> void:
	var t := world.time
	for b: Variant in bubbles_of(world.sim):
		var d := b as Dictionary
		SquadArt.bubble(ci, d.get("pos", Vector2.ZERO), int(d.get("level", 1)), int(d.get("frames", 999)), t,
				reduce_flashes, _ring)
	for i: int in range(2):
		var pl := _pilot(i)
		if pl == null or not pl.alive:
			continue
		var k := 0
		for at: Variant in drones_of(pl):
			SquadArt.drone(ci, at as Vector2, t, reduce_flashes, k)
			k += 1


func _draw_add(ci: CanvasItem) -> void:
	var t := world.time
	for b: Variant in bubbles_of(world.sim):
		var d := b as Dictionary
		SquadArt.bubble_light(ci, d.get("pos", Vector2.ZERO), int(d.get("frames", 999)), t, reduce_flashes, _glow)
	var firing := world._muzzle > 0.0
	for i: int in range(2):
		var pl := _pilot(i)
		if pl == null or not pl.alive:
			continue
		var k := 0
		for at: Variant in drones_of(pl):
			SquadArt.drone_light(ci, at as Vector2, t, reduce_flashes, firing, _glow, k)
			k += 1
		var alpha := _ship_alpha(pl)
		if ascended(pl) and fx_level >= 1 and i == 0:
			# Rastro de ouro mais quente que o da Ascendida do hangar: halo sob cada centelha do WorldView.
			for w: int in range(world._wake.size()):
				var u := 1.0 - float(w) / float(WorldView.WAKE_LEN)
				_glow_at(ci, _glow, world._wake[w], 10.0 * u, Color(GOLD, TRAIL_GLOW * u * alpha))
		ship_light(ci, _art_of(i), _xform(i), {"pos": pl.pos, "hangar": _hangar(i), "ascended": ascended(pl),
				"gained": gains(pl.level, _start[i]) + (1 if ascended(pl) else 0), "overdrive": overdrive_left(pl) > 0,
				"wings": wings_firing(pl), "alpha": alpha, "tint": world._weapon_tint(), "time": t,
				"calm": reduce_flashes, "detail": fx_level})


## Luz da nave (camada aditiva): aura da Ascensão, brilho da Sobrecarga, coroa de ouro do hangar 10 que cresce com
## os níveis ganhos e a boca dos canhões de asa. `look`: {pos, hangar, gained, ascended, overdrive, wings, alpha,
## tint (cor da arma), time, calm, detail (qualidade gráfica)}.
static func ship_light(ci: CanvasItem, art: Dictionary, xf: Transform2D, look: Dictionary) -> void:
	if art.is_empty():
		return
	var glow := SpriteBank.generated("fx/glow_32")
	var t := float(look.get("time", 0.0))
	var calm := bool(look.get("calm", false))
	var alpha := float(look.get("alpha", 1.0))
	var pos: Vector2 = look.get("pos", xf.origin)
	var used := ShipArt.game_used(art)
	var reach := maxf(used.size.x, used.size.y)
	var breathe := 0.5 + 0.5 * sin(t * 2.4) if not calm else 0.6
	var gold := bool(look.get("ascended", false))
	if gold:
		_glow_at(ci, glow, pos, reach * 1.6, Color(GOLD, AURA_GLOW * (0.7 + 0.3 * breathe) * alpha))
		var ring := SpriteBank.generated("fx/ring_128")
		if ring != null:
			var r := reach * (1.2 + 0.08 * breathe)
			ci.draw_texture_rect(ring, Rect2(pos - Vector2(r, r) * 0.5, Vector2(r, r)), false,
					Color(GOLD, AURA_RING * (0.7 + 0.3 * breathe) * alpha))
	if bool(look.get("overdrive", false)):
		_glow_at(ci, glow, pos + Vector2(0, used.position.y), reach * 0.9,
				Color(GOLD, OVERDRIVE_GLOW * (0.7 + 0.3 * breathe) * alpha))
	var gained := int(look.get("gained", 0))
	if int(look.get("hangar", 1)) >= Economy.SHIP_MAX_LEVEL:
		var crown: Variant = ShipLivery.anchors(StringName(String(art.get("id", "")))).get("crown")
		if crown != null and gained > 0:
			_glow_at(ci, glow, xf * ShipLivery.point(art, crown), (7.0 + 3.0 * float(gained)) * (0.9 + 0.1 * breathe),
					Color(GOLD, minf(CROWN_GLOW, 0.1 + 0.04 * float(gained)) * alpha))
	if bool(look.get("wings", false)):
		var flash := 1.0 if calm or fposmod(t * 12.0, 1.0) < 0.5 else 0.45
		var tint: Color = GOLD if gold else (look.get("tint", Color(0.7, 0.9, 1.0)) as Color).lightened(0.3)
		var flare := SpriteBank.generated("fx/flare_64")
		for m: Vector2 in ShipLivery.part_points(art, &"wing_guns", "muzzle"):
			var at := xf * m
			_glow_at(ci, glow, at, 9.0 * (0.7 + 0.3 * flash), Color(tint, 0.85 * flash * alpha))
			if flare != null and int(look.get("detail", 2)) >= 1:
				ci.draw_texture_rect(flare, Rect2(at - Vector2(3.0, 6.0), Vector2(6.0, 8.0)), false,
						Color(tint, 0.6 * flash * alpha))


static func _glow_at(ci: CanvasItem, tex: Texture2D, at: Vector2, side: float, color: Color) -> void:
	if tex == null:
		return
	ci.draw_texture_rect(tex, Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), false, color)


## Camada desenhada por um Callable (a mesma ideia do WorldView._Layer).
class _Layer:
	extends Node2D

	var _painter: Callable

	func _init(painter: Callable) -> void:
		_painter = painter

	func _draw() -> void:
		_painter.call(self)
