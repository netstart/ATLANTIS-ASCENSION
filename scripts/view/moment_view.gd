class_name MomentView
extends Node2D
## Desenho do clipe do melhor momento (1.45, plano .ai/09 item T; MomentClip): a água do cenário da fase, os
## inimigos e o chefe com a arte HD da partida (SpriteBank), a nave do jogador com a evolução do hangar (ShipArt),
## as balas com o mesmo BulletRenderer do WorldView (as mesmas texturas, halos e rastros) e os estouros da janela.
## Um quadro qualquer do clipe (`show_frame`, em passos, fracionário): inimigos e naves interpolados entre dois
## retratos, balas extrapoladas pela velocidade (o clipe guarda um retrato a cada MomentRecorder.STEP passos).
##
## A câmera aproxima ZOOM vezes e acompanha a nave e o auge (o feito fica no quadro). Em `fx_level` 0 não há halos,
## rastros nem bolas de fogo (só os anéis). Só lê o clipe: nenhum nó da partida.

const ZOOM := 1.15
const ANIM_FPS := 12.0
const KILL_TIME := 30.0
const BOSS_TIME := 70.0
const HIT_TIME := 24.0
const FOAM_DOTS := 26

var clip: MomentClip
var fx_level: int = 2
var reduce_flashes: bool = false
var colorblind: String = "off"
## Tamanho do quadro na tela (px); a escala sai daqui (o MomentCard põe o tamanho).
var view_size := Vector2(120, 200):
	set(value):
		view_size = value
		_place()
## Passo do clipe mostrado agora.
var frame: float = 0.0

var _bg: _Layer
var _ents: _Layer
var _ship: _Layer
var _fx: _Layer
var _hud: _Layer
var _pb: BulletRenderer
var _eb: BulletRenderer
var _pb_pool: BulletPool
var _eb_pool: BulletPool
var _art: Dictionary = {}
var _paint := Color(0, 0, 0, 0)
var _palette: Dictionary = {}
var _ring: Texture2D
var _glow: Texture2D
var _blasts: Dictionary = {}
var _focus := Vector2(135, 225)
var _cam := Vector2.ZERO
var _window := Vector2(208, 346)
var _a: MomentClip.Snap
var _b: MomentClip.Snap
var _u: float = 0.0
var _dt: float = 0.0


func setup(p_clip: MomentClip) -> void:
	clip = p_clip
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_palette = OceanBackdrop.palette_of(clip.backdrop)
	_ring = SpriteBank.generated("fx/ring_32")
	_glow = SpriteBank.generated("fx/glow_32")
	if fx_level > 0:
		for size: int in [80, 128, 192]:
			_blasts[size] = SpriteBank.texture("res://assets/art/oga/explosions/ansimuz_explosion_%d.png" % size)
	_art = SpriteBank.player(clip.ship_id)
	var paint := Store.tint_of(clip.cosmetic)
	_paint = Color(paint) if not paint.is_empty() else Color(0, 0, 0, 0)
	_bg = _Layer.new(_draw_bg)
	add_child(_bg)
	_ents = _Layer.new(_draw_ents)
	_ents.texture_filter = SpriteBank.HD_FILTER
	add_child(_ents)
	_pb_pool = BulletPool.new(MomentRecorder.MAX_PLAYER_BULLETS)
	_pb_pool.age.fill(1000)
	_pb = BulletRenderer.new()
	_pb.halo_alpha = [0.0, 0.6, 0.85][clampi(fx_level, 0, 2)]
	_pb.halo_scale = BulletRenderer.HALO_SCALE_PLAYER
	_pb.setup(BulletKinds.PLAYER, MomentRecorder.MAX_PLAYER_BULLETS)
	add_child(_pb)
	_ship = _Layer.new(_draw_ship)
	_ship.texture_filter = SpriteBank.HD_FILTER
	add_child(_ship)
	_eb_pool = BulletPool.new(MomentRecorder.MAX_ENEMY_BULLETS)
	_eb_pool.age.fill(1000)
	_eb = BulletRenderer.new()
	_eb.palette = colorblind
	_eb.halo_alpha = 0.22 if fx_level >= 2 else 0.0
	_eb.halo_scale = 2.4
	_eb.setup(BulletKinds.ENEMY, MomentRecorder.MAX_ENEMY_BULLETS)
	add_child(_eb)
	_fx = _Layer.new(_draw_fx)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_fx.material = add
	add_child(_fx)
	_hud = _Layer.new(_draw_hud)
	add_child(_hud)
	_focus = _focus_of(clip)
	show_frame(float(clip.peak))


