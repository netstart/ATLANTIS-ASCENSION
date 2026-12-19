extends RefCounted
## Maestria da arma (1.44, plano .ai/09 item K2; WeaponMastery, ResultsMastery, MasteryStrip):
## - regras (run_unit): a curva dos 10 níveis (o "340/500 → nível 4" do plano; o 10 leva horas), a soma no save, a
##   junção das fases de uma corrida, a migração do save v4 -> v5 (com "seen.nodes" da 1.43 intacto), os abates por
##   arma de uma partida do bot (somam o total da Sim) e o determinismo: a mesma missão e semente com a maestria no 1
##   e no 10 dão o mesmo hash da Sim (a maestria só veste o tiro);
## - leitura (run_contrast, chamado por tests/flow_tests.gd): o núcleo da bala do jogador nunca muda, cada cor fica
##   na família da arma e nunca mais perto do matiz de uma bala inimiga que o halo de sempre, e em todo nível, água,
##   paleta e qualidade, halo + rastro deixam cada bala inimiga com contraste igual ou maior que o halo de sempre;
## - tela (run_view): quem conta (nem bot, nem replay), o tiro vestido na partida (halo, rastro, Laser, som), a barra
##   subindo no resultado depois da subida e antes do placar, também na derrota, o pulo com uma tecla e a Oficina;
## - leiaute (run_layout_case): o painel do resultado e a faixa da Oficina em cada caso de tests/device_profiles.gd,
##   em cada idioma e nas duas mãos: textos inteiros, dentro do cartão, sem corte e sem encostar.
## Chamado por tests/integration_tests.gd.

const LayoutTests := preload("res://tests/layout_tests.gd")
const DeviceProfiles := preload("res://tests/device_profiles.gd")
const VIEW := Vector2(305, 678)
## Abates por minuto do bot (c1m1, c2m2, c3m2, c5m1 e c9m2, semente 7, Falcão, Sim da 1.44: 1.033 abates em 19,7 min
## de partida) e a parte do Pulsar, a arma de partida (689 dos 1.033). Dão as horas até o nível 10: ~12 h só de
## Pulsar no ritmo do bot, ~32 h para as quatro armas.
const BOT_KILLS_PER_MIN := 52.5
const PULSAR_SHARE := 0.67


## Resultados de exemplo (os mesmos nas capturas do tests/screens_runner.gd, `--result=mastery-up` e `mastery-max`).
static func sample(kind: String) -> Dictionary:
	var base := {"score": 31_480, "kills": 196, "grazes": 21, "max_chain": 18, "medals": 6, "credits": 60, "seed": 7,
			"mode": "", "mission": "c3m2", "cleared": false, "progress": 0.55, "bosses": 1, "boss_left": -1.0,
			"section_grades": [Grade.A], "stars": [false, false, false, false], "drones": 0,
			"ascent_before": {"best": 0.48, "last_death": 0.41}}
	match kind:
		"mastery-max":
			base.merge({"mission": "c1m1", "cleared": true, "progress": 1.0, "stars": [true, true, false, true],
					"section_grades": [Grade.S, Grade.A, Grade.SS, Grade.B], "bosses": 3,
					"ascent_before": {"best": 1.0, "last_death": -1.0},
					"mastery": [{"weapon": "railgun", "before": WeaponMastery.threshold(10) - 120,
						"after": WeaponMastery.threshold(10) + 64},
						{"weapon": "laser", "before": 2_950, "after": 3_010},
						{"weapon": "plasma", "before": 10, "after": 22},
						{"weapon": "pulsar", "before": 0, "after": 9}]}, true)
		_:
			# Derrota: o Pulsar passa do nível 3 ao 4 (o "340/500 → nível 4" do plano) e o Laser só soma.
			base.merge({"mastery": [{"weapon": "pulsar", "before": WeaponMastery.threshold(3) + 340,
					"after": WeaponMastery.threshold(4) + 36}, {"weapon": "laser", "before": 120, "after": 141}]}, true)
	return base


# --- Regras ---------------------------------------------------------------------------------------


