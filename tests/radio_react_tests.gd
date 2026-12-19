extends RefCounted
## Rádio que nota o que você faz (1.42, plano .ai/09 item O; scripts/game/radio_reactions.gd): a tabela das falas
## (data/dialogue.json, vozes e capítulos), cada gatilho com eventos e estado da Sim simulados, a prioridade, uma fala
## por gatilho na missão, o intervalo entre falas, a validade do gatilho, o respiro (balas, Muralha, chefe entrando,
## bênção), nunca cortar uma fala na tela, a primeira fala da escolta no lugar do "Atlante na escolta!", só a nave
## deste aparelho, desligado no bot; e uma partida do bot com as reações ligadas, em que toda fala saiu num respiro.
## O encaixe no rádio: a fala mais longa nos idiomas do HUD em check_layout (tests/layout_tests.gd run_hud_case) e
## todas as falas nos 11 idiomas em todas as resoluções em run_layout. Chamado por tests/integration_tests.gd.

const GAME := preload("res://scenes/game/Game.tscn")
const DeviceProfiles := preload("res://tests/device_profiles.gd")
const PORTRAIT := Vector2(305, 678)
## Linhas de texto no rádio, no máximo (a fala é curta: lê-se num relance, num respiro).
const MAX_LINES := 3


func run_view(host: Node, check: Callable) -> void:
	_table(check)
	_calm_rule(check)
	await _triggers(host, check)
	await _timing(host, check)
	await _squad(host, check)
	await _bot_play(host, check)


static func reactions_of(game: Game) -> RadioReactions:
	return game.get("_radio_react") as RadioReactions


func _game(host: Node, mission: Variant = &"c1m1") -> Game:
	var game := GAME.instantiate() as Game
	game.configure(mission, &"falcon", 7, true)
	game.screen = PORTRAIT
	host.add_child(game)
	await host.get_tree().process_frame
	game.relayout_for(PORTRAIT)
	game.hud().size = PORTRAIT / game.hud_scale()
	game.paused = true
	game.sim.take_events()
	game.hud().refresh(game.sim, 9.0)
	clear_ahead(game.sim)
	return game


## Roteiro sem nada à frente (o olhar à frente tem verificação própria em _calm_rule).
static func clear_ahead(sim: Sim) -> void:
	sim.stage.index = sim.stage.events.size()
	sim.objectives.enabled = false


## Tabela: toda fala do LINES é uma linha de data/dialogue.json com texto "dialogue.<id>", voz com retrato e capítulo;
## toda linha "react_" está no LINES; cada gatilho tem uma fala para o capítulo 1.
func _table(check: Callable) -> void:
	var rows: Dictionary = {}
	for row: Variant in JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue.json")):
		var r := row as Dictionary
		if String(r["id"]).begins_with("react_"):
			rows[String(r["id"])] = r
	var listed: Dictionary = {}
	var ok := true
	for entry: Array in RadioReactions.LINES:
		var first_ch := 99
		for id: String in entry[1]:
			listed[id] = true
			var r: Dictionary = rows.get(id, {})
			ok = ok and not r.is_empty() and String(r.get("text_key", "")) == "dialogue." + id \
					and Portraits.texture(String(r.get("speaker", ""))) != null and r.has("from_chapter")
			first_ch = mini(first_ch, int(r.get("from_chapter", 99)))
		# A última candidata vale para qualquer capítulo.
		ok = ok and int((rows.get(String((entry[1] as Array)[-1]), {}) as Dictionary).get("from_chapter", 99)) == 1
	check.call(ok, "Rádio que nota: cada fala é uma linha de dialogue.json com texto, retrato e capítulo")
	check.call(listed.size() == rows.size() and rows.size() >= 30,
			"Rádio que nota: %d falas, todas com gatilho" % rows.size())
	for id: String in rows:
		var text := TranslationServer.translate("dialogue." + id)
		check.call(text != "dialogue." + id and text.length() <= 60,
				"Rádio que nota: '%s' curta em pt-BR (%d letras)" % [id, text.length()])
	# Vozes que ainda não existem na história ficam para depois: Thalassa do capítulo 2, Duarte do 6.
	for id: String in rows:
		var r: Dictionary = rows[id]
		var sp := String(r["speaker"])
		var need := 2 if sp == "thalassa" else 6 if sp == "duarte" else 1
		check.call(int(r["from_chapter"]) >= need, "Rádio que nota: %s fala em '%s' só do capítulo %d" % [sp, id, need])


