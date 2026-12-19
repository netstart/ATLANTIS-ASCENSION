class_name BulletRenderer
extends Node2D
## Desenha um BulletPool com um MultiMeshInstance2D por tipo de bala (docs/policies/qualidade.md:
## nenhum nó por bala). A cada quadro escreve o buffer de transformações só dos vivos e ajusta o
## visible_instance_count; o motor desenha cada tipo numa chamada.
## Halo (opcional): um segundo MultiMesh por tipo, aditivo e com filtro linear, que reaproveita o
## mesmo buffer com a textura de clarão maior e a cor "glow" do tipo. Fica atrás das balas: o núcleo e
## o contorno continuam por cima (leitura), o halo só dá a luz neon.
## Entrada (balas inimigas): a bala nasce a GROW_FROM do tamanho e chega ao cheio em `grow_frames` passos, com
## saída rápida e freio no fim; a saída do emissor parece um disparo, não um bolo que surge pronto. Só desenho: a
## hitbox é a mesma desde o primeiro passo, e GROW_FROM mantém o desenho maior que ela (BulletKinds "radius").
## Maestria da arma (1.44, WeaponMastery.bullet_looks): por tipo, a cor do halo e um rastro aditivo atrás da bala, na
## camada do halo (só com halo: some na qualidade gráfica mínima). O núcleo e o contorno nunca mudam (leitura).

## Floats por instância no buffer 2D: duas linhas de 4 (base x, base y, origem).
const STRIDE := 8
## Modos de daltonismo (plano mestre 2.4 e 6.1): as cores das balas trocam juntas, mantendo o núcleo
## claro e o contorno escuro (o contraste continua ≥ 4,5:1). Tinta multiplicada sobre a textura.
const COLORBLIND := {
	"protanopia": {&"orb_coral_l": Color(1.0, 0.95, 0.45), &"orb_violet_m": Color(0.55, 0.75, 1.0),
			&"orb_gold_m": Color(1.0, 1.0, 1.0)},
	"deuteranopia": {&"orb_coral_l": Color(1.0, 0.9, 0.4), &"orb_violet_m": Color(0.5, 0.7, 1.0),
			&"orb_gold_m": Color(1.0, 1.0, 1.0)},
	"tritanopia": {&"orb_cyan_s": Color(1.0, 0.65, 0.8), &"orb_cyan_m": Color(1.0, 0.65, 0.8),
			&"orb_gold_m": Color(1.0, 0.72, 0.72), &"needle_gold": Color(1.0, 0.72, 0.72)},
}

## Halo das balas do jogador em vezes o tamanho da bala (WorldView; o rastro da maestria fica bem menor que ele).
const HALO_SCALE_PLAYER := 3.6
## Tamanho em que a bala nasce na entrada (fração do cheio).
const GROW_FROM := 0.65

## Paleta de daltonismo ativa ("off" = cores originais).
var palette: String = "off"
## Alfa do halo aditivo (0 = sem halo) e quanto ele é maior que a bala.
var halo_alpha: float = 0.0
var halo_scale: float = 3.0
## Passos da entrada (0 = nasce no tamanho cheio).
var grow_frames: int = 0

var _kinds: Array[Dictionary] = []
var _instances: Array[MultiMeshInstance2D] = []
var _halos: Array[MultiMeshInstance2D] = []
## Rastro da maestria por tipo (null = sem rastro), o comprimento e o buffer próprio.
var _trails: Array[MultiMeshInstance2D] = []
var _trail_len := PackedFloat32Array()
var _trail_buffers: Array[PackedFloat32Array] = []
var _buffers: Array[PackedFloat32Array] = []
var _counts := PackedInt32Array()
var _orient := PackedByteArray()


