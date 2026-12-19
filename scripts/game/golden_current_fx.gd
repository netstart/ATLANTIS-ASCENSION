class_name GoldenCurrentFx
extends RefCounted
## Vista da Corrente Dourada no Game (1.44, plano .ai/09 item P; SimGolden): liga os eventos golden_* da Sim ao
## desenho (GoldenView, filho do WorldView logo acima dos itens), à faixa e ao contador do HUD (HudSections) e aos sons
## (tools/mix_alert_audio.py). A variação clara da trilha é do MusicDirector; a fala do rádio, do RadioReactions.
##
## Só vista: nunca escreve na Sim. Peixe acertado: um sino que sobe um grau da escala maior da trilha por peixe (o
## cardume "canta"); a explosão comum do abate não toca para ele (consumes_kill).

## Volumes (dB) dos sons e os graus do sino do peixe antes de voltar à tônica (uma oitava).
const START_DB := -3.0
const HIT_DB := -7.0
const END_DB := -4.0
const PERFECT_DB := -1.0
const MEDAL_DB := -4.0
const HIT_DEGREES := 8
## Nota do sino do peixe no arquivo (Lá) e o modo da escala quando a trilha não tem tom.
const HIT_ROOT := 9

var view: GoldenView
var _sim: Sim
var _hud: GameHud
var _world: WorldView


func setup(sim: Sim, world: WorldView, hud: GameHud, reduce_flashes: bool, reduce_motion: bool) -> void:
	_sim = sim
	_world = world
	_hud = hud
	if view == null:
		view = GoldenView.new()
		world.add_child(view)
		var items := world.get("_items") as Node
		if items != null:
			world.move_child(view, items.get_index() + 1)
	view.reduce_flashes = reduce_flashes
	view.reduce_motion = reduce_motion
	view.setup(sim)
	view.visible = false


## O abate é de um peixe-luz (o Game pula a explosão e o tranco dele).
static func consumes_kill(ev: Dictionary) -> bool:
	return StringName(String(ev.get("id", ""))) == SimGolden.FISH


func on_event(ev: Dictionary) -> void:
	if view == null:
		return
	view.on_event(ev)
	match StringName(ev["type"]):
		&"golden_start":
			_hud.sections().golden_start()
			AudioManager.play_priority("fx_golden_start", 1.0, 0.0, START_DB)
			Settings.vibrate(20, 0.3, 0)
		&"golden_hit":
			AudioManager.play("fx_golden_hit", hit_pitch(int(ev.get("hit", 1)), _track()), 0.0, HIT_DB)
		&"golden_end":
			var perfect := bool(ev.get("perfect", false))
			_hud.sections().golden_end(int(ev.get("hit", 0)), int(ev.get("total", 0)), perfect,
					int(ev.get("bonus", 0)), int(ev.get("orichalcum", 0)))
			AudioManager.play_priority("fx_golden_perfect" if perfect else "fx_golden_end", 1.0, 0.0,
					PERFECT_DB if perfect else END_DB)
			if perfect:
				Settings.vibrate(40, 0.5, 0)
		&"golden_medal":
			_world.fx.popup(ev.get("pos", Vector2.ZERO), int(ev.get("value", 0)), UiTheme.GOLD)
			AudioManager.play("coin_medal", 1.25, 0.0, MEDAL_DB)
			AudioManager.play("fx_golden_hit", 0.5, 0.0, MEDAL_DB)


## A cada quadro: o pulso no tempo da trilha (com grade, pela posição da música; sem ela, o do cardume na Sim), o
## desenho e o contador do cardume.
func update(delta: float) -> void:
	if view == null:
		return
	var golden := _sim.stage.golden
	var beats := -1.0
	var info := _track()
	var pos := AudioManager.music_position()
	if golden.active() and bool(info.get("grid", false)) and pos >= 0.0:
		beats = (pos - float(info.get("offset", 0.0))) * float(info["bpm"]) / 60.0
	elif golden.active():
		beats = golden.pulse(_sim)
	if beats >= 0.0:
		view.beat_phase = fposmod(beats, 1.0)
		view.beat_index = floori(beats)
	view.tick(delta)
	_hud.sections().golden_count(golden.hit, golden.total, golden.active())


func _track() -> Dictionary:
	return MusicTheory.track(AudioManager.music_id())


## Altura do sino do `hit`-ésimo peixe: um grau da escala da trilha acima do anterior, da tônica à oitava, e então
## recomeça; trilha sem tom: maior em Lá. Desce uma quarta do arquivo para caber de ~Mi4 a Lá5 (agudo demais chia).
static func hit_pitch(hit: int, info: Dictionary) -> float:
	var root := MusicTheory.root_of(String(info.get("key", "")))
	var mode := String(info.get("mode", "major"))
	var shift := MusicTheory.key_shift(HIT_ROOT, root) if root >= 0 else 0
	return MusicTheory.pitch_for(shift - 5 + MusicTheory.degree_semitones(mode, (maxi(1, hit) - 1) % HIT_DEGREES))
