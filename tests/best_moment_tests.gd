extends RefCounted
## Melhor momento no resultado (1.45, plano .ai/09 item T; MomentPicker, MomentRecorder, MomentClip, MomentCard):
## - regras (run_unit, sem autoloads): a escolha do feito em fluxos sintéticos de eventos (golpe final, corrente,
##   raspões em série, muralha e Corrente Dourada perfeitas, empate, nada notável, eventos desconhecidos); o anel e o
##   clipe dentro dos tetos com 1.000 balas; a janela do clipe em volta do auge (PRE antes, POST depois, cortada no fim
##   da partida); o hash da Sim igual com e sem o gravador;
## A tela e o leiaute ficam em tests/best_moment_view_tests.gd. Chamado por tests/run_tests.gd.


# --- Regras ---------------------------------------------------------------------------------------


func run_unit(check: Callable) -> void:
	_unit_picker(check)
	_unit_window(check)
	_unit_bounds(check)
	_unit_hash(check)


func _unit_picker(check: Callable) -> void:
	var final := MomentPicker.pick([{"type": "boss_dead", "final": true, "frame": 900}], 1, 2)
	check.call(final.get("kind") == &"final_blow" and int(final["peak"]) == 900
			and is_equal_approx(float(final["score"]), MomentPicker.FINAL_BLOW),
			"Melhor momento: golpe final no chefe final, auge no passo do evento")
	var flawless := MomentPicker.pick([{"type": "boss_dead", "final": true, "frame": 900}], 0, 3)
	var close := MomentPicker.pick([{"type": "boss_dead", "final": true, "frame": 900}], 2, 1)
	check.call(bool(flawless["flags"]["flawless"]) and float(flawless["score"]) > float(close["score"])
			and bool(close["flags"]["close_call"]) and float(close["score"]) > float(final["score"]),
			"Melhor momento: sem dano vale mais que por um fio, que vale mais que o golpe comum")
	# Corrente: o auge é o último abate que fez a maior corrente crescer (não o passo em que ela quebrou).
	var stream: Array = []
	for k: int in range(1, 49):
		stream.append({"type": "chain", "frame": 100 + k * 10, "value": k})
	stream.append({"type": "chain", "frame": 700, "value": 0})
	stream.append({"type": "chain", "frame": 900, "value": 20})
	var chain := MomentPicker.pick(stream)
	check.call(chain.get("kind") == &"chain" and int(chain["value"]) == 48 and int(chain["peak"]) == 580
			and is_equal_approx(float(chain["score"]), 48 * MomentPicker.PER_CHAIN),
			"Melhor momento: maior corrente x48 com o auge no último abate dela (%s)" % chain)
	check.call(MomentPicker.pick([{"type": "chain", "frame": 50, "value": MomentPicker.CHAIN_MIN - 1}]).is_empty(),
			"Melhor momento: corrente curta não é notável")
	# Corrente x48 (120) vence o golpe final comum (100); o golpe sem dano (140) vence a corrente.
	var mixed := stream.duplicate()
	mixed.append({"type": "boss_dead", "final": true, "frame": 1500})
	check.call(MomentPicker.pick(mixed, 1, 2).get("kind") == &"chain"
			and MomentPicker.pick(mixed, 0, 3).get("kind") == &"final_blow",
			"Melhor momento: a nota compara corrente e golpe final")
	# Raspões em série: até GRAZE_GAP passos entre um e outro; a série mede do primeiro ao último.
	var grazes: Array = []
	for k: int in range(0, 40):
		grazes.append({"type": "graze", "frame": 1000 + k * 5})
	grazes.append({"type": "graze", "frame": 1000 + 39 * 5 + MomentPicker.GRAZE_GAP + 1})
	var graze := MomentPicker.pick(grazes)
	check.call(graze.get("kind") == &"graze" and int(graze["value"]) == 39 * 5 and int(graze["peak"]) == 1195
			and int(graze["flags"]["count"]) == 40, "Melhor momento: raspão de 3,2 s, auge no último raspão (%s)" % graze)
	var broken := grazes.slice(0, 20)
	broken.insert(10, {"type": "player_hit", "frame": 1048})
	check.call(MomentPicker.pick(broken).is_empty(), "Melhor momento: o dano quebra a série de raspões")
	var wall := MomentPicker.pick([{"type": "wall_clear", "perfect": false, "frame": 10},
			{"type": "wall_clear", "perfect": true, "frame": 400}])
	var golden := MomentPicker.pick([{"type": "wall_clear", "perfect": true, "frame": 400},
			{"type": "golden_hit", "frame": 610}, {"type": "golden_hit", "frame": 700},
			{"type": "golden_end", "perfect": true, "frame": 800}])
	check.call(wall.get("kind") == &"wall" and int(wall["peak"]) == 400 and golden.get("kind") == &"golden",
			"Melhor momento: muralha perfeita e Corrente Dourada perfeita (a imperfeita não conta)")
	check.call(int(golden["peak"]) == 700, "Melhor momento: o auge da Corrente Dourada é o último peixe acertado")
	var tie := MomentPicker.pick([{"type": "wall_clear", "perfect": true, "frame": 100},
			{"type": "wall_clear", "perfect": true, "frame": 600}])
	check.call(int(tie["peak"]) == 100, "Melhor momento: no empate fica o mais antigo")
	check.call(MomentPicker.pick([{"type": "kill", "frame": 5}, {"type": "fork_chosen", "branch": "deep", "frame": 9},
			{"type": "boss_dead", "final": false, "frame": 30}]).get("kind") == &"boss"
			and MomentPicker.pick([{"type": "kill", "frame": 5}, {"type": "pearl", "frame": 6}]).is_empty(),
			"Melhor momento: chefe intermediário vale um clipe; eventos comuns e desconhecidos, nada")