## Onde está o feito: o estouro do auge (chefe, abate) ou a nave.
static func _focus_of(c: MomentClip) -> Vector2:
	var best := Vector2.INF
	var gap := 1 << 30
	for ev: Dictionary in c.events:
		var d := absi(int(ev["frame"]) - c.peak)
		if String(ev["type"]) != "hit" and d < gap:
			gap = d
			best = ev["pos"]
	if best == Vector2.INF or gap > 30:
		var i := c.peak_index()
		best = c.snaps[i].player if i >= 0 else c.field * 0.5
	return best


## Mostra o passo `f` do clipe (limitado ao começo e ao fim).
func show_frame(f: float) -> void:
	if clip == null or clip.is_empty():
		return
	frame = clampf(f, float(clip.start_frame()), float(clip.end_frame()))
	var i := clip.index_at(frame)
	_a = clip.snaps[i]
	_b = clip.snaps[mini(i + 1, clip.snaps.size() - 1)]
	var span := float(_b.frame - _a.frame)
	_u = clampf((frame - _a.frame) / span, 0.0, 1.0) if span > 0.0 else 0.0
	_dt = (frame - _a.frame) / 60.0
	_fill(_pb_pool, _a.pb_pos, _a.pb_vel, _a.pb_kind)
	_fill(_eb_pool, _a.eb_pos, _a.eb_vel, _a.eb_kind)
	_pb.render(_pb_pool)
	_eb.render(_eb_pool)
	_place()
	for layer: _Layer in [_bg, _ents, _ship, _fx, _hud]:
		layer.queue_redraw()


## Escala e câmera: a janela (campo / ZOOM) segue a nave e o feito, sem sair do campo.
func _place() -> void:
	if clip == null or _a == null:
		return
	# A largura do quadro mostra campo / ZOOM; a altura vem da proporção do quadro.
	var k := view_size.x / (clip.field.x / ZOOM)
	_window = view_size / k
	var pl := _a.player.lerp(_b.player, _u)
	var want := Vector2(lerpf(clip.field.x * 0.5, pl.x, 0.5), lerpf(_focus.y, pl.y, 0.45))
	var half := _window * 0.5
	var y := clip.field.y * 0.5 if _window.y >= clip.field.y else clampf(want.y, half.y, clip.field.y - half.y)
	_cam = Vector2(clampf(want.x, half.x, clip.field.x - half.x), y) - half
	scale = Vector2(k, k)
	position = -_cam * k


func _fill(pool: BulletPool, pos: PackedVector2Array, vel: PackedVector2Array, kind: PackedInt32Array) -> void:
	var n := mini(pos.size(), pool.capacity)
	pool.count = n
	var dt := _dt
	for i: int in range(n):
		pool.pos[i] = pos[i] + vel[i] * dt
		pool.vel[i] = vel[i]
		pool.kind[i] = kind[i]


# --- Desenho --------------------------------------------------------------------------------------

