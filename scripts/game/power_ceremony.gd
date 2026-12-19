class_name PowerCeremony
extends RefCounted
## "Sentir o poder" no HUD e no som (1.41, plano .ai/09 Pilar D3 a D5 e item J): a Game passa cada evento da Sim
## (on_event) e, depois de todos os eventos do quadro, chama flush(). O anel de luz e as bolhas são da PowerFx (vista).
##
## Cerimônia de nível (0,4 s): micro-pausa de 60 ms (a mesma do hitstop da Game: congela o relógio da Sim, a partida
## não muda, só atrasa; o bot, os replays e o co-op LAN não param), um tom que sobe um semitom por nível
## (power_level_up, tools/mix_power_audio.py, tocado em 2^((n-1)/12)), os pips da arma estalam e a legenda de 1 s
## "NÍVEL 3 · PULSAR". Ascensão: "ASCENSÃO", som próprio e clarão de ouro. Sobrecarga: "SOBRECARGA", clarão de ouro e
## som próprio. Um mesmo quadro pode trazer mais de um (orbe que leva à Ascensão, orbe com a Sobrecarga): fica o mais
## alto (Ascensão, Sobrecarga, nível), um por nave. Pausa, legenda e pips só para a nave deste aparelho; a da
## parceira no co-op ganha só o som (mais baixo) e o anel.
## Bolha de poder, escolta e bônus da cápsula: sons próprios, falas curtas no rádio (sem tirar uma fala que ainda está
## na tela) e um toque leve na mão.

enum Rank { NONE, RESONANCE, LEVEL, OVERDRIVE, ASCEND }

## Micro-pausa da cerimônia (s).
const PAUSE := 0.06
## Volume do tom de nível e dos sons da parceira (dB).
const TONE_DB := -3.0
const PARTNER_DB := -9.0
## Volume do som da Ressonância (macio: um a cada meio minuto não pode cansar).
const RESONANCE_DB := -8.0

var game: Game
var hud: GameHud
var caption: HudPower
## Pausa da Game (Game._hitstop_for); vazia nos testes que não querem pausa.
var hitstop := Callable()
var reduced := false
## Rádio que nota (1.42): ligado, a primeira entrada da escolta na missão é fala dele (sem o "Atlante na escolta!").
var reactions: RadioReactions

## Pedidos do quadro por nave (índice 0 ou 1): {rank, level, weapon}.
var _pending: Dictionary = {}


func setup(p_game: Game, p_hud: GameHud, p_hitstop: Callable) -> void:
	game = p_game
	hud = p_hud
	hitstop = p_hitstop
	reduced = UiFx.reduced()
	caption = HudPower.new()
	caption.reduced = reduced
	hud.add_child(caption)


func on_event(ev: Dictionary) -> void:
	var who := int(ev.get("player", 0))
	var local := _local(who)
	match StringName(String(ev.get("type", ""))):
		&"orb":
			if bool(ev.get("overdrive", false)):
				_ask(who, Rank.OVERDRIVE, ev)
			elif bool(ev.get("up", false)):
				_ask(who, Rank.LEVEL, ev)
		&"ascend":
			_ask(who, Rank.ASCEND, ev)
		&"resonance_level":
			_ask(who, Rank.RESONANCE, ev)
		&"overdrive":
			_ask(who, Rank.OVERDRIVE, ev)
		&"power_bubble":
			AudioManager.play("power_bubble", 1.0, 0.04, -6.0 if local else PARTNER_DB)
		&"power_recapture":
			AudioManager.play("power_recapture", 1.0, 0.0, -2.0 if local else PARTNER_DB)
			if local:
				HudPower.pop_pips(hud.get("_weapon_pips") as Control, reduced)
				Settings.vibrate(14, 0.3, 0)
		&"bubble_lost":
			AudioManager.play("power_bubble_lost", 1.0, 0.04, -8.0 if local else PARTNER_DB - 3.0)
		&"drone_join":
			AudioManager.play("power_drone_join", 1.0, 0.0, -4.0 if local else PARTNER_DB)
			if local and (reactions == null or not reactions.takes_join(ev)):
				_radio(tr("hud.squad_join"), RescuePodArt.HALO)
		&"drone_sacrifice":
			AudioManager.play_priority("power_drone_lost", 1.0, 0.03, -2.0 if local else PARTNER_DB)
			if local:
				_radio(tr("hud.squad_sacrifice"), UiTheme.CORAL)
				Settings.vibrate(40, 0.5, 1)
		&"pod_bonus":
			AudioManager.play("coin_medal", 1.25, 0.0, -6.0)


## Depois dos eventos do quadro: um pedido por nave, o mais alto.
func flush() -> void:
	if _pending.is_empty():
		return
	for who: int in _pending.keys():
		_perform(who, _pending[who])
	_pending.clear()


func tick(delta: float) -> void:
	caption.tick(delta)


