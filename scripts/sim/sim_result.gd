class_name SimResult
extends RefCounted
## Estrelas e resultado da missão, fora da Sim só para ela caber no limite de linhas. Estrelas (plano mestre 4.5):
## concluir, sem perder casco, 100% dos marcados e o objetivo da missão. A Sim chama por Sim.stars() e Sim.result().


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


## Resultado da missão (Sim.result): o que a tela de resultado, a economia, o save e os testes leem. "fork" é o lado
## da Bifurcação da m2 (revisão 15, SimFork; "" sem garfo) e "fork_done" diz se o trecho III dele foi vencido.
static func result(sim: Sim) -> Dictionary:
	var scoring := sim.scoring
	var stage := sim.stage
	var boss := sim.boss
	return {
		"mission": String(sim.mission_id), "cleared": sim.cleared, "score": scoring.score, "stars": sim.stars(),
		"kills": scoring.kills, "marked": [scoring.marked_killed, scoring.marked_total], "grazes": scoring.grazes,
		"max_chain": scoring.max_chain, "medals": scoring.medals, "max_medal": scoring.max_medal,
		"pearls": sim.sea.pearls(scoring.pearls), "hull_lost": scoring.hull_lost, "bombs_used": scoring.bombs_used,
		"seconds": sim.frame * Sim.STEP, "miniboss_seconds": sim.miniboss_seconds, "log_found": sim.log_found,
		"secret": String(sim.secret_found), "blessings": sim.mods.taken.duplicate(), "difficulty": String(sim.difficulty),
		"orichalcum": floori(scoring.medals / 2.0) + sim.bosses_killed * 5 + sim.objectives.orichalcum
				+ stage.golden.orichalcum,
		"bosses": sim.bosses_killed, "objectives": sim.objectives.results.duplicate(true),
		"rescued": sim.rescued, "max_capsule_combo": sim.max_capsule_combo, "ending": String(sim.ending),
		"revives": sim.revives, "lane": Hazards.favorite_lane(sim), "bosses_met": sim.bosses_met,
		"captured": sim.captured, "depth": sim.abyss_depth, "drones": SimSquad.count(sim), "sea_peak": sim.sea.peak,
		"pearls_raw": scoring.pearls, "weapon_kills": scoring.weapon_kills.duplicate(),
		"section_grades": stage.sections.grades.duplicate(), "golden": stage.golden.summary(),
		"fork": String(stage.fork.branch) if stage.fork.enabled else "", "fork_done": stage.fork.done(sim),
		# Data do Diário jogado (Modes.daily), não a do fim (passar da meia-noite não muda o dia); vazio fora dele.
		"daily": String(sim.mission.get("daily", "")),
		"progress": sim.progress(), "boss_left": boss.hp / maxf(1.0, boss.max_hp) if boss != null and boss.is_final
				else -1.0, "bombs_left": sim.player.bombs, "cause": String(sim.last_cause),
	}
