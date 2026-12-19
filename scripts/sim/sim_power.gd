class_name SimPower
extends RefCounted
## "Sentir o poder" (revisão 12 da Sim; plano 09, Pilar D itens 1, 4 e 5): o que vem depois do teto da arma e o perder
## poder sem punição seca. Fora da Sim para ela caber no limite de linhas. Os níveis 1 ao teto atiram igual à revisão
## 11 (a abertura não fica mais fraca); só soma:
## - Asas de fogo: com a arma no teto (ou na Ascensão), as armas de asa da nave atiram junto, um par reto a cada
##   WING_INTERVAL passos com WING_SHARE do dano por segundo do teto (tiros do jogador, tipo "shot_wing").
## - Ascensão (max_level() + 1, só dentro da fase): o chefe intermediário (o "mid_*", que solta núcleos de força,
##   "power" em data/bosses.json "drops"; não o elite, que solta um só) cai com a arma no teto. Tiro principal e asas
##   com o DPS do teto (SimPlayer.dps_level) vezes ASCEND_MULT. Fora do Boss Rush e da Prática de chefe (missões
##   "boss_rush:*"). Levar dano na Ascensão a perde (volta ao teto, a bolha guarda o nível); trocar de arma não.
## - Sobrecarga: orbe (ou núcleo) pego com a arma no máximo vira OVERDRIVE_FRAMES de tiro com OVERDRIVE_MULT, uma
##   medalha e OVERDRIVE_CHARGE de Corrente (só a nave 1 tem Corrente).
## - Bolha de poder: o nível perdido num dano sai da nave e sobe devagar por BUBBLE_FRAMES; só a nave que o perdeu
##   (co-op) o recupera tocando nela depois de BUBBLE_ARM passos. Recupera um nível, nunca acima do perdido.
##   Com drone de escolta (SimSquad), o drone se sacrifica no lugar do nível e não sai bolha.
##
## Estado lido pela visão: Sim.power_bubbles (Array[Dictionary] {pos: Vector2, frames: int (passos restantes),
## level: int (o nível perdido), player: int (0 nave 1, 1 ala), age: int}); SimPlayer.ascended, overdrive,
## wings_firing() e drones. Eventos (todos com "player": 0 ou 1): &"ascend" {pos, level}, &"overdrive" {pos, frames},
## &"power_bubble" {pos, level}, &"power_recapture" {pos, level}, &"bubble_lost" {pos}; &"orb" ganha "overdrive"
## (bool) e "player". Sorteio nenhum: nada aqui toca o RNG.

const REVISION := 12
const WING_INTERVAL := 8
const WING_SHARE := 0.12
const WING_OFFSET := Vector2(11.0, -2.0)
const ASCEND_MULT := 1.15
const OVERDRIVE_FRAMES := 60
const OVERDRIVE_MULT := 1.3
const OVERDRIVE_CHARGE := 0.25
const BUBBLE_FRAMES := 180
const BUBBLE_ARM := 20
const BUBBLE_LIFT := 26.0
const BUBBLE_RISE := 20.0
const BUBBLE_RADIUS := 18.0


static func enabled(sim: Sim) -> bool:
	return SimRevision.of(sim.loadout) >= REVISION


## Liga as regras nas naves da partida (chamado no fim de Sim.setup, depois da ala do co-op).
static func setup(sim: Sim) -> void:
	sim.player.surge = enabled(sim)
	if sim.wing != null:
		sim.wing.surge = sim.player.surge


## Índice da nave nos eventos e nas bolhas: 0 a nave 1, 1 a ala do co-op.
static func index_of(sim: Sim, ship: SimPlayer) -> int:
	return 1 if ship == sim.wing and ship != null else 0


static func ship_of(sim: Sim, index: int) -> SimPlayer:
	return sim.wing if index == 1 and sim.wing != null else sim.player


## Um passo (depois do tiro das naves): sobrecarga, asas de fogo, bolhas e drones de escolta.
static func step(sim: Sim, input: SimInput, input2: SimInput) -> void:
	if not enabled(sim):
		return
	_ship_step(sim, sim.player, input)
	if sim.wing != null:
		_ship_step(sim, sim.wing, input2 if input2 != null else SimInput.new())
	_bubbles_step(sim)
	SimSquad.step(sim, input, input2)


static func _ship_step(sim: Sim, ship: SimPlayer, input: SimInput) -> void:
	if ship.overdrive > 0:
		ship.overdrive -= 1
	ship.ascended = ship.level > ship.max_level()
	if input.fire and ship.wings_firing() and sim.frame % WING_INTERVAL == 0:
		var def: Dictionary = (sim.tables["weapons"] as Dictionary).get(ship.weapon, {})
		var per := WeaponFire.dps(def, ship.dps_level()) * WING_SHARE * sim.damage_mult() * ship.shot_mult() \
				/ (60.0 / WING_INTERVAL) / 2.0
		var kind := BulletKinds.player_index(&"shot_wing")
		for side: float in [-1.0, 1.0]:
			sim.player_bullets.spawn(ship.pos + Vector2(WING_OFFSET.x * side, WING_OFFSET.y),
					Vector2(0, -WeaponFire.SHOT_SPEED), 3.0, kind, per)