func run_unit(check: Callable) -> void:
	check.call(WeaponMastery.threshold(1) == 0 and WeaponMastery.level_of(0) == 1
			and WeaponMastery.NEEDS.size() == WeaponMastery.MAX_LEVEL - 1, "Maestria: começa no nível 1, dez níveis")
	var ok := true
	for level: int in range(2, WeaponMastery.MAX_LEVEL + 1):
		var at := WeaponMastery.threshold(level)
		ok = ok and WeaponMastery.level_of(at) == level and WeaponMastery.level_of(at - 1) == level - 1
		if level >= 3:
			ok = ok and WeaponMastery.NEEDS[level - 2] > WeaponMastery.NEEDS[level - 3]
	check.call(ok, "Maestria: cada nível pede mais abates que o anterior e a conta bate nas bordas")
	var plan := WeaponMastery.progress(WeaponMastery.threshold(3) + 340)
	check.call(int(plan["level"]) == 3 and int(plan["into"]) == 340 and int(plan["need"]) == 500
			and int(plan["next"]) == 4, "Maestria: o '340/500 → nível 4' do plano")
	var top := WeaponMastery.progress(WeaponMastery.threshold(10) + 5_000)
	check.call(bool(top["max"]) and int(top["level"]) == 10 and is_equal_approx(WeaponMastery.fraction(
			WeaponMastery.threshold(10) + 5_000), 1.0), "Maestria: o 10 é o teto (barra cheia)")
	# O 10 leva horas: no ritmo do bot com o Pulsar (a arma que a nave mais usa), mais de 6 h só nessa arma.
	var hours := WeaponMastery.threshold(10) / (BOT_KILLS_PER_MIN * PULSAR_SHARE) / 60.0
	check.call(hours >= 6.0 and WeaponMastery.threshold(2) <= 190,
			"Maestria: nível 2 numa fase (%d abates) e o 10 em %.1f h de Pulsar no ritmo do bot" % [
			WeaponMastery.threshold(2), hours])
	# Soma no save: arma desconhecida e contagem zero não contam; a de mais abates vem primeiro.
	var p := {"mastery": {"laser": 40}}
	var gains := WeaponMastery.add(p, {"pulsar": 12, "laser": 30, "plasma": 0, "bogus": 99})
	check.call(gains.size() == 2 and gains[0]["weapon"] == "laser" and int(gains[0]["before"]) == 40
			and int(gains[0]["after"]) == 70 and int(p["mastery"]["pulsar"]) == 12 and not p["mastery"].has("bogus")
			and not p["mastery"].has("plasma"), "Maestria: os abates somam na arma certa")
	var empty := {}
	WeaponMastery.add(empty, {"railgun": 3})
	check.call(int(empty["mastery"]["railgun"]) == 3, "Maestria: save sem a chave ganha a chave")
	var run := WeaponMastery.merge(gains, WeaponMastery.add(p, {"pulsar": 50}))
	var pulsar := run.filter(func(g: Dictionary) -> bool: return g["weapon"] == "pulsar")
	check.call(pulsar.size() == 1 and int(pulsar[0]["before"]) == 0 and int(pulsar[0]["after"]) == 62
			and run[0]["weapon"] == "pulsar", "Maestria: a corrida junta as fases (antes da 1ª, depois da última)")
	var levels := WeaponMastery.levels({"mastery": {"pulsar": WeaponMastery.threshold(4)}})
	check.call(int(levels["pulsar"]) == 4 and int(levels["railgun"]) == 1 and levels.size() == 4,
			"Maestria: a carga leva o nível de cada arma")
	# O que cada nível veste: rastro 2/5/8, impacto 3/6/9, cor 4/7/10.
	check.call(WeaponMastery.step(1, &"trail") == 0 and WeaponMastery.step(2, &"trail") == 1
			and WeaponMastery.step(8, &"trail") == 3 and WeaponMastery.step(3, &"impact") == 1
			and WeaponMastery.step(10, &"tint") == 3 and WeaponMastery.reward_at(1) == &"",
			"Maestria: rastro, som e cor em degraus")
	var load := {"mastery": {"pulsar": 6, "laser": 1.0, "railgun": 10}}
	check.call(WeaponMastery.hit_sound(load, &"pulsar") == "power_mastery_hit2"
			and WeaponMastery.hit_sound(load, &"laser") == "hit" and WeaponMastery.hit_sound({}, &"plasma") == "hit"
			and WeaponMastery.hit_volume("hit", -16.0) == -16.0
			and WeaponMastery.hit_volume("power_mastery_hit3", -16.0) < -16.0,
			"Maestria: o som do acerto sobe com o nível (e fica no volume do 'hit')")
	var looks := WeaponMastery.bullet_looks(load)
	check.call(looks.has(&"shot_pulsar") and looks.has(&"shot_back") and looks.has(&"rail")
			and not looks.has(&"plasma_s") and not looks.has(&"shot_wing") and int(looks[&"rail"]["trail"]) == 3
			and looks[&"rail"]["glow"] == WeaponMastery.glow(&"railgun", 10, BulletKinds.PLAYER[
					BulletKinds.player_index(&"rail")]["glow"], WeaponMastery.TRAIL_SHARE[3]),
			"Maestria: só os tiros da arma com nível mudam (asas e escolta, não)")
	_unit_save(check)
	_unit_sim(check)


