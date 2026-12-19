class_name BulletKinds
extends RefCounted
## Tipos de projétil: id numérico (usado no BulletPool e no MultiMesh), raio de colisão e textura.
## Balas inimigas têm contorno escuro e núcleo claro (leitura, docs/policies/qualidade.md); o raio
## de colisão é menor que o desenho, como manda o gênero. "glow": cor do halo aditivo (BulletRenderer).

const ENEMY: Array[Dictionary] = [
	{"id": &"orb_cyan_s", "radius": 2.5, "texture": "res://assets/art/generated/bullets/orb_cyan_8.png",
			"glow": Color(0.25, 0.9, 1.0)},
	{"id": &"orb_cyan_m", "radius": 3.5, "texture": "res://assets/art/generated/bullets/orb_cyan_12.png",
			"glow": Color(0.25, 0.9, 1.0)},
	{"id": &"orb_gold_m", "radius": 3.5, "texture": "res://assets/art/generated/bullets/orb_gold_12.png",
			"glow": Color(1.0, 0.75, 0.25)},
	{"id": &"orb_violet_m", "radius": 3.5, "texture": "res://assets/art/generated/bullets/orb_violet_12.png",
			"glow": Color(0.75, 0.4, 1.0)},
	{"id": &"orb_coral_l", "radius": 5.0, "texture": "res://assets/art/generated/bullets/orb_coral_16.png",
			"glow": Color(1.0, 0.35, 0.4)},
	{"id": &"needle_gold", "radius": 2.0, "texture": "res://assets/art/generated/bullets/needle_gold.png",
			"glow": Color(1.0, 0.75, 0.25)},
]
const PLAYER: Array[Dictionary] = [
	{"id": &"shot_pulsar", "radius": 4.0, "texture": "res://assets/art/generated/bullets/shot_pulsar.png",
			"glow": Color(0.4, 0.7, 1.0)},
	{"id": &"shot_back", "radius": 4.0, "texture": "res://assets/art/generated/bullets/shot_pulsar.png",
			"glow": Color(0.4, 0.7, 1.0)},
	{"id": &"plasma_s", "radius": 6.0, "texture": "res://assets/art/generated/bullets/plasma_10.png",
			"glow": Color(0.75, 0.45, 1.0)},
	{"id": &"plasma_l", "radius": 10.0, "texture": "res://assets/art/generated/bullets/plasma_18.png",
			"glow": Color(0.75, 0.45, 1.0)},
	{"id": &"rail", "radius": 3.0, "texture": "res://assets/art/generated/bullets/rail.png",
			"glow": Color(1.0, 0.5, 0.35)},
	# Tiro dos drones da secundária nos níveis 4 e 5 da fase (SecondaryFire, revisão 10): mais grosso e de outra cor.
	{"id": &"shot_drone_heavy", "radius": 4.0, "texture": "res://assets/art/generated/bullets/shot_drone_heavy.png",
			"glow": Color(0.75, 0.45, 1.0)},
	{"id": &"shot_drone_gold", "radius": 4.0, "texture": "res://assets/art/generated/bullets/shot_drone_gold.png",
			"glow": Color(1.0, 0.92, 0.65)},
	# Revisão 12 (SimPower, SimSquad): asas de fogo no teto da arma e o feixe fino dos drones de escolta.
	{"id": &"shot_wing", "radius": 3.0, "texture": "res://assets/art/generated/bullets/shot_pulsar.png",
			"glow": Color(1.0, 0.7, 0.35)},
	{"id": &"shot_escort", "radius": 3.0, "texture": "res://assets/art/generated/bullets/shot_pulsar.png",
			"glow": Color(0.45, 1.0, 0.85)},
]


static func enemy_index(id: StringName) -> int:
	for i: int in range(ENEMY.size()):
		if ENEMY[i]["id"] == id:
			return i
	return 1


static func enemy_radius(index: int) -> float:
	return float(ENEMY[clampi(index, 0, ENEMY.size() - 1)]["radius"])


static func player_index(id: StringName) -> int:
	for i: int in range(PLAYER.size()):
		if PLAYER[i]["id"] == id:
			return i
	return 0
