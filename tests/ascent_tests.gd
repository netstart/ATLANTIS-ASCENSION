extends RefCounted
## Profundímetro (1.39, plano .ai/09 Pilar A), regras puras: a régua da Carta da Ascensão (AscensionChart) e os
## traços "Quase lá" por missão e modo (AscentRecord). Chamado por tests/run_tests.gd; o medidor na tela fica em
## tests/ascent_view_tests.gd.


func run_unit(check: Callable) -> void:
	_chart(check)
	_record(check)


func _chart(check: Callable) -> void:
	check.call(AscensionChart.span(&"c1m1") == Vector2(880, 1110), "Carta: a 1-1 vai do nó dela até o da 1-2")
	check.call(AscensionChart.span(&"c3m2") == Vector2(2630, 2880),
			"Carta: com duas rotas à frente vale a da superfície (a primeira da Carta)")
	check.call(AscensionChart.span(&"c9m3") == Vector2(7460, 7710),
			"Carta: a 9-3 não desce pela ponte; termina um passo acima, no sentido da linha")
	check.call(AscensionChart.span(&"c10m1") == Vector2(640, 420), "Carta: a Fossa Hadal desce")
	check.call(AscensionChart.span(&"c10m3") == Vector2(200, 0), "Carta: a 10-3 desce até o fundo, sem passar dele")
	check.call(AscensionChart.span(&"s1") == Vector2(1760, 1760 + AscensionChart.DEFAULT_STEP),
			"Carta: secreta sem seguinte sobe um passo típico")
	for id: StringName in [&"daily:2026-12-19", &"survival", &"boss_rush:0", &"abyss", &""]:
		check.call(AscensionChart.span(id) == Vector2.ZERO and AscensionChart.y_at(id, 0.5) < 0.0,
				"Carta: %s fica fora da régua, sem erro" % id)
	for n: Dictionary in Economy.CAMPAIGN:
		var id := StringName(n["id"])
		var s := AscensionChart.span(id)
		check.call(s.x == float(n["y"]) and s.y >= 0.0 and s.y < AscensionChart.STRATUM * AscensionChart.STRATA,
				"Carta: %s começa no nó dele e termina dentro da Carta" % id)
		var a := AscensionChart.y_at(id, 0.0)
		var b := AscensionChart.y_at(id, 0.5)
		var c := AscensionChart.y_at(id, 1.0)
		check.call(a == s.x and c == s.y and (b - a) * (c - b) >= 0.0, "Carta: %s anda num sentido só" % id)
		check.call(AscensionChart.stratum_key(float(n["y"])) == "map.chapter%d" % int(n["chapter"]),
				"Carta: o nó %s fica no estrato do capítulo dele" % id)
	check.call(AscensionChart.stratum(0.0) == 0 and AscensionChart.stratum(-5.0) == 0
			and AscensionChart.stratum(1e6) == AscensionChart.STRATA - 1, "Carta: estrato preso entre o fundo e o topo")
	check.call(AscensionChart.stratum_key(AscensionChart.STRATUM * 10.5).is_empty(), "Carta: o topo não tem nome")
	check.call(AscensionChart.altitude(880.0) == roundi(880.0 * AscensionChart.ALTITUDE_PER_UNIT),
			"Carta: a altura é o y vezes um fator único")
	check.call(AscensionChart.short_name("Capítulo 4 · Vulcões") == "Vulcões"
			and AscensionChart.short_name("第8章・軌道") == "軌道" and AscensionChart.short_name("Órbita") == "Órbita",
			"Carta: nome curto do estrato (depois do · ou do ・)")


func _record(check: Callable) -> void:
	var p := {}
	var k := AscentRecord.key("c3m2", "")
	check.call(AscentRecord.read(p, k) == {"best": -1.0, "last_death": -1.0}, "Quase lá: perfil novo sem traços")
	AscentRecord.record(p, k, 0.4, false)
	check.call(AscentRecord.read(p, k) == {"best": 0.4, "last_death": 0.4}, "Quase lá: a derrota grava onde caiu")
	AscentRecord.record(p, k, 0.3, false)
	check.call(AscentRecord.read(p, k) == {"best": 0.4, "last_death": 0.3},
			"Quase lá: cair antes move o coral e mantém o melhor")
	AscentRecord.record(p, k, 0.55, false)
	check.call(AscentRecord.read(p, k) == {"best": 0.55, "last_death": 0.55},
			"Quase lá: passar do melhor sobe o dourado")
	AscentRecord.record(p, k, 0.8, true)
	check.call(AscentRecord.read(p, k) == {"best": 1.0, "last_death": -1.0},
			"Quase lá: vencer põe o melhor em 1 e apaga o coral")
	AscentRecord.record(p, k, 0.005, false)
	check.call(float(AscentRecord.read(p, k)["last_death"]) < 0.0 and float(AscentRecord.read(p, k)["best"]) == 1.0,
			"Quase lá: cair no começo não vira traço nem baixa o melhor")
	var tide := AscentRecord.key("c3m2", "second_tide")
	check.call(tide != k and AscentRecord.key("c3m2", "practice") == k,
			"Quase lá: chave por modo (a Prática é a campanha)")
	AscentRecord.record(p, tide, 0.2, false)
	check.call(float(AscentRecord.read(p, tide)["last_death"]) == 0.2 and float(AscentRecord.read(p, k)["best"]) == 1.0,
			"Quase lá: a Segunda Maré guarda à parte")
	check.call(AscentRecord.tracks(Sim.load_mission(&"c1m1")) and AscentRecord.tracks(Modes.survival(7))
			and AscentRecord.tracks(Modes.daily("2026-12-19", 9)), "Quase lá: campanha e modos com ondas têm subida")
	check.call(not AscentRecord.tracks(Modes.abyss(7)) and not AscentRecord.tracks(Modes.boss_only(&"kraken_engine", 0))
			and not AscentRecord.tracks({}), "Quase lá: Abismo, luta de um chefe só e missão vazia não têm traços")
	var before := p.duplicate(true)
	AscentRecord.record(p, "", 0.7, false)
	check.call(p == before, "Quase lá: sem chave (replay, bot, convidada do coop) nada é gravado")