## Save v4 -> v5 (e as seguintes): "mastery" vazio, "seen.nodes" (v4) intacto, idempotente; valor corrompido vira vazio.
func _unit_save(check: Callable) -> void:
	var old := {"version": 4, "seen": {"ships": ["falcon"], "nodes": ["c1m1", "c1m2"]},
			"stats": {"kills": 1234}}
	var migrated := SaveManager.migrate(old)
	check.call(int(migrated["version"]) == SaveManager.VERSION and SaveManager.VERSION >= 5 and migrated["mastery"] == {}
			and migrated["seen"]["nodes"] == ["c1m1", "c1m2"] and float(migrated["stats"]["kills"]) == 1234.0,
			"Save v5: maestria vazia, os nós vistos da v4 e os abates da carreira intactos")
	migrated["mastery"]["pulsar"] = 77
	var again := SaveManager.migrate(migrated.duplicate(true))
	check.call(int(again["mastery"]["pulsar"]) == 77 and again["seen"]["nodes"] == ["c1m1", "c1m2"],
			"Save v5: migrar de novo não apaga a maestria")
	check.call(SaveManager.migrate({"version": 5, "mastery": 3})["mastery"] == {},
			"Save v5: maestria corrompida volta a vazia")
	check.call(SaveManager.default_profile().has("mastery"), "Save v5: perfil novo já tem a maestria")


## A Sim conta os abates por arma (a soma é o total) e a maestria não muda a partida: hash igual no nível 1 e no 10.
func _unit_sim(check: Callable) -> void:
	var tables := Sim.load_tables()
	var mission := Sim.load_mission(&"c1m1")
	var full := _bot(mission, tables, Sim.default_loadout(&"falcon"), 40_000)
	var r: Dictionary = full["result"]
	var wk: Dictionary = r.get("weapon_kills", {})
	var sum := 0
	for v: Variant in wk.values():
		sum += int(v)
	check.call(int(r["kills"]) > 0 and sum == int(r["kills"]) and wk.keys().all(func(k: Variant) -> bool:
		return k is String and StringName(String(k)) in WeaponMastery.WEAPONS),
			"Maestria: abates por arma no resultado somam o total (%d) %s" % [int(r["kills"]), wk])
	var p := {}
	var gains := WeaponMastery.add(p, wk)
	check.call(not gains.is_empty() and WeaponMastery.level_of(int(gains[0]["after"])) >= 2,
			"Maestria: uma fase do bot leva a arma mais usada ao nível 2 (%s)" % [gains[0] if not gains.is_empty() else {}])
	var low := Sim.default_loadout(&"falcon")
	low["mastery"] = {"pulsar": 1, "laser": 1, "plasma": 1, "railgun": 1}
	var high := Sim.default_loadout(&"falcon")
	high["mastery"] = {"pulsar": 10, "laser": 10, "plasma": 10, "railgun": 10}
	var a := _bot(mission, tables, low, 3_600)
	var b := _bot(mission, tables, high, 3_600)
	check.call(a["hash"] == b["hash"] and a["result"]["score"] == b["result"]["score"]
			and a["result"]["weapon_kills"] == b["result"]["weapon_kills"],
			"Maestria: mesma partida no nível 1 e no 10 (hash %s)" % a["hash"])
	var sim := Sim.new()
	sim.setup(mission, tables, low, 7)
	var bot := BotPilot.new()
	while sim.frame < 600:
		sim.step(bot.decide(sim))
		sim.take_events()
	var before := sim.state_hash()
	sim.scoring.credit(&"railgun")
	sim.scoring.weapon_kills["pulsar"] = 9_999
	check.call(sim.state_hash() == before, "Maestria: o hash da Sim não lê os abates por arma")


static func _bot(mission: Dictionary, tables: Dictionary, load: Dictionary, frames: int) -> Dictionary:
	var sim := Sim.new()
	sim.setup(mission, tables, load, 7)
	var bot := BotPilot.new()
	while not sim.finished and sim.frame < frames:
		sim.step(bot.decide(sim))
		sim.take_events()
	return {"result": sim.result(), "hash": sim.state_hash()}


