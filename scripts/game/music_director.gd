class_name MusicDirector
extends RefCounted
## A música sobe junto com a fase (1.42.0; plano .ai/09, Pilar E e item N). Só visão: lê a Sim (trecho, tempo de
## fase, roteiro, corrente) e pede ao AudioManager filtro, ganho, realce, camada de percussão e notas afinadas; nunca
## escreve na Sim (o hash da partida não muda com ou sem ele).
##
## | Trecho        | O que o jogador ouve                                                                     |
## |---------------|------------------------------------------------------------------------------------------|
## | I. Descida    | trilha abafada (passa-baixa em 900 Hz que abre até o fim do trecho), 3 dB mais baixa     |
## | II. Escalada  | filtro aberto e entra a percussão em laço (tambores na tônica e na quinta, no BPM)       |
## | III. Virada   | o realce de agudos da Corrente vira piso: a trilha inteira e brilhante                   |
## | IV. Rompimento| como a Virada; o tema do chefe ou o jingle de vitória fecham                             |
## | antes do chefe| 1,5 s quase em silêncio, só o pulso de sonar e a sirene; o tema do chefe entra seco      |
##
## Trecho vencido: stinger de três sinos (tônica, terça, quinta) no tom e no modo da trilha. Abate: uma nota de macete
## na escala da trilha que sobe um grau por abate da corrente; pérola: a moeda afinada no arpejo da tônica. Os dois
## caem na próxima colcheia (AudioManager.play_on_beat; no máximo 60 ms de espera).
## Missões sem trechos (replays antigos, Abismo) e trilhas sem medida tocam como antes.
##
## Corrente Dourada (1.44, item P): enquanto o cardume nada, a variação clara da mesma trilha (sem arquivo novo):
## filtro aberto, realce de agudos acima da Virada (GOLDEN_SHELF), a percussão em laço e, a cada compasso, um sino de
## brilho afinado na tônica da trilha (fx_golden_shimmer); sem grade, o compasso vem do tempo do cardume. Volta sozinha
## ao fim (a mistura do trecho de novo).

## Notas do abate e da pérola (volume e o intervalo que encerra uma rajada de pérolas).
const KILL_NOTE_DB := -12.0
const KILL_NOTES: Array[String] = ["fx_note_kill_low", "fx_note_kill_high"]
const PEARLS: Array[String] = ["coin_pearl_1", "coin_pearl_2", "coin_pearl_3"]
const PEARL_DB := -1.0
const PEARL_BURST_MS := 500
## Stinger do trecho vencido: tônica de referência das amostras (Ré) e volume.
const STINGER_ROOT := 2
const STINGER_DB := -4.0
## Percussão: volume da camada (o arquivo já vem uns 6 LU abaixo da trilha) e entrada em um compasso.
const PERC_DB := -1.0
## Troca de volume entre trechos.
const SECTION_GAIN_FADE := 0.6
## Silêncio antes do chefe: descida, a sirene depois do primeiro pulso de sonar e o limite de segurança (um chefe
## que não chega, por exemplo com a bênção aberta, devolve a música).
const SILENCE_FADE := 0.2
const SIREN_AT := 0.7
const SILENCE_MAX := 4.0
const BOSS_HIT_FADE := 0.08
## Corrente Dourada: realce de agudos, volume do sino de brilho e a tônica dele (Ré, como o stinger).
const GOLDEN_SHELF := 1.6
const GOLDEN_SHIMMER_DB := -9.0
const GOLDEN_ROOT := 2

var mission_music: String = ""
## Última mistura pedida (testes e capturas leem).
var mix: Dictionary = MusicTheory.section_mix(-1, 0.0)
var _starts: Array[float] = []
var _length: float = 0.0
var _bosses: Dictionary = {}
var _silent: bool = false
var _silence_t: float = 0.0
var _siren_done: bool = false
var _pearl_step: int = 0
var _last_pearl_ms: int = -100000
var _done: bool = false
## Compasso do último sino de brilho da Corrente Dourada (-1 fora dela) e o relógio sem grade (s).
var _golden_bar: int = -1
var _golden_t: float = 0.0


func setup(sim: Sim) -> void:
	mission_music = String(sim.mission.get("music", ""))
	_starts = MusicTheory.section_starts(sim.stage.events)
	_length = float(sim.mission.get("length_s", 0.0))
	_bosses = sim.tables.get("bosses", {})


