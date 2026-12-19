extends SceneTree

const SimTests := preload("res://tests/sim_tests.gd")
## Ferramenta de balanceamento: o bot joga cada missão e imprime quanto dura cada luta de chefe e a fase toda,
## quantos segmentos de casco perdeu (danos), o menor casco a que chegou e os abates. Meta do bot na dificuldade
## normal: plano mestre 4.7 ("Meta de dificuldade medida pelo bot").
## Uso: Godot --headless --path . --script res://tests/boss_timing.gd [-- --only=c1m1,c9m3] [--hits] [--rev=1]
##        [--seeds=7,11,23] [--diff=brisa|normal|veteran|abyssal] [--hangar] [--secondary=missiles:3] [--coop]
## --coop joga com as duas naves (a ala é a Manta, pilotada por BotPilot.decide_wing): compare com a rodada solo.
## --secondary dá à nave a secundária com esse nível da Oficina (missiles ou drones, 1 a 5).
## --rev roda com as regras de uma revisão antiga da Sim (SimRevision), para comparar o balanceamento.
## --hangar dá à nave o nível típico do hangar no capítulo da missão (Economy.TYPICAL_LEVEL, arredondado para baixo).
## No fim imprime o resumo por capítulo (linhas "Capítulo"). "res N@t1/t2/…" são os níveis de Ressonância da nave 1
## (revisão 14, SimResonance) e o segundo de cada um; "bênçãos B" as escolhidas. Nas m2 (Bifurcação, revisão 15,
## SimFork) "ramo calm|deep" é o trecho III que rodou: o bot procura a Calma com semente par e a Funda com ímpar
## (BotPilot.fork_wish); "RAMO ERRADO" marca a partida em que ele não chegou ao portão que queria.


func _init() -> void:
	var tables := Sim.load_tables()
	var args := OS.get_cmdline_user_args()
	var only := ""
	var seeds: Array[int] = [7]
	var hangar := "--hangar" in args
	var base := Sim.default_loadout(&"falcon")
	if "--coop" in args:
		base["coop"] = true
		base["coop_ship"] = "manta"
	for arg: String in args:
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
		elif arg.begins_with("--rev="):
			base["rev"] = int(arg.trim_prefix("--rev="))
		elif arg.begins_with("--secondary="):
			var pick := arg.trim_prefix("--secondary=").split(":")
			base["secondary"] = pick[0]
			base["secondary_level"] = int(pick[1]) if pick.size() > 1 else 1
		elif arg.begins_with("--diff="):
			base["difficulty"] = arg.trim_prefix("--diff=")
		elif arg.begins_with("--seeds="):
			seeds.clear()
			for s: String in arg.trim_prefix("--seeds=").split(","):
				seeds.append(int(s))
	var chapters := {}
	for id: StringName in SimTests.mission_ids():
		if not only.is_empty() and not String(id) in only.split(","):
			continue
		var mission := Sim.load_mission(id)
		var chapter := int(mission.get("chapter", 1))
		var load := base.duplicate()
		if hangar:
			var bonus := Economy.ship_bonus(int(Economy.TYPICAL_LEVEL[clampi(chapter, 1, 10) - 1]))
			load["damage"] = bonus["damage"]
			load["hull"] = bonus["hull"]
		for seed: int in seeds:
			var row := _run(mission, tables, load, seed, "--hits" in args)
			print("%s s%d %.0fs %s danos %d casco_min %d abates %d res %d@%s bênçãos %d%s | %s" % [id, seed,
					row["seconds"], "ok" if row["cleared"] else "PERDEU", row["hits"], row["min_hull"], row["kills"],
					(row["res"] as Array).size(), "/".join(row["res"]), row["blessings"], row["fork"], row["log"]])
			var c: Dictionary = chapters.get(chapter, {"runs": 0, "seconds": 0.0, "hits": 0, "lost": 0, "last": 0,
					"max_hits": 0})
			c["runs"] = int(c["runs"]) + 1
			c["seconds"] = float(c["seconds"]) + float(row["seconds"])
			c["hits"] = int(c["hits"]) + int(row["hits"])
			c["max_hits"] = maxi(int(c["max_hits"]), int(row["hits"]))
			c["lost"] = int(c["lost"]) + (0 if row["cleared"] else 1)
			c["last"] = int(c["last"]) + (1 if row["cleared"] and int(row["min_hull"]) <= 1 else 0)
			chapters[chapter] = c
	var keys := chapters.keys()
	keys.sort()
	for chapter: int in keys:
		var c: Dictionary = chapters[chapter]
		print("Capítulo %d: %d partidas, tempo médio %.0fs, danos %d (média %.1f, máx %d), perdidas %d, no último segmento %d"
				% [chapter, c["runs"], float(c["seconds"]) / int(c["runs"]), c["hits"],
				float(c["hits"]) / int(c["runs"]), c["max_hits"], c["lost"], c["last"]])
	quit()


func _run(mission: Dictionary, tables: Dictionary, load: Dictionary, seed: int, verbose: bool) -> Dictionary:
	var sim := Sim.new()
	sim.setup(mission, tables, load.duplicate(), seed)
	var bot := BotPilot.new()
	var mate := BotPilot.new()
	var start := {}
	var fights: Array[String] = []
	var hits := 0
	var res: Array[String] = []
	var blessings := 0
	var min_hull := sim.player.hull
	while not sim.finished and sim.frame < 36000:
		sim.step(bot.decide(sim), mate.decide_wing(sim) if sim.wing != null else null)
		min_hull = mini(min_hull, sim.player.hull)
		for ev: Dictionary in sim.take_events():
			if ev["type"] == &"boss_intro":
				start[String(ev["id"])] = sim.frame
				if verbose:
					fights.append("[%s nv%d casco%d bombas%d]" % [sim.player.weapon, sim.player.level,
							sim.player.hull, sim.player.bombs])
			elif ev["type"] == &"player_hit":
				hits += 1
				if verbose:
					fights.append("dano %s %.0fs (%s)" % [ev["cause"], sim.frame / 60.0,
							sim.boss.id if sim.boss != null else "-"])
			elif ev["type"] == &"resonance_level" and int(ev["player"]) == 0:
				res.append("%.0f" % (sim.frame / 60.0))
			elif ev["type"] == &"blessing":
				blessings += 1
			elif ev["type"] == &"boss_dead":
				fights.append("%s %.0fs" % [ev["id"], (sim.frame - int(start.get(String(ev["id"]), 0))) / 60.0])
	var r := sim.result()
	var fork := ""
	if SimFork.has_fork(mission) and sim.stage.fork.enabled:
		fork = " ramo %s%s" % [r["fork"], "" if StringName(String(r["fork"])) == bot.fork_wish(sim) else " RAMO ERRADO"]
	return {"seconds": float(r["seconds"]), "cleared": bool(r["cleared"]), "hits": hits, "min_hull": maxi(0, min_hull),
			"kills": int(r.get("kills", 0)), "log": ", ".join(fights), "res": res, "blessings": blessings,
			"fork": fork}