func _calm_rule(check: Callable) -> void:
	check.call(RadioReactions.is_fury("Fúria") and RadioReactions.is_fury("fury") and RadioReactions.is_fury(4)
			and not RadioReactions.is_fury("Tempestade") and not RadioReactions.is_fury(3) and not RadioReactions.is_fury(""),
			"Rádio que nota: Mar em Fúria pelo nome ou pelo índice")
	var sim := Sim.new()
	sim.setup(Sim.load_mission(&"c1m1"), Sim.load_tables(), Sim.default_loadout(&"falcon"), 7)
	check.call(not RadioReactions.calm(sim), "Respiro: a fala de abertura da missão vem aí, silêncio")
	clear_ahead(sim)
	check.call(RadioReactions.calm(sim), "Respiro: campo vazio e nada à frente no roteiro")
	for op: String in RadioReactions.AHEAD_OPS:
		sim.stage.events.append({"t": (sim.stage.frame + RadioReactions.AHEAD - 10) / 60.0, "op": op})
		check.call(not RadioReactions.calm(sim), "Respiro: '%s' chegando no roteiro, silêncio" % op)
		sim.stage.events.pop_back()
	sim.stage.events.append({"t": (sim.stage.frame + 20) / 60.0, "op": "wave"})
	sim.stage.events.append({"t": (sim.stage.frame + RadioReactions.AHEAD + 30) / 60.0, "op": "boss"})
	check.call(RadioReactions.calm(sim), "Respiro: onda à frente e chefe além da fala, vale")
	sim.stage.events.clear()
	sim.stage.index = 0
	sim.objectives.enabled = true
	sim.objectives.current = {}
	sim.objectives.schedule = [{"t": (sim.stage.frame + 60) / 60.0, "type": "rescue", "count": 6, "seconds": 12.0}]
	sim.objectives.next = 0
	check.call(not RadioReactions.calm(sim), "Respiro: aviso de objetivo chegando, silêncio")
	clear_ahead(sim)
	for k: int in range(RadioReactions.BREATHER_BULLETS):
		sim.fire_enemy(Vector2(135, 40), 90.0, 10.0, 0, 0.0, 0.0)
	check.call(RadioReactions.calm(sim), "Respiro: até %d balas inimigas" % RadioReactions.BREATHER_BULLETS)
	sim.fire_enemy(Vector2(135, 40), 90.0, 10.0, 0, 0.0, 0.0)
	check.call(not RadioReactions.calm(sim), "Respiro: com mais balas, silêncio")
	sim.enemy_bullets.clear()
	sim.stage.sections.wall_end = 100
	check.call(not RadioReactions.calm(sim), "Respiro: não dentro da Muralha")
	sim.stage.sections.wall_end = -1
	sim.offer_blessings()
	check.call(sim.offer.is_empty() or not RadioReactions.calm(sim), "Respiro: não com a oferta de bênção")
	sim.offer.clear()
	var boss_id: StringName = (sim.tables["bosses"] as Dictionary).keys()[0]
	sim.spawn_boss(boss_id, true)
	check.call(sim.boss.state == SimBoss.State.ENTER and not RadioReactions.calm(sim),
			"Respiro: não com o chefe entrando")
	sim.boss.state = SimBoss.State.FIGHT
	check.call(RadioReactions.calm(sim), "Respiro: chefe já lutando, com poucas balas, vale")
	sim.finished = true
	check.call(not RadioReactions.calm(sim), "Respiro: partida terminada, silêncio")


## Avança a vista: `frames` passos da Sim (de 10 em 10), o rádio correndo junto, e as reações olhando.
static func advance(game: Game, rr: RadioReactions, frames: int) -> void:
	var left := frames
	while left > 0:
		var n := mini(10, left)
		game.sim.frame += n
		game.hud().refresh(game.sim, n / 60.0)
		rr.update()
		left -= n


static func radio_text(game: Game) -> String:
	var panel := game.hud().get("_radio_panel") as Control
	return String((game.hud().get("_radio") as Label).text) if panel.visible else ""


static func reset(rr: RadioReactions) -> void:
	rr.set("_next_at", 0)
	rr.set("_armed", {})