## `kinds`: BulletKinds.ENEMY ou PLAYER. `capacity`: tamanho do pool. `looks`: maestria por tipo
## ({tipo: {"glow": Color, "trail": 0..3}}, WeaponMastery.bullet_looks).
func setup(kinds: Array[Dictionary], capacity: int, looks: Dictionary = {}) -> void:
	_kinds = kinds
	var halo_layer: Node2D = null
	if halo_alpha > 0.0:
		halo_layer = Node2D.new()
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		halo_layer.material = mat
		halo_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(halo_layer)
	var flare := SpriteBank.generated("fx/flare_64")
	for k: Dictionary in kinds:
		var tex := SpriteBank.texture(String(k["texture"]))
		var mesh := QuadMesh.new()
		mesh.size = Vector2(tex.get_size()) if tex != null else Vector2(8, 8)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_2D
		mm.mesh = mesh
		mm.instance_count = capacity
		mm.visible_instance_count = 0
		var node := MultiMeshInstance2D.new()
		node.multimesh = mm
		node.texture = tex
		node.modulate = (COLORBLIND.get(palette, {}) as Dictionary).get(k["id"], Color(1, 1, 1))
		add_child(node)
		_instances.append(node)
		if halo_layer != null:
			var hmesh := QuadMesh.new()
			hmesh.size = mesh.size * halo_scale
			var hmm := MultiMesh.new()
			hmm.transform_format = MultiMesh.TRANSFORM_2D
			hmm.mesh = hmesh
			hmm.instance_count = capacity
			hmm.visible_instance_count = 0
			var halo := MultiMeshInstance2D.new()
			halo.multimesh = hmm
			halo.texture = flare
			halo.use_parent_material = true
			var look: Dictionary = looks.get(k["id"], {})
			halo.modulate = Color(look.get("glow", k.get("glow", Color(1, 1, 1))) as Color, halo_alpha)
			halo_layer.add_child(halo)
			_halos.append(halo)
			_add_trail(halo_layer, int(look.get("trail", 0)), halo.modulate, mesh.size.x, capacity)
		else:
			_add_trail(null, 0, Color.WHITE, 0.0, 0)
		var buf := PackedFloat32Array()
		buf.resize(capacity * STRIDE)
		_buffers.append(buf)
		# Agulhas e tiros alongados giram com a velocidade; bolas não.
		_orient.append(1 if String(k["id"]).begins_with("needle") or String(k["id"]).begins_with("shot") else 0)
	_counts.resize(kinds.size())


## Halo de todos os tipos numa cor (pintura do jogador, Store.paint_fx "shot"). O núcleo e o contorno
## continuam os do tipo: só a luz muda, e a pintura só usa cor pastel, longe das balas inimigas.
func set_glow(color: Color) -> void:
	for halo: MultiMeshInstance2D in _halos:
		halo.modulate = Color(color, halo_alpha)
	for trail: MultiMeshInstance2D in _trails:
		if trail != null:
			trail.modulate = Color(color, trail.modulate.a)


## Rastro da maestria de um tipo: um traço que esmaece para trás, deitado na velocidade da bala.
func _add_trail(layer: Node2D, level: int, glow: Color, width: float, capacity: int) -> void:
	if layer == null or level <= 0:
		_trails.append(null)
		_trail_len.append(0.0)
		_trail_buffers.append(PackedFloat32Array())
		return
	var length: float = WeaponMastery.TRAIL_LENGTH[level]
	var mesh := QuadMesh.new()
	mesh.size = Vector2(maxf(3.0, width * 0.6), length)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.mesh = mesh
	mm.instance_count = capacity
	mm.visible_instance_count = 0
	var node := MultiMeshInstance2D.new()
	node.multimesh = mm
	node.texture = streak()
	node.use_parent_material = true
	node.modulate = Color(glow, halo_alpha * WeaponMastery.TRAIL_SHARE[level])
	layer.add_child(node)
	_trails.append(node)
	_trail_len.append(length)
	var buf := PackedFloat32Array()
	buf.resize(capacity * STRIDE)
	_trail_buffers.append(buf)


