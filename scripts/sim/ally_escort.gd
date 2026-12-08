class_name AllyEscort
extends RefCounted
## Escolta atlante (capítulo 5, op "escort" do roteiro): dois cruzadores aliados entram pelas bordas
## (um pela esquerda, outro pela direita), voam ao lado da nave por um tempo e saem inclinando para fora e subindo.
## No lugar dos antigos prédios de cobertura (Hazards, op "cover", que continua só para os replays antigos: o replay
## guarda a missão inteira, então o roteiro de lá ainda traz "cover").
##
## Regras (determinísticas, sem sorteio):
## - Entrada: ENTER_FRAMES passos de fora da tela até a formação, com desaceleração (ease-out).
## - Formação: cada um a OFFSET_X do centro da escolta (a nave; no co-op, o meio das naves vivas; sem nave viva, o
##   último centro), seguindo suave e nunca a menos de MIN_GAP dela (o casco não cobre a nave; perto da borda o
##   cruzador sai em parte da tela).
## - Casco: elipse HULL (um pouco menor que a arte) absorve as balas inimigas, com brilho de escudo onde acerta.
##   As balas do jogador passam por ele.
## - Rajada: de VOLLEY_FRAMES em VOLLEY_FRAMES passos, dois tiros para cima das pontas das asas, com SHARE do dano
##   por segundo da arma da nave cada cruzador. São balas do jogador: abate conta como o da nave, sem bônus à parte.
## - Saída: os últimos EXIT_FRAMES passos inclinam para fora e aceleram para cima até sumir; então somem da lista.
## Morrer ou renascer não muda nada: eles seguem até o fim.
## Naves: duas do hangar do próprio jogo (SHIPS, na ordem), sem repetir a que o jogador (ou a ala) pilota; a vista as
## desenha grandes (AllyArt).
##
## Evento: &"ally_escort" {} na chegada (faixa e trompa na vista).

const ENTER_FRAMES := 60
const EXIT_FRAMES := 72
const OFFSET_X := 44.0
const MIN_GAP := 34.0
## Um pouco atrás (abaixo) da nave.
const OFFSET_Y := 6.0
const FOLLOW_X := 0.07
const FOLLOW_Y := 0.05
## Raios da elipse que absorve as balas (a vista desenha a nave com AllyArt.TALL unidades de altura).
const HULL := Vector2(12.0, 21.0)
## Borda de baixo: o centro não desce além disto (pouco mais de meio casco, que fica inteiro na tela).
const BOTTOM_MARGIN := 30.0
const VOLLEY_FRAMES := 40
const SHARE := 0.15
const SHOT_SPEED := 420.0
## Pontas das asas (em relação ao centro), de onde sai a rajada.
const MUZZLES: Array[Vector2] = [Vector2(-10, -9), Vector2(10, -9)]
const FLASH_FRAMES := 10
## Naves do hangar que viram cruzadores, em ordem de preferência (as de casco mais pesado primeiro).
const SHIPS: Array[StringName] = [&"titan", &"atlas", &"ram", &"trident"]

## Cruzadores: {"side" (-1 esquerda, 1 direita), "ship" (id de data/ships.json), "pos", "bank" (-1..1, para a
## vista), "flash" (passos do brilho do escudo), "flash_at" (ponto do último acerto, relativo ao centro)}.
var ships: Array[Dictionary] = []
## Passos desde a chegada e duração total.
var age: int = 0
var life: int = 0
var _anchor := Vector2.ZERO


func active() -> bool:
	return not ships.is_empty()


func start(sim: Sim, ev: Dictionary) -> void:
	life = maxi(ENTER_FRAMES + EXIT_FRAMES, int(float(ev.get("duration", 10.0)) * 60.0))
	age = 0
	_anchor = _center(sim, sim.player.pos)
	ships.clear()
	var ids := pick_ships(sim)
	for side: float in [-1.0, 1.0]:
		var x := -HULL.x * 3.0 if side < 0.0 else sim.field.x + HULL.x * 3.0
		ships.append({"side": side, "ship": ids[0 if side < 0.0 else 1], "pos": Vector2(x, _target(sim, side).y),
				"bank": 0.0, "flash": 0, "flash_at": Vector2.ZERO})
	sim.emit(&"ally_escort", {})


func clear() -> void:
	ships.clear()


