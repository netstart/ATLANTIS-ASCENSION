class_name RadioReactions
extends Node
## Rádio que nota o que você faz (1.42, plano .ai/09 item O; referências: Hades e os alas de Ace Combat): falas curtas
## dos personagens ligadas ao que o jogador acabou de fazer (passou do traço "Quase lá", ritmo de recorde, Muralha
## perfeita, nota S, arma no máximo, Ascensão, escolta, Mar em Fúria, última vida, chefe cedendo...). As falas são
## linhas de data/dialogue.json (id "react_*", textos em tools/i18n/radio_react.py) e saem pelo rádio de sempre
## (GameHud.show_radio: retrato, nome, cor e a sintonia da voz).
##
## Só vista: lê os eventos e o estado da Sim e o perfil, nunca muda a Sim (nem o sorteio dela). O tempo conta em
## passos da Sim (sim.frame): pausa, micro-pausa e câmera lenta congelam tudo junto com a partida.
##
## Regras (P1 nº 21 de .ai/04, "rádio só nos respiros"):
## - respiro: nenhum chefe entrando, fora da Muralha e da Corrente Dourada, sem oferta de bênção na tela, nave viva,
##   partida em curso, no máximo BREATHER_BULLETS balas inimigas no campo e nada do roteiro chegando nos próximos
##   AHEAD passos de fase (chefe, aviso da Muralha, fala da missão, a Corrente Dourada, aviso de objetivo): a fala
##   inteira cabe no respiro; tudo isso por HOLD passos seguidos;
## - nunca corta uma fala na tela e espera QUIET passos depois que o rádio fecha;
## - no máximo uma fala a cada COOLDOWN passos (25 s) e cada fala uma vez por missão;
## - um gatilho armado vale por STALE passos (a reação perde o sentido depois); fica a de maior prioridade (LINES).
## Fora do bot e dos replays (o perfil é do jogador); no co-op, só o que acontece com a nave deste aparelho.

## Respiro: balas inimigas no campo (calibrado com o bot: ~40-50% do tempo das fases fica em 0 a 7 balas; acima de 12
## já é padrão de tiro).
const BREATHER_BULLETS := 12
## Passos seguidos de respiro antes de falar (1 s).
const HOLD := 60
## Passos de silêncio no rádio depois da última fala (de qualquer origem) (1,5 s).
const QUIET := 90
## Intervalo mínimo entre duas reações (25 s).
const COOLDOWN := 1500
## Validade de um gatilho armado (8 s).
const STALE := 480
## Olhar à frente no roteiro (passos de fase): a fala dura até ~6,5 s (GameHud.RADIO_SECONDS e a digitação).
const AHEAD := 420
## Ops do roteiro que trazem perigo ou o próprio rádio: a fala não começa se um deles chega dentro de AHEAD.
const AHEAD_OPS: Array[String] = ["boss", "miniboss", "wall_warn", "wall", "dialogue", "golden_current"]
## Chefe cedendo: vida restante (o chefe de fase de máquina ganha a fala do Protocolo mais perto do fim).
const BOSS_LOW := 0.2
const BOSS_FINAL_LOW := 0.12
## Marcos da missão.
const GRAZES := 60
const KILLS := 150
const RESCUED := 6
const CLEAN_HALF := 0.5
## Gatilho → falas candidatas (a primeira cujo capítulo mínimo, from_chapter de data/dialogue.json, já chegou).
## A ordem é a prioridade: a última vida (calma) vem antes de tudo; o progresso da subida, antes da festa.
const LINES: Array = [
	["last_life", ["react_last_life"]],
	["near_mark", ["react_near_mark"]],
	["new_height", ["react_new_height"]],
	["ghost_ahead", ["react_ghost_ahead"]],
	["record_pace", ["react_record_pace_duarte", "react_record_pace"]],
	["section_ss", ["react_section_ss_thalassa", "react_section_ss"]],
	["section_s", ["react_section_s_duarte", "react_section_s"]],
	["wall_perfect", ["react_wall_perfect_protocol", "react_wall_perfect"]],
	["golden_perfect", ["react_golden_perfect_thalassa", "react_golden_perfect"]],
	["sea_fury", ["react_sea_fury"]],
	["boss_final_low", ["react_boss_final_low"]],
	["boss_low", ["react_boss_low"]],
	["ascension", ["react_ascension_thalassa", "react_ascension"]],
	["weapon_max", ["react_weapon_max"]],
	["first_drone", ["react_first_drone_thalassa", "react_first_drone"]],
	["squad_full", ["react_squad_full"]],
	["comeback", ["react_comeback"]],
	["chain_max", ["react_chain_max"]],
	["revived", ["react_revived_duarte", "react_revived"]],
	["wall_rough", ["react_wall_rough"]],
	["clean_half", ["react_clean_half"]],
	["supreme", ["react_supreme_thalassa", "react_supreme"]],
	["storm_tamed", ["react_storm_tamed"]],
	["rescued", ["react_rescued_thalassa", "react_rescued"]],
	["grazes", ["react_grazes"]],
	["kills", ["react_kills"]],
	["guardian_down", ["react_guardian_down"]],
]