## A janela do clipe: PRE passos antes do auge a POST depois, num retrato a cada STEP; cortada no fim da partida.
func _unit_window(check: Callable) -> void:
	var sim := sim_of(&"c1m1", 7)
	var rec := MomentRecorder.new()
	rec.setup(sim)
	var bot := BotPilot.new()
	var peak := 400
	while sim.frame < peak + MomentRecorder.POST + 6:
		sim.step(bot.decide(sim))
		rec.sample(sim)
		for ev: Dictionary in sim.take_events():
			rec.on_event(ev, sim)
		if sim.frame == peak + 3:
			# O evento chega alguns passos depois (lido no quadro): o auge é o "frame" dele.
			rec.on_event({"type": "wall_clear", "perfect": true, "frame": peak}, sim)
	var clip := rec.best
	check.call(clip != null and clip.kind == &"wall" and clip.peak == peak,
			"Melhor momento: o feito fecha o clipe POST passos depois do auge")
	if clip == null:
		return
	var step := MomentRecorder.STEP
	check.call(clip.start_frame() >= peak - MomentRecorder.PRE and clip.start_frame() < peak - MomentRecorder.PRE + step
			and clip.end_frame() <= peak + MomentRecorder.POST and clip.end_frame() > peak + MomentRecorder.POST - step,
			"Melhor momento: janela de %d a %d em volta do auge %d" % [clip.start_frame(), clip.end_frame(), peak])
	check.call(clip.snaps.size() == (MomentRecorder.PRE + MomentRecorder.POST) / step + 1
			and absi(clip.snaps[clip.peak_index()].frame - peak) < step,
			"Melhor momento: um retrato a cada %d passos (%d) e o auge dentro" % [step, clip.snaps.size()])
	var ordered := true
	for k: int in range(1, clip.snaps.size()):
		ordered = ordered and clip.snaps[k].frame - clip.snaps[k - 1].frame == step
	check.call(ordered, "Melhor momento: retratos em ordem, sem buraco")
	# Fim da partida 20 passos depois de um feito maior: o clipe fecha com o que houver depois do auge.
	var late := sim.frame
	rec.on_event({"type": "golden_end", "perfect": true, "frame": late}, sim)
	for k: int in range(20):
		sim.step(bot.decide(sim))
		rec.sample(sim)
	var cut := rec.finish()
	check.call(cut != null and cut.kind == &"golden" and cut.end_frame() >= late + 20 - step
			and cut.end_frame() <= late + 20 and cut.start_frame() < late - MomentRecorder.PRE + step,
			"Melhor momento: no fim da partida o clipe fecha cortado depois do auge")
	check.call(rec.finish() == cut, "Melhor momento: fechar de novo devolve o mesmo clipe")
	var none := MomentRecorder.new()
	none.setup(sim_of(&"c1m1", 7))
	check.call(none.finish() == null, "Melhor momento: sem feito, sem clipe")


