class_name SimGolden
extends RefCounted
## Corrente Dourada (revisão 14 da Sim; plano .ai/09, item P): a fase bônus no meio da fase. O op "golden_current" do
## roteiro (tools/gen_missions.py, logo depois do chefe intermediário) abre uma janela de `duration` s. Se o jogador
## venceu o trecho II sem perder casco, um cardume de peixes-luz dourados nada nela em coreografia (data/
## golden_currents.json), no andamento `bpm` gravado no op; senão a janela é só um respiro, sem cardume.
##
## - Peixe: inimigo "golden_fish" (data/enemies.json, "golden": true): 1 de vida, não atira, não fere no contato,
##   não conta no trecho (nasce fora do SimSections) e não solta a bala de vingança da Segunda Maré. Trajetória
##   "swirl" (Paths) com parâmetros em segundos convertidos dos pulsos da coreografia. Sai sozinho ao fim da vida
##   dele (life) e o que sobrar no fim da janela também sai: escapou.
## - Placar: cada peixe acertado vale o abate comum; no fim, PER_FISH por peixe acertado (parcial = proporcional) e,
##   se acertou todos, a CORRENTE PERFEITA: PERFECT pontos, PERFECT_ORICHALCUM de oricalco no resultado e a medalha
##   grande (coletável "golden_medal": BIG_MEDAL_COUNT medalhas e BIG_MEDAL_POINTS pontos).
## Tudo no passo do roteiro (o tempo da fase): replays e o co-op em rede dão o mesmo resultado. Revisão ≤ 13: nada
## liga (o op é ignorado e a janela é o respiro vazio).
##
## Estado lido pela visão: active(), hit, total, pulse() (pulsos desde a abertura), window_left(); peixes em
## Sim.enemies com SimEnemy.golden.
## Eventos: &"golden_start" {duration, total, bpm, grid, pattern}; &"golden_skip" {} (condição falhou);
## &"golden_hit" {pos, hit, total}; &"golden_escape" {pos}; &"golden_end" {hit, total, perfect, bonus, orichalcum};
## &"golden_medal" {pos, value} ao pegar a medalha grande.

const REVISION := 14
const FISH := &"golden_fish"
const PER_FISH := 300
const PERFECT := 5000
const PERFECT_ORICHALCUM := 2
const BIG_MEDAL_COUNT := 2
const BIG_MEDAL_POINTS := 10000
const BIG_MEDAL_FALL := 46.0
## Limites de segurança do op (andamento e duração).
const BPM_RANGE := Vector2(60.0, 240.0)
const MAX_SECONDS := 30.0

var enabled: bool = false
var hit: int = 0
var total: int = 0
var perfect: bool = false
var orichalcum: int = 0
var bonus: int = 0
## Já houve uma corrente nesta partida (aberta ou pulada) e se o cardume nadou.
var offered: bool = false
var opened: bool = false
var bpm: float = 120.0
var pattern: StringName = &""
## Passos do roteiro (StageScript.frame) da abertura e do fim da janela (-1 = sem janela).
var start_frame: int = -1
var end_frame: int = -1
var _hull_ii: int = -1
var _queue: Array[Dictionary] = []
var _fish: Array[SimEnemy] = []
var _def: Dictionary = {}


func setup(sim: Sim) -> void:
	enabled = SimRevision.of(sim.loadout) >= REVISION
	_def = (sim.tables.get("enemies", {}) as Dictionary).get(FISH, {})


func active() -> bool:
	return end_frame >= 0


## Pulsos (tempos do cardume) desde a abertura; -1 sem janela aberta.
func pulse(sim: Sim) -> float:
	if not active():
		return -1.0
	return (sim.stage.frame - start_frame) * bpm / 3600.0


## Segundos que faltam na janela (0 sem janela).
func window_left(sim: Sim) -> float:
	return maxf(0.0, (end_frame - sim.stage.frame) / 60.0) if active() else 0.0


func on_event(sim: Sim, ev: Dictionary) -> void:
	if not enabled or offered:
		return
	offered = true
	var sections := sim.stage.sections
	# Trecho II vencido sem perder casco: o casco perdido no fim dele (agora, logo depois do chefe) igual ao do
	# começo. Sem trechos (missão de modo) ou sem a tabela do peixe, a janela é só respiro.
	# Ainda no trecho II (o normal: o op vem antes do trecho III), o casco do começo dele é o do SimSections (gravado
	# no mesmo passo em que o trecho abre); senão, o que o step guardou.
	if sections.index == 1:
		_hull_ii = int(sections.get("_hull_at"))
	if _hull_ii < 0 or sim.scoring.hull_lost != _hull_ii or _def.is_empty() or not sections.enabled:
		sim.emit(&"golden_skip", {})
		return
	bpm = clampf(float(ev.get("bpm", 120.0)), BPM_RANGE.x, BPM_RANGE.y)
	var duration := clampf(float(ev.get("duration", 12.0)), 1.0, MAX_SECONDS)
	pattern = StringName(String(ev.get("pattern", "")))
	var choreo: Dictionary = (sim.tables.get("golden_currents", {}) as Dictionary).get(pattern, {})
	_queue = schedule(choreo, bpm, duration, sim.stage.frame)
	if _queue.is_empty():
		sim.emit(&"golden_skip", {})
		return
	opened = true
	total = _queue.size()
	start_frame = sim.stage.frame
	end_frame = start_frame + roundi(duration * 60.0)
	sim.emit(&"golden_start", {"duration": duration, "total": total, "bpm": bpm, "grid": bool(ev.get("grid", false)),
			"pattern": String(pattern)})


