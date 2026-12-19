class_name SimResonance
extends RefCounted
## Ressonância da fase (revisão 14 da Sim; plano .ai/09, item K1): subir de nível durante a fase.
##
## - Essência: cada abate solta pontos de luz (units_for: pelos pontos do inimigo) e o chefe solta mais a cada
##   BOSS_SLICE da vida tirada e a cada parte quebrada. Os pontos saem num leque fixo (sem sorteio: nada aqui toca o
##   RNG), freiam e voam sozinhos para a nave dona, sem coleta. Dona: a nave viva mais perto do abate (no co-op cada
##   uma enche o próprio anel; se a dona cai, o ponto vai para a outra; sem nave viva, ele flutua).
## - Anel: need(n) unidades levam do nível n-1 ao n (cresce devagar). No co-op cada anel pede COOP_SHARE disso, para
##   as duas naves subirem no ritmo do solo dividindo os abates.
## - Nível: melhoria pequena e automática, sem pausa, em ciclo fixo (UPGRADES): cadência +RATE_STEP (intervalo do
##   tiro com resto acumulado, WeaponFire._interval; no Laser, o dano), ímã +MAGNET_STEP (só da nave dona), tiro
##   WIDTH_STEP mais largo (leque, canhões e feixe) e Corrente +CHAIN_FRAMES passos de janela.
## - Bênção: no nível BLESSING_FIRST e depois a cada BLESSING_EVERY níveis da equipe (2, 5, 8; soma das naves, no co-op
##   contada por nave) entra a oferta de 1 entre 3 (Sim.offer_blessings). Ela espera a hora certa: sem saída da fase,
##   sem outra oferta aberta e sem chefe na tela (ou com ele no respiro da troca de fase). Nas missões que não são
##   Sobrevivência nem Abismo, a Ressonância é dona das bênçãos e o op "blessing" do roteiro é ignorado; a
##   Sobrevivência segue com as bênçãos fixas (sem oferta por nível) e o Abismo Infinito (módulos e bênçãos por
##   profundidade) fica sem Ressonância.
## Revisão ≤ 13: nada liga, a partida é a de antes (o hash também).
##
## Estado lido pela visão: Sim.essence_points (Array[Dictionary] {pos: Vector2, vel: Vector2, amount: int,
## player: int (0 nave 1, 1 ala), age: int}); SimPlayer.resonance (nível) e essence_frac (0..1 do anel).
## Eventos: &"essence" {pos, amount, player} (um por nave e por passo, somando o que chegou nela) e
## &"resonance_level" {level, upgrade, player, pos}.

const REVISION := 14
## Melhorias em ciclo, do nível 1 em diante.
const UPGRADES: Array[StringName] = [&"rate", &"magnet", &"width", &"chain"]
const RATE_STEP := 0.08
const MAGNET_STEP := 14.0
const WIDTH_STEP := 0.06
const CHAIN_FRAMES := 6
const BLESSING_EVERY := 3
## Primeira bênção cedo (nível 2, perto de onde o roteiro antigo a dava), para ela pesar antes do primeiro chefe.
const BLESSING_FIRST := 2
## Unidades do anel n: NEED_BASE + NEED_STEP × (n - 1).
const NEED_BASE := 38
const NEED_STEP := 8
const COOP_SHARE := 0.55
## Pontos do inimigo por unidade de essência (no mínimo 1, no máximo KILL_MAX por abate).
const POINTS_PER_UNIT := 150.0
const KILL_MAX := 8
## Pontos de luz por abate (a essência se divide entre eles).
const SPLIT_MAX := 3
## Chefe: unidades a cada fatia da vida tirada (o da missão, de luta longa, solta mais; o de meio de fase e o elite,
## que caem rápido, pouco: minor) e por parte quebrada.
const BOSS_SLICE := 0.04
const BOSS_UNITS := 5
const MINOR_BOSS_UNITS := 1
const PART_UNITS := 4
## Voo: saída, freio, aceleração até a nave e o raio em que ela absorve.
const BURST_SPEED := 70.0
const DRAG := 0.9
const HOME_DELAY := 10
const HOME_ACCEL := 14.0
const HOME_MAX := 420.0
const ABSORB := 10.0
const MAX_AGE := 300
## Pontos vivos no máximo: o excedente soma no mais novo da mesma nave.
const MAX_POINTS := 64

var enabled: bool = false
## Dona das bênçãos (o op "blessing" do roteiro é ignorado e a oferta vem por nível).
var owns_blessings: bool = false
## Ofertas de bênção à espera da hora certa.
var pending: int = 0
## Unidades no anel atual de cada nave (0 nave 1, 1 ala).
var essence: Array[int] = [0, 0]
var _boss: SimBoss
var _boss_hp: float = 0.0
var _boss_acc: float = 0.0
var _arrived: Array[int] = [0, 0]