func _triggers(host: Node, check: Callable) -> void:
	var game := await _game(host)
	var rr := reactions_of(game)
	var pl := game.sim.player
	check.call(rr != null and not rr.active, "Rádio que nota: desligado no bot")
	rr.on_event({"type": "wall_clear", "perfect": true, "bonus": 2000})
	check.call(not rr.armed("wall_perfect"), "Rádio que nota: bot não arma gatilho")
	rr.active = true
	var cases: Array = [
		[{"type": "wall_clear", "perfect": true}, "wall_perfect"],
		[{"type": "wall_clear", "perfect": false}, "wall_rough"],
		[{"type": "section_clear", "index": 0, "grade": "S", "score": 10}, "section_s"],
		[{"type": "section_clear", "index": 0, "grade": "SS", "score": 10}, "section_ss"],
		[{"type": "ascend", "pos": pl.pos, "level": 5, "player": 0}, "ascension"],
		[{"type": "orb", "up": true, "level": pl.max_level(), "player": 0}, "weapon_max"],
		[{"type": "power_recapture", "pos": pl.pos, "level": 2, "player": 0}, "comeback"],
		[{"type": "drone_join", "count": SimSquad.MAX, "pos": pl.pos, "player": 0}, "squad_full"],
		[{"type": "sea_state", "state": "Fúria", "prev": "Tempestade"}, "sea_fury"],
		[{"type": "sea_state", "state": 4, "prev": 3}, "sea_fury"],
		[{"type": "power", "id": "falcon_3", "tier": 3, "pos": pl.pos}, "supreme"],
		[{"type": "weather_mastered", "kind": "storm", "points": 100, "pos": pl.pos}, "storm_tamed"],
		[{"type": "boss_dead", "id": "x", "pos": pl.pos, "final": false}, "guardian_down"],
		[{"type": "revive", "pos": pl.pos, "checkpoint": 0}, "revived"],
	]
	for c: Array in cases:
		reset(rr)
		rr.on_event(c[0])
		check.call(rr.armed(String(c[1])), "Gatilho %s: %s" % [c[1], c[0]["type"]])
	var negative: Array = [
		[{"type": "orb", "up": true, "level": pl.max_level() - 1, "player": 0}, "weapon_max"],
		[{"type": "orb", "up": false, "level": pl.max_level(), "player": 0}, "weapon_max"],
		[{"type": "sea_state", "state": "Fúria", "prev": "Fúria"}, "sea_fury"],
		[{"type": "sea_state", "state": "Tempestade", "prev": "Revolto"}, "sea_fury"],
		[{"type": "boss_dead", "id": "x", "pos": pl.pos, "final": true}, "guardian_down"],
		[{"type": "power", "id": "falcon_2", "tier": 2, "pos": pl.pos}, "supreme"],
		# A parceira do co-op (nave 2) sem ala nesta partida: não é a nave deste aparelho.
		[{"type": "ascend", "pos": pl.pos, "level": 5, "player": 1}, "ascension"],
	]
	for c: Array in negative:
		reset(rr)
		rr.on_event(c[0])
		check.call(not rr.armed(String(c[1])), "Gatilho %s não arma: %s" % [c[1], c[0]])
	# Última vida: casco 1 de vários, sem cair; com o casco de volta, o gatilho sai.
	reset(rr)
	pl.max_hull = 3
	pl.hull = 1
	rr.on_event({"type": "player_hit", "pos": pl.pos, "hull": 1, "down": false})
	check.call(rr.armed("last_life"), "Gatilho last_life: casco 1")
	pl.hull = 2
	rr.update()
	check.call(not rr.armed("last_life"), "Gatilho last_life: sai com o casco de volta")
	pl.hull = 3
	reset(rr)
	rr.on_event({"type": "player_hit", "pos": pl.pos, "hull": 2, "down": false})
	check.call(not rr.armed("last_life"), "Gatilho last_life: não com casco 2")
	# Parciais: à frente do Fantasma no trecho III; à frente da parcial guardada nos outros; sem referência, nada.
	rr.split_reference = func(_i: int) -> int: return 100
	rr.has_ghost = true
	reset(rr)
	rr.on_event({"type": "section_clear", "index": 2, "grade": "A", "score": 500})
	check.call(rr.armed("ghost_ahead") and not rr.armed("record_pace"), "Gatilho ghost_ahead: trecho III à frente")
	reset(rr)
	rr.on_event({"type": "section_clear", "index": 1, "grade": "A", "score": 500})
	check.call(rr.armed("record_pace"), "Gatilho record_pace: trecho II à frente")
	reset(rr)
	rr.on_event({"type": "section_clear", "index": 1, "grade": "A", "score": 50})
	check.call(not rr.armed("record_pace"), "Gatilho record_pace: atrás, nada")
	rr.split_reference = func(_i: int) -> int: return -1
	rr.on_event({"type": "section_clear", "index": 2, "grade": "A", "score": 500})
	check.call(not rr.armed("ghost_ahead") and not rr.armed("record_pace"), "Parciais: sem referência, nada")
	# Estado: "Quase lá" (passou de onde caiu), novo recorde de altura, metade limpa, corrente, raspões, abates,
	# resgates e o chefe cedendo.
	reset(rr)
	rr.last_death = 0.1
	rr.best = 0.15
	game.sim.stage.frame = int(float(game.sim.mission["length_s"]) * 60.0 * 0.12)
	rr.update()
	check.call(rr.armed("near_mark") and not rr.armed("new_height"), "Gatilho near_mark: passou do traço \"Quase lá\"")
	game.sim.stage.frame = int(float(game.sim.mission["length_s"]) * 60.0 * 0.55)
	rr.update()
	check.call(rr.armed("new_height") and rr.armed("clean_half"), "Gatilhos new_height e clean_half pela subida")
	game.sim.scoring.chain = Scoring.CHAIN_PER_MULT * Scoring.MAX_MULT
	game.sim.scoring.grazes = RadioReactions.GRAZES
	game.sim.scoring.kills = RadioReactions.KILLS
	game.sim.rescued = RadioReactions.RESCUED
	rr.update()
	check.call(rr.armed("chain_max") and rr.armed("grazes") and rr.armed("kills") and rr.armed("rescued"),
			"Gatilhos de marco: corrente máxima, raspões, abates, resgates")
	game.sim.scoring.chain = 0
	var boss_id: StringName = (game.sim.tables["bosses"] as Dictionary).keys()[0]
	game.sim.spawn_boss(boss_id, false)
	var b := game.sim.boss
	b.state = SimBoss.State.FIGHT
	b.hp = b.max_hp * 0.5
	rr.update()
	check.call(not rr.armed("boss_low"), "Gatilho boss_low: chefe com metade da vida, nada")
	b.hp = b.max_hp * 0.15
	rr.update()
	check.call(rr.armed("boss_low"), "Gatilho boss_low: chefe cedendo")
	game.sim.boss = null
	rr.update()
	check.call(not rr.armed("boss_low"), "Gatilho boss_low: sai sem chefe")
	# Prioridade e vozes por capítulo.
	reset(rr)
	rr.arm("kills")
	rr.arm("last_life")
	rr.arm("section_s")
	check.call(rr.pick() == "react_last_life", "Prioridade: a última vida vem antes de tudo")
	rr.chapter = 1
	check.call(rr.line_for("ascension") == "react_ascension" and rr.line_for("record_pace") == "react_record_pace",
			"Capítulo 1: Maré e Farol (Thalassa e Duarte ainda não falaram na história)")
	rr.chapter = 2
	check.call(rr.line_for("ascension") == "react_ascension_thalassa", "Capítulo 2: Thalassa na Ascensão")
	rr.chapter = 6
	check.call(rr.line_for("record_pace") == "react_record_pace_duarte" and rr.line_for("wall_perfect")
			== "react_wall_perfect_protocol", "Capítulo 6: Duarte nas parciais, o Protocolo na Muralha perfeita")
	rr.chapter = 1
	game.queue_free()
	await host.get_tree().process_frame