## Antevisão (passos de fase) do chefe que troca a música; -1 se nenhum dentro de `horizon`.
static func boss_ahead(sim: Sim, horizon: int) -> int:
	if sim.boss != null or not sim.offer.is_empty() or sim.stage.waiting_boss:
		return -1
	return MusicTheory.frames_to_boss(sim.stage.events, sim.stage.index, sim.stage.frame,
			sim.tables.get("bosses", {}), horizon)


## Mistura do trecho atual (-1 sem trechos) com o quanto dele já passou.
static func mix_for(sim: Sim, starts: Array[float], length: float) -> Dictionary:
	var sections := sim.stage.sections
	var index := sections.index if sections.enabled else -1
	var m := MusicTheory.section_mix(index, MusicTheory.section_within(starts, index, sim.stage.frame / 60.0, length))
	if sim.stage.golden.active():
		m = golden_mix(m)
	return m


## A variação clara da Corrente Dourada sobre a mistura do trecho.
static func golden_mix(base: Dictionary) -> Dictionary:
	var m := base.duplicate()
	m["cutoff"] = MusicTheory.OPEN_HZ
	m["shelf"] = maxf(GOLDEN_SHELF, float(base.get("shelf", 1.0)))
	m["perc"] = true
	m["db"] = maxf(0.0, float(base.get("db", 0.0)))
	m["golden"] = true
	return m


## A cada quadro (depois do passo da Sim).
func update(sim: Sim, delta: float) -> void:
	# Pausado (menu de pausa, oferta do reviver): nada anda, nem o relógio do silêncio antes do chefe.
	if _done or GameClock.paused:
		return
	var on_track := AudioManager.music_id() == mission_music and not mission_music.is_empty()
	mix = mix_for(sim, _starts, _length) if on_track else MusicTheory.section_mix(-1, 0.0)
	AudioManager.set_music_filter(float(mix["cutoff"]))
	AudioManager.set_presence_floor(float(mix["shelf"]))
	if _silent:
		_silence_t += delta
		if not _siren_done and _silence_t >= SIREN_AT:
			_siren_done = true
			AudioManager.play_priority("fx_alarm", 0.84, 0.0, -9.0)
		if _silence_t >= SILENCE_MAX:
			_end_silence(SECTION_GAIN_FADE)
		return
	var info := MusicTheory.track(mission_music)
	var perc := "layer_perc_" + mission_music
	if on_track and bool(mix["perc"]) and bool(info.get("grid", false)):
		if AudioManager.music_layer() != perc:
			AudioManager.set_music_layer(perc, PERC_DB, float(info.get("offset", 0.0)), 60.0 / float(info["bpm"]) * 4.0)
	elif not AudioManager.music_layer().is_empty():
		AudioManager.set_music_layer("", 0.0, 0.0, 0.5)
	_golden_shimmer(sim, info, on_track and bool(mix.get("golden", false)), delta)
	var horizon := roundi(MusicTheory.PREBOSS_FRAMES * maxf(1.0, GameClock.turbo))
	if boss_ahead(sim, horizon) >= 0:
		_start_silence()
	elif not is_equal_approx(AudioManager.music_gain(), float(mix["db"]) if on_track else 0.0):
		AudioManager.set_music_gain(float(mix["db"]) if on_track else 0.0, SECTION_GAIN_FADE)


## Sino de brilho no primeiro tempo de cada compasso da Corrente Dourada (pela posição da trilha com grade; sem grade,
## quatro pulsos do cardume).
func _golden_shimmer(sim: Sim, info: Dictionary, on: bool, delta: float) -> void:
	if not on:
		_golden_bar = -1
		_golden_t = 0.0
		return
	var bar := 0
	var pos := AudioManager.music_position()
	if bool(info.get("grid", false)) and pos >= 0.0:
		bar = floori((pos - float(info.get("offset", 0.0))) / (60.0 / float(info["bpm"]) * 4.0))
	else:
		_golden_t += delta
		bar = floori(_golden_t / (60.0 / maxf(1.0, sim.stage.golden.bpm) * 4.0))
	if bar == _golden_bar:
		return
	var first := _golden_bar < 0
	_golden_bar = bar
	if first and bool(info.get("grid", false)):
		return
	var root := MusicTheory.root_of(String(info.get("key", "")))
	var pitch := MusicTheory.pitch_for(MusicTheory.key_shift(GOLDEN_ROOT, root)) if root >= 0 else 1.0
	AudioManager.play("fx_golden_shimmer", pitch, 0.0, GOLDEN_SHIMMER_DB)