## Orbe e núcleo de força coletados (Sim.collect): sobe o nível, troca a arma ou, no máximo (teto ou Ascensão), liga
## a Sobrecarga. Antes da revisão 12 é exatamente o caminho de antes (o evento só ganha campos).
static func collect_orb(sim: Sim, kind: StringName, frames: int, who: SimPlayer) -> void:
	# Núcleo de força (chefes de meio de fase): +1 nível na arma atual, sem trocar de arma.
	var weapon := who.weapon
	if kind == &"orb":
		weapon = Sim.orb_weapon(frames)
		if who == sim.wing and weapon == &"laser":
			weapon = &"pulsar"
	var up := who.collect_orb(weapon)
	var secondary_up := SecondaryFire.level_up(sim)
	var over := enabled(sim) and not up
	sim.emit(&"orb", {"weapon": who.weapon, "level": who.level, "up": up, "pos": who.pos,
			"secondary_up": secondary_up, "overdrive": over, "player": index_of(sim, who)})
	if over:
		_overdrive(sim, who)


static func _overdrive(sim: Sim, who: SimPlayer) -> void:
	who.overdrive = OVERDRIVE_FRAMES
	sim.emit(&"medal", {"value": sim.scoring.on_medal(), "pos": who.pos})
	if who == sim.player:
		sim.powers.fill(sim, OVERDRIVE_CHARGE)
	sim.emit(&"overdrive", {"pos": who.pos, "frames": OVERDRIVE_FRAMES, "player": index_of(sim, who)})


## Missão de um chefe só (Boss Rush e Prática de chefe): sem Ascensão, que é a recompensa da fase.
static func boss_only(sim: Sim) -> bool:
	return String(sim.mission_id).begins_with("boss_rush")


## O chefe intermediário (com núcleos de força nos "drops") caiu: cada nave viva com a arma no teto ascende.
static func on_boss_defeated(sim: Sim, b: SimBoss) -> void:
	if not enabled(sim) or b.is_final or boss_only(sim) or String(b.id).begins_with("elite_") \
			or not "power" in (b.def.get("drops", []) as Array):
		return
	for ship: SimPlayer in [sim.player, sim.wing]:
		if ship != null and ship.alive and not ship.ascended and ship.level >= ship.max_level():
			ascend(sim, ship)


static func ascend(sim: Sim, ship: SimPlayer) -> void:
	ship.level = ship.max_level() + 1
	ship.ascended = true
	sim.emit(&"ascend", {"pos": ship.pos, "level": ship.level, "player": index_of(sim, ship)})


## Dano que tirou o casco de `ship` (Sim._player_hit, depois de o nível cair): o último drone de escolta se
## sacrifica no lugar do nível; sem drone, o nível perdido vira bolha. `before`: o nível da nave antes do dano.
static func on_hit(sim: Sim, ship: SimPlayer, before: int, down: bool) -> void:
	if not enabled(sim):
		return
	var who := index_of(sim, ship)
	if not ship.drones.is_empty():
		ship.level = before
		var at: Vector2 = ship.drones.pop_back()
		sim.emit(&"drone_sacrifice", {"pos": at, "count": ship.drones.size(), "player": who})
	elif ship.level < before and not down:
		var at := ship.pos + Vector2(0, -BUBBLE_LIFT)
		sim.power_bubbles.append({"pos": at, "frames": BUBBLE_FRAMES, "level": before, "player": who, "age": 0})
		sim.emit(&"power_bubble", {"pos": at, "level": before, "player": who})
	ship.ascended = ship.level > ship.max_level()


static func _bubbles_step(sim: Sim) -> void:
	var i := sim.power_bubbles.size() - 1
	while i >= 0:
		var b: Dictionary = sim.power_bubbles[i]
		var at: Vector2 = b["pos"] + Vector2(0, -BUBBLE_RISE * Sim.STEP)
		b["pos"] = at
		b["frames"] = int(b["frames"]) - 1
		b["age"] = int(b["age"]) + 1
		var who := int(b["player"])
		var ship := ship_of(sim, who)
		if int(b["age"]) >= BUBBLE_ARM and ship.alive and at.distance_to(ship.pos) <= BUBBLE_RADIUS:
			ship.level = maxi(ship.level, mini(ship.level + 1, int(b["level"])))
			ship.ascended = ship.level > ship.max_level()
			sim.power_bubbles.remove_at(i)
			sim.emit(&"power_recapture", {"pos": at, "level": ship.level, "player": who})
		elif int(b["frames"]) <= 0:
			sim.power_bubbles.remove_at(i)
			sim.emit(&"bubble_lost", {"pos": at, "player": who})
		i -= 1


## Parte do hash do estado (SimHash) só da revisão 12: as naves, as bolhas e os drones.
static func hash_parts(sim: Sim, parts: PackedStringArray) -> void:
	if not enabled(sim):
		return
	for ship: SimPlayer in [sim.player, sim.wing]:
		if ship == null:
			continue
		var sum := Vector2.ZERO
		for d: Vector2 in ship.drones:
			sum += d
		parts.append("p%d:%d:%d:%d:%.2f,%.2f" % [ship.level, int(ship.ascended), ship.overdrive, ship.drones.size(),
				sum.x, sum.y])
	for b: Dictionary in sim.power_bubbles:
		parts.append("b%d:%d:%.2f" % [int(b["frames"]), int(b["level"]), (b["pos"] as Vector2).y])