## Respiro, intervalo, uma vez por missão, validade e nunca cortar uma fala.
func _timing(host: Node, check: Callable) -> void:
	var game := await _game(host)
	var rr := reactions_of(game)
	var sim := game.sim
	rr.active = true
	reset(rr)
	rr.on_event({"type": "wall_clear", "perfect": true})
	rr.update()
	check.call(radio_text(game).is_empty(), "Respiro: espera %d passos calmos antes de falar" % RadioReactions.HOLD)
	advance(game, rr, RadioReactions.HOLD + 20)
	check.call(radio_text(game) == tr("dialogue.react_wall_perfect") and rr.said == ["react_wall_perfect"],
			"Fala: Muralha perfeita no respiro, na voz do Farol")
	check.call(String((game.hud().get("_radio_name") as Label).text) == tr("speaker.farol"),
			"Fala: com o nome e o retrato de quem fala")
	# Intervalo: um gatilho novo logo depois espera; passa da validade e cai.
	rr.on_event({"type": "ascend", "pos": sim.player.pos, "level": 5, "player": 0})
	advance(game, rr, 300)
	check.call(rr.said.size() == 1 and rr.armed("ascension"), "Intervalo: nada de outra fala logo depois")
	advance(game, rr, RadioReactions.STALE)
	check.call(not rr.armed("ascension") and rr.said.size() == 1, "Validade: o gatilho velho cai sem falar")
	advance(game, rr, RadioReactions.COOLDOWN)
	rr.on_event({"type": "ascend", "pos": sim.player.pos, "level": 5, "player": 0})
	advance(game, rr, RadioReactions.HOLD + 20)
	check.call(rr.said.size() == 2 and rr.said[1] == "react_ascension", "Intervalo: passado o intervalo, fala de novo")
	# Uma vez por missão: a Muralha perfeita de novo não arma.
	reset(rr)
	rr.on_event({"type": "wall_clear", "perfect": true})
	check.call(not rr.armed("wall_perfect"), "Uma vez por missão: a mesma fala não volta")
	# Nunca corta: com outra fala na tela, espera ela sair e o silêncio de depois.
	reset(rr)
	game.hud().show_radio_text("teste", UiTheme.GOLD, 4.0)
	rr.on_event({"type": "power_recapture", "pos": sim.player.pos, "level": 2, "player": 0})
	advance(game, rr, 200)
	check.call(radio_text(game) == "teste", "Rádio: não corta uma fala na tela")
	advance(game, rr, 300)
	check.call(rr.said.has("react_comeback"), "Rádio: fala depois que a outra sai")
	# Balas demais: silêncio até limpar.
	reset(rr)
	game.hud().refresh(sim, 9.0)
	for k: int in range(RadioReactions.BREATHER_BULLETS + 8):
		sim.fire_enemy(Vector2(135, 40), 90.0, 0.0, 0, 0.0, 0.0)
	rr.on_event({"type": "weather_mastered", "kind": "storm", "points": 100, "pos": sim.player.pos})
	advance(game, rr, 300)
	check.call(not rr.said.has("react_storm_tamed"), "Respiro: com o padrão denso, silêncio")
	sim.enemy_bullets.clear()
	advance(game, rr, 100)
	check.call(rr.said.has("react_storm_tamed"), "Respiro: limpou, fala")
	# Muralha chegando no roteiro: a fala não começa (ela ainda estaria na tela no aviso).
	reset(rr)
	game.hud().refresh(sim, 9.0)
	sim.stage.events.append({"t": (sim.stage.frame + 200) / 60.0, "op": "wall_warn"})
	rr.arm("kills")
	advance(game, rr, 300)
	check.call(not rr.said.has("react_kills"), "Respiro: com a Muralha chegando, silêncio")
	sim.stage.events.pop_back()
	advance(game, rr, 100)
	check.call(rr.said.has("react_kills"), "Respiro: sem nada chegando, fala")
	game.queue_free()
	await host.get_tree().process_frame