func _start_silence() -> void:
	_silent = true
	_silence_t = 0.0
	_siren_done = false
	AudioManager.set_music_gain(MusicTheory.PREBOSS_DB, SILENCE_FADE)
	AudioManager.set_music_layer("", 0.0, 0.0, SILENCE_FADE)
	AudioManager.play_priority("fx_sonar", 0.9, 0.0, -4.0)


func _end_silence(fade: float) -> void:
	_silent = false
	AudioManager.set_music_gain(0.0, fade)


func silent() -> bool:
	return _silent


## Eventos da Sim (chamado antes do resto do Game: o tema do chefe entra seco e o play_music dele vira no-op).
func on_event(ev: Dictionary, sim: Sim) -> void:
	match StringName(ev["type"]):
		&"boss_intro":
			var def: Dictionary = _bosses.get(StringName(String(ev.get("id", ""))), {})
			var theme := ""
			if bool(ev.get("final", false)):
				theme = String(def.get("music", ""))
			elif String(def.get("tier", "")) == "mid":
				theme = Game.MID_BOSS_MUSIC
			if _silent or not theme.is_empty():
				_end_silence(0.0)
				AudioManager.set_music_layer("", 0.0, 0.0, 0.1)
				if not theme.is_empty():
					AudioManager.play_music(theme, BOSS_HIT_FADE)
		&"section_clear":
			stinger()
		&"kill":
			# O peixe-luz da Corrente Dourada já tem o sino dele (GoldenCurrentFx).
			if not GoldenCurrentFx.consumes_kill(ev):
				kill_note(sim.scoring.chain)
		&"pearl":
			pearl()
		&"outro", &"finished":
			finish()
		&"revive":
			# Reviveu depois da derrota (o jingle de derrota já tocou): a trilha da fase volta e o Diretor também.
			_done = false
			if sim.boss == null and AudioManager.music_id() == "kenney_jingle_defeat":
				AudioManager.play_music(mission_music)
		&"boss_dead":
			if bool(ev.get("final", false)):
				finish()


## Fim da partida: a música volta ao normal para o jingle e os menus.
func finish() -> void:
	_done = true
	_silent = false
	AudioManager.reset_music_fx()


func _info() -> Dictionary:
	return MusicTheory.track(AudioManager.music_id())


## Trecho vencido: três sinos subindo no tom e no modo da trilha (o fx_section de antes sem trilha medida).
func stinger() -> void:
	var info := _info()
	var root := MusicTheory.root_of(String(info.get("key", "")))
	if root < 0:
		AudioManager.play_priority("fx_section", 1.0, 0.0, STINGER_DB)
		return
	var id := "fx_stinger_minor" if String(info.get("mode", "")) == "minor" else "fx_stinger_major"
	AudioManager.play_priority(id, MusicTheory.pitch_for(MusicTheory.key_shift(STINGER_ROOT, root)), 0.0, STINGER_DB)


## Nota do abate na escala, subindo com a corrente, na colcheia.
func kill_note(chain: int) -> void:
	var info := _info()
	var root := MusicTheory.root_of(String(info.get("key", "")))
	if root < 0:
		return
	var tuned := MusicTheory.tune(KILL_NOTES, MusicTheory.kill_midi(root, String(info.get("mode", "")), chain))
	AudioManager.play_on_beat(String(tuned[0]), float(tuned[1]), KILL_NOTE_DB)


## Pérola: a moeda no arpejo da tônica, subindo dentro da rajada, na colcheia; sem trilha medida, como antes.
func pearl() -> void:
	var info := _info()
	var root := MusicTheory.root_of(String(info.get("key", "")))
	if root < 0:
		AudioManager.play("coin_pearl", 1.0, 0.1, PEARL_DB)
		return
	var now := Time.get_ticks_msec()
	_pearl_step = _pearl_step + 1 if now - _last_pearl_ms <= PEARL_BURST_MS else 0
	_last_pearl_ms = now
	var notes := MusicTheory.pearl_notes(root, String(info.get("mode", "")))
	var tuned := MusicTheory.tune(PEARLS, notes[_pearl_step % notes.size()])
	AudioManager.play_on_beat(String(tuned[0]), float(tuned[1]), PEARL_DB)
