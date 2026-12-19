extends Node
## Áudio do jogo (plano mestre 9): buses, música com troca suave, pool de efeitos com limite por som
## e ducking. Os efeitos e músicas vêm de res://assets/audio (ainda vazios na Fase 0: tocar um id sem
## arquivo é ignorado em silêncio e contado em `missing`).
##
## Buses: Master → Music, SFX, UI; SFX → Ambience (clima em laço e trovões, segue o volume dos efeitos).
## Volumes de Settings (linear 0..1). Music e Ambience têm um passa-baixa desligado que o clima liga
## sob a água (`set_muffle`): a trilha e a chuva chegam abafadas, os alertas e tiros (SFX) não.
##
## Variantes: um efeito sem arquivo próprio que tem `id_1`, `id_2`... (ex.: `hit` → hit_1..hit_5) toca uma
## delas a cada vez, sem repetir a anterior, para a rajada não soar como uma metralhadora de um som só.
## A escolha usa um gerador só do áudio, nunca o RNG da simulação (que é determinística por semente).
##
## Prioridade (`play_priority`): os sons do chefe (parte quebrada, morte) não passam pela recarga nem pelo
## limite por id, e com o banco cheio tomam a voz que toca há mais tempo: a rajada de mortes comuns, que
## usa os mesmos arquivos, nunca os cala.

const MUSIC_DIR := "res://assets/audio/music/"
const SFX_DIR := "res://assets/audio/sfx/"
const EXTENSIONS: Array[String] = ["ogg", "wav", "mp3"]
const BUSES: Array[String] = ["Music", "SFX", "UI"]
const POOL_SIZE := 24
const MAX_PER_SOUND := 4
const SOUND_COOLDOWN_MS := 30
const CROSSFADE := 1.2
const SILENT_DB := -40.0
const AMBIENCE_BUS := "Ambience"
## Ambiente: velocidade da troca de volume (nível/s) e corte do passa-baixa limpo e no máximo abafado.
const AMBIENCE_RATE := 0.6
const MUFFLE_OPEN_HZ := 20500.0
const MUFFLE_CLOSED_HZ := 700.0
## Intensidade da música pela Corrente (combo): realce de presença/agudos (ganho do high-shelf) por nível
## 0/1/2, cutoff da faixa e os tempos de subida (entra) e de volta suave (a corrente quebrou). O nível 0 é
## plano (ganho 1,0) e o efeito fica desligado, então a trilha chega igual à mixada.
const MUSIC_INTENSITY_GAIN: Array[float] = [1.0, 1.3, 1.6]
const MUSIC_INTENSITY_CUTOFF := 3500.0
const MUSIC_INTENSITY_RISE := 0.6
const MUSIC_INTENSITY_FALL := 1.1
## Música que sobe junto (1.42.0; MusicDirector e MusicTheory): passa-baixa do trecho (no mesmo filtro do clima, o
## menor corte dos dois vale), ganho do trecho e do silêncio antes do chefe (AudioEffectAmplify no fim do bus Music:
## não briga com o volume das opções, o duck nem o crossfade) e a camada de percussão em laço, presa à fase da trilha.
const SECTION_FADE := 0.6
## A percussão fica presa à trilha: se ela sair mais que isto da posição certa (a trilha deu a volta), salta para lá.
const LAYER_RESYNC := 0.03

## Ids pedidos sem arquivo (diagnóstico e testes).
var missing: Dictionary = {}

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _active_music: AudioStreamPlayer
var _music_id: String = ""
var _pool: Array[AudioStreamPlayer] = []
var _playing: Dictionary = {}
var _last_play_ms: Dictionary = {}
var _streams: Dictionary = {}
var _duck_tween: Tween
var _fade_tween: Tween
## Realce de presença no bus Music (índice do AudioEffectHighShelfFilter), nível atual e o tween do ganho.
var _music_presence: int = -1
var _music_intensity: int = 0
var _intensity_tween: Tween
## Piso do realce (a Virada) e o corte do passa-baixa pedido pelo trecho.
var _presence_floor: float = 1.0
var _section_hz: float = MUFFLE_OPEN_HZ
## Ganho do trecho/silêncio no bus Music (índice do AudioEffectAmplify) e o tween dele.
var _music_gain: int = -1
var _gain_tween: Tween
## Camada de percussão: o player (bus Music), o id tocando e o volume pedido.
var _layer: AudioStreamPlayer
var _layer_id: String = ""
var _layer_tween: Tween
## Sons quantizados à espera da colcheia: {"at" (ms), "id", "pitch", "db"}.
var _beat_queue: Array[Dictionary] = []
## Camadas de ambiente: id → {player, level, target, db}.
var _ambience: Dictionary = {}
var _muffle: float = 0.0
## Variantes por id (id → Array[String], vazio se não há arquivo) e a última tocada (id → índice).
var _variants: Dictionary = {}
var _last_variant: Dictionary = {}
var _variant_rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	_music_a = _make_player("Music")
	_music_b = _make_player("Music")
	_active_music = _music_a
	_layer = _make_player("Music")
	for i: int in range(POOL_SIZE):
		_pool.append(_make_player("SFX"))
	apply_volumes()
	Settings.changed.connect(func(key: String) -> void:
		if key.ends_with("_volume"):
			apply_volumes())