## Todo passo do roteiro: guarda o casco no começo do trecho II, solta os peixes no pulso de cada um, tira os que
## terminaram a vida e fecha a janela.
func step(sim: Sim) -> void:
	if not enabled:
		return
	if _hull_ii < 0 and sim.stage.sections.index == 1:
		_hull_ii = sim.scoring.hull_lost
	if not active():
		return
	var frame := sim.stage.frame
	while not _queue.is_empty() and int(_queue[0]["at"]) <= frame:
		_spawn(sim, _queue.pop_front())
	for e: SimEnemy in _fish:
		if e.alive and e.frames >= int(e.params.get("life", 0)):
			e.alive = false
			sim.emit(&"golden_escape", {"pos": e.pos})
	if frame >= end_frame:
		_close(sim)


## Abate (SimSections.on_kill, que a Sim chama em todo abate): conta o peixe.
func on_kill(sim: Sim, e: SimEnemy) -> void:
	if not e.golden or not active():
		return
	hit += 1
	sim.emit(&"golden_hit", {"pos": e.pos, "hit": hit, "total": total})


## Medalha grande coletada (Sim.collect).
func collect_medal(sim: Sim, who: SimPlayer) -> void:
	sim.scoring.medals += BIG_MEDAL_COUNT
	sim.scoring.max_medal = maxi(sim.scoring.max_medal, BIG_MEDAL_POINTS)
	var value := int(BIG_MEDAL_POINTS * sim.scoring.point_mult)
	sim.scoring.add_bonus(value)
	sim.emit(&"golden_medal", {"pos": who.pos, "value": value})


## Resumo para o resultado (vazio se o cardume não nadou).
func summary() -> Dictionary:
	if not opened:
		return {}
	return {"hit": hit, "total": total, "perfect": perfect, "orichalcum": orichalcum}


## Peixes da coreografia numa janela: [{at (passo do roteiro), origin, params}] em ordem de nascimento. Cada voo
## repete a cada `cycle` pulsos enquanto o peixe ainda termina a vida dentro da janela.
static func schedule(choreo: Dictionary, p_bpm: float, duration: float, from_frame: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var flights: Array = choreo.get("flights", [])
	if flights.is_empty() or p_bpm <= 0.0:
		return out
	var pulses := duration * p_bpm / 60.0
	var sec := 60.0 / p_bpm
	var cycle := maxf(1.0, float(choreo.get("cycle", 8.0)))
	var k := 0
	while k * cycle < pulses:
		for fv: Variant in flights:
			var f := fv as Dictionary
			var life := float(f.get("life", 8.0))
			for m: int in range(maxi(1, int(f.get("count", 1)))):
				var beat := k * cycle + float(f.get("beat", 0.0)) + m * float(f.get("every", 0.0))
				if beat + life > pulses + 0.001:
					continue
				var period := float(f.get("period", 4.0)) * sec
				out.append({"at": from_frame + roundi(beat * sec * 60.0),
						"origin": Vector2(float(f.get("x", 0.5)) * Playfield.FIELD.x, float(f.get("y", 0.0))),
						"params": {"vx": float(f.get("vx", 0.0)) / sec, "vy": float(f.get("vy", 0.0)) / sec,
								"r": float(f.get("r", 0.0)), "dr": float(f.get("dr", 0.0)) / sec,
								"period": period if absf(period) > 0.01 else 1.0,
								"phase": float(f.get("phase", 0.0)) + m * float(f.get("phase_step", 0.0)),
								"ry": float(f.get("ry", 1.0)), "wy": float(f.get("wy", 1.0)),
								"life": roundi(life * sec * 60.0)}})
		k += 1
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["at"]) < int(b["at"]))
	return out


func _spawn(sim: Sim, item: Dictionary) -> void:
	var e := SimEnemy.new()
	# Sobe do fundo (SimEnemy.DEPTH_FRAMES, sem colisão até chegar) já dentro do campo: o cardume aparece à vista e só
	# vale acertar depois que ele "acende". A posição de nascimento já é a da trajetória (o raio sai da origem).
	e.setup(_def, item["origin"], &"swirl", item["params"], sim.tables["patterns"], true)
	e.pos = Paths.position(&"swirl", e.origin, 0.0, e.params)
	sim.enemies.append(e)
	_fish.append(e)


func _close(sim: Sim) -> void:
	for e: SimEnemy in _fish:
		if e.alive:
			e.alive = false
			sim.emit(&"golden_escape", {"pos": e.pos})
	_fish.clear()
	_queue.clear()
	end_frame = -1
	perfect = total > 0 and hit == total
	bonus = int((PER_FISH * hit + (PERFECT if perfect else 0)) * sim.scoring.point_mult)
	sim.scoring.add_bonus(bonus)
	if perfect:
		orichalcum = PERFECT_ORICHALCUM
		sim.pickups.append({"kind": &"golden_medal", "pos": Vector2(sim.field.x * 0.5, -16.0),
				"vel": Vector2(0, BIG_MEDAL_FALL), "frames": 0})
	sim.emit(&"golden_end", {"hit": hit, "total": total, "perfect": perfect, "bonus": bonus, "orichalcum": orichalcum})


## Partes do hash do estado (SimHash), só com a corrente ligada.
func hash_parts(parts: PackedStringArray) -> void:
	if enabled:
		parts.append("g%d:%d:%d:%d:%d" % [hit, total, end_frame, bonus, _hull_ii])
