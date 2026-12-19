extends RefCounted
## Corrente Dourada na vista (1.44; plano .ai/09 item P; GoldenCurrentFx, GoldenView, HudSections, MusicDirector):
## - sons e textos: os cinco sons sintetizados abrem e são curtos; título, dica, contagem, contador e o oricalco nos
##   11 idiomas, sem chave crua nem marcador sobrando; as duas falas do rádio existem em data/dialogue.json;
## - partida: o GoldenView logo acima dos itens no WorldView, escondido fora da corrente; o evento golden_start abre a
##   faixa dourada e o contador; o abate do peixe não toca a explosão comum (consumes_kill); golden_end perfeito
##   arma a fala do rádio; o desenho acontece com peixes e medalha no campo, nas qualidades e em "reduzir flashes";
## - música: a variação clara (MusicDirector.golden_mix) e o sino de cada peixe subindo na escala da trilha.
## O encaixe da faixa e do contador em todas as resoluções, idiomas e mãos fica em tests/section_view_tests.gd
## check_layout. Chamado por tests/integration_tests.gd.

const SectionViewTests := preload("res://tests/section_view_tests.gd")
const SOUNDS: Array[String] = ["fx_golden_start", "fx_golden_hit", "fx_golden_perfect", "fx_golden_end",
		"fx_golden_shimmer"]
const KEYS: Array[String] = ["hud.golden_start", "hud.golden_hint", "hud.golden_perfect", "enemy.golden_fish"]


func run_view(host: Node, check: Callable) -> void:
	_texts(check)
	_music(check)
	await _game(host, check)


func _texts(check: Callable) -> void:
	for id: String in SOUNDS:
		var stream := load(AudioManager.SFX_DIR + id + ".ogg") as AudioStream
		check.call(stream != null and stream.get_length() <= 1.6, "Corrente Dourada: som %s curto" % id)
	for lang: String in TranslationServer.get_loaded_locales():
		TranslationServer.set_locale(lang)
		for key: String in KEYS:
			var text := TranslationServer.translate(key)
			check.call(text != key and not text.contains("%"), "Corrente Dourada [%s]: %s" % [lang, key])
		var count := TranslationServer.translate("hud.golden_count") % [18, 25]
		var live := TranslationServer.translate("hud.golden_counter") % [18, 25]
		var ori := TranslationServer.translate("hud.golden_orichalcum") % 2
		check.call(count.contains("18") and count.contains("25") and live.contains("18") and ori.contains("2"),
				"Corrente Dourada [%s]: contagem \"%s\", contador \"%s\", \"%s\"" % [lang, count, live, ori])
	TranslationServer.set_locale("pt_BR")
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue.json"))
	var ids := rows.map(func(r: Dictionary) -> String: return String(r.get("id", "")))
	for entry: Array in RadioReactions.LINES:
		if entry[0] == "golden_perfect":
			for id: String in entry[1]:
				check.call(ids.has(id), "Corrente Dourada: fala %s no data/dialogue.json" % id)


func _music(check: Callable) -> void:
	for index: int in range(-1, 4):
		var base := MusicTheory.section_mix(index, 0.0)
		var m := MusicDirector.golden_mix(base)
		check.call(is_equal_approx(float(m["cutoff"]), MusicTheory.OPEN_HZ) and bool(m["perc"]) and bool(m["golden"])
				and float(m["shelf"]) >= MusicDirector.GOLDEN_SHELF and float(m["shelf"]) > MusicTheory.VIRADA_SHELF
				and float(m["db"]) >= 0.0, "Corrente Dourada: variação clara da trilha sobre o trecho %d" % index)
		check.call(not base.has("golden"), "Corrente Dourada: a mistura do trecho %d fica como era" % index)
	for track: Dictionary in [{"key": "D", "mode": "minor"}, {"key": "A", "mode": "major"}, {}]:
		var rising := true
		for hit: int in range(2, GoldenCurrentFx.HIT_DEGREES + 1):
			rising = rising and GoldenCurrentFx.hit_pitch(hit, track) > GoldenCurrentFx.hit_pitch(hit - 1, track)
		var low := GoldenCurrentFx.hit_pitch(1, track)
		check.call(rising and is_equal_approx(GoldenCurrentFx.hit_pitch(GoldenCurrentFx.HIT_DEGREES + 1, track), low)
				and low >= 0.45 and GoldenCurrentFx.hit_pitch(GoldenCurrentFx.HIT_DEGREES, track) <= 2.0,
				"Corrente Dourada: o sino do peixe sobe na escala %s e recomeça" % str(track))


