class_name SimSquad
extends RefCounted
## A esquadrilha cresce (revisão 12 da Sim; plano 09, item J): cada cápsula de resgate pega na fase (Hazards,
## op "capsule") vira um Atlante de escolta da nave que a pegou (co-op: de quem resgatou). Fora da Sim para ela caber
## no limite de linhas.
## - Segue a nave em fila pelo rastro dela, como as "opções" (SimPlayer.trail, gravado só quando a nave se move: parada,
##   a fila fica onde estava), um drone a cada TRAIL_GAP pontos do rastro.
## - Atira um feixe fino e fraco reto para cima (a direção do tiro principal) enquanto a nave atira: SHARE do dano por
##   segundo da arma atual por drone, tiros do jogador do tipo "shot_escort".
## - No máximo MAX por nave; a cápsula seguinte vira POD_BONUS pontos.
## - No dano, o último drone se sacrifica no lugar de um nível de arma (SimPower.on_hit; o casco cai igual).
## - Acabam com a fase; Sim.result()["drones"] conta os que chegaram ao fim.
## Eventos (com "player": 0 nave 1, 1 ala): &"drone_join" {count, pos}, &"drone_sacrifice" {pos, count} (SimPower),
## &"pod_bonus" {pos, score}. Sorteio nenhum.

const MAX := 3
const POD_BONUS := 2000
const TRAIL_GAP := 9
const TRAIL_LEN := MAX * TRAIL_GAP + 1
## Movimento mínimo num passo para gravar um ponto novo no rastro.
const TRAIL_STEP := 0.75
const INTERVAL := 10
const SHARE := 0.06
const RADIUS := 3.0


## Cápsula pega por `who` (Hazards.collect_capsule): drone novo ou bônus de pontos.
static func on_capsule(sim: Sim, who: SimPlayer) -> void:
	if not SimPower.enabled(sim):
		return
	var index := SimPower.index_of(sim, who)
	if who.drones.size() >= MAX:
		var score := int(POD_BONUS * sim.scoring.point_mult)
		sim.scoring.add_bonus(score)
		sim.emit(&"pod_bonus", {"pos": who.pos, "score": score, "player": index})
		return
	if who.trail.is_empty():
		_seed_trail(who)
	who.drones.append(_slot(who, who.drones.size()))
	sim.emit(&"drone_join", {"count": who.drones.size(), "pos": who.pos, "player": index})


## Um passo (SimPower.step): rastro, posição e tiro dos drones de cada nave.
static func step(sim: Sim, input: SimInput, input2: SimInput) -> void:
	_ship_step(sim, sim.player, input.fire)
	if sim.wing != null:
		_ship_step(sim, sim.wing, input2 != null and input2.fire)


static func _ship_step(sim: Sim, ship: SimPlayer, firing: bool) -> void:
	if ship.drones.is_empty():
		return
	if ship.trail.is_empty() or ship.pos.distance_to(ship.trail.back()) >= TRAIL_STEP:
		ship.trail.append(ship.pos)
		if ship.trail.size() > TRAIL_LEN:
			ship.trail.pop_front()
	var def: Dictionary = (sim.tables["weapons"] as Dictionary).get(ship.weapon, {})
	var per := WeaponFire.dps(def, ship.dps_level()) * SHARE * sim.damage_mult() / (60.0 / INTERVAL)
	var kind := BulletKinds.player_index(&"shot_escort")
	for k: int in range(ship.drones.size()):
		var at := _slot(ship, k)
		ship.drones[k] = at
		if firing and ship.alive and (sim.frame + k * 3) % INTERVAL == 0:
			sim.player_bullets.spawn(at + Vector2(0, -5), Vector2(0, -WeaponFire.SHOT_SPEED * 1.2), RADIUS, kind, per)


## Posição do drone `k` na fila: TRAIL_GAP pontos de rastro atrás do anterior (o mais antigo, se o rastro for curto).
static func _slot(ship: SimPlayer, k: int) -> Vector2:
	var i := maxi(0, ship.trail.size() - 1 - (k + 1) * TRAIL_GAP)
	return ship.trail[i]


## Primeiro drone: rastro reto abaixo da nave, para a fila já nascer atrás dela.
static func _seed_trail(ship: SimPlayer) -> void:
	for k: int in range(TRAIL_LEN - 1, -1, -1):
		ship.trail.append(ship.pos + Vector2(0, k * 1.6))


## Drones que chegaram ao fim da fase (as duas naves; resultado da missão).
static func count(sim: Sim) -> int:
	return sim.player.drones.size() + (sim.wing.drones.size() if sim.wing != null else 0)