# --- Leitura --------------------------------------------------------------------------------------


## Chamado por tests/flow_tests.gd com todas as cores da água (FlowTests.waters_all).
func run_contrast(check: Callable, waters: Array[Color]) -> void:
	var bases := {&"pulsar": BulletKinds.PLAYER[0]["glow"], &"laser": EnergyStream.CYAN_HALO,
			&"plasma": BulletKinds.PLAYER[BulletKinds.player_index(&"plasma_s")]["glow"],
			&"railgun": BulletKinds.PLAYER[BulletKinds.player_index(&"rail")]["glow"]}
	# Matiz: na família da arma (até HUE_SPAN graus do halo de sempre) e nunca mais perto de uma bala inimiga que ele.
	for weapon: StringName in WeaponMastery.WEAPONS:
		var base: Color = bases[weapon]
		for c: Color in WeaponMastery.TINTS[weapon]:
			var gap := _hue_gap(c, base)
			var near := _enemy_gap(c)
			check.call(gap <= WeaponMastery.HUE_SPAN and near >= _enemy_gap(base) - 0.5,
					"Leitura: cor de maestria %s %s a %.0f° do halo de sempre e a %.0f° da bala inimiga mais perto (o "
					% [weapon, c.to_html(false), gap, near] + "halo de sempre: %.0f°)" % _enemy_gap(base))
	# O núcleo e o contorno da bala nunca mudam; o rastro é uma parte do alfa do halo, no teto.
	var r := BulletRenderer.new()
	r.halo_alpha = 0.85
	var load := {"mastery": {"pulsar": 10, "laser": 10, "plasma": 10, "railgun": 10}}
	r.setup(BulletKinds.PLAYER, 8, WeaponMastery.bullet_looks(load))
	for kind: StringName in [&"shot_pulsar", &"plasma_l", &"rail"]:
		var look := r.look_of(kind)
		check.call(look[2] == Color(1, 1, 1) and is_equal_approx((look[0] as Color).a, 0.85)
				and float(look[1]) > 0.0 and float(look[1]) <= WeaponMastery.TRAIL_MAX_ALPHA,
				"Leitura: %s no nível 10 com núcleo intacto e rastro fraco (%.2f)" % [kind, float(look[1])])
	r.free()
	# Luz sob as balas inimigas: em todo nível, qualidade e água, a água + o halo da maestria + o rastro (onde ele cruza
	# o halo, junto da bala) nunca fica mais clara que a água + o halo de sempre. O contraste com o miolo só depende da
	# luminância do fundo e tem um só vale: entre a água sozinha (≥ 4,5:1, teste de leitura) e a água com o halo de
	# sempre (o que o jogo já mostra no efeito máximo), ele fica no que o jogo já mostra (min dos dois), em toda paleta.
	for weapon: StringName in WeaponMastery.WEAPONS:
		var base: Color = bases[weapon]
		var worst := -INF
		var at := ""
		for level: int in range(2, WeaponMastery.MAX_LEVEL + 1):
			var share: float = 0.0 if weapon == &"laser" else WeaponMastery.TRAIL_SHARE[WeaponMastery.step(level, &"trail")]
			var g := WeaponMastery.glow(weapon, level, base, share)
			for a: float in ([0.26] if weapon == &"laser" else [0.6, 0.85]):
				for water: Color in waters:
					var before := WeaponMastery.luminance(_add(water, base, a))
					var after := WeaponMastery.luminance(_add(water, g, a * (1.0 + share)))
					if after - before > worst:
						worst = after - before
						at = "nível %d, alfa %.2f, água %s" % [level, a, water.to_html(false)]
		check.call(worst <= 0.0005, "Leitura: maestria de %s nunca clareia a água mais que o halo de sempre (%+.4f, %s)"
				% [weapon, worst, at])
	# E o miolo de cada bala inimiga em cada paleta (usado acima só pelo argumento): a cor de fundo já testada.
	check.call(not _enemy_cores().is_empty(), "Leitura: miolos das balas inimigas lidos")


static func _add(water: Color, light: Color, a: float) -> Color:
	return Color(minf(water.r + light.r * a, 1.0), minf(water.g + light.g * a, 1.0), minf(water.b + light.b * a, 1.0))


static func _contrast(a: Color, b: Color) -> float:
	var la := WeaponMastery.luminance(a)
	var lb := WeaponMastery.luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