## A primeira entrada da escolta é a fala do Rádio que nota (se pode sair logo); as seguintes, e a primeira quando o
## rádio está no intervalo, são o "Atlante na escolta!" da 1.41, na hora.
func _squad(host: Node, check: Callable) -> void:
	var game := await _game(host)
	var rr := reactions_of(game)
	rr.active = true
	var pl := game.sim.player
	game.call("_on_event", {"type": "drone_join", "count": 1, "pos": pl.pos, "player": 0})
	check.call(radio_text(game) != tr("hud.squad_join") and rr.armed("first_drone"),
			"Escolta: a primeira entrada fica com o Rádio que nota (sem o \"Atlante na escolta!\")")
	advance(game, rr, RadioReactions.HOLD + 20)
	check.call(radio_text(game) == tr("dialogue.react_first_drone"), "Escolta: a primeira fala no respiro")
	game.hud().refresh(game.sim, 9.0)
	game.call("_on_event", {"type": "drone_join", "count": 1, "pos": pl.pos, "player": 0})
	check.call(radio_text(game) == tr("hud.squad_join") and not rr.armed("first_drone"),
			"Escolta: as próximas entradas voltam ao \"Atlante na escolta!\"")
	game.queue_free()
	await host.get_tree().process_frame
	# No intervalo de outra reação: a cerimônia fala na hora e nada fica armado (a escolta nunca fica muda).
	game = await _game(host)
	rr = reactions_of(game)
	rr.active = true
	rr.set("_next_at", game.sim.frame + 600)
	game.call("_on_event", {"type": "drone_join", "count": 1, "pos": game.sim.player.pos, "player": 0})
	check.call(radio_text(game) == tr("hud.squad_join") and not rr.armed("first_drone"),
			"Escolta: no intervalo, a primeira entrada é o \"Atlante na escolta!\" na hora")
	game.queue_free()
	await host.get_tree().process_frame


