extends RefCounted
## Testes da música que sobe junto (1.42.0; plano .ai/09, Pilar E e item N; MusicTheory e MusicDirector):
## - regras puras (run_unit, sem autoloads): trecho → filtro, volume, percussão e realce; começo e parte andada dos
##   trechos; antevisão do chefe que troca a música (89, 90 e 91 passos, elites fora, final sem tema fora);
##   quantização (espera de no máximo 60 ms e o som cai na colcheia; senão já); quantização no Android pela
##   latência; graus de escala, deslocamento de tom, nota da corrente, arpejo das pérolas e afinação das amostras;
##   metadados (BPM, fase, tom e modo) de toda trilha tocada em fase, chefe, modo e menu, a percussão de toda
##   trilha de fase com grade e as amostras afinadas;
## A visão (Diretor com autoloads) fica em tests/music_view_tests.gd. Chamado por tests/run_tests.gd: sem referência a
## autoload aqui (o runner de regras pré-carrega este arquivo antes de os autoloads existirem).

const STAGES := "res://data/stages"
## Músicas tocadas fora dos roteiros (App.MENU_MUSIC, Game.MID_BOSS_MUSIC e os modos de scripts/core/modes.gd).
const EXTRA_TRACKS: Array[String] = ["flow_tide_rising", "mintodog_space_boss_battle", "flow_tactical_combat",
		"fardifferent_ritual", "fardifferent_another_step_back", "esiltir_calamity"]


func run_unit(check: Callable) -> void:
	_mix(check)
	_sections(check)
	_lookahead(check)
	_quantize(check)
	_scales(check)
	_metadata(check)


func _mix(check: Callable) -> void:
	var none := MusicTheory.section_mix(-1, 0.5)
	check.call(none["cutoff"] == MusicTheory.OPEN_HZ and none["db"] == 0.0 and not none["perc"] and none["shelf"] == 1.0,
			"Música: sem trechos a trilha toca como mixada")
	var start := MusicTheory.section_mix(0, 0.0)
	var mid := MusicTheory.section_mix(0, 0.5)
	var end := MusicTheory.section_mix(0, 1.0)
	check.call(is_equal_approx(float(start["cutoff"]), 900.0) and float(start["db"]) == -3.0 and not start["perc"],
			"Música: Descida começa com passa-baixa em 900 Hz e -3 dB, sem percussão")
	check.call(float(mid["cutoff"]) > 900.0 and float(mid["cutoff"]) < MusicTheory.OPEN_HZ
			and is_equal_approx(float(end["cutoff"]), MusicTheory.OPEN_HZ),
			"Música: o filtro da Descida abre com o progresso do trecho (%.0f Hz no meio)" % float(mid["cutoff"]))
	var climb := MusicTheory.section_mix(1, 0.0)
	check.call(climb["cutoff"] == MusicTheory.OPEN_HZ and climb["db"] == 0.0 and climb["perc"] and climb["shelf"] == 1.0,
			"Música: Escalada com filtro aberto e a percussão")
	for i: int in [2, 3]:
		var turn := MusicTheory.section_mix(i, 0.3)
		check.call(turn["perc"] and float(turn["shelf"]) == MusicTheory.VIRADA_SHELF and turn["db"] == 0.0,
				"Música: trecho %d com o realce de agudos como piso" % (i + 1))


func _sections(check: Callable) -> void:
	var events := [{"op": "section", "index": 0, "t": 0.0}, {"op": "wave", "t": 1.0},
			{"op": "section", "index": 1, "t": 10.0}, {"op": "section", "index": 2, "t": 30.0}]
	var starts := MusicTheory.section_starts(events)
	check.call(starts == [0.0, 10.0, 30.0], "Música: começo dos trechos lido do roteiro")
	check.call(is_equal_approx(MusicTheory.section_within(starts, 0, 5.0, 60.0), 0.5)
			and is_equal_approx(MusicTheory.section_within(starts, 2, 45.0, 60.0), 0.5)
			and MusicTheory.section_within(starts, -1, 5.0, 60.0) == 0.0,
			"Música: parte andada do trecho (o último vai até o fim da missão)")