## Miolo de cada bala inimiga em cada paleta (o pixel do centro da textura, como no teste de leitura de sempre).
static func _enemy_cores() -> Array[Color]:
	var out: Array[Color] = []
	for k: Dictionary in BulletKinds.ENEMY:
		var tex := SpriteBank.texture(String(k["texture"]))
		if tex == null:
			continue
		var img := tex.get_image()
		var c := img.get_pixel(img.get_width() / 2, img.get_height() / 2)
		for palette: String in ["off"] + BulletRenderer.COLORBLIND.keys():
			out.append(c * (BulletRenderer.COLORBLIND.get(palette, {}) as Dictionary).get(k["id"], Color(1, 1, 1)))
	return out


static func _hue_gap(a: Color, b: Color) -> float:
	return absf(fposmod(a.h * 360.0 - b.h * 360.0 + 180.0, 360.0) - 180.0)


## Distância em graus do matiz até o halo de bala inimiga mais perto.
static func _enemy_gap(c: Color) -> float:
	var out := INF
	for k: Dictionary in BulletKinds.ENEMY:
		out = minf(out, _hue_gap(c, k["glow"]))
	return out


# --- Tela ----------------------------------------------------------------------------------------


func run_view(host: Node, check: Callable) -> void:
	SaveManager.reset_profile()
	var app := App.new()
	host.add_child(app)
	await host.get_tree().process_frame
	LayoutTests.fit(app, VIEW)
	# Quem conta: o bot não soma; a partida de verdade soma no save (antes da tela de resultado).
	app.play(&"c1m1", true, 7)
	check.call(not bool(app.get("_mastery_on")), "Maestria: a partida do bot não conta")
	app.call("_add_mastery", {"weapon_kills": {"pulsar": 500}})
	check.call(WeaponMastery.xp(SaveManager.data, &"pulsar") == 0, "Maestria: abates do bot não vão para o save")
	app.game.queue_free()
	app.game = null
	await host.get_tree().process_frame
	var load := Economy.loadout(SaveManager.data)
	load["mastery"] = {"pulsar": 10, "laser": 8, "plasma": 1, "railgun": 4}
	app.play_mission(Sim.load_mission(&"c1m1"), false, 7, load)
	check.call(bool(app.get("_mastery_on")), "Maestria: a partida de verdade conta")
	await LayoutTests.settle(host)
	# O tiro vestido na partida: halo e rastro do Pulsar no 10, o Laser com o halo do 8, o som do acerto.
	var world := _find_world(app.game)
	var bullets := world.get("_player_bullets") as BulletRenderer if world != null else null
	var look := bullets.look_of(&"shot_pulsar") if bullets != null else []
	check.call(not look.is_empty() and Color(look[0] as Color, 1.0) == WeaponMastery.glow(&"pulsar", 10,
			BulletKinds.PLAYER[0]["glow"], WeaponMastery.TRAIL_SHARE[3])
			and float(look[1]) > 0.0 and bullets.look_of(&"plasma_s")[1] == 0.0,
			"Maestria: na partida o tiro do Pulsar 10 tem a cor de mestre e rastro; o Plasma 1, não")
	var enemy := world.get("_enemy_bullets") as BulletRenderer if world != null else null
	check.call(bullets != null and enemy != null and enemy.get_index() > bullets.get_index(),
			"Leitura: as balas inimigas são desenhadas por cima do tiro (e do rastro) do jogador")
	var stream := world.get("stream") as EnergyStream if world != null else null
	check.call(stream != null and stream.halo_cyan == WeaponMastery.glow(&"laser", 8, EnergyStream.CYAN_HALO, 0.0)
			and stream.flow_gain > 1.0, "Maestria: o Laser no 8 com o halo da 2ª cor e a energia mais rápida")
	for tier: int in [1, 2, 3]:
		check.call(AudioManager.variants("power_mastery_hit%d" % tier).size() == 3,
				"Maestria: três variantes do acerto no degrau %d" % tier)
	check.call(not AudioManager.variants("power_mastery_up").is_empty(), "Maestria: tom de nível no resultado")
	check.call(AudioManager.variants("hit").size() == 5, "Maestria: o 'hit' de sempre segue com 5 variantes")
	app.call("_add_mastery", {"weapon_kills": {"pulsar": 160, "laser": 3}})
	check.call(WeaponMastery.xp(SaveManager.data, &"pulsar") == 160 and WeaponMastery.xp(SaveManager.data, &"laser") == 3
			and (app.get("_mastery_gains") as Array).size() == 2, "Maestria: a partida soma no save e guarda o ganho")
	app.game.queue_free()
	app.game = null
	var cleared: Array[Dictionary] = []
	app.set("_mastery_gains", cleared)
	# A partida foi largada aqui sem passar pelo fim (App._on_mission_finished): os menus voltam à vista.
	(app.get("_layer") as CanvasLayer).visible = true
	await host.get_tree().process_frame
	await _real_flow(host, check, app)
	await _results_view(host, check, app)
	await _hangar_view(host, check, app)
	app.queue_free()
	await host.get_tree().process_frame
	SaveManager.reset_profile()