## Textura do rastro (8x32): forte junto da bala (embaixo da textura), sumindo para trás e para os lados.
static func streak() -> Texture2D:
	var img := Image.create(8, 32, false, Image.FORMAT_RGBA8)
	for y: int in range(32):
		for x: int in range(8):
			var side := 1.0 - absf(float(x) - 3.5) / 4.0
			img.set_pixel(x, y, Color(1, 1, 1, pow(float(y) / 31.0, 1.6) * pow(side, 1.4)))
	return ImageTexture.create_from_image(img)


## Pedaços da maestria para os testes: [cor do halo, alfa do rastro] de um tipo (alfa 0 = sem rastro).
func look_of(kind: StringName) -> Array:
	for k: int in range(_kinds.size()):
		if _kinds[k]["id"] == kind:
			var halo := _halos[k].modulate if k < _halos.size() else Color(0, 0, 0, 0)
			return [halo, _trails[k].modulate.a if _trails[k] != null else 0.0, _instances[k].modulate]
	return []


func render(pool: BulletPool) -> void:
	_counts.fill(0)
	for i: int in range(pool.count):
		var k: int = pool.kind[i]
		if k < 0 or k >= _kinds.size():
			continue
		var n: int = _counts[k]
		var p: Vector2 = pool.pos[i]
		var base := n * STRIDE
		var buf := _buffers[k]
		var sc := 1.0
		var age: int = pool.age[i]
		if age < grow_frames:
			var u := float(age + 1) / float(grow_frames + 1)
			sc = lerpf(GROW_FROM, 1.0, 1.0 - (1.0 - u) * (1.0 - u))
		if _orient[k] == 1:
			var dir: Vector2 = (pool.vel[i] as Vector2).normalized() * sc
			# Eixo y da textura ao longo da velocidade (a agulha aponta para onde vai); eixo x
			# perpendicular: x = (d.y, -d.x), y = (d.x, d.y). Buffer: [x.x, y.x, _, o.x, x.y, y.y, _, o.y].
			buf[base] = dir.y
			buf[base + 1] = dir.x
			buf[base + 3] = p.x
			buf[base + 4] = -dir.x
			buf[base + 5] = dir.y
			buf[base + 7] = p.y
		else:
			buf[base] = sc
			buf[base + 1] = 0.0
			buf[base + 3] = p.x
			buf[base + 4] = 0.0
			buf[base + 5] = sc
			buf[base + 7] = p.y
		if _trails[k] != null:
			_trail_at(k, base, p, pool.vel[i])
		_counts[k] = n + 1
	for k: int in range(_kinds.size()):
		var mm := _instances[k].multimesh
		mm.buffer = _buffers[k]
		mm.visible_instance_count = _counts[k]
		if k < _halos.size():
			_halos[k].multimesh.buffer = _buffers[k]
			_halos[k].multimesh.visible_instance_count = _counts[k]
		if _trails[k] != null:
			_trails[k].multimesh.buffer = _trail_buffers[k]
			_trails[k].multimesh.visible_instance_count = _counts[k]


## Rastro: deitado na velocidade (como as agulhas), com o centro meio comprimento atrás da bala.
func _trail_at(k: int, base: int, p: Vector2, vel: Vector2) -> void:
	var dir := vel.normalized()
	var at := p - dir * _trail_len[k] * 0.5
	var buf := _trail_buffers[k]
	buf[base] = dir.y
	buf[base + 1] = dir.x
	buf[base + 3] = at.x
	buf[base + 4] = -dir.x
	buf[base + 5] = dir.y
	buf[base + 7] = at.y


## Posições das balas desenhadas no último quadro (até `limit`), lidas do buffer: o cancelamento de
## balas da bomba precisa de onde elas estavam antes de a Sim apagá-las.
func last_positions(limit: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k: int in range(_kinds.size()):
		var buf := _buffers[k]
		var n := _instances[k].multimesh.visible_instance_count
		for i: int in range(n):
			if out.size() >= limit:
				return out
			out.append(Vector2(buf[i * STRIDE + 3], buf[i * STRIDE + 7]))
	return out