func _setup_buses() -> void:
	for bus: String in BUSES:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var index := AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus)
			AudioServer.set_bus_send(index, "Master")
	if AudioServer.get_bus_index(AMBIENCE_BUS) == -1:
		AudioServer.add_bus()
		var ambience := AudioServer.bus_count - 1
		AudioServer.set_bus_name(ambience, AMBIENCE_BUS)
		AudioServer.set_bus_send(ambience, "SFX")
	for bus: String in ["Music", AMBIENCE_BUS]:
		var index := AudioServer.get_bus_index(bus)
		if AudioServer.get_bus_effect_count(index) == 0:
			var low := AudioEffectLowPassFilter.new()
			low.cutoff_hz = MUFFLE_OPEN_HZ
			AudioServer.add_bus_effect(index, low)
			AudioServer.set_bus_effect_enabled(index, 0, false)
	# Realce de presença da música (depois do passa-baixa do clima), desligado e plano até a Corrente pedir.
	var music := AudioServer.get_bus_index("Music")
	if music >= 0 and _music_presence < 0:
		var shelf := AudioEffectHighShelfFilter.new()
		shelf.cutoff_hz = MUSIC_INTENSITY_CUTOFF
		shelf.gain = MUSIC_INTENSITY_GAIN[0]
		AudioServer.add_bus_effect(music, shelf)
		_music_presence = AudioServer.get_bus_effect_count(music) - 1
		AudioServer.set_bus_effect_enabled(music, _music_presence, false)
	# Ganho do trecho e do silêncio antes do chefe (o último do bus; 0 dB e desligado até um trecho pedir).
	if music >= 0 and _music_gain < 0:
		AudioServer.add_bus_effect(music, AudioEffectAmplify.new())
		_music_gain = AudioServer.get_bus_effect_count(music) - 1
		AudioServer.set_bus_effect_enabled(music, _music_gain, false)


func _make_player(bus: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	add_child(player)
	player.finished.connect(_release.bind(player))
	return player


## A voz acabou (ou foi tomada): desconta do id que ela tocava.
func _release(player: AudioStreamPlayer) -> void:
	var id := String(player.get_meta(&"id", ""))
	if not id.is_empty():
		_playing[id] = maxi(0, int(_playing.get(id, 1)) - 1)
	player.set_meta(&"id", "")


func apply_volumes() -> void:
	_set_bus_volume("Music", float(Settings.get_value("music_volume")))
	_set_bus_volume("SFX", float(Settings.get_value("sfx_volume")))
	_set_bus_volume("UI", float(Settings.get_value("ui_volume")))


func _set_bus_volume(bus: String, linear: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		return
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(linear, 0.0001)))
	AudioServer.set_bus_mute(index, linear <= 0.001)


## Troca a música com crossfade. Mesmo id: não reinicia.
func play_music(id: String, fade: float = CROSSFADE) -> bool:
	if id == _music_id:
		return true
	var stream := _stream(MUSIC_DIR, id)
	if stream == null:
		return false
	_music_id = id
	var old := _active_music
	var fresh := _music_b if old == _music_a else _music_a
	fresh.stream = stream
	fresh.volume_db = SILENT_DB
	fresh.play()
	_active_music = fresh
	if _fade_tween != null:
		_fade_tween.kill()
	_fade_tween = create_tween().set_parallel()
	_fade_tween.tween_property(fresh, "volume_db", 0.0, fade)
	_fade_tween.tween_property(old, "volume_db", SILENT_DB, fade)
	_fade_tween.chain().tween_callback(old.stop)
	return true