## O caminho de verdade até o resultado (App._on_mission_finished -> record_result -> tela): na campanha
## (Economy.apply_result e a Arca) e numa corrida do Arcade de duas fases (Modes.apply_result), com os ganhos somados.
func _real_flow(host: Node, check: Callable, app: App) -> void:
	SaveManager.reset_profile()
	app.play(&"c1m1", false, 7)
	await host.get_tree().process_frame
	var result := app.game.sim.result()
	result["weapon_kills"] = {"pulsar": 40}
	result["cleared"] = true
	app.call("_on_mission_finished", result)
	await LayoutTests.settle(host)
	var gains: Array = app.last_result.get("mastery", [])
	var panel := app.screen(&"results").find_child("Mastery", true, false) as ResultsMastery
	check.call(gains.size() == 1 and int(gains[0]["after"]) == 40 and panel != null and panel.visible
			and WeaponMastery.xp(SaveManager.data, &"pulsar") == 40,
			"Maestria: na campanha o ganho chega à tela de resultado (%s)" % [gains])
	app.start_mode(&"arcade")
	await host.get_tree().process_frame
	result = app.game.sim.result()
	result["weapon_kills"] = {"plasma": 30}
	result["cleared"] = true
	app.call("_on_mission_finished", result)
	await host.get_tree().process_frame
	check.call(app.game != null, "Maestria: o Arcade segue para a 2ª fase")
	if app.game == null:
		return
	result = app.game.sim.result()
	result["weapon_kills"] = {"plasma": 20, "pulsar": 5}
	result["cleared"] = false
	app.call("_on_mission_finished", result)
	await LayoutTests.settle(host)
	gains = app.last_result.get("mastery", [])
	var plasma := gains.filter(func(g: Dictionary) -> bool: return g["weapon"] == "plasma")
	check.call(gains.size() == 2 and plasma.size() == 1 and int(plasma[0]["before"]) == 0
			and int(plasma[0]["after"]) == 50 and panel.visible,
			"Maestria: no Arcade a corrida junta as duas fases no resultado (%s)" % [gains])
	app.run_mode = &""
	SaveManager.reset_profile()
	app.go(&"map")
	await LayoutTests.settle(host)


static func _find_world(node: Node) -> Node:
	for n: Node in node.find_children("*", "Node2D", true, false):
		if n is WorldView:
			return n
	return null