var game: Game
var hud: GameHud
var sim: Sim
## Liga as reações (setup: fora do bot e dos replays; os testes ligam à mão).
var active := false
## Capítulo da missão (decide quais vozes já existem na história).
var chapter: int = 1
## Traços do Profundímetro (AscentRecord.read): onde caiu da última vez e o melhor progresso (-1 = sem traço).
var last_death: float = -1.0
var best: float = -1.0
## Fantasma do recorde na partida e a parcial de referência de um trecho (Game._split_reference).
var has_ghost := false
var split_reference := Callable()
## Ids das falas ditas na missão, na ordem (os testes leem).
var said: Array[String] = []

## {gatilho: passo em que deixa de valer}.
var _armed: Dictionary = {}
## Gatilhos de estado que já armaram uma vez (não rearmam a cada passo).
var _seen: Dictionary = {}
var _from: Dictionary = {}
var _next_at: int = 0
var _calm_since: int = -1
var _radio_at: int = -1000000
var _joined := false
var _peak: float = 0.0
var _tracks := false


## Liga na partida (Game._ready, depois da cerimônia): vira filho da Game e roda no _process dela, depois dos eventos
## do quadro. A primeira fala da escolta passa a ser daqui (PowerCeremony.reactions).
func setup(p_game: Game, p_hud: GameHud) -> void:
	name = "RadioReactions"
	game = p_game
	active = not game.use_bot and game.playback == null
	var memory: Dictionary = game.ascent_memory if not game.ascent_memory.is_empty() \
			else AscentRecord.read(SaveManager.data, game.ascent_key)
	bind(game.sim, p_hud, memory)
	has_ghost = game.get("_ghost_sim") != null
	split_reference = Callable(game, "_split_reference")
	var ceremony := game.get("_ceremony") as PowerCeremony
	if ceremony != null:
		ceremony.reactions = self
	game.add_child(self)


## Partida e HUD (sem Game, nos testes de regra): missão, capítulo, traços e a tabela das falas.
func bind(p_sim: Sim, p_hud: GameHud, memory: Dictionary = {}) -> void:
	sim = p_sim
	hud = p_hud
	chapter = int(sim.mission.get("chapter", 1))
	last_death = float(memory.get("last_death", -1.0))
	best = float(memory.get("best", -1.0))
	_tracks = AscentRecord.tracks(sim.mission)
	_from.clear()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue.json"))
	var rows: Array = parsed if typeof(parsed) == TYPE_ARRAY else []
	for row: Variant in rows:
		var r := row as Dictionary
		if String(r.get("id", "")).begins_with("react_"):
			_from[String(r["id"])] = int(r.get("from_chapter", 1))


func _process(_delta: float) -> void:
	if game != null and not game.paused:
		update()


# --- Gatilhos ------------------------------------------------------------------------------------------------