func stop_music(fade: float = 1.0) -> void:
	_music_id = ""
	var player := _active_music
	if _fade_tween != null:
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(player, "volume_db", SILENT_DB, fade)
	_fade_tween.tween_callback(player.stop)


func music_id() -> String:
	return _music_id


## Mapa puro Corrente→intensidade (0/1/2): a percussão/energia "entra" em x8 (nível 1) e chega ao pico em
## x16 (nível 2). Estático e sem estado, para o teste de regras cobrir os limiares 7/8/15/16.
static func music_intensity_for(chain: int) -> int:
	if chain >= 16:
		return 2
	if chain >= 8:
		return 1
	return 0


## Intensidade reativa à Corrente (0/1/2): realça a presença/agudos da trilha (OGG único, sem stems) com um
## tween suave do ganho do high-shelf — sobe rápido quando a Corrente cresce e volta devagar quando ela
## quebra. O volume base do bus continua vindo das opções (não brigam: são efeito × volume do bus). No
## nível 0 o ganho volta a 1,0 (plano) e o efeito é desligado, garantindo a música normal.
func set_music_intensity(level: int) -> void:
	level = clampi(level, 0, MUSIC_INTENSITY_GAIN.size() - 1)
	if level == _music_intensity:
		return
	var rising := level > _music_intensity
	_music_intensity = level
	_tween_presence(rising)


## Leva o realce ao maior entre o nível da Corrente e o piso do trecho; desliga quando volta ao plano.
func _tween_presence(rising: bool) -> void:
	var index := AudioServer.get_bus_index("Music")
	if index < 0 or _music_presence < 0:
		return
	var effect := AudioServer.get_bus_effect(index, _music_presence) as AudioEffectHighShelfFilter
	if effect == null:
		return
	var target := maxf(MUSIC_INTENSITY_GAIN[_music_intensity], _presence_floor)
	if _intensity_tween != null:
		_intensity_tween.kill()
	AudioServer.set_bus_effect_enabled(index, _music_presence, true)
	_intensity_tween = create_tween()
	_intensity_tween.tween_property(effect, "gain", target, MUSIC_INTENSITY_RISE if rising else MUSIC_INTENSITY_FALL)
	if target <= 1.0:
		_intensity_tween.tween_callback(AudioServer.set_bus_effect_enabled.bind(index, _music_presence, false))


## Toca um efeito (ou uma das variantes `id_N`). Devolve false se o arquivo não existe, o som passou do
## limite ou está em recarga. Limite e recarga contam por `id`, somando as variantes.
func play(id: String, pitch: float = 1.0, pitch_jitter: float = 0.0, volume_db: float = 0.0,
		bus: String = "SFX") -> bool:
	return _play(id, pitch, pitch_jitter, volume_db, bus, false)


## Som que não pode faltar (chefe): sem recarga nem limite por id; com o banco cheio, toma a voz mais
## antiga que não seja outra prioritária.
func play_priority(id: String, pitch: float = 1.0, pitch_jitter: float = 0.0, volume_db: float = 0.0) -> bool:
	return _play(id, pitch, pitch_jitter, volume_db, "SFX", true)


func _play(id: String, pitch: float, pitch_jitter: float, volume_db: float, bus: String, priority: bool) -> bool:
	var now := Time.get_ticks_msec()
	if not priority and now - int(_last_play_ms.get(id, -100000)) < SOUND_COOLDOWN_MS:
		return false
	if not priority and int(_playing.get(id, 0)) >= MAX_PER_SOUND:
		return false
	var ids := variants(id)
	if ids.is_empty():
		missing[id] = int(missing.get(id, 0)) + 1
		return false
	var player := _free_player()
	if player == null and priority:
		player = _oldest_player()
		if player != null:
			player.stop()
			_release(player)
	if player == null:
		return false
	_last_play_ms[id] = now
	var pick := next_variant(ids.size(), int(_last_variant.get(id, -1)), _variant_rng.randi())
	_last_variant[id] = pick
	player.stream = _stream(SFX_DIR, ids[pick])
	player.bus = bus
	player.volume_db = volume_db
	player.pitch_scale = pitch + randf_range(-pitch_jitter, pitch_jitter)
	player.play()
	player.set_meta(&"id", id)
	player.set_meta(&"priority", priority)
	player.set_meta(&"started", now)
	_playing[id] = int(_playing.get(id, 0)) + 1
	return true


func play_ui(id: String) -> bool:
	return play(id, 1.0, 0.0, 0.0, "UI")