## Água do cenário: degradê do fundo ao raso, faixas de luz e partículas que sobem com a rolagem da fase.
func _draw_bg(ci: CanvasItem) -> void:
	var f := clip.field
	var deep: Color = _palette.get("deep", Color(0.01, 0.03, 0.05))
	var mid: Color = _palette.get("mid", Color(0.04, 0.16, 0.22))
	var lit: Color = _palette.get("lit", Color(0.11, 0.27, 0.35))
	var foam: Color = _palette.get("foam", Color(0.7, 0.95, 1.0))
	ci.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(f.x, 0), f, Vector2(0, f.y)]),
			PackedColorArray([deep.lerp(mid, 0.35), deep.lerp(mid, 0.35), mid.lerp(lit, 0.55), mid.lerp(lit, 0.55)]))
	var scroll := lerpf(_a.scroll, _b.scroll, _u)
	for k: int in range(4):
		var x := fposmod(40.0 + k * 83.0 - scroll * 0.08, f.x + 80.0) - 40.0
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + 26, 0), Vector2(x - 30, f.y),
				Vector2(x - 56, f.y)]), Color(lit.lightened(0.4), 0.05))
	for k: int in range(FOAM_DOTS):
		var x := fposmod(k * 61.7, f.x)
		var y := fposmod(k * 97.3 + scroll * (0.6 + 0.4 * float(k % 3) / 2.0), f.y)
		ci.draw_rect(Rect2(x, y, 1.5, 1.5 + float(k % 3)), Color(foam, 0.12 + 0.05 * float(k % 3)))


func _draw_ents(ci: CanvasItem) -> void:
	var time := frame / 60.0
	# Inimigos: o mesmo inimigo no retrato seguinte (pela identidade) dá a posição interpolada.
	var next := {}
	for j: int in range(_b.e_id.size()):
		next[_b.e_id[j]] = j
	for i: int in range(_a.e_pos.size()):
		var at := _a.e_pos[i]
		var j: Variant = next.get(_a.e_id[i])
		if j != null:
			at = at.lerp(_b.e_pos[int(j)], _u)
		var ship := SpriteBank.ship(clip.sprites[_a.e_sprite[i]])
		_draw_hull(ci, ship, at, _a.e_depth[i], _a.e_scale[i], _a.e_tint[i], time)
	if _a.boss != Vector2.INF and _a.boss_sprite >= 0:
		var at := _a.boss.lerp(_b.boss, _u) if _b.boss != Vector2.INF else _a.boss
		_draw_hull(ci, SpriteBank.ship(clip.sprites[_a.boss_sprite]), at, 1.0, _a.boss_scale, _a.boss_tint, time)


func _draw_hull(ci: CanvasItem, ship: Dictionary, at: Vector2, depth: float, s: float, tint: Color,
		time: float) -> void:
	var base: Texture2D = ship["base"]
	if base == null:
		return
	var tex_size: int = ship["tex_size"]
	var size: float = ship["size"]
	var modulate := tint
	if depth < 1.0:
		var rise := WorldView.rise_of(depth)
		s *= lerpf(WorldView.RISE_SCALE, 1.0, rise)
		modulate = Color(Color(_palette.get("mid", Color(0.04, 0.16, 0.22))).lightened(0.35), 0.55).lerp(tint, rise)
	ci.draw_set_transform(at, PI, Vector2(s, s))
	var half := Vector2(size, size) * 0.5
	var engine: Texture2D = ship["engine"]
	if engine != null:
		var f := int(time * ANIM_FPS) % int(ship["engine_frames"])
		ci.draw_texture_rect_region(engine, Rect2(-half, half * 2.0), SpriteBank.frame_rect(f, tex_size), modulate)
	ci.draw_texture_rect_region(base, Rect2(-half, half * 2.0), Rect2(0, 0, tex_size, tex_size), modulate)
	ci.draw_set_transform(Vector2.ZERO)


func _draw_ship(ci: CanvasItem) -> void:
	var time := frame / 60.0
	if _a.wing != Vector2.INF:
		var w := _a.wing.lerp(_b.wing, _u) if _b.wing != Vector2.INF else _a.wing
		ci.draw_set_transform(w, 0.0, Vector2.ONE * ShipArt.game_scale(_art) * 0.9)
		ShipArt.draw(ci, _art, time, 1, 0.8, false, Color(0.55, 1.0, 1.0), true)
		ci.draw_set_transform(Vector2.ZERO)
	if not _a.alive:
		return
	var p := _a.player.lerp(_b.player, _u)
	var alpha := 0.45 if _a.blink and int(time * 20.0) % 2 == 0 else 1.0
	var bank := clampf(lerpf(_a.bank, _b.bank, _u) / 2.5, -1.0, 1.0)
	ci.draw_set_transform(p, bank * WorldView.BANK_ROT,
			Vector2(1.0 - WorldView.BANK_SQUEEZE * absf(bank), 1.0) * ShipArt.game_scale(_art))
	ShipArt.draw(ci, _art, time, clip.livery, alpha, _a.thrust, _paint, reduce_flashes)
	ci.draw_set_transform(Vector2.ZERO)


