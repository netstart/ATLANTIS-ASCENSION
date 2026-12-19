class_name SimSections
extends RefCounted
## Trechos da missão (revisão 11 da Sim; plano 09, Pilar C e item I): os ops "section", "checkpoint", "wall_warn" e
## "wall" do roteiro (tools/gen_missions.py), o bônus de formação e o reviver no checkpoint. Fora da Sim para ela caber
## no limite de linhas; o StageScript é o dono (roda os ops e chama step) e a Sim só avisa nascimentos, abates e o
## reviver. Tudo dentro do passo: replays e o co-op em rede (passo travado) dão o mesmo resultado nas duas máquinas.
## Antes da revisão 11 nada daqui roda (as missões antigas, guardadas nos replays, nem têm estes ops).
##
## Eventos (contrato com o HUD, o áudio e o cenário):
##   &"section_start" {"index", "name_key"} no começo de cada trecho;
##   &"section_clear" {"index", "name_key", "kills_pct", "grade", "bonus", "score"} ao abrir o trecho seguinte e, no
##     último, quando a missão é vencida (começo da saída da nave, SimOutro); nunca na derrota;
##   &"formation_clear" {"pos", "bonus"} quando o jogador derruba todos os `count` de uma formação do roteiro;
##   &"wall_warn" {} 3 s antes da muralha (op próprio no roteiro), &"wall_start" {"duration"} e, ao fim,
##     &"wall_clear" {"perfect", "bonus"} (perfeita: sem perder casco; dá uma chuva de pérolas);
##   &"checkpoint" {"index"} em cada fronteira de trecho.
##
## Nota do trecho: a régua do Grade (C a SS) sobre um resultado montado com o trecho. As 4 "estrelas" são: venceu o
## trecho (sempre), sem perder casco, ao menos 80% abatidos e ao menos 95% abatidos; a corrente é a maior do trecho
## (contada em dobro: o trecho é 1/4 da fase), a bomba é a do trecho e reviver no trecho conta como na missão.

const REVISION := 11
## Pontos do fim de trecho por inimigo surgido nele (mínimo SECTION_MIN_ENEMIES), vezes a nota.
const SECTION_PER_ENEMY := 20
const SECTION_MIN_ENEMIES := 10
const GRADE_MULT: Array[float] = [0.5, 1.0, 1.5, 2.0, 3.0]
## Estrelas do trecho: parte dos inimigos derrubados.
const STAR_KILLS := 0.8
const STAR_ALL := 0.95
## Bônus de formação: por nave, vezes o multiplicador da corrente no último abate.
const FORMATION_PER_SHIP := 15
## Muralha: atravessada e perfeita (sem perder casco), e a chuva de pérolas da perfeita (grade fixa, sem sorteio).
const WALL_SURVIVED := 500
const WALL_PERFECT := 2000
const WALL_PEARL_COLUMNS := 8
const WALL_PEARL_ROWS := 2
## Reviver depois de um checkpoint: 2 s sem dano, nave de volta ao ponto de partida, tela sem balas.
const REVIVE_INVULN := 120

var enabled: bool = false
## Trecho atual (-1 antes do primeiro op "section") e o nome dele.
var index: int = -1
var name_key: String = ""
var spawned: int = 0
var killed: int = 0
var checkpoints: int = 0
## Passo do roteiro (StageScript.frame) do último checkpoint (-1 = nenhum).
var checkpoint_frame: int = -1
## Fim da muralha em passos do roteiro (-1 = sem muralha) e o casco perdido até o começo dela.
var wall_end: int = -1
var bonus_total: int = 0
## Nota de cada trecho fechado (para o resultado).
var grades: Array[int] = []
var _hull_at: int = 0
var _bombs_at: int = 0
var _revives_at: int = 0
var _max_chain: int = 0
var _wall_hull: int = 0
var _closed: bool = false


func setup(sim: Sim) -> void:
	enabled = SimRevision.of(sim.loadout) >= REVISION


## Formação do roteiro (2 ou mais naves, fora glifo): contador que os membros dividem. Vazio = não conta.
func group_for(ev: Dictionary, count: int) -> Dictionary:
	if not enabled or count < 2 or String(ev.get("formation", "single")) == "single" or ev.has("glyph"):
		return {}
	return {"count": count, "killed": 0}


func on_event(sim: Sim, ev: Dictionary) -> void:
	if not enabled:
		return
	match StringName(String(ev.get("op", ""))):
		&"section":
			_close(sim)
			_open(sim, int(ev.get("index", index + 1)), String(ev.get("name_key", "")))
		&"checkpoint":
			checkpoints += 1
			checkpoint_frame = sim.stage.frame
			sim.emit(&"checkpoint", {"index": checkpoints})
		&"wall_warn":
			sim.emit(&"wall_warn", {})
		&"wall":
			var duration := clampf(float(ev.get("duration", 9.0)), 1.0, 30.0)
			wall_end = sim.stage.frame + roundi(duration * 60.0)
			_wall_hull = sim.scoring.hull_lost
			sim.emit(&"wall_start", {"duration": duration})