func _results_view(host: Node, check: Callable, app: App) -> void:
	var reduce: Variant = Settings.get_value("reduce_motion")
	Settings.set_value("reduce_motion", false)
	app.last_result = sample("mastery-up")
	app.go(&"results")
	await LayoutTests.settle(host)
	var screen := app.screen(&"results")
	var panel := screen.find_child("Mastery", true, false) as ResultsMastery
	var climb := screen.find_child("Climb", true, false) as ResultsClimb
	var score := screen.get("_score") as Label
	check.call(panel != null and panel.visible and climb.visible and climb.get_index() < panel.get_index()
			and panel.get_index() < score.get_index(), "Maestria: na derrota, o painel abaixo da subida e antes do placar")
	check.call(panel.rows.size() == 2 and panel.rows[0]["weapon"] == "pulsar" and int(panel.rows[0]["to"]) == 4
			and panel.rows[0]["reward"] == &"tint" and panel.rows[1]["reward"] == &"",
			"Maestria: o Pulsar sobe ao nível 4 (cor nova) e o Laser só soma")
	var frames := 0
	while not panel.playing() and frames < 6 * 60:
		await host.get_tree().process_frame
		frames += 1
	check.call(panel.playing() and not climb.playing(), "Maestria: a barra sobe depois da subida")
	var first := panel.shown_xp()[0]
	var row0: Dictionary = panel.rows[0]
	check.call(first < int(row0["after"]), "Maestria: a barra começa abaixo do fim (%d)" % first)
	while panel.playing() and frames < 10 * 60:
		await host.get_tree().process_frame
		frames += 1
	var labels := panel.labels()
	check.call(panel.shown_xp()[0] == int(row0["after"]) and labels[1].text == tr("mastery.level_short") % 4
			and labels[3].text.contains(tr("mastery.level_up") % 4), "Maestria: a barra chega e o selo diz nível 4")
	check.call(labels[2].text == ResultsMastery.progress_text(int(row0["after"])),
			"Maestria: '%s'" % labels[2].text)
	# Uma tecla no meio da barra pula para o estado final.
	app.go(&"map")
	await LayoutTests.settle(host)
	app.last_result = sample("mastery-max")
	app.go(&"results")
	frames = 0
	while not panel.playing() and frames < 6 * 60:
		await host.get_tree().process_frame
		frames += 1
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_SPACE
	screen.call("_input", key)
	check.call(not panel.playing() and panel.shown_xp()[0] == int(panel.rows[0]["after"])
			and is_equal_approx(panel.labels()[3].modulate.a, 1.0),
			"Maestria: uma tecla pula a barra para o fim (%s)" % [panel.shown_xp()])
	check.call(panel.labels()[2].text == tr("mastery.max") % Locale.format_number(int(panel.rows[0]["after"]))
			and panel.labels()[3].text.contains(tr("mastery.reward_master")),
			"Maestria: o 10 é 'Mestre' com a cor de mestre ('%s' / '%s')" % [panel.labels()[2].text, panel.labels()[3].text])
	# Sem ganho (replay, bot, resultado antigo): sem painel.
	app.go(&"map")
	await LayoutTests.settle(host)
	var none := sample("mastery-up")
	none.erase("mastery")
	app.last_result = none
	app.go(&"results")
	await LayoutTests.settle(host)
	check.call(not panel.visible, "Maestria: sem ganho, sem painel")
	Settings.set_value("reduce_motion", reduce)
	app.go(&"map")
	await LayoutTests.settle(host)


func _hangar_view(host: Node, check: Callable, app: App) -> void:
	SaveManager.data["mastery"] = {"pulsar": WeaponMastery.threshold(4) + 340, "railgun": WeaponMastery.threshold(10)}
	app.go(&"hangar")
	await LayoutTests.settle(host)
	var hangar := app.screen(&"hangar")
	check.call(hangar.find_child("Mastery", true, false) == null, "Maestria: a faixa só na aba Armas")
	(hangar.find_child("Tab_weapons", true, false) as Button).pressed.emit()
	await LayoutTests.settle(host)
	var strip := hangar.find_child("Mastery", true, false) as MasteryStrip
	check.call(strip != null and strip.find_children("Weapon_*", "", true, false).size() == 4,
			"Maestria: a aba Armas mostra as quatro armas principais")
	if strip == null:
		return
	var pulsar := strip.find_child("Weapon_pulsar", true, false)
	check.call((pulsar.find_child("Level", true, false) as Label).text == tr("mastery.level_short") % 4
			and (pulsar.find_child("Progress", true, false) as Label).text == ResultsMastery.progress_text(
			WeaponMastery.threshold(4) + 340), "Maestria: Pulsar nível 4 com a barra do nível")
	var rail := strip.find_child("Weapon_railgun", true, false)
	check.call((rail.find_child("Progress", true, false) as Label).text.begins_with(tr("mastery.max").split("%")[0]),
			"Maestria: Railgun no 10 diz 'Mestre'")
	(hangar.find_child("Tab_ship", true, false) as Button).pressed.emit()
	await LayoutTests.settle(host)


# --- Leiaute -------------------------------------------------------------------------------------


