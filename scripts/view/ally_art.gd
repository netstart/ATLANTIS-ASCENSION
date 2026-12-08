class_name AllyArt
extends RefCounted
## Desenho da escolta atlante (AllyEscort), fora do WorldView para ele caber no limite de linhas: duas naves do
## próprio hangar (SpriteBank.player, arte HD com a evolução da ShipLivery no nível LEVEL) desenhadas grandes, com a
## chama e o brilho da evolução, de nariz para cima, inclinando na curva e na saída; e o brilho do escudo onde o
## casco segura uma bala (camada aditiva).

## Altura da nave na tela, em unidades lógicas (o campo tem 270 de largura).
const TALL := 48.0
## Nível do hangar das peças: blindagem, canhões, motores extras, aletas e luzes de navegação, sem a aura (nível 7),
## que viraria um anel enorme em volta do casco grande.
const LEVEL := 6
## Giro e estreitamento na inclinação (como a nave do jogador, mais contido: é um casco grande).
const BANK_ROT := 0.16
const BANK_SQUEEZE := 0.18
const SHIELD := Color(0.45, 1.0, 0.92)


static func art_of(s: Dictionary) -> Dictionary:
	return SpriteBank.player(StringName(String(s["ship"])))


## Escala que deixa a nave com TALL de altura (pela parte opaca da arte).
static func scale_of(art: Dictionary) -> float:
	var used: Rect2 = art.get("used", Rect2(-12, -12, 24, 24))
	return TALL / maxf(1.0, used.size.y)


static func transform_of(s: Dictionary, scale: float) -> Transform2D:
	var bank := float(s["bank"])
	return Transform2D(bank * BANK_ROT, Vector2(1.0 - BANK_SQUEEZE * absf(bank), 1.0) * scale, 0.0, s["pos"])


## Naves, chamas e peças (camada das entidades HD).
static func draw(ci: CanvasItem, sim: Sim, time: float) -> void:
	var leaving := sim.allies.age > sim.allies.life - AllyEscort.EXIT_FRAMES
	for s: Dictionary in sim.allies.ships:
		var art := art_of(s)
		ci.draw_set_transform_matrix(transform_of(s, scale_of(art)))
		# Saindo: pós-combustão e chama esticada na arrancada.
		ShipArt.draw(ci, art, time + float(s["side"]), LEVEL, 1.0, leaving, Color(0, 0, 0, 0), false, 0,
				1.6 if leaving else 1.0)
	ci.draw_set_transform(Vector2.ZERO)


## Brilho do escudo (camada aditiva): clarão no ponto do acerto e a elipse do casco acendendo de leve.
static func shield(ci: CanvasItem, sim: Sim, glow: Texture2D) -> void:
	if glow == null:
		return
	var g := Vector2(glow.get_size())
	for s: Dictionary in sim.allies.ships:
		var k := float(s["flash"]) / AllyEscort.FLASH_FRAMES
		if k <= 0.0:
			continue
		var at: Vector2 = s["pos"]
		ci.draw_set_transform(at, 0.0, AllyEscort.HULL * 2.6 / g)
		ci.draw_texture(glow, -g * 0.5, Color(SHIELD, 0.22 * k))
		var hit: Vector2 = s["flash_at"]
		ci.draw_set_transform(at + hit, 0.0, Vector2.ONE * (0.7 + 0.5 * k))
		ci.draw_texture(glow, -g * 0.5, Color(SHIELD.lightened(0.4), 0.8 * k))
	ci.draw_set_transform(Vector2.ZERO)