## Tetos: o anel e o clipe com 1.000 balas inimigas vivas (o caso do tests/game_bench_runner.gd).
func _unit_bounds(check: Callable) -> void:
	var sim := sim_of(&"c1m1", 7)
	var rec := MomentRecorder.new()
	rec.setup(sim)
	var bot := BotPilot.new()
	var most := 0
	while sim.frame < MomentRecorder.RING + 120:
		_stress(sim, 1000)
		sim.step(bot.decide(sim))
		rec.sample(sim)
		sim.take_events()
		if sim.frame == MomentRecorder.RING:
			rec.on_event({"type": "golden_end", "perfect": true, "frame": sim.frame}, sim)
		most = maxi(most, sim.enemy_bullets.count)
	var clip := rec.best
	var cap := clip != null
	var snaps: Array[MomentClip.Snap] = clip.snaps if clip != null else []
	for s: MomentClip.Snap in snaps:
		cap = cap and s.eb_pos.size() <= MomentRecorder.MAX_ENEMY_BULLETS \
				and s.pb_pos.size() <= MomentRecorder.MAX_PLAYER_BULLETS and s.e_pos.size() <= MomentRecorder.MAX_ENEMIES
	var bytes := rec.bytes()
	check.call(most >= 900 and clip != null and cap and bytes <= MomentRecorder.MAX_BYTES,
			"Melhor momento: anel + clipe com %d balas em %.2f MB (teto %.0f MB)" % [most, bytes / 1048576.0,
			MomentRecorder.MAX_BYTES / 1048576.0])
	# Pior caso teórico (todos os retratos no teto, anel e clipe sem nenhum retrato em comum) também cabe.
	var snap_max := 160 + MomentRecorder.MAX_ENEMIES * 44 \
			+ (MomentRecorder.MAX_ENEMY_BULLETS + MomentRecorder.MAX_PLAYER_BULLETS) * 20
	var worst := snap_max * (MomentRecorder.RING + MomentRecorder.PRE + MomentRecorder.POST) / MomentRecorder.STEP
	check.call(worst <= MomentRecorder.MAX_BYTES, "Melhor momento: pior caso %.2f MB ≤ 8 MB" % (worst / 1048576.0))


## O gravador só lê: a mesma missão e semente dão o mesmo hash com e sem ele.
func _unit_hash(check: Callable) -> void:
	var hashes: Array[String] = []
	for on: bool in [false, true]:
		var sim := sim_of(&"c2m1", 11)
		var rec := MomentRecorder.new()
		rec.setup(sim)
		var bot := BotPilot.new()
		while sim.frame < 1800 and not sim.finished:
			sim.step(bot.decide(sim))
			if on:
				rec.sample(sim)
			for ev: Dictionary in sim.take_events():
				if on:
					rec.on_event(ev, sim)
		if on:
			rec.finish()
		hashes.append(sim.state_hash())
	check.call(hashes[0] == hashes[1], "Melhor momento: o gravador não muda o hash da Sim (%s)" % hashes[1])


static func sim_of(id: StringName, seed: int) -> Sim:
	var sim := Sim.new()
	sim.setup(Sim.load_mission(id), Sim.load_tables(), Sim.default_loadout(&"falcon"), seed)
	return sim


static func _stress(sim: Sim, total: int) -> void:
	var missing := total - sim.enemy_bullets.count
	var k := 0
	while missing > 0 and k < 64:
		var a := float((sim.frame * 7 + k * 13) % 360)
		sim.fire_enemy(Vector2(135, 40), a, 30.0 + float(k % 5) * 6.0, k % BulletKinds.ENEMY.size(), 0.0, 0.0)
		missing -= 1
		k += 1
