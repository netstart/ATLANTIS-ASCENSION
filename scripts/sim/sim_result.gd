class_name SimResult
extends RefCounted
## Estrelas da missão (plano mestre 4.5), fora da Sim só para ela caber no limite de linhas: concluir, sem perder
## casco, 100% dos marcados e o objetivo da missão. A Sim chama por Sim.stars().


static func stars(sim: Sim) -> Array[bool]:
	var scoring := sim.scoring
	var objective := false
	var obj: Dictionary = sim.mission.get("objective", {})
	match StringName(String(obj.get("type", ""))):
		&"miniboss_time":
			objective = sim.miniboss_seconds >= 0.0 and sim.miniboss_seconds <= float(obj.get("seconds", 30.0))
		&"no_bomb":
			objective = scoring.bombs_used == 0
		&"log":
			objective = sim.log_found
		&"grazes":
			objective = scoring.grazes >= int(obj.get("count", 100))
		&"chain":
			objective = scoring.max_chain >= int(obj.get("count", 40))
		&"secret":
			objective = sim.secret_found != &""
		&"score":
			objective = scoring.score >= int(obj.get("count", 100000))
		&"rescue":
			objective = sim.rescued >= int(obj.get("count", 10))
		&"capsule_combo":
			objective = sim.max_capsule_combo >= int(obj.get("count", 5))
		&"boss_time":
			objective = sim.boss_seconds >= 0.0 and sim.boss_seconds <= float(obj.get("seconds", 90.0))
	var all_marked := scoring.marked_killed >= scoring.marked_total
	var cleared := sim.cleared
	return [cleared, cleared and scoring.hull_lost == 0, cleared and all_marked, cleared and objective]