## Ids que tocam por `id`: ele mesmo se tem arquivo, senão `id_1`, `id_2`... em sequência; vazio se nada.
func variants(id: String) -> Array[String]:
	if _variants.has(id):
		return _variants[id]
	var out: Array[String] = []
	if not _path(SFX_DIR, id).is_empty():
		out.append(id)
	else:
		while not _path(SFX_DIR, "%s_%d" % [id, out.size() + 1]).is_empty():
			out.append("%s_%d" % [id, out.size() + 1])
	_variants[id] = out
	return out


## Próxima variante entre `count`, nunca igual à `last` (-1 = nenhuma ainda); `roll` é um inteiro >= 0.
static func next_variant(count: int, last: int, roll: int) -> int:
	if count <= 1:
		return 0
	if last < 0 or last >= count:
		return roll % count
	var pick := roll % (count - 1)
	return pick + 1 if pick >= last else pick


## Camada de ambiente em laço (chuva, vento, corrente): `level` 0..1 chega aos poucos; `db` é o volume
## no nível 1. A camada nasce na primeira vez que um nível > 0 é pedido e para sozinha quando chega a 0.
func set_ambience(id: String, level: float, db: float = 0.0) -> void:
	if not _ambience.has(id):
		if level <= 0.0:
			return
		var stream := _stream(SFX_DIR, id)
		if stream == null:
			return
		_make_loop(stream)
		var player := _make_player(AMBIENCE_BUS)
		player.stream = stream
		player.volume_db = SILENT_DB
		player.play()
		_ambience[id] = {"player": player, "level": 0.0, "target": 0.0, "db": db}
	var layer: Dictionary = _ambience[id]
	layer["target"] = clampf(level, 0.0, 1.0)
	layer["db"] = db


## Nível atual de uma camada de ambiente (0 se não existe).
func ambience_level(id: String) -> float:
	return float((_ambience.get(id, {}) as Dictionary).get("level", 0.0))


## Desce todas as camadas a zero (fim da missão); cada uma para quando chega lá.
func stop_ambience() -> void:
	for id: String in _ambience:
		(_ambience[id] as Dictionary)["target"] = 0.0
	set_muffle(0.0)


## Abafa a música e o ambiente (0 = limpo, 1 = no fundo do mar turvo).
func set_muffle(amount: float) -> void:
	_muffle = clampf(amount, 0.0, 1.0)
	_apply_lowpass()


## O passa-baixa de cada bus: o clima abafa música e ambiente; o trecho, só a música (vale o menor corte).
func _apply_lowpass() -> void:
	var hz := MUFFLE_OPEN_HZ * pow(MUFFLE_CLOSED_HZ / MUFFLE_OPEN_HZ, _muffle)
	for bus: String in ["Music", AMBIENCE_BUS]:
		var index := AudioServer.get_bus_index(bus)
		if index < 0 or AudioServer.get_bus_effect_count(index) == 0:
			continue
		var cut := minf(hz, _section_hz) if bus == "Music" else hz
		var low := AudioServer.get_bus_effect(index, 0) as AudioEffectLowPassFilter
		if low != null:
			low.cutoff_hz = cut
		AudioServer.set_bus_effect_enabled(index, 0, cut < MUFFLE_OPEN_HZ - 1.0)


func muffle() -> float:
	return _muffle


func _process(delta: float) -> void:
	_run_beat_queue()
	_sync_layer()
	for id: String in _ambience.keys():
		var layer: Dictionary = _ambience[id]
		var level := move_toward(float(layer["level"]), float(layer["target"]), AMBIENCE_RATE * delta)
		layer["level"] = level
		var player: AudioStreamPlayer = layer["player"]
		if level <= 0.0 and float(layer["target"]) <= 0.0:
			player.queue_free()
			_ambience.erase(id)
			continue
		player.volume_db = float(layer["db"]) + linear_to_db(maxf(level, 0.0001))


## Vinheta curta (da pasta da música) por cima da trilha, que abaixa `db` enquanto ela toca; a música
## não troca. Toca no barramento UI (o volume da música não a abafa).
func play_jingle(id: String, db: float = -14.0) -> bool:
	var stream := _stream(MUSIC_DIR, id)
	var player := _free_player()
	if stream == null or player == null:
		return false
	player.stream = stream
	player.bus = "UI"
	player.volume_db = 0.0
	player.pitch_scale = 1.0
	player.play()
	duck(db, stream.get_length())
	return true


