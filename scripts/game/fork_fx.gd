class_name ForkFx
extends RefCounted
## Vista da Bifurcação no Game (1.45, plano .ai/09 item S; SimFork): liga os eventos fork_* da Sim aos portões no
## cenário (ForkGates, filho do WorldView logo abaixo dos itens), às placas do HUD (HudFork) e ao som da escolha
## (fx_fork_calm e fx_fork_deep, tools/mix_alert_audio.py). O nome do trecho III do ramo sai na faixa dos trechos
## (HudSections, pelo section_start de sempre) e o garfo no trilho é do Profundímetro (HudDepthGauge).
##
## Só vista: nunca escreve na Sim.

## Volumes (dB): a abertura (sonar, como os marcos) e a escolha de cada ramo (a Funda é mais grave e precisa de mais).
const OPEN_DB := -6.0
const CALM_DB := -3.0
const DEEP_DB := 0.0

var gates: ForkGates
var signs: HudFork
var _sim: Sim


func setup(sim: Sim, world: WorldView, hud: GameHud, reduce_flashes: bool, reduce_motion: bool) -> void:
	_sim = sim
	if gates == null:
		gates = ForkGates.new()
		world.add_child(gates)
		var items := world.get("_items") as Node
		if items != null:
			# Logo abaixo dos itens: pérolas e cápsulas leem por cima da pedra (e a Corrente Dourada segue acima deles).
			world.move_child(gates, items.get_index())
	gates.reduce_flashes = reduce_flashes
	gates.reduce_motion = reduce_motion
	gates.setup(sim)
	if signs == null:
		signs = HudFork.new()
		hud.add_child(signs)
	signs.reduced = reduce_motion
	signs.setup(sim, hud)


func on_event(ev: Dictionary) -> void:
	if gates == null:
		return
	match StringName(ev["type"]):
		&"fork_open":
			signs.open()
			AudioManager.play("fx_sonar", 0.8, 0.0, OPEN_DB)
		&"fork_chosen":
			gates.on_event(ev)
			signs.chosen(int(ev.get("side", 0)))
			var deep := StringName(String(ev.get("branch", ""))) == SimFork.DEEP
			AudioManager.play_priority("fx_fork_deep" if deep else "fx_fork_calm", 1.0, 0.0, DEEP_DB if deep else CALM_DB)
			Settings.vibrate(30 if deep else 18, 0.4, 0)


## A cada quadro: os portões e as placas.
func update(delta: float) -> void:
	if gates == null:
		return
	gates.tick(delta)
	signs.tick(delta)