## Cada evento da Sim (Game._on_event, depois da cerimônia).
func on_event(ev: Dictionary) -> void:
	if not active or sim == null:
		return
	var local := _local(int(ev.get("player", 0)))
	match StringName(String(ev.get("type", ""))):
		&"player_hit":
			if int(ev.get("hull", 0)) == 1 and sim.player.max_hull > 1 and not bool(ev.get("down", false)):
				arm("last_life")
		&"revive":
			arm("revived")
		&"wall_clear":
			arm("wall_perfect" if bool(ev.get("perfect", false)) else "wall_rough")
		&"golden_end":
			if bool(ev.get("perfect", false)):
				arm("golden_perfect")
		&"section_clear":
			_on_section(ev)
		&"orb":
			var ship := _ship(int(ev.get("player", 0)))
			if local and bool(ev.get("up", false)) and ship != null and int(ev.get("level", 0)) >= ship.max_level():
				arm("weapon_max")
		&"ascend":
			if local:
				arm("ascension")
		&"drone_join":
			if local:
				if takes_join(ev):
					arm("first_drone")
				_joined = true
				if int(ev.get("count", 0)) >= SimSquad.MAX:
					arm("squad_full")
		&"power_recapture":
			if local:
				arm("comeback")
		&"sea_state":
			if is_fury(ev.get("state", "")) and not is_fury(ev.get("prev", "")):
				arm("sea_fury")
		&"power":
			if int(ev.get("tier", 1)) >= 3 and local:
				arm("supreme")
		&"weather_mastered":
			arm("storm_tamed")
		&"boss_dead":
			if not bool(ev.get("final", false)):
				arm("guardian_down")


## A primeira entrada da escolta na missão é desta fala (a cerimônia não diz o "Atlante na escolta!" por cima), se
## ela pode sair logo: fora do intervalo, num respiro e com o rádio livre. Senão a cerimônia fala na hora, como na 1.41.
func takes_join(ev: Dictionary) -> bool:
	if not active or _joined or sim == null or hud == null or not _local(int(ev.get("player", 0))):
		return false
	var panel := hud.get("_radio_panel") as Control
	return sim.frame >= _next_at and calm(sim) and (panel == null or not panel.visible) \
			and not line_for("first_drone").is_empty()


## Rank do Mar no topo ("Fúria"): aceita o nome (pt ou en, com ou sem acento) ou o índice 4 (Calmo a Fúria).
static func is_fury(state: Variant) -> bool:
	if typeof(state) == TYPE_INT or typeof(state) == TYPE_FLOAT:
		return int(state) >= 4
	var s := String(state).to_lower()
	return s.begins_with("fur") or s.begins_with("fúr")


func arm(trigger: String) -> void:
	if sim != null and not _spent(trigger):
		_armed[trigger] = sim.frame + STALE


func armed(trigger: String) -> bool:
	return _armed.has(trigger)


func _on_section(ev: Dictionary) -> void:
	var grade := String(ev.get("grade", ""))
	if grade == "SS":
		arm("section_ss")
	elif grade == "S":
		arm("section_s")
	var i := int(ev.get("index", 0))
	if not split_reference.is_valid() or i >= AscentRecord.SECTIONS - 1:
		return
	var delta: Variant = AscentRecord.split_delta(int(ev.get("score", 0)), int(split_reference.call(i)))
	if delta != null and int(delta) > 0:
		arm("ghost_ahead" if i == 2 and has_ghost else "record_pace")


## Gatilhos de estado: armam uma vez quando a condição chega.
func _watch() -> void:
	_peak = maxf(_peak, sim.progress()) if _tracks else 0.0
	if last_death >= AscentRecord.MIN_MARK and _peak > last_death:
		_once("near_mark")
	if best >= AscentRecord.MIN_MARK and best < 1.0 and _peak > best:
		_once("new_height")
	if _tracks and _peak >= CLEAN_HALF and sim.scoring.hull_lost == 0:
		_once("clean_half")
	if sim.scoring.multiplier() >= Scoring.MAX_MULT:
		_once("chain_max")
	if sim.scoring.grazes >= GRAZES:
		_once("grazes")
	if sim.scoring.kills >= KILLS:
		_once("kills")
	if sim.rescued >= RESCUED:
		_once("rescued")
	var b := sim.boss
	var fighting := b != null and (b.state == SimBoss.State.FIGHT or b.state == SimBoss.State.DUEL) and b.max_hp > 0.0
	if fighting:
		var left := b.hp / b.max_hp
		var machine := not String(b.def.get("sprite", "")).begins_with("nautolan")
		if b.is_final and machine and left <= BOSS_FINAL_LOW:
			_once("boss_final_low")
		elif left <= BOSS_LOW:
			_once("boss_low")
	else:
		_armed.erase("boss_low")
		_armed.erase("boss_final_low")
	if sim.player.hull > 1:
		_armed.erase("last_life")


