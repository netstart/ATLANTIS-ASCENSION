class_name MusicTheory
extends RefCounted
## Regras puras da música que sobe junto (1.42.0; plano .ai/09, Pilar E e item N). Sem autoloads e sem estado
## (os testes de regras as cobrem sem cena): o mapa trecho → filtro, volume, percussão e realce; a antevisão do
## chefe que troca a música; a quantização na próxima colcheia; graus de escala e afinação das amostras.
##
## Dados das trilhas: data/music.json (tools/measure_music.py): BPM, `offset` (o primeiro tempo forte, em segundos
## do começo do arquivo), tonalidade (`key`, "C".."B") e modo ("major" | "minor"); `grid` falso quando a faixa não
## tem pulso estável (sem quantizar nem percussão, só afinar). `samples`: nota de base MIDI das amostras afinadas.
## Nada daqui lê ou escreve a Sim: só a visão (MusicDirector) chama.

const DATA_PATH := "res://data/music.json"
const NAMES: Array[String] = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
## Graus em semitons a partir da tônica, até a oitava (índice 7).
const MAJOR_STEPS: Array[int] = [0, 2, 4, 5, 7, 9, 11, 12]
const MINOR_STEPS: Array[int] = [0, 2, 3, 5, 7, 8, 10, 12]
## Quantização: espera máxima até a próxima colcheia (mais que isso, toca já) e a folga de "acabou de passar":
## até QUANTIZE_LATE depois da linha da grade conta como em cima dela.
const QUANTIZE_MAX := 0.060
const QUANTIZE_LATE := 0.012
## Android: só quantiza sozinho com a latência de saída medida abaixo disto (acima, o atraso soma e embola).
const ANDROID_LATENCY_MAX := 0.040
## Trechos (Pilar E): passa-baixa da Descida (abre com o progresso do trecho), filtro aberto, volume da Descida,
## o realce de agudos que vira piso na Virada (ganho do high-shelf, o mesmo do nível 1 da Corrente).
const DESCENT_HZ := 900.0
const OPEN_HZ := 20500.0
const DESCENT_DB := -3.0
const VIRADA_SHELF := 1.3
## Silêncio antes do chefe: 1,5 s (90 passos da Sim a 60/s) com a música quase muda.
const PREBOSS_FRAMES := 90
const PREBOSS_DB := -30.0
## Nota da corrente: a tônica cai entre MIDI 60 e 71 e a corrida sobe uma oitava (8 graus) e recomeça.
const KILL_BASE := 60
const KILL_DEGREES := 8
## Pérolas: arpejo da tríade da tônica entre MIDI 88 e 100 (perto das três variantes da moeda).
const PEARL_LOW := 88
const PEARL_HIGH := 100

static var _data: Dictionary = {}


## Os dados de data/music.json (lidos uma vez).
static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		_data = parsed if typeof(parsed) == TYPE_DICTIONARY else {"tracks": {}, "samples": {}}
	return _data


## Metadados de uma trilha ({} se não medida).
static func track(id: String) -> Dictionary:
	return ((data().get("tracks", {}) as Dictionary).get(id, {}) as Dictionary)


## Nota de base MIDI de uma amostra afinada (-1 se não medida).
static func sample_root(id: String) -> float:
	return float((data().get("samples", {}) as Dictionary).get(id, -1.0))


## Tônica em classe de altura (C = 0 .. B = 11); -1 se o nome não existe.
static func root_of(key: String) -> int:
	return NAMES.find(key)


static func steps_for(mode: String) -> Array[int]:
	return MINOR_STEPS if mode == "minor" else MAJOR_STEPS


## Semitons do grau `degree` (0 = tônica) na escala; acima de 7 segue para a oitava de cima.
static func degree_semitones(mode: String, degree: int) -> int:
	var steps := steps_for(mode)
	var d := maxi(0, degree)
	@warning_ignore("integer_division")
	return steps[d % 7] + 12 * (d / 7)


## Fator de pitch_scale para subir `semitones`.
static func pitch_for(semitones: float) -> float:
	return pow(2.0, semitones / 12.0)


## Menor deslocamento em semitons (-6 a +5) que leva a classe `from` à classe `to`.
static func key_shift(from: int, to: int) -> int:
	return posmod(to - from + 6, 12) - 6


## Duração de uma colcheia (s) no BPM.
static func eighth(bpm: float) -> float:
	return 30.0 / maxf(bpm, 1.0)


## Atraso (s) para tocar um som na colcheia da trilha: 0 = já (em cima da grade, ou a espera passaria de
## QUANTIZE_MAX); senão a espera até a próxima linha da grade. `pos`: posição tocada da trilha (s).
static func quantize_delay(pos: float, bpm: float, offset: float) -> float:
	var step := eighth(bpm)
	var into := fposmod(pos - offset, step)
	if into <= QUANTIZE_LATE:
		return 0.0
	var wait := step - into
	return wait if wait <= QUANTIZE_MAX else 0.0