func setup(sim: Sim) -> void:
	var mission := sim.mission
	enabled = SimRevision.of(sim.loadout) >= REVISION and not bool(mission.get("abyss", false))
	owns_blessings = enabled and not bool(mission.get("survival", false))


## Unidades de essência de um abate com `points` pontos.
static func units_for(points: int) -> int:
	return clampi(roundi(points / POINTS_PER_UNIT), 1, KILL_MAX)


## Unidades para encher o anel do nível `level` (1 = o primeiro).
func need(sim: Sim, level: int) -> int:
	var n := NEED_BASE + NEED_STEP * (maxi(1, level) - 1)
	return ceili(n * COOP_SHARE) if sim.wing != null else n


## Melhoria do nível `level`.
static func upgrade_for(level: int) -> StringName:
	return UPGRADES[(maxi(1, level) - 1) % UPGRADES.size()]


## O roteiro pede uma bênção fixa: a Ressonância a ignora quando é dona das bênçãos.
func skips_blessing() -> bool:
	return owns_blessings


func on_kill(sim: Sim, e: SimEnemy) -> void:
	if enabled:
		spawn(sim, e.pos, units_for(e.points))


## Parte do chefe quebrada.
func on_boss_part(sim: Sim, at: Vector2) -> void:
	if enabled:
		spawn(sim, at, PART_UNITS)


## `units` de essência saindo de `at`, para a nave viva mais perto.
func spawn(sim: Sim, at: Vector2, units: int) -> void:
	var who := _owner(sim, at)
	var count := clampi(units, 1, SPLIT_MAX)
	for k: int in range(count):
		var amount := units / count + (1 if k < units % count else 0)
		if sim.essence_points.size() >= MAX_POINTS:
			_merge(sim, who, amount)
			continue
		var deg := float((sim.frame * 53 + sim.essence_points.size() * 137 + k * 120) % 360)
		sim.essence_points.append({"pos": at, "vel": Vector2.from_angle(deg_to_rad(deg)) * BURST_SPEED,
				"amount": amount, "player": who, "age": 0})


func step(sim: Sim) -> void:
	if not enabled:
		return
	_boss_step(sim)
	_arrived[0] = 0
	_arrived[1] = 0
	var i := sim.essence_points.size() - 1
	while i >= 0:
		var pt := sim.essence_points[i]
		if _fly(sim, pt):
			_arrived[int(pt["player"])] += int(pt["amount"])
			sim.essence_points.remove_at(i)
		i -= 1
	for who: int in range(2):
		if _arrived[who] > 0:
			var ship := SimPower.ship_of(sim, who)
			sim.emit(&"essence", {"pos": ship.pos, "amount": _arrived[who], "player": who})
			add(sim, who, _arrived[who])
	_offer(sim)


## Soma `units` no anel da nave `who`; cada anel cheio sobe um nível.
func add(sim: Sim, who: int, units: int) -> void:
	var ship := SimPower.ship_of(sim, who)
	essence[who] += units
	while essence[who] >= need(sim, ship.resonance + 1):
		essence[who] -= need(sim, ship.resonance + 1)
		_level_up(sim, ship, who)
	ship.essence_frac = clampf(float(essence[who]) / need(sim, ship.resonance + 1), 0.0, 1.0)


func hash_parts(sim: Sim, parts: PackedStringArray) -> void:
	if not enabled:
		return
	var sum := Vector2.ZERO
	for pt: Dictionary in sim.essence_points:
		sum += pt["pos"]
	parts.append("r%d:%d:%d:%d:%d:%d:%.2f,%.2f" % [sim.player.resonance, essence[0],
			sim.wing.resonance if sim.wing != null else 0, essence[1], pending, sim.essence_points.size(), sum.x, sum.y])


## Nave que puxa um coletável em `p` (Sim._pickups_step): o ímã das bênçãos mais o da Ressonância na nave 1, só o
## da Ressonância na ala; null fora do alcance. Sem ímã nenhum, null como antes da revisão 14.
static func magnet_ship(sim: Sim, p: Vector2) -> SimPlayer:
	var r := sim.mods.magnet_radius + sim.player.magnet
	if r > 0.0 and sim.player.alive and p.distance_to(sim.player.pos) <= r:
		return sim.player
	var w := sim.wing
	if w != null and w.magnet > 0.0 and w.alive and p.distance_to(w.pos) <= w.magnet:
		return w
	return null