## Todo passo do roteiro (o tempo da fase, parado enquanto um chefe luta): fecha a muralha no tempo dela.
func step(sim: Sim) -> void:
	if wall_end >= 0 and sim.stage.frame >= wall_end:
		wall_end = -1
		var perfect := sim.scoring.hull_lost == _wall_hull
		var bonus := int((WALL_PERFECT if perfect else WALL_SURVIVED) * sim.scoring.point_mult)
		_award(sim, bonus)
		if perfect:
			sim.pearls_from(_pearl_rain(sim))
		sim.emit(&"wall_clear", {"perfect": perfect, "bonus": bonus})


## Missão vencida: fecha o último trecho (uma vez).
func finish(sim: Sim) -> void:
	if enabled and not _closed:
		_close(sim)
		_closed = true


## Inimigo nascido (Sim.spawn_enemy). `group`: null fora do roteiro (objetivos), senão o de group_for. Mar e glifos
## não contam no trecho.
func on_spawn(e: SimEnemy, group: Variant) -> void:
	if not enabled or group == null or e.sea or e.glyph >= 0:
		return
	e.section = index
	if index >= 0:
		spawned += 1
	if not (group as Dictionary).is_empty():
		e.formation = group


func on_kill(sim: Sim, e: SimEnemy) -> void:
	# A Corrente Dourada (revisão 14) conta os peixes daqui: este é o gancho de abate do roteiro.
	sim.stage.golden.on_kill(sim, e)
	if not enabled:
		return
	_max_chain = maxi(_max_chain, sim.scoring.chain)
	if e.section == index and index >= 0:
		killed += 1
	var group := e.formation
	if group.is_empty():
		return
	group["killed"] = int(group["killed"]) + 1
	if int(group["killed"]) == int(group["count"]):
		var bonus := int(FORMATION_PER_SHIP * int(group["count"]) * sim.scoring.multiplier() * sim.scoring.point_mult)
		_award(sim, bonus)
		sim.pickups.append({"kind": &"medal", "pos": e.pos, "vel": Vector2(0, Sim.MEDAL_FALL), "frames": 0})
		sim.emit(&"formation_clear", {"pos": e.pos, "bonus": bonus})


## Reviver (Sim.revive) depois de um checkpoint: a nave volta ao ponto de partida com 2 s sem dano e a tela já limpa
## de balas. O relógio continua: nada do roteiro volta no tempo.
func on_revive(sim: Sim) -> void:
	if not enabled or checkpoints == 0:
		return
	sim.player.invuln = REVIVE_INVULN
	sim.player.place(sim.field)
	if sim.wing != null:
		sim.wing.alive = true
		sim.wing.invuln = REVIVE_INVULN
		sim.player.pos.x -= Sim.COOP_OFFSET
		sim.wing.place(sim.field)
		sim.wing.pos.x += Sim.COOP_OFFSET


func _open(sim: Sim, p_index: int, p_name_key: String) -> void:
	index = p_index
	name_key = p_name_key
	spawned = 0
	killed = 0
	_hull_at = sim.scoring.hull_lost
	_bombs_at = sim.scoring.bombs_used
	_revives_at = sim.revives
	_max_chain = sim.scoring.chain
	sim.emit(&"section_start", {"index": index, "name_key": name_key})


func _close(sim: Sim) -> void:
	if index < 0:
		return
	var pct := clampf(killed / float(spawned), 0.0, 1.0) if spawned > 0 else 1.0
	var grade := grade_of(pct, sim.scoring.hull_lost - _hull_at, sim.scoring.bombs_used - _bombs_at,
			sim.revives - _revives_at, _max_chain)
	var bonus := int(SECTION_PER_ENEMY * maxi(spawned, SECTION_MIN_ENEMIES) * GRADE_MULT[grade] * sim.scoring.point_mult)
	_award(sim, bonus)
	grades.append(grade)
	sim.emit(&"section_clear", {"index": index, "name_key": name_key, "kills_pct": pct,
			"grade": Grade.letter(grade), "bonus": bonus, "score": sim.scoring.score})


func _award(sim: Sim, bonus: int) -> void:
	sim.scoring.add_bonus(bonus)
	bonus_total += bonus


## Nota de um trecho (C a SS, Grade.C a Grade.SS) pela régua do Grade.
static func grade_of(kills_pct: float, hull_lost: int, bombs: int, revives: int, max_chain: int) -> int:
	var stars := [true, hull_lost == 0, kills_pct >= STAR_KILLS, kills_pct >= STAR_ALL]
	return Grade.compute({"cleared": true, "stars": stars, "max_chain": max_chain * 2, "bombs_used": bombs,
			"revives": revives, "hull_lost": hull_lost})


## Chuva de pérolas da muralha perfeita: uma grade fixa no alto do campo (as pérolas vêm sozinhas até a nave).
static func _pearl_rain(sim: Sim) -> PackedVector2Array:
	var out := PackedVector2Array()
	var gap := sim.field.x / (WALL_PEARL_COLUMNS + 1)
	for row: int in range(WALL_PEARL_ROWS):
		for col: int in range(WALL_PEARL_COLUMNS):
			out.append(Vector2(gap * (col + 1) + (gap * 0.5 if row % 2 == 1 else 0.0), 40.0 + 22.0 * row))
	return out