## Partida inteira do bot (c1m1: duas Muralhas, mini-chefes e o chefe) com as reações ligadas e um traço "Quase lá"
## logo no começo: ao menos uma fala; em todo passo com uma fala de reação na tela, nenhum chefe entrando, fora da
## Muralha e do aviso dela; e o intervalo entre as falas.
func _bot_play(host: Node, check: Callable) -> void:
	# A partida de verdade, com o roteiro inteiro (sem o clear_ahead do _game).
	var game := GAME.instantiate() as Game
	game.configure(&"c1m1", &"falcon", 7, true)
	game.screen = PORTRAIT
	host.add_child(game)
	await host.get_tree().process_frame
	game.relayout_for(PORTRAIT)
	game.hud().size = PORTRAIT / game.hud_scale()
	game.paused = true
	var sim := game.sim
	var rr := reactions_of(game)
	rr.active = true
	rr.last_death = 0.05
	var bot := BotPilot.new()
	var shown: Array[int] = []
	var ok := true
	var bad := ""
	var warned := false
	var walls := 0
	var bosses := 0
	sim.player.invuln = 1 << 24
	while not sim.finished and sim.frame < 60 * 400:
		sim.step(bot.decide(sim))
		for ev: Dictionary in sim.take_events():
			match StringName(String(ev["type"])):
				&"wall_warn":
					warned = true
					walls += 1
				&"wall_start":
					warned = false
				&"boss_intro":
					bosses += 1
			game.call("_on_event", ev)
		game.hud().refresh(sim, 1.0 / 60.0)
		rr.update()
		if rr.said.size() > shown.size():
			shown.append(sim.frame)
		if not rr.said.is_empty() and radio_text(game) == tr("dialogue." + rr.said[-1]):
			var entering := sim.boss != null and sim.boss.state == SimBoss.State.ENTER
			if entering or warned or sim.stage.sections.wall_end >= 0:
				ok = false
				bad = "%s no passo %d (chefe entrando %s, aviso %s, muralha %s)" % [rr.said[-1], sim.frame, entering,
						warned, sim.stage.sections.wall_end >= 0]
	check.call(walls >= 1 and bosses >= 2, "Bot com o rádio: a partida passou por Muralha e chefes (%d, %d)" % [walls,
			bosses])
	check.call(shown.size() >= 1, "Bot com o rádio: ao menos uma fala (%s)" % ", ".join(rr.said))
	check.call(ok, "Bot com o rádio: nenhuma fala na tela com chefe entrando ou na Muralha %s" % bad)
	var spaced := true
	for i: int in range(1, shown.size()):
		spaced = spaced and shown[i] - shown[i - 1] >= RadioReactions.COOLDOWN
	check.call(spaced, "Bot com o rádio: intervalo de %d s entre falas" % (RadioReactions.COOLDOWN / 60))
	game.queue_free()
	await host.get_tree().process_frame


## HUD de um caso (idiomas do run_hud_case): a fala mais longa do idioma no rádio, inteira na área segura e no campo
## (em retrato) ou no painel ao lado (no PC), sem corte e em até MAX_LINES linhas.
static func check_layout(game: Game, hsafe: Rect2, check: Callable, tag: String, fit: Callable) -> void:
	var hud := game.hud()
	var id := longest(Locale.font)
	hud.show_radio(id)
	settle(hud)
	_check_panel(game, hsafe, check, "%s rádio '%s'" % [tag, id], fit)
	hud.refresh(game.sim, 9.0)