## Abaixa a música por `seconds` (falas, alertas de chefe).
func duck(db: float, seconds: float) -> void:
	if _duck_tween != null:
		_duck_tween.kill()
	var index := AudioServer.get_bus_index("Music")
	var base := linear_to_db(maxf(float(Settings.get_value("music_volume")), 0.0001))
	AudioServer.set_bus_volume_db(index, base + db)
	_duck_tween = create_tween()
	_duck_tween.tween_interval(seconds)
	_duck_tween.tween_callback(apply_volumes)


func _free_player() -> AudioStreamPlayer:
	for player: AudioStreamPlayer in _pool:
		if not player.playing:
			return player
	return null


## A voz comum que toca há mais tempo (null se todas são prioritárias).
func _oldest_player() -> AudioStreamPlayer:
	var best: AudioStreamPlayer
	for player: AudioStreamPlayer in _pool:
		if bool(player.get_meta(&"priority", false)):
			continue
		if best == null or int(player.get_meta(&"started", 0)) < int(best.get_meta(&"started", 0)):
			best = player
	return best


## Trilhas de fase e de menu tocam em laço (o import padrão do Godot não repete); vinhetas não.
static func _make_loop(stream: AudioStream) -> void:
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * wav.mix_rate)


func _stream(dir: String, id: String) -> AudioStream:
	var key := dir + id
	if _streams.has(key):
		return _streams[key]
	var file_path := _path(dir, id)
	if file_path.is_empty():
		missing[id] = int(missing.get(id, 0)) + 1
		return null
	var stream := load(file_path) as AudioStream
	if dir == MUSIC_DIR and not id.begins_with("kenney_jingle"):
		_make_loop(stream)
	_streams[key] = stream
	return stream


## Caminho do arquivo de `id` na pasta (a primeira extensão que existe), ou "" se não há.
static func _path(dir: String, id: String) -> String:
	for ext: String in EXTENSIONS:
		var file_path := "%s%s.%s" % [dir, id, ext]
		if ResourceLoader.exists(file_path):
			return file_path
	return ""


# ---------------------------------------------------------------- música que sobe junto (1.42.0)

## Corte do passa-baixa do trecho na música (OPEN = aberto). Chamado a cada quadro pela Descida: sem tween.
func set_music_filter(hz: float) -> void:
	hz = clampf(hz, 20.0, MUFFLE_OPEN_HZ)
	if is_equal_approx(hz, _section_hz):
		return
	_section_hz = hz
	_apply_lowpass()


func music_filter() -> float:
	return _section_hz


## Ganho do trecho/silêncio (dB) na música, em `seconds` (0 = já). 0 dB desliga o efeito no fim.
func set_music_gain(db: float, seconds: float = SECTION_FADE) -> void:
	var index := AudioServer.get_bus_index("Music")
	if index < 0 or _music_gain < 0:
		return
	var amp := AudioServer.get_bus_effect(index, _music_gain) as AudioEffectAmplify
	if amp == null:
		return
	if _gain_tween != null:
		_gain_tween.kill()
		_gain_tween = null
	AudioServer.set_bus_effect_enabled(index, _music_gain, true)
	if seconds <= 0.0:
		amp.volume_db = db
	else:
		_gain_tween = create_tween()
		_gain_tween.tween_property(amp, "volume_db", db, seconds)
	if is_zero_approx(db):
		if _gain_tween != null:
			_gain_tween.tween_callback(AudioServer.set_bus_effect_enabled.bind(index, _music_gain, false))
		else:
			AudioServer.set_bus_effect_enabled(index, _music_gain, false)


## Ganho pedido agora (dB; 0 sem efeito).
func music_gain() -> float:
	var index := AudioServer.get_bus_index("Music")
	if index < 0 or _music_gain < 0 or not AudioServer.is_bus_effect_enabled(index, _music_gain):
		return 0.0
	return (AudioServer.get_bus_effect(index, _music_gain) as AudioEffectAmplify).volume_db


## Piso do realce de agudos (ganho do high-shelf; 1 = plano): a Virada mantém a trilha brilhante.
func set_presence_floor(gain: float) -> void:
	if is_equal_approx(gain, _presence_floor):
		return
	var rising := gain > _presence_floor
	_presence_floor = gain
	_tween_presence(rising)


func presence_floor() -> float:
	return _presence_floor


