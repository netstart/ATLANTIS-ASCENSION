class_name SimPlayer
extends RefCounted
## Aeronave do jogador (plano mestre 2.3, 4.1, 4.3): movimento relativo, casco em segmentos, arma
## com níveis, especial com recarga, bombas e invulnerabilidade depois do dano.

const START := Vector2(135, 390)
## Teclado e controle: unidades por passo (modo preciso pela metade).
const AXIS_SPEED := 3.2
## Arrasto: no máximo isto por passo, para o dedo nunca teleportar a nave.
const MAX_DRAG_STEP := 14.0
const MARGIN := Vector2(10, 14)
const HIT_INVULN := 90
const BOMB_INVULN := 90
const SPECIAL_INVULN := 30
const SPECIAL_FRAMES := 25 * 60
const GRAZE_CHARGE := 0.0025
const START_BOMBS := 2

var ship: Dictionary = {}
var pos := START
var hull: int = 3
var max_hull: int = 3
var hitbox: float = 3.0
## Ponto da hitbox em relação a `pos` (o centro do desenho): a cabine da nave HD (Hitboxes, revisão 5).
var hit_offset := Vector2.ZERO
var speed_mult: float = 1.0
var weapon: StringName = &"pulsar"
var level: int = 1
var signature: StringName = &"pulsar"
var fire_timer: int = 0
var invuln: int = 0
var special_charge: float = 0.0
## Corrente dos poderes (0,0 a 3,0; um segmento por unidade). Regras em Powers.
var power_charge: float = 0.0
var bombs: int = START_BOMBS
var alive: bool = true
## Modificadores do hangar e das bênçãos (SimMods).
var precise_mult: float = 0.5
var invuln_bonus: int = 0
var cap_bonus: int = 0
## Arma travada (missão secreta "só Railgun"): orbes não trocam a arma.
var weapon_lock: StringName = &""
## Velocidade do último passo (inclinação da nave no desenho).
var last_move := Vector2.ZERO
## Resistência do meio (Weather: água turva, gelo no casco, cinzas): multiplica o movimento pedido no
## mesmo passo, sem atraso.
var resist: float = 1.0
## Campo da partida (Sim.field): a nave fica dentro dele.
var field := Playfield.FIELD
## Regras da revisão 12 (SimPower, SimSquad; "Sentir o poder"): asas de fogo no teto, Ascensão, Sobrecarga, bolha de
## poder e drones de escolta. Ligadas por SimPower.setup; desligadas, nada abaixo muda.
var surge: bool = false
## Nível Ascensão (max_level() + 1, só na fase): o chefe intermediário caiu (ou o núcleo dele veio) com a arma no teto.
var ascended: bool = false
## Sobrecarga: passos restantes do tiro dourado mais forte (orbe coletado com a arma no máximo).
var overdrive: int = 0
## Drones de escolta (cápsulas resgatadas, no máximo SimSquad.MAX): posição de cada um no mundo, a cada passo.
var drones: Array[Vector2] = []
## Rastro da nave (só quando ela se move; mais recente no fim), que os drones de escolta seguem em fila.
var trail: Array[Vector2] = []
## Ressonância da fase (revisão 14, SimResonance): nível, fração do anel atual (0..1) e as melhorias dela. Com os
## valores neutros (1, 1 e 0) a nave atira e coleta como antes.
var resonance: int = 0
var essence_frac: float = 0.0
## Cadência: multiplica a do tiro principal (WeaponFire._interval, com o resto acumulado em fire_carry).
var cadence: float = 1.0
var fire_carry: float = 0.0
## Largura do tiro: leque do Pulsar, abertura do Plasma, espaço entre os trilhos e largura do feixe.
var spread: float = 1.0
## Ímã próprio (soma ao das bênçãos na nave 1; a ala só tem o dela).
var magnet: float = 0.0


func setup(p_ship: Dictionary, sensitivity: float) -> void:
	ship = p_ship
	max_hull = int(ship.get("hull", 3))
	hull = max_hull
	hitbox = float(ship.get("hitbox", 3.0))
	speed_mult = float(ship.get("speed", 1.0)) * sensitivity
	signature = StringName(String(ship.get("signature", "pulsar")))
	weapon = signature


## Caixa medida na arte HD (Hitboxes.find "ships"); vazio = a hitbox de data/ships.json no centro.
func fit(box: Dictionary) -> void:
	if box.is_empty():
		return
	hitbox = float(box.get("radius", hitbox))
	hit_offset = Hitboxes.vec(box.get("offset"))


## Ponto que leva o tiro (colisão, raspão e o ponto desenhado na nave).
func hit_pos() -> Vector2:
	return pos + hit_offset


func max_level() -> int:
	return (4 if weapon == signature else 3) + cap_bonus


## Nível que vale para o dano por segundo (data/weapons.json): a Ascensão atira com o DPS do teto e o
## SimPower.ASCEND_MULT por cima, igual em todas as armas (fora da assinatura o teto é 3, e o nível 4 da tabela seria
## um salto grande demais).
func dps_level() -> int:
	return mini(level, max_level())


## As asas de fogo atiram (revisão 12): arma no teto ou na Ascensão.
func wings_firing() -> bool:
	return surge and alive and level >= max_level()


## Multiplicador do tiro principal agora: Ascensão e Sobrecarga (1,0 antes da revisão 12).
func shot_mult() -> float:
	var m := 1.0
	if ascended:
		m *= SimPower.ASCEND_MULT
	if overdrive > 0:
		m *= SimPower.OVERDRIVE_MULT
	return m


func move(input: SimInput) -> void:
	var before := pos
	var drag := input.move * speed_mult
	if drag.length() > MAX_DRAG_STEP:
		drag = drag.normalized() * MAX_DRAG_STEP
	var axis := input.axis.limit_length(1.0) * AXIS_SPEED * float(ship.get("speed", 1.0))
	if input.precise:
		axis *= precise_mult
	pos += (drag + axis) * resist
	keep_inside()
	last_move = pos - before


## Campo da partida e posição inicial: START no campo de 450, a mesma distância do fundo no campo alto.
func place(p_field: Vector2) -> void:
	field = p_field
	pos = START + Vector2(0.0, field.y - Playfield.FIELD.y)


func keep_inside() -> void:
	pos = pos.clamp(MARGIN, field - MARGIN)


func tick() -> void:
	if invuln > 0:
		invuln -= 1
	special_charge = minf(1.0, special_charge + 1.0 / SPECIAL_FRAMES)


func vulnerable() -> bool:
	return alive and invuln <= 0


## Dano: tira um segmento e um nível de arma. Devolve true se a aeronave caiu.
func take_hit() -> bool:
	hull -= 1
	level = maxi(1, level - 1)
	invuln = HIT_INVULN + invuln_bonus
	if hull <= 0:
		alive = false
	return not alive


## Orbe coletado: mesma cor sobe o nível; outra cor troca a arma e mantém o nível. A Ascensão (revisão 12) passa
## para a arma nova e nunca é perdida por um orbe.
func collect_orb(orb_weapon: StringName) -> bool:
	if weapon_lock != &"":
		orb_weapon = weapon_lock
	if orb_weapon == weapon:
		var before := level
		level = mini(level + 1, maxi(max_level(), level))
		return level != before
	weapon = orb_weapon
	level = max_level() + 1 if ascended else mini(level, max_level())
	return true