func _once(trigger: String) -> void:
	if not _seen.has(trigger):
		_seen[trigger] = true
		arm(trigger)


# --- Fala ------------------------------------------------------------------------------------------------------

## Um passo de vista: gatilhos de estado, validade, respiro e, se der, a fala de maior prioridade.
func update() -> void:
	if not active or sim == null or hud == null:
		return
	_watch()
	for trigger: String in _armed.keys():
		if sim.frame > int(_armed[trigger]):
			_armed.erase(trigger)
	var panel := hud.get("_radio_panel") as Control
	if panel != null and panel.visible:
		_radio_at = sim.frame
	if not calm(sim):
		_calm_since = -1
		return
	if _calm_since < 0:
		_calm_since = sim.frame
	if _armed.is_empty() or sim.frame < _next_at or sim.frame - _calm_since < HOLD or sim.frame - _radio_at < QUIET:
		return
	var id := pick()
	if id.is_empty():
		return
	hud.show_radio(id)
	said.append(id)
	_armed.clear()
	_next_at = sim.frame + COOLDOWN
	_radio_at = sim.frame


## Respiro mensurável (ver o cabeçalho).
static func calm(s: Sim) -> bool:
	if s.finished or not s.player.alive or not s.offer.is_empty() or s.stage.sections.wall_end >= 0 \
			or s.stage.golden.active():
		return false
	if s.boss != null and s.boss.state == SimBoss.State.ENTER:
		return false
	return s.enemy_bullets.count <= BREATHER_BULLETS and quiet_ahead(s, AHEAD)


## Nada do roteiro que traga perigo ou fale no rádio nos próximos `frames` passos de fase (o relógio da fase para com
## o chefe na tela, como o roteiro), nem o aviso do próximo objetivo.
static func quiet_ahead(s: Sim, frames: int) -> bool:
	var st := s.stage
	for i: int in range(st.index, st.events.size()):
		var ev := st.events[i] as Dictionary
		if float(ev.get("t", 0.0)) * 60.0 - st.frame > frames:
			break
		# Ramo da Bifurcação que não foi o escolhido nunca chega; antes da escolha, os dois contam.
		if String(ev.get("op", "")) in AHEAD_OPS and (st.fork.branch == &"" or SimFork.runs(ev, st.fork.branch)):
			return false
	var goals := s.objectives
	if goals.enabled and goals.current.is_empty() and goals.next < goals.schedule.size():
		var at := float((goals.schedule[goals.next] as Dictionary).get("t", 0.0)) * 60.0
		if at - st.frame <= frames:
			return false
	return true


## A fala do gatilho armado de maior prioridade ("" = nenhuma que ainda caiba).
func pick() -> String:
	for entry: Array in LINES:
		if _armed.has(entry[0]):
			var id := line_for(String(entry[0]))
			if not id.is_empty():
				return id
	return ""


## A fala do gatilho para este capítulo, ainda não dita ("" = nenhuma).
func line_for(trigger: String) -> String:
	for entry: Array in LINES:
		if entry[0] != trigger:
			continue
		for id: String in entry[1]:
			if chapter >= int(_from.get(id, 1)) and not id in said:
				return id
			if chapter >= int(_from.get(id, 1)):
				return ""
	return ""


## Gatilho já gasto: a fala dele para este capítulo já foi dita.
func _spent(trigger: String) -> bool:
	return line_for(trigger).is_empty()


func _local(who: int) -> bool:
	if game == null or sim == null or sim.wing == null:
		return who == 0
	return who == (1 if game.call("_my_ship") == sim.wing else 0)


func _ship(who: int) -> SimPlayer:
	return sim.wing if who == 1 and sim.wing != null else sim.player