func _lookahead(check: Callable) -> void:
	var bosses := {
		&"elite": {"id": "elite", "tier": "elite"}, &"mid": {"id": "mid", "tier": "mid"},
		&"final": {"id": "final", "tier": "", "music": "esiltir_calamity"}, &"mute": {"id": "mute", "tier": ""},
	}
	var events := [{"op": "miniboss", "id": "elite", "t": 2.0}, {"op": "miniboss", "id": "mid", "t": 3.0}]
	var at := 180
	check.call(MusicTheory.frames_to_boss(events, 0, at - 91, bosses, 90) == -1,
			"Pré-chefe: a 91 passos ainda não silencia")
	check.call(MusicTheory.frames_to_boss(events, 0, at - 90, bosses, 90) == 90,
			"Pré-chefe: a 90 passos (1,5 s) silencia")
	check.call(MusicTheory.frames_to_boss(events, 0, at - 89, bosses, 90) == 89, "Pré-chefe: a 89 passos continua")
	check.call(MusicTheory.frames_to_boss(events, 1, at - 10, bosses, 90) == 10,
			"Pré-chefe: a partir do índice do roteiro")
	check.call(MusicTheory.frames_to_boss([events[0]], 0, 100, bosses, 90) == -1,
			"Pré-chefe: elite não troca a música, não silencia")
	check.call(MusicTheory.frames_to_boss([{"op": "boss", "id": "final", "t": 2.0}], 0, 60, bosses, 90) == 60
			and MusicTheory.frames_to_boss([{"op": "boss", "id": "mute", "t": 2.0}], 0, 60, bosses, 90) == -1,
			"Pré-chefe: o final com tema silencia; o final sem tema, não")


func _quantize(check: Callable) -> void:
	var bpm := 120.0
	var offset := 0.1
	var step := MusicTheory.eighth(bpm)
	check.call(is_equal_approx(step, 0.25), "Quantização: colcheia de 250 ms a 120 BPM")
	check.call(MusicTheory.quantize_delay(0.1, bpm, offset) == 0.0
			and MusicTheory.quantize_delay(0.11, bpm, offset) == 0.0,
			"Quantização: em cima da grade (ou até 12 ms depois) toca já")
	check.call(is_equal_approx(MusicTheory.quantize_delay(0.3, bpm, offset), 0.05),
			"Quantização: 50 ms antes da colcheia espera 50 ms")
	check.call(MusicTheory.quantize_delay(0.2, bpm, offset) == 0.0, "Quantização: espera de 150 ms vira toque já")
	var ok := true
	for k: int in range(400):
		var pos := 0.0137 * k
		var wait := MusicTheory.quantize_delay(pos, bpm, offset)
		if wait < 0.0 or wait > MusicTheory.QUANTIZE_MAX + 1e-6:
			ok = false
		if wait > 0.0:
			var phase := fposmod(pos + wait - offset, step)
			ok = ok and minf(phase, step - phase) < 1e-4
	check.call(ok, "Quantização: nunca espera mais de 60 ms e, quando espera, cai na colcheia")
	check.call(MusicTheory.quantize_allowed("auto", "Windows", 0.0) and MusicTheory.quantize_allowed("auto", "Linux", 0.1),
			"Quantização: ligada no PC")
	check.call(not MusicTheory.quantize_allowed("auto", "Android", 0.0)
			and MusicTheory.quantize_allowed("auto", "Android", 0.03)
			and not MusicTheory.quantize_allowed("auto", "Android", 0.05),
			"Quantização: no Android só com latência medida abaixo de 40 ms")
	check.call(MusicTheory.quantize_allowed("on", "Android", 0.2)
			and not MusicTheory.quantize_allowed("off", "Windows", 0.0),
			"Quantização: a opção ligada ou desligada manda")


