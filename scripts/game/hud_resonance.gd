class_name HudResonance
extends Control
## Anel da Ressonância no botão de PODER (1.44; SimResonance, revisão 14): um aro fino em jade, entre o anel da
## Corrente (HudKit.draw_power) e a borda do botão, que enche com a essência da nave deste aparelho
## (SimPlayer.essence_frac). No nível novo o aro fecha cheio, brilha e volta a encher do zero. Também liga a
## essência no campo (EssenceView). A legenda e o som do nível são da PowerCeremony (Rank.RESONANCE).
## "Reduzir movimento": o aro anda direto para a carga real e não brilha.

## Unidades do anel por segundo que o desenho anda até a carga real.
const FILL_RATE := 1.6
## Degraus do aro: redesenho só na troca de degrau.
const STEPS := 64
const WIDTH := 1.6
## Tempo do brilho do nível novo (s).
const PULSE := 0.45

var reduced := false
var game: Game
var _shown: float = 0.0
var _q: int = -1
var _level: int = 0
var _pulse: float = 0.0


## Entra no botão de PODER do `hud` e põe a essência no `world`.
func attach(p_game: Game, hud: GameHud, world: WorldView) -> void:
	game = p_game
	reduced = UiFx.reduced()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.power_button().add_child(self)
	visible = game.sim.resonance.enabled
	EssenceView.new().attach(game.sim, world)


## Raio do aro num botão `side` × `side`: entre o anel da Corrente e a borda (no grande, logo fora do anel).
static func ring_radius(c: Control, big: bool) -> float:
	var inner := HudKit.gauge_radius(c, big)
	if big:
		return inner + 4.0
	return inner + (minf(c.size.x, c.size.y) * 0.5 - inner) * 0.55


func _process(delta: float) -> void:
	if not visible or game == null or game.sim == null:
		return
	var ship: SimPlayer = game.call("_my_ship")
	if ship.resonance != _level:
		_level = ship.resonance
		_shown = 0.0
		_pulse = 0.0 if reduced else PULSE
	var frac := clampf(ship.essence_frac, 0.0, 1.0)
	_shown = frac if reduced or frac < _shown else move_toward(_shown, frac, FILL_RATE * delta)
	var q := int(_shown * STEPS + 0.0001)
	if _pulse > 0.0:
		_pulse = maxf(0.0, _pulse - delta)
		queue_redraw()
	elif q != _q:
		_q = q
		queue_redraw()


func _draw() -> void:
	var btn := get_parent() as PowerButton
	var big := btn != null and btn.big
	var o := HudKit.gauge_center(self, big)
	var r := ring_radius(self, big)
	draw_arc(o, r, 0.0, TAU, 48, Color(EssenceView.COLOR, 0.16), WIDTH, true)
	if _pulse > 0.0:
		var u := _pulse / PULSE
		draw_arc(o, r, 0.0, TAU, 48, Color(EssenceView.COLOR.lerp(Color.WHITE, 0.4), u), WIDTH + 1.2 * u, true)
		return
	if _shown > 0.0:
		draw_arc(o, r, -PI * 0.5, -PI * 0.5 + TAU * _shown, maxi(3, int(48 * _shown)), EssenceView.COLOR, WIDTH, true)