## Quantizar está ligado? `setting`: "on" | "off" | "auto"; no automático, PC sim, Android só com a latência
## medida (> 0) abaixo de ANDROID_LATENCY_MAX (0 = não medida: desligado).
static func quantize_allowed(setting: String, os_name: String, latency: float) -> bool:
	match setting:
		"on":
			return true
		"off":
			return false
	if os_name == "Android" or os_name == "iOS":
		return latency > 0.0 and latency < ANDROID_LATENCY_MAX
	return true


## Mistura de um trecho: {"cutoff", "db", "perc", "shelf"}. `index` -1 (missão sem trechos: replays antigos,
## Abismo) é a trilha como foi mixada. `within`: 0..1 dentro do trecho (só a Descida usa: o filtro abre).
static func section_mix(index: int, within: float) -> Dictionary:
	match index:
		0:
			var u := clampf(within, 0.0, 1.0)
			return {"cutoff": DESCENT_HZ * pow(OPEN_HZ / DESCENT_HZ, u), "db": DESCENT_DB, "perc": false, "shelf": 1.0}
		1:
			return {"cutoff": OPEN_HZ, "db": 0.0, "perc": true, "shelf": 1.0}
		2, 3:
			return {"cutoff": OPEN_HZ, "db": 0.0, "perc": true, "shelf": VIRADA_SHELF}
	return {"cutoff": OPEN_HZ, "db": 0.0, "perc": false, "shelf": 1.0}


## Início (s de tempo de fase) de cada trecho do roteiro, em ordem de índice (vazio sem ops "section").
static func section_starts(events: Array) -> Array[float]:
	var out: Array[float] = []
	for ev: Variant in events:
		var e := ev as Dictionary
		if String(e.get("op", "")) == "section":
			var i := int(e.get("index", out.size()))
			while out.size() <= i:
				out.append(-1.0)
			out[i] = float(e.get("t", 0.0))
	return out


## Parte (0..1) já andada do trecho `index` no tempo de fase `t`; o último vai até `length`.
static func section_within(starts: Array[float], index: int, t: float, length: float) -> float:
	if index < 0 or index >= starts.size():
		return 0.0
	var a := starts[index]
	var b := starts[index + 1] if index + 1 < starts.size() else length
	return clampf((t - a) / maxf(b - a, 0.001), 0.0, 1.0)


## O op de chefe troca a música? O final com tema próprio e o de meio de fase (tier "mid"); os de elite, não.
static func boss_changes_music(ev: Dictionary, bosses: Dictionary) -> bool:
	var op := String(ev.get("op", ""))
	if op != "boss" and op != "miniboss":
		return false
	var def: Dictionary = bosses.get(StringName(String(ev.get("id", ""))), {})
	if op == "boss":
		return not String(def.get("music", "")).is_empty()
	return String(def.get("tier", "")) == "mid"


## Passos de fase até o próximo chefe que troca a música, olhando `events` (ordenados por "t") a partir de
## `from`; -1 se nenhum chega em até `horizon` passos. Só leitura.
static func frames_to_boss(events: Array, from: int, frame: int, bosses: Dictionary, horizon: int) -> int:
	for i: int in range(maxi(0, from), events.size()):
		var ev := events[i] as Dictionary
		var at := roundi(float(ev.get("t", 0.0)) * 60.0) - frame
		if at > horizon:
			return -1
		if boss_changes_music(ev, bosses):
			return maxi(0, at)
	return -1


## Grau da nota do abate na corrente: a 1ª tônica, cada abate sobe um grau, depois da oitava recomeça.
static func kill_degree(chain: int) -> int:
	return posmod(maxi(1, chain) - 1, KILL_DEGREES)


## Nota MIDI do abate: a tônica entre KILL_BASE e KILL_BASE+11 mais o grau.
static func kill_midi(key_root: int, mode: String, chain: int) -> int:
	return KILL_BASE + posmod(key_root - KILL_BASE, 12) + degree_semitones(mode, kill_degree(chain))


## Notas da tríade da tônica entre PEARL_LOW e PEARL_HIGH, subindo.
static func pearl_notes(key_root: int, mode: String) -> Array[int]:
	var triad: Array[int] = [0, 3 if mode == "minor" else 4, 7]
	var out: Array[int] = []
	for midi: int in range(PEARL_LOW, PEARL_HIGH + 1):
		if posmod(midi - key_root, 12) in triad:
			out.append(midi)
	return out


## A amostra (id) de nota de base mais perto de `midi` e o pitch_scale para chegar lá: [id, pitch].
static func tune(ids: Array[String], midi: float) -> Array:
	var best := ""
	var best_root := 0.0
	for id: String in ids:
		var root := sample_root(id)
		if root < 0.0:
			continue
		if best.is_empty() or absf(midi - root) < absf(midi - best_root):
			best = id
			best_root = root
	if best.is_empty():
		return [ids[0] if not ids.is_empty() else "", 1.0]
	return [best, pitch_for(midi - best_root)]