func _scales(check: Callable) -> void:
	var major: Array[int] = []
	var minor: Array[int] = []
	for d: int in range(9):
		major.append(MusicTheory.degree_semitones("major", d))
		minor.append(MusicTheory.degree_semitones("minor", d))
	check.call(major == [0, 2, 4, 5, 7, 9, 11, 12, 14] and minor == [0, 2, 3, 5, 7, 8, 10, 12, 14],
			"Escala: graus maior e menor até a nona")
	check.call(MusicTheory.key_shift(2, 2) == 0 and MusicTheory.key_shift(2, 9) == -5 and MusicTheory.key_shift(2, 7) == 5
			and MusicTheory.key_shift(2, 8) == -6, "Escala: deslocamento de tom entre -6 e +5 semitons")
	check.call(MusicTheory.kill_degree(1) == 0 and MusicTheory.kill_degree(2) == 1 and MusicTheory.kill_degree(8) == 7
			and MusicTheory.kill_degree(9) == 0 and MusicTheory.kill_degree(0) == 0,
			"Corrente: cada abate sobe um grau e, depois da oitava, recomeça")
	var ok := true
	for root: int in range(12):
		for mode: String in ["major", "minor"]:
			var tonic := MusicTheory.kill_midi(root, mode, 1)
			ok = ok and tonic >= 60 and tonic <= 71 and posmod(tonic - root, 12) == 0
			ok = ok and MusicTheory.kill_midi(root, mode, 8) == tonic + 12
			for chain: int in range(1, 9):
				var tuned := MusicTheory.tune(["fx_note_kill_low", "fx_note_kill_high"], MusicTheory.kill_midi(root, mode,
						chain))
				ok = ok and float(tuned[1]) >= MusicTheory.pitch_for(-6.01) and float(tuned[1]) <= MusicTheory.pitch_for(7.01)
			var notes := MusicTheory.pearl_notes(root, mode)
			ok = ok and notes.size() >= 3
			for midi: int in notes:
				ok = ok and posmod(midi - root, 12) in [0, 3 if mode == "minor" else 4, 7]
				var pearl := MusicTheory.tune(["coin_pearl_1", "coin_pearl_2", "coin_pearl_3"], midi)
				ok = ok and float(pearl[1]) >= MusicTheory.pitch_for(-4.0) and float(pearl[1]) <= MusicTheory.pitch_for(4.0)
	check.call(ok, "Escala: nota do abate na tônica e na escala, pérolas na tríade, amostras afinadas em ±6 semitons")


## Toda trilha tocada numa fase, chefe, modo ou menu tem BPM, fase, tom e modo; as de fase com grade têm percussão.
func _metadata(check: Callable) -> void:
	var stage_tracks: Dictionary = {}
	for file: String in DirAccess.get_files_at(STAGES):
		if file.ends_with(".json"):
			var mission: Variant = JSON.parse_string(FileAccess.get_file_as_string(STAGES + "/" + file))
			stage_tracks[String((mission as Dictionary).get("music", ""))] = true
	var all: Dictionary = stage_tracks.duplicate()
	var bosses: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/bosses.json"))
	for row: Variant in bosses as Array:
		var music := String((row as Dictionary).get("music", ""))
		if not music.is_empty():
			all[music] = true
	for id: String in EXTRA_TRACKS:
		all[id] = true
	all.erase("")
	var bad: Array[String] = []
	for id: String in all:
		var info := MusicTheory.track(id)
		var bpm := float(info.get("bpm", 0.0))
		if bpm < 60.0 or bpm > 200.0 or float(info.get("offset", -1.0)) < 0.0 \
				or MusicTheory.root_of(String(info.get("key", ""))) < 0 or not String(info.get("mode", "")) in ["major", "minor"] \
				or not info.has("grid"):
			bad.append(id)
	check.call(bad.is_empty() and all.size() >= 10, "Música: %d trilhas com BPM, fase, tom e modo em data/music.json %s"
			% [all.size(), bad])
	var no_perc: Array[String] = []
	for id: String in stage_tracks:
		if bool(MusicTheory.track(id).get("grid", false)) \
				and not ResourceLoader.exists("res://assets/audio/sfx/layer_perc_%s.ogg" % id):
			no_perc.append(id)
	check.call(no_perc.is_empty(), "Música: toda trilha de fase com grade tem a percussão em laço %s" % [no_perc])
	var samples := true
	for id: String in ["coin_pearl_1", "coin_pearl_2", "coin_pearl_3", "fx_note_kill_low", "fx_note_kill_high",
			"fx_stinger_major", "fx_stinger_minor"]:
		samples = samples and MusicTheory.sample_root(id) > 0.0 \
				and ResourceLoader.exists("res://assets/audio/sfx/%s.ogg" % id)
	check.call(samples, "Música: amostras afinadas com nota de base medida e arquivo")