func _ask(who: int, rank: Rank, ev: Dictionary) -> void:
	var have: Dictionary = _pending.get(who, {})
	if int(have.get("rank", Rank.NONE)) >= rank:
		return
	_pending[who] = {"rank": rank, "level": int(ev.get("level", 1)), "weapon": String(ev.get("weapon", "")),
			"upgrade": StringName(String(ev.get("upgrade", "")))}


func _perform(who: int, ask: Dictionary) -> void:
	var local := _local(who)
	var rank := int(ask["rank"])
	if rank == Rank.RESONANCE:
		_resonance(local, int(ask["level"]), ask["upgrade"])
		return
	var level := clampi(int(ask["level"]), 1, 12)
	match rank:
		Rank.ASCEND:
			AudioManager.play_priority("power_ascend", 1.0, 0.0, -1.0 if local else PARTNER_DB)
		Rank.OVERDRIVE:
			AudioManager.play_priority("power_overdrive", 1.0, 0.0, -2.0 if local else PARTNER_DB)
		_:
			# Um semitom por nível: o ouvido conta os degraus.
			AudioManager.play("power_level_up", tone_pitch(level), 0.0, TONE_DB if local else PARTNER_DB)
	if not local:
		return
	if rank != Rank.OVERDRIVE and hitstop.is_valid():
		hitstop.call(PAUSE)
	HudPower.pop_pips(hud.get("_weapon_pips") as Control, reduced)
	_place()
	match rank:
		Rank.ASCEND:
			caption.show_caption(tr("hud.ascension"), UiTheme.GOLD)
			_flash(0.32)
			Settings.vibrate(45, 0.6, 1)
		Rank.OVERDRIVE:
			caption.show_caption(tr("hud.overdrive"), UiTheme.GOLD)
			_flash(0.22)
			Settings.vibrate(25, 0.45, 0)
		_:
			caption.show_caption(level_text(level, String(ask["weapon"])), UiTheme.CYAN)
			Settings.vibrate(16, 0.35, 0)


## Nível de Ressonância (1.44, SimResonance): a variante leve da cerimônia. Sem pausa e sem os pips: o som macio
## (power_resonance, um semitom acima a cada nível, voltando na oitava), a legenda em jade "RESSONÂNCIA 3" sobre "TIRO
## MAIS LARGO" e um toque bem leve na mão. A parceira do co-op ganha só o som, mais baixo.
func _resonance(local: bool, level: int, upgrade: StringName) -> void:
	AudioManager.play("power_resonance", tone_pitch(1 + (maxi(1, level) - 1) % 12), 0.0,
			RESONANCE_DB if local else PARTNER_DB - 3.0)
	if not local:
		return
	_place()
	caption.show_caption(resonance_text(level, upgrade), EssenceView.COLOR)
	Settings.vibrate(8, 0.2, 0)


## "RESSONÂNCIA 3" e, na linha de baixo, "TIRO MAIS LARGO" (a melhoria em versalete; duas linhas para caber ao lado
## da pilha de botões em toda tela e idioma).
func resonance_text(level: int, upgrade: StringName) -> String:
	var what := ""
	match upgrade:
		&"rate":
			what = tr("resonance.rate") % roundi(SimResonance.RATE_STEP * 100.0)
		&"magnet":
			what = tr("resonance.magnet")
		&"width":
			what = tr("resonance.width")
		&"chain":
			what = tr("resonance.chain")
	return (tr("hud.resonance_caption") % level) + ("\n" + what.to_upper() if not what.is_empty() else "")


## "NÍVEL 3 · PULSAR" (o nome da arma em versalete).
func level_text(level: int, weapon: String) -> String:
	var name := tr("weapon." + weapon) if not weapon.is_empty() else ""
	return (tr("hud.level_caption") % [level, name.to_upper()]).strip_edges().trim_suffix(" ·")


## Tom do nível: 1 no nível 1, um semitom acima a cada nível.
static func tone_pitch(level: int) -> float:
	return pow(2.0, float(maxi(1, level) - 1) / 12.0)


func _local(who: int) -> bool:
	if game == null or game.sim == null:
		return who == 0
	var mine := 1 if game.sim.wing != null and game.call("_my_ship") == game.sim.wing else 0
	return who == mine


func _place() -> void:
	var avoid: Array[Rect2] = []
	for c: Control in hud.layout_controls():
		if c.is_visible_in_tree():
			avoid.append(c.get_global_rect())
	caption.place(hud.layout.get("field", Rect2(Vector2.ZERO, hud.size)), avoid)


func _flash(amount: float) -> void:
	var screen := game.get("_screen") as ScreenFx if game != null else null
	if screen != null:
		screen.flash(amount, Color(1.0, 0.85, 0.45))


## Fala curta no rádio, sem cortar uma fala que ainda está na tela.
func _radio(text: String, color: Color) -> void:
	var panel := hud.get("_radio_panel") as Control
	if panel != null and panel.visible:
		return
	hud.show_radio_text(text, color, 2.5)