## Camada em laço (id de efeito) presa à fase da trilha tocando: começa na posição certa e entra em `fade`.
## "" para (sai em `fade`). `offset`: o primeiro tempo forte da trilha (s); a camada começa nele.
func set_music_layer(id: String, db: float = 0.0, offset: float = 0.0, fade: float = 1.0) -> void:
	if _layer_tween != null:
		_layer_tween.kill()
	if id.is_empty():
		if _layer_id.is_empty():
			return
		_layer_id = ""
		_layer_tween = create_tween()
		_layer_tween.tween_property(_layer, "volume_db", SILENT_DB, fade)
		_layer_tween.tween_callback(_layer.stop)
		return
	if id != _layer_id or not _layer.playing:
		var stream := _stream(SFX_DIR, id)
		if stream == null:
			return
		_make_loop(stream)
		_layer_id = id
		_layer.set_meta(&"offset", offset)
		_layer.stream = stream
		_layer.volume_db = SILENT_DB
		_layer.play(_layer_position())
	_layer_tween = create_tween()
	_layer_tween.tween_property(_layer, "volume_db", db, fade)


func music_layer() -> String:
	return _layer_id


## Posição tocada da trilha (s), com o pedaço já mixado desde o último bloco; -1 sem trilha.
func music_position() -> float:
	if _music_id.is_empty() or not _active_music.playing:
		return -1.0
	return _active_music.get_playback_position() + AudioServer.get_time_since_last_mix()


## Onde a camada deveria estar agora: a trilha menos o primeiro tempo forte, no comprimento do laço.
func _layer_position() -> float:
	var length := _layer.stream.get_length() if _layer.stream != null else 0.0
	var pos := music_position()
	if length <= 0.0 or pos < 0.0:
		return 0.0
	return fposmod(pos - float(_layer.get_meta(&"offset", 0.0)), length)


func _sync_layer() -> void:
	if _layer_id.is_empty() or not _layer.playing or _layer.stream == null:
		return
	var length := _layer.stream.get_length()
	var want := _layer_position()
	var diff := absf(_layer.get_playback_position() + AudioServer.get_time_since_last_mix() - want)
	if minf(diff, length - diff) > LAYER_RESYNC:
		_layer.seek(want)


## Quantizar está ligado (opção "beat_sync": auto/on/off; no automático PC sim, Android só com pouca latência)?
func beat_sync_enabled() -> bool:
	return MusicTheory.quantize_allowed(String(Settings.get_value("beat_sync")), OS.get_name(),
			AudioServer.get_output_latency())


## Toca um efeito na próxima colcheia da trilha (espera até MusicTheory.QUANTIZE_MAX; senão já). Dois pedidos do
## mesmo id na mesma colcheia viram um só, com o tom mais alto (a rajada não come a nota). Sem trilha medida, sem
## grade estável ou com a quantização desligada, toca já.
func play_on_beat(id: String, pitch: float = 1.0, volume_db: float = 0.0) -> bool:
	var info := MusicTheory.track(_music_id)
	var pos := music_position()
	var wait := 0.0
	if bool(info.get("grid", false)) and pos >= 0.0 and beat_sync_enabled():
		wait = MusicTheory.quantize_delay(pos, float(info["bpm"]), float(info["offset"]))
	if wait <= 0.0:
		return play(id, pitch, 0.0, volume_db)
	var at := Time.get_ticks_msec() + int(round(wait * 1000.0))
	for queued: Dictionary in _beat_queue:
		if String(queued["id"]) == id and absi(int(queued["at"]) - at) <= 8:
			queued["pitch"] = maxf(float(queued["pitch"]), pitch)
			return true
	_beat_queue.append({"at": at, "id": id, "pitch": pitch, "db": volume_db})
	return true


## Sons quantizados: toca os que vencem até meio quadro à frente (o quadro seguinte já passaria da colcheia).
func _run_beat_queue() -> void:
	if _beat_queue.is_empty():
		return
	var now := Time.get_ticks_msec() + 8
	var i := 0
	while i < _beat_queue.size():
		var q := _beat_queue[i]
		if int(q["at"]) <= now:
			play(String(q["id"]), float(q["pitch"]), 0.0, float(q["db"]))
			_beat_queue.remove_at(i)
		else:
			i += 1


## Volta a música ao normal (fim da partida, vitória, derrota, saída): filtro aberto, ganho 0, sem piso de realce,
## sem percussão e sem notas à espera.
func reset_music_fx(fade: float = 0.3) -> void:
	_beat_queue.clear()
	set_music_layer("", 0.0, 0.0, fade)
	set_music_filter(MUFFLE_OPEN_HZ)
	set_music_gain(0.0, fade)
	set_presence_floor(1.0)