## Um caso de tests/device_profiles.gd: cada idioma, as duas variantes e as duas mãos; e a faixa da Oficina.
func run_layout_case(host: Node, check: Callable, c: Dictionary) -> void:
	var view: Vector2 = c["view"]
	var safe := DeviceProfiles.safe_rect(view, c["insets"])
	DeviceProfiles.simulate_insets(c["insets"])
	var hand: Variant = Settings.get_value("handedness")
	SaveManager.reset_profile()
	SaveManager.data["mastery"] = {"pulsar": WeaponMastery.threshold(4) + 340, "laser": 2_950,
			"railgun": WeaponMastery.threshold(10) + 64}
	for lang: String in c["langs"]:
		Locale.set_language(lang, false)
		var app := App.new()
		host.add_child(app)
		await host.get_tree().process_frame
		LayoutTests.fit(app, view)
		for kind: String in ["mastery-up", "mastery-max"]:
			for side: String in ["right", "left"]:
				Settings.set_value("handedness", side)
				app.last_result = sample(kind)
				app.go(&"results")
				await LayoutTests.settle(host)
				var screen := app.screen(&"results")
				screen.call("_finish_reveal")
				await host.get_tree().process_frame
				var tag := "Layout maestria %s %s %s [%s]" % [kind, side, lang, c["label"]]
				_check_panel(screen, safe, check, tag)
				LayoutTests.check_screen(screen, safe, check, tag, app.shell())
		app.go(&"hangar")
		await LayoutTests.settle(host)
		var hangar := app.screen(&"hangar")
		(hangar.find_child("Tab_weapons", true, false) as Button).pressed.emit()
		await LayoutTests.settle(host)
		_check_strip(hangar, check, "Layout maestria Oficina %s [%s]" % [lang, c["label"]])
		app.queue_free()
		await host.get_tree().process_frame
	Settings.set_value("handedness", hand)
	SaveManager.reset_profile()
	DeviceProfiles.clear_insets()
	Locale.set_language("pt_BR", false)
	LayoutTests.finish()


## O cartão do resultado rola: o painel começa à vista (o título e a primeira barra sem rolar) e, dentro dele, cada
## texto fica inteiro na largura do cartão, sem corte e sem encostar em outro.
static func _check_panel(screen: Screen, safe: Rect2, check: Callable, tag: String) -> void:
	var panel := screen.find_child("Mastery", true, false) as ResultsMastery
	check.call(panel != null and panel.visible, "%s: painel da maestria à vista" % tag)
	if panel == null or not panel.visible:
		return
	var scroll := (screen.get("_scroll") as ScrollContainer).get_global_rect().grow(0.5)
	var box := panel.get_global_rect()
	var bars := panel.find_children("Bar", "Control", true, false)
	var first := (bars[0] as Control).get_global_rect() if not bars.is_empty() else Rect2()
	check.call(box.position.x >= scroll.position.x and box.end.x <= scroll.end.x and scroll.encloses(first)
			and safe.grow(0.5).encloses(first), "%s: painel na largura do cartão e a 1ª barra à vista (%s)" % [tag, box])
	check.call(panel.rows.size() <= ResultsMastery.MAX_ROWS, "%s: até %d armas" % [tag, ResultsMastery.MAX_ROWS])
	for bar: Node in bars:
		var r := (bar as Control).get_global_rect()
		check.call(r.size.x >= 40.0 and box.grow(0.5).encloses(r), "%s: barra inteira no painel (%s)" % [tag, r])
	var rects: Array[Rect2] = []
	for label: Label in panel.labels():
		var r := label.get_global_rect()
		var need := label.get_minimum_size()
		check.call(box.grow(0.5).encloses(r) and r.position.x >= safe.position.x - 0.5 and r.end.x <= safe.end.x + 0.5
				and need.x <= r.size.x + 0.5 and need.y <= r.size.y + 0.5,
				"%s: '%s' inteiro no painel (%s > %s)" % [tag, label.text, need, r.size])
		for other: Rect2 in rects:
			check.call(not other.intersects(r), "%s: '%s' não encosta em outro texto" % [tag, label.text])
		rects.append(r)


## A faixa rola com a aba (pode ficar abaixo da dobra): confere dentro dela, sem corte e sem encostar.
static func _check_strip(hangar: Screen, check: Callable, tag: String) -> void:
	var strip := hangar.find_child("Mastery", true, false) as MasteryStrip
	check.call(strip != null and strip.visible, "%s: faixa à vista" % tag)
	if strip == null:
		return
	var box := strip.get_global_rect()
	var scroll := hangar.get("_scroll") as ScrollContainer
	check.call(box.size.x <= scroll.get_global_rect().size.x + 0.5, "%s: faixa na largura da aba (%s)" % [tag, box])
	var rects: Array[Rect2] = []
	for label: Label in strip.labels():
		var r := label.get_global_rect()
		var need := label.get_minimum_size()
		check.call(box.grow(0.5).encloses(r) and need.x <= r.size.x + 0.5 and need.y <= r.size.y + 0.5,
				"%s: '%s' inteiro na faixa (%s > %s)" % [tag, label.text, need, r.size])
		for other: Rect2 in rects:
			check.call(not other.intersects(r), "%s: '%s' não encosta em outro texto" % [tag, label.text])
		rects.append(r)
