class_name StageScript
extends RefCounted
## Roteiro de uma missão (plano mestre 10.6; data/stages/<id>.json): eventos por tempo de missão.
## O tempo da fase para enquanto um chefe ou mini-chefe luta, para a fase nunca "andar" debaixo dele.
##
## Eventos: wave, dialogue, ocean_shift, scroll_speed, music_layer, miniboss, boss, secret_trigger, end e, da
## revisão 11 em diante, section, checkpoint, wall_warn e wall (SimSections). Ondas: enemy, formation (single | line |
## v | column), count, x (0..1), spacing, interval (passos entre membros), path, params, from_depth, drop_last, marked,
## wall (da muralha), escort (entra com um chefe). Da revisão 14 em diante, golden_current (SimGolden): duration,
## bpm, grid, pattern. Da revisão 15 em diante, fork (SimFork): duration, left, right; e qualquer op pode levar
## "branch" ("calm" | "deep"), que só roda no ramo escolhido da Bifurcação.

var mission: Dictionary = {}
var events: Array = []
var index: int = 0
## Passos de tempo de fase (não conta enquanto espera um chefe).
var frame: int = 0
var waiting_boss: bool = false
var ended: bool = false
## Trechos, formações, muralhas e checkpoints (revisão 11).
var sections := SimSections.new()
## Corrente Dourada depois do chefe intermediário (revisão 14).
var golden := SimGolden.new()
## Bifurcação da m2 (revisão 15).
var fork := SimFork.new()
var _pending: Array[Dictionary] = []


## `sim`: a partida (liga os trechos pela revisão dela); null nos testes que só leem o roteiro.
func setup(p_mission: Dictionary, sim: Sim = null) -> void:
	mission = p_mission
	if sim != null:
		sections.setup(sim)
		golden.setup(sim)
		fork.setup(sim)
	events = (mission.get("events", []) as Array).duplicate()
	events.sort_custom(func(a: Variant, b: Variant) -> bool:
		return float((a as Dictionary).get("t", 0.0)) < float((b as Dictionary).get("t", 0.0)))


func step(sim: Sim) -> void:
	if waiting_boss:
		if sim.boss != null:
			return
		waiting_boss = false
	frame += 1
	sections.step(sim)
	golden.step(sim)
	fork.step(sim)
	while index < events.size() and float((events[index] as Dictionary).get("t", 0.0)) * 60.0 <= frame:
		_run(events[index], sim)
		index += 1
		if waiting_boss:
			break
	var i := 0
	while i < _pending.size():
		var p := _pending[i]
		if int(p["at"]) <= frame:
			sim.spawn_enemy(p["spec"], int(p["member"]), p["group"])
			_pending.remove_at(i)
		else:
			i += 1


## Membros de onda ainda por nascer (já disparadas pelo roteiro)?
func has_pending_spawns() -> bool:
	return not _pending.is_empty()


## Ainda há ondas por nascer?
func has_pending() -> bool:
	return not _pending.is_empty() or index < events.size()


func _run(ev: Dictionary, sim: Sim) -> void:
	if ev.has("branch") and not fork.admits(sim, ev):
		return
	match StringName(String(ev.get("op", ""))):
		&"wave":
			var count := maxi(1, int(ev.get("count", 1)))
			var interval := int(ev.get("interval", 0))
			# Contador da formação (bônus de formação): um dicionário novo, nunca escrito no evento (vai no replay).
			var group := sections.group_for(ev, count)
			for m: int in range(count):
				if interval <= 0:
					sim.spawn_enemy(ev, m, group)
				else:
					_pending.append({"at": frame + interval * m, "spec": ev, "member": m, "group": group})
		&"miniboss", &"boss":
			sim.spawn_boss(StringName(String(ev.get("id", ""))), String(ev.get("op")) == "boss")
			waiting_boss = true
		&"end":
			ended = true
		&"section", &"checkpoint", &"wall_warn", &"wall":
			sections.on_event(sim, ev)
		&"golden_current":
			golden.on_event(sim, ev)
		&"fork":
			fork.on_event(sim, ev)
		_:
			sim.on_stage_event(ev)