## Um passo: move, atira e absorve as balas inimigas (depois de elas andarem, antes de acertarem a nave).
func step(sim: Sim) -> void:
	if ships.is_empty():
		return
	age += 1
	if age >= life:
		ships.clear()
		return
	_anchor = _center(sim, _anchor)
	var exit_at := life - EXIT_FRAMES
	for s: Dictionary in ships:
		var side := float(s["side"])
		var pos: Vector2 = s["pos"]
		var was := pos
		if age > exit_at:
			if age == exit_at + 1:
				s["exit_from"] = pos
			var u := float(age - exit_at) / EXIT_FRAMES
			var from: Vector2 = s["exit_from"]
			pos = from + Vector2(side * 40.0 * u * u, -(from.y + HULL.y * 4.0) * u * u)
			s["bank"] = side * minf(1.0, u * 2.5)
		else:
			var want := _target(sim, side)
			if age <= ENTER_FRAMES:
				var t := float(age) / ENTER_FRAMES
				var start_x := -HULL.x * 3.0 if side < 0.0 else sim.field.x + HULL.x * 3.0
				pos = Vector2(lerpf(start_x, want.x, 1.0 - pow(1.0 - t, 3.0)), lerpf(pos.y, want.y, FOLLOW_Y))
			else:
				pos = Vector2(lerpf(pos.x, want.x, FOLLOW_X), lerpf(pos.y, want.y, FOLLOW_Y))
			# Nunca em cima da nave: empurra para fora se ficou perto demais.
			if side * (pos.x - _anchor.x) < MIN_GAP:
				pos.x = _anchor.x + side * MIN_GAP
			s["bank"] = clampf((pos.x - was.x) / 2.0, -1.0, 1.0)
			if age > ENTER_FRAMES and sim.can_fire() and (age + (20 if side > 0.0 else 0)) % VOLLEY_FRAMES == 0:
				_volley(sim, pos)
		s["pos"] = pos
		s["flash"] = maxi(0, int(s["flash"]) - 1)
		_absorb(sim, s)


## As duas primeiras de SHIPS que ninguém está pilotando.
static func pick_ships(sim: Sim) -> Array[StringName]:
	var flying: Array[StringName] = [StringName(String(sim.player.ship.get("id", "")))]
	if sim.wing != null:
		flying.append(StringName(String(sim.wing.ship.get("id", ""))))
	var out: Array[StringName] = []
	for id: StringName in SHIPS:
		if not flying.has(id) and out.size() < 2:
			out.append(id)
	return out


## O casco (elipse HULL em volta do centro) contém o ponto?
static func hull_has(center: Vector2, p: Vector2) -> bool:
	var d := (p - center) / HULL
	return d.length_squared() <= 1.0


## Centro da escolta: a nave, ou o meio das naves vivas no co-op; sem nenhuma viva, `fallback`.
static func _center(sim: Sim, fallback: Vector2) -> Vector2:
	var alive: Array[Vector2] = []
	if sim.player.alive:
		alive.append(sim.player.pos)
	if sim.wing != null and sim.wing.alive:
		alive.append(sim.wing.pos)
	if alive.is_empty():
		return fallback
	return alive[0] if alive.size() == 1 else (alive[0] + alive[1]) * 0.5


func _target(sim: Sim, side: float) -> Vector2:
	# Até meio casco para fora da tela; perto da borda o MIN_GAP (em step) ainda o empurra mais para fora.
	var x := clampf(_anchor.x + side * OFFSET_X, -HULL.x, sim.field.x + HULL.x)
	return Vector2(x, minf(_anchor.y + OFFSET_Y, sim.field.y - BOTTOM_MARGIN))


func _volley(sim: Sim, at: Vector2) -> void:
	var weapon_def: Dictionary = (sim.tables["weapons"] as Dictionary).get(sim.player.weapon, {})
	var dmg := WeaponFire.dps(weapon_def, sim.player.level) * SHARE * sim.damage_mult() \
			/ (60.0 / VOLLEY_FRAMES) / MUZZLES.size()
	var kind := BulletKinds.player_index(&"shot_drone_gold")
	for m: Vector2 in MUZZLES:
		sim.player_bullets.spawn(at + m, Vector2(0, -SHOT_SPEED), 4.0, kind, dmg)


func _absorb(sim: Sim, s: Dictionary) -> void:
	var center: Vector2 = s["pos"]
	var pool := sim.enemy_bullets
	var i := pool.count - 1
	while i >= 0:
		var p: Vector2 = pool.pos[i]
		if hull_has(center, p):
			s["flash"] = FLASH_FRAMES
			s["flash_at"] = p - center
			pool.kill(i)
		i -= 1