## Estouros, anéis e acertos (soma de luz). O auge do golpe final ganha a bola de fogo grande.
func _draw_fx(ci: CanvasItem) -> void:
	for ev: Dictionary in clip.events:
		var age := frame - float(ev["frame"])
		if age < 0.0:
			continue
		var at: Vector2 = ev["pos"]
		match String(ev["type"]):
			"kill":
				if age <= KILL_TIME:
					var size := 128 if bool(ev["big"]) else 80
					_draw_blast(ci, size, at, age, 1.0)
					_draw_ring(ci, at, age / 14.0, 34.0 if bool(ev["big"]) else 20.0, Color(1.0, 0.9, 0.75))
			"boss":
				if age <= BOSS_TIME:
					_draw_blast(ci, 192, at, age, 1.3)
					_draw_blast(ci, 128, at + Vector2(18, -10), age - 8.0, 1.0)
					_draw_blast(ci, 128, at + Vector2(-20, 12), age - 16.0, 1.0)
					_draw_ring(ci, at, age / 30.0, 110.0, Color(1.0, 0.8, 0.45))
					if not reduce_flashes and age < 10.0:
						_tex(ci, _glow, at, 9.0 * (1.0 - age / 10.0), Color(1.0, 0.95, 0.8, 0.5 * (1.0 - age / 10.0)))
			"hit":
				if age <= HIT_TIME:
					_draw_ring(ci, at, age / HIT_TIME, 30.0, Color(1.0, 0.35, 0.35))


func _draw_blast(ci: CanvasItem, size: int, at: Vector2, age: float, zoom: float) -> void:
	var tex: Texture2D = _blasts.get(size)
	if tex == null or age < 0.0:
		return
	var frames := maxi(1, tex.get_width() / size)
	var f := int(age / 3.0)
	if f >= frames:
		return
	var side := size * zoom * 0.5
	ci.draw_texture_rect_region(tex, Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)),
			Rect2(f * size, 0, size, size))


func _draw_ring(ci: CanvasItem, at: Vector2, u: float, radius: float, color: Color) -> void:
	if u < 0.0 or u > 1.0:
		return
	var e := 1.0 - (1.0 - u) * (1.0 - u)
	_tex(ci, _ring, at, radius * e / 16.0, Color(color, (1.0 - u) * 0.8))


func _tex(ci: CanvasItem, tex: Texture2D, at: Vector2, s: float, color: Color) -> void:
	if tex == null:
		return
	var size := tex.get_size() * s
	ci.draw_texture_rect(tex, Rect2(at - size * 0.5, size), false, color)


## A corrente conta no canto nos momentos de corrente (o número que o jogador viu subir no HUD).
func _draw_hud(ci: CanvasItem) -> void:
	var font: Font = Locale.font
	if font == null or clip.kind != &"chain" or _a.chain <= 0:
		return
	var text := "×%d" % _a.chain
	var at := _cam + Vector2(_window.x - 88.0, 24.0)
	ci.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_RIGHT, 80, 20, 5, Color(0.02, 0.04, 0.08, 0.85))
	ci.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_RIGHT, 80, 20, UiTheme.GOLD)


## Camada desenhada por um Callable (a ordem dos filhos é a ordem do desenho).
class _Layer:
	extends Node2D
	var _paint: Callable

	func _init(paint: Callable) -> void:
		_paint = paint

	func _draw() -> void:
		_paint.call(self)