## Encaixe do rádio sem esperar um quadro (o run_hud_case é síncrono): os contêineres arrumam os filhos já com o
## texto novo e o painel toma a altura da fala.
static func settle(hud: GameHud) -> void:
	var panel := hud.get("_radio_panel") as Control
	var label := hud.get("_radio") as Label
	for k: int in range(2):
		panel.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
		# A altura mínima da fala quebrada depende da largura recém-dada: o cache dos contêineres acima é refeito.
		var node: Control = label
		while node != null and node != hud:
			node.update_minimum_size()
			node = node.get_parent() as Control
		hud.call("_place_radio")


static func _check_panel(game: Game, hsafe: Rect2, check: Callable, tag: String, fit: Callable) -> void:
	var hud := game.hud()
	var panel := hud.get("_radio_panel") as Control
	var label := hud.get("_radio") as Label
	label.visible_characters = -1
	panel.modulate.a = 1.0
	var rect := panel.get_global_rect()
	check.call(hsafe.grow(0.5).encloses(rect), "%s: rádio inteiro na área segura (%s em %s)" % [tag, rect, hsafe])
	var field: Rect2 = hud.layout.get("field", Rect2())
	if game.screen.x <= game.screen.y:
		check.call(field.grow(0.5).encloses(rect), "%s: rádio dentro do campo" % tag)
	check.call(label.get_line_count() <= MAX_LINES, "%s: até %d linhas (%d)" % [tag, MAX_LINES, label.get_line_count()])
	var controls: Array[Control] = [label, hud.get("_radio_name") as Label]
	fit.call(controls, hsafe, check, tag)


## Fala mais larga numa linha só com a fonte (a que mais quebra).
static func longest(font: Font) -> String:
	var best := ""
	var width := -1.0
	for entry: Array in RadioReactions.LINES:
		for id: String in entry[1]:
			var w := font.get_string_size(TranslationServer.translate("dialogue." + id), HORIZONTAL_ALIGNMENT_LEFT, -1,
					UiTheme.FONT_SIZE).x
			if w > width:
				width = w
				best = id
	return best


## Todas as falas nos 11 idiomas em cada resolução: até MAX_LINES linhas no rádio; a mais longa de cada idioma
## inteira na área segura (e no campo, em retrato). Uma partida por resolução; o idioma troca o tema do HUD.
func run_layout(host: Node, check: Callable, c: Dictionary, fit: Callable) -> void:
	var view: Vector2 = c["view"]
	var safe := DeviceProfiles.safe_rect(view, c["insets"])
	DeviceProfiles.simulate_insets(c["insets"])
	var game := GAME.instantiate() as Game
	game.configure(&"c1m1", &"falcon", 7, true)
	game.screen = view
	host.add_child(game)
	await host.get_tree().process_frame
	game.relayout_for(view)
	var u := game.hud_scale()
	game.hud().size = view / u
	game.paused = true
	var hsafe := Rect2(safe.position / u, safe.size / u)
	var hud := game.hud()
	var label := hud.get("_radio") as Label
	for lang: String in c["langs"]:
		Locale.set_language(lang, false)
		hud.theme = UiTheme.build(Locale.font)
		# O nome de quem fala é um título com a fonte em negrito própria: segue o idioma como numa partida nova.
		(hud.get("_radio_name") as Label).add_theme_font_override("font", UiTheme.bold_font())
		check.call(label.get_theme_font(&"font") == Locale.font, "Rádio que nota %s: a fala usa a fonte do idioma" % lang)
		var id := longest(Locale.font)
		hud.show_radio(id)
		await host.get_tree().process_frame
		var tag := "Rádio que nota %s [%s]" % [lang, c["label"]]
		_check_panel(game, hsafe, check, "%s '%s'" % [tag, id], fit)
		var worst := 0
		var worst_id := ""
		for entry: Array in RadioReactions.LINES:
			for line: String in entry[1]:
				hud.show_radio(line)
				if label.get_line_count() > worst:
					worst = label.get_line_count()
					worst_id = line
		check.call(worst <= MAX_LINES, "%s: todas as falas em até %d linhas (%d em '%s')" % [tag, MAX_LINES, worst, worst_id])
	game.queue_free()
	await host.get_tree().process_frame
	DeviceProfiles.clear_insets()
	Locale.set_language("pt_BR", false)