func _level_up(sim: Sim, ship: SimPlayer, who: int) -> void:
	ship.resonance += 1
	var upgrade := upgrade_for(ship.resonance)
	match upgrade:
		&"rate":
			ship.cadence += RATE_STEP
		&"magnet":
			ship.magnet += MAGNET_STEP
		&"width":
			ship.spread += WIDTH_STEP
		&"chain":
			sim.mods.chain_window += CHAIN_FRAMES
			sim.scoring.window = Scoring.CHAIN_WINDOW + sim.mods.chain_window
	sim.emit(&"resonance_level", {"level": ship.resonance, "upgrade": upgrade, "player": who, "pos": ship.pos})
	var team := sim.player.resonance + (sim.wing.resonance if sim.wing != null else 0)
	var ships := 2 if sim.wing != null else 1
	var past := team - BLESSING_FIRST * ships
	if owns_blessings and past >= 0 and past % (BLESSING_EVERY * ships) == 0:
		pending += 1


## A oferta por nível sai numa hora calma: sem saída da fase, sem outra oferta, fora da Corrente Dourada, com a nave
## viva e sem chefe, ou com o chefe no respiro da troca de fase (SimBoss.PHASE_QUIET, sem tiro novo; fora do duelo
## e da entrada).
func _offer(sim: Sim) -> void:
	if pending <= 0 or not sim.offer.is_empty() or sim.outro.active() or sim.finished or not sim.player.alive:
		return
	# A Corrente Dourada (12 s de cardume) não para por uma bênção: a oferta espera ela acabar.
	if sim.stage.golden.active():
		return
	var b := sim.boss
	if b != null and not (b.state == SimBoss.State.FIGHT and b.phase_index >= 0 and b.phase_frames < SimBoss.PHASE_QUIET):
		return
	pending -= 1
	sim.offer_blessings()


## Um passo do ponto `pt`; true quando a nave o absorve.
func _fly(sim: Sim, pt: Dictionary) -> bool:
	pt["age"] = int(pt["age"]) + 1
	var who := int(pt["player"])
	var ship := SimPower.ship_of(sim, who)
	if not ship.alive and sim.wing != null:
		var other := SimPower.ship_of(sim, 1 - who)
		if other.alive:
			who = 1 - who
			pt["player"] = who
			ship = other
	var p: Vector2 = pt["pos"]
	var vel: Vector2 = pt["vel"]
	var age := int(pt["age"])
	if not ship.alive:
		vel *= DRAG
	elif age <= HOME_DELAY:
		vel *= DRAG
	else:
		var speed := minf(HOME_MAX, vel.length() + HOME_ACCEL)
		vel = (ship.pos - p).normalized() * speed
	p += vel * Sim.STEP
	pt["pos"] = p
	pt["vel"] = vel
	return ship.alive and (p.distance_to(ship.pos) <= ABSORB or age >= MAX_AGE)


func _merge(sim: Sim, who: int, amount: int) -> void:
	for j: int in range(sim.essence_points.size() - 1, -1, -1):
		if int(sim.essence_points[j]["player"]) == who:
			sim.essence_points[j]["amount"] = int(sim.essence_points[j]["amount"]) + amount
			return
	var last := sim.essence_points[-1]
	last["amount"] = int(last["amount"]) + amount


## Chefe de meio de fase ("mid_*") ou elite ("elite_*"): luta curta, pouca essência pelo dano.
static func minor(b: SimBoss) -> bool:
	var id := String(b.id)
	return id.begins_with("mid_") or id.begins_with("elite_")


## Dano no chefe: a cada BOSS_SLICE da vida tirada, BOSS_UNITS de essência saem do corpo (MINOR_BOSS_UNITS nos de meio
## de fase e elites).
func _boss_step(sim: Sim) -> void:
	var b := sim.boss
	if b != _boss:
		_boss = b
		_boss_hp = b.hp if b != null else 0.0
		_boss_acc = 0.0
	if b == null:
		return
	_boss_acc += maxf(0.0, _boss_hp - b.hp) / maxf(1.0, b.max_hp)
	_boss_hp = b.hp
	while _boss_acc >= BOSS_SLICE:
		_boss_acc -= BOSS_SLICE
		spawn(sim, b.body_pos(), MINOR_BOSS_UNITS if minor(b) else BOSS_UNITS)


func _owner(sim: Sim, at: Vector2) -> int:
	if sim.wing == null:
		return 0
	if not sim.wing.alive:
		return 0
	if not sim.player.alive:
		return 1
	return 1 if at.distance_squared_to(sim.wing.pos) < at.distance_squared_to(sim.player.pos) else 0