func _game(host: Node, check: Callable) -> void:
	var game := await SectionViewTests.new()._game(host)
	var world := game.get("_world") as WorldView
	var fx := game.get("_golden") as GoldenCurrentFx
	var view := fx.view
	var items := world.get("_items") as Node
	check.call(view != null and view.get_parent() == world and view.get_index() == items.get_index() + 1,
			"Corrente Dourada: o desenho logo acima dos itens no campo")
	fx.update(0.016)
	check.call(not view.visible and not game.hud().sections().count_label().visible,
			"Corrente Dourada: fora da corrente nada aparece")
	# Abre a corrente de verdade na Sim (trecho II limpo) e manda o evento ao Game como a partida faz.
	var sim := game.sim
	var golden := sim.stage.golden
	sim.stage.sections.index = 1
	sim.stage.sections.set("_hull_at", sim.scoring.hull_lost)
	golden.on_event(sim, {"duration": 6.0, "bpm": 120.0, "grid": true, "pattern": "whirl"})
	for ev: Dictionary in sim.take_events():
		SectionViewTests._event(game, ev)
	check.call(golden.active() and golden.total > 0, "Corrente Dourada: a corrente abre na partida")
	for i: int in range(40):
		golden.step(sim)
		sim.stage.frame += 1
		for e: SimEnemy in sim.enemies:
			e.step(sim)
	fx.update(0.016)
	game.hud().refresh(sim, 0.016)
	var s := game.hud().sections()
	check.call(s.count_label().visible and s.count_label().text.contains(str(golden.total)),
			"Corrente Dourada: o contador do cardume à vista (%s)" % s.count_label().text)
	check.call(view.visible and sim.enemies.any(func(e: SimEnemy) -> bool: return e.golden),
			"Corrente Dourada: o cardume no campo e o desenho ligado")
	check.call(GoldenCurrentFx.consumes_kill({"type": &"kill", "id": &"golden_fish"})
			and not GoldenCurrentFx.consumes_kill({"type": &"kill", "id": &"skiff"}),
			"Corrente Dourada: só o abate do peixe troca a explosão pelo sino")
	for flashes: bool in [false, true]:
		view.reduce_flashes = flashes
		view.on_event({"type": &"golden_hit", "pos": Vector2(100, 200), "hit": 1, "total": golden.total})
		view.tick(0.1)
		await host.get_tree().process_frame
	sim.pickups.append({"kind": &"golden_medal", "pos": Vector2(135, 200), "vel": Vector2(0, 46), "frames": 0})
	check.call(view.has_medal(), "Corrente Dourada: a medalha grande desenhada pelo GoldenView")
	# Fim perfeito: a faixa "CORRENTE PERFEITA" e a fala do rádio armada.
	var radio := game.get("_radio_react") as RadioReactions
	var end := {"type": &"golden_end", "hit": golden.total, "total": golden.total, "perfect": true, "bonus": 11000,
			"orichalcum": 2}
	radio.active = true
	SectionViewTests._event(game, end)
	game.hud().refresh(sim, 2.0)
	var titles := s.visible_labels().map(func(l: Label) -> String: return l.text)
	check.call(titles.has(TranslationServer.translate("hud.golden_perfect").to_upper())
			or titles.has(TranslationServer.translate("hud.golden_perfect")),
			"Corrente Dourada: a faixa CORRENTE PERFEITA (%s)" % str(titles))
	check.call(radio.pick() in ["react_golden_perfect", "react_golden_perfect_thalassa"],
			"Corrente Dourada: a perfeita arma a fala do rádio (%s)" % radio.pick())
	sim.pickups.clear()
	game.queue_free()
	await host.get_tree().process_frame
