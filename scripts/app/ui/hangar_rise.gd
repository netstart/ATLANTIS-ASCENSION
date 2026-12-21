class_name HangarRise
extends Control
## Subida do hangar com cerimônia (1.43, plano .ai/09 Pilar G4): ao evoluir a nave na Oficina, a peça nova da pintura
## se monta em câmera lenta — a MESMA peça que o jogador viu em holograma ciano durante a fase (Pilar D2, PowerFx.
## draw_holo com shaders/ship_hologram.gdshader, sem arte nova). Fecha o laço "vi, quis, conquistei".
##
## Sequência (1,5 s; nível 5, 2 s; a Ascendida, nível 10, 2,5 s e em ouro; o UpgradeFx soma a martelada no encaixe):
##   1. a nave volta a mostrar o casco do nível anterior e a peça acende em holograma, um pouco afastada do casco, e
##      encaixa devagar enquanto uma linha de varredura desce pela nave (som power_hangar_holo);
##   2. a peça vira pintura de verdade: clarão branco na forma da peça, centelhas saindo dela, a onda da ShipView
##      (no 10, os raios de ouro), a trava de metal e o acorde que sobe um semitom por nível (power_hangar_lock; no
##      10, power_hangar_crown e a vinheta);
##   3. o selo "Nível N" do palco estala com o número novo e a legenda "NÍVEL N · <peça>" salta (no 10, mais o título
##      "Nave Ascendida!"); no fim as legendas somem e o palco fica igual ao de uma Oficina aberta agora.
## Um toque (ou A/B, Enter, Esc) pula para o fim e não chega aos botões. "Reduzir movimento": sem câmera lenta, o
## estado final na hora, legendas paradas e o som. "Reduzir flashes": sem clarão branco nem tremular do holograma.
## Só apresentação: a compra e o débito continuam na Economy (HangarScreen._upgrade_ship), antes da cerimônia.
## Filha da ShipView do palco (mesmo retângulo e mesma flutuação da nave).

## A peça virou pintura (o encaixe): o martelo do UpgradeFx dispara aqui. `animated` falso: pulou ou reduzir movimento.
signal solidified(animated: bool)

## Fim da sequência e quando a peça vira pintura, encaixa o número e salta a legenda (s): comum e Ascendida.
const TIME := 1.5
const MILESTONE_TIME := 2.0
const CROWN_TIME := 2.5
const SOLID := 0.55
const MILESTONE_SOLID := 0.7
const CROWN_SOLID := 1.0
const POP_DELAY := 0.12
const CAPTION_DELAY := 0.22
## Holograma acende; a varredura desce de SCAN_FROM até a peça virar pintura; as legendas somem nos últimos FADE s.
const HOLO_IN := 0.2
const SCAN_FROM := 0.1
const FADE := 0.25
## Clarão branco da peça e voo das centelhas (s).
const FLASH := 0.32
const SPARK_TIME := 0.7
const SPARKS := 10
## Afastamento da peça no começo (fração do tamanho) que se fecha até encaixar.
const SPREAD := 0.16
const CYAN := Vector3(0.35, 0.95, 1.0)
const GOLD := Vector3(1.0, 0.84, 0.4)
## Coroa da Ascendida: o ouro novo quase não muda a forma do casco (é acabamento), então o holograma mostra a nave
## inteira fraca, com a borda acesa, e as peças novas reforçadas, contando também o que só mudou de cor
## (shaders/ship_hologram.gdshader hull_outline, part_boost e color_diff).
const CROWN_OUTLINE := 0.3
const CROWN_BOOST := 2.0
const CROWN_COLOR_DIFF := 3.0
## Salto do selo "Nível N": pico de 1 + BADGE_POP, crescendo a partir do lado longe do nome da nave.
const BADGE_POP := 0.22
const BADGE_POP_TIME := 0.35
## Volume do acorde e da varredura (dB); o acorde sobe um semitom por nível a partir do 2.
const LOCK_DB := -2.0
const HOLO_DB := -6.0

## Cerimônias começadas desde que o jogo abriu (os testes conferem uma por subida).
static var started: int = 0

var view: ListScreen.ShipView
var level: int = 2
## "Reduzir flashes": sem clarão nem tremular.
var calm: bool = false
## "Reduzir movimento": sem câmera lenta (o estado final na hora).
var reduced: bool = false
## Selo "Nível N" do palco (estala com o número novo) e as legendas (somem no fim).
var level_badge: Control
var level_label: Label
var captions: Array[Control] = []

var _t: float = 0.0
var _art: Dictionary = {}
var _part: StringName = &""
var _solid: bool = false
var _popped: bool = false
var _done: bool = false
## Terminou porque a tela sumiu: sem som.
var _quiet: bool = false
var _holo: Control
var _fx: Control
var _holo_mat: ShaderMaterial
var _sparks: Array[Dictionary] = []


## Começa a cerimônia sobre a `view` do palco, já no nível novo `p_level` (a compra já aconteceu).
static func begin(p_view: ListScreen.ShipView, p_level: int, badge: Control, p_captions: Array[Control]) -> HangarRise:
	var rise := HangarRise.new()
	rise.view = p_view
	rise.level = p_level
	rise.level_badge = badge
	if badge != null:
		var labels := badge.find_children("*", "Label", true, false)
		rise.level_label = labels[0] as Label if not labels.is_empty() else null
	rise.captions = p_captions
	rise.reduced = UiFx.reduced()
	rise.calm = bool(Settings.get_value("reduce_flashes"))
	p_view.add_child(rise)
	return rise


## Duração da sequência deste nível.
static func duration(p_level: int) -> float:
	if p_level >= Economy.SHIP_MAX_LEVEL:
		return CROWN_TIME
	return MILESTONE_TIME if p_level == UpgradeFx.MILESTONE else TIME


static func solid_at(p_level: int) -> float:
	if p_level >= Economy.SHIP_MAX_LEVEL:
		return CROWN_SOLID
	return MILESTONE_SOLID if p_level == UpgradeFx.MILESTONE else SOLID


## Tom do acorde: um semitom por nível acima do 2 (o ouvido conta os níveis, como na cerimônia da fase).
static func lock_pitch(p_level: int) -> float:
	return pow(2.0, float(clampi(p_level, 2, Economy.SHIP_MAX_LEVEL) - 2) / 12.0)


## Encolhe a fonte das legendas para caberem em `width` (idiomas longos em 270 de largura).
static func fit_caption(pill: Control, width: float) -> void:
	for node: Node in pill.find_children("*", "Label", true, false):
		var l := node as Label
		var room := width - (pill.get_combined_minimum_size().x - l.get_combined_minimum_size().x)
		l.add_theme_font_size_override("font_size", CommandKit.fit_size(l.get_theme_font("font"), l.text, room,
				l.get_theme_font_size("font_size"), 7))


func _ready() -> void:
	name = "HangarRise"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	started += 1
	_art = SpriteBank.player(view.ship)
	_part = ShipLivery.part_at(level)
	for c: Control in captions:
		c.modulate.a = 1.0 if reduced else 0.0
	if reduced:
		_solidify(false)
		_pop_number()
		return
	view.level = level - 1
	if level_label != null:
		level_label.text = tr("hangar.level") % (level - 1)
	_holo = _layer()
	_holo_mat = PowerFx.holo_material(_art)
	_holo_mat.set_shader_parameter("holo_color", GOLD if _crown() else CYAN)
	if _crown():
		_holo_mat.set_shader_parameter("hull_outline", CROWN_OUTLINE)
		_holo_mat.set_shader_parameter("part_boost", CROWN_BOOST)
		_holo_mat.set_shader_parameter("color_diff", CROWN_COLOR_DIFF)
	_holo.material = _holo_mat
	_holo.draw.connect(_draw_holo)
	_fx = _layer()
	_fx.draw.connect(_draw_fx)
	AudioManager.play("power_hangar_holo", 1.0, 0.0, HOLO_DB, "UI")


## Está rodando (ainda não chegou ao fim nem foi pulada).
func running() -> bool:
	return not _done


## Segundos desde o começo.
func elapsed() -> float:
	return _t


## A peça já virou pintura.
func solid() -> bool:
	return _solid


## Pula para o fim: a nave no nível novo, o selo com o número novo e as legendas fora (o palco de uma Oficina
## aberta agora). Sem a onda da ShipView se a peça ainda era holograma.
func finish() -> void:
	if _done:
		return
	_done = true
	if not _solid:
		_solidify(false)
	_pop_number()
	if level_badge != null:
		level_badge.scale = Vector2.ONE
	for c: Control in captions:
		if is_instance_valid(c):
			if c.get_parent() != null:
				c.get_parent().remove_child(c)
			c.queue_free()
	captions.clear()
	queue_free()


func _input(event: InputEvent) -> void:
	if _done:
		return
	var tap := (event is InputEventMouseButton or event is InputEventScreenTouch) and event.is_pressed()
	if tap or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		finish()


func _process(delta: float) -> void:
	if _done:
		return
	if not is_visible_in_tree():
		_quiet = true
		finish()
		return
	advance(delta)


## Anda `delta` segundos na sequência (o quadro chama; os testes e as capturas também).
func advance(delta: float) -> void:
	if _done:
		return
	_t += delta
	var solid_time := solid_at(level)
	if not reduced:
		if not _solid and _t >= solid_time:
			_solidify(true)
		if not _popped and _t >= solid_time + POP_DELAY:
			_pop_number()
		_animate(solid_time)
		_holo.queue_redraw()
		_fx.queue_redraw()
	if _t >= duration(level):
		finish()


func _crown() -> bool:
	return level >= Economy.SHIP_MAX_LEVEL


func _layer() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	return c


## A peça vira pintura: a nave no nível novo, a onda da ShipView (`wave`), as centelhas e o som.
func _solidify(wave: bool) -> void:
	_solid = true
	view.level = level
	if wave:
		view.reveal()
		_spawn_sparks()
	solidified.emit(wave)
	if _quiet:
		return
	AudioManager.play_ui("kenney_part_clamp")
	if _crown():
		AudioManager.play("power_hangar_crown", 1.0, 0.0, LOCK_DB, "UI")
		AudioManager.play_jingle("kenney_jingle_ascend")
	else:
		AudioManager.play("power_hangar_lock", lock_pitch(level), 0.0, LOCK_DB, "UI")


## O selo do palco ganha o número novo.
func _pop_number() -> void:
	_popped = true
	if level_label != null:
		level_label.text = tr("hangar.level") % level


## Escala do selo (estalo com mola) e entrada e saída das legendas.
func _animate(solid_time: float) -> void:
	if level_badge != null and _popped:
		var p := clampf((_t - solid_time - POP_DELAY) / BADGE_POP_TIME, 0.0, 1.0)
		level_badge.pivot_offset = badge_pivot(level_badge)
		level_badge.scale = Vector2.ONE * (1.0 + BADGE_POP * sin(p * PI) * (1.0 - p * 0.4))
	var show := clampf((_t - solid_time - CAPTION_DELAY) / 0.3, 0.0, 1.0)
	var gone := clampf((duration(level) - _t) / FADE, 0.0, 1.0)
	for c: Control in captions:
		if not is_instance_valid(c):
			continue
		c.pivot_offset = c.size * 0.5
		c.modulate.a = minf(show, gone)
		c.scale = Vector2.ONE * (0.6 + 0.4 * _back(show))


## Pivô do salto do selo: o lado longe do nome da nave (selo ao lado do nome: a borda esquerda, ele cresce para a
## direita; selo embaixo do nome: o meio da borda de cima, ele cresce para baixo). Assim o salto nunca cobre o nome.
static func badge_pivot(badge: Control) -> Vector2:
	if badge.get_parent() is HBoxContainer:
		var after_name := badge.get_index() > 0
		return Vector2(0.0 if after_name else badge.size.x, badge.size.y * 0.5)
	return Vector2(badge.size.x * 0.5, 0.0)


## Instante do pico do salto do selo (s desde o começo).
static func badge_peak(p_level: int) -> float:
	return solid_at(p_level) + POP_DELAY + BADGE_POP_TIME * 0.5


## Curva com salto (passa de 1 e volta), como a TRANS_BACK dos selos.
static func _back(x: float) -> float:
	var c := 1.70158
	var u := x - 1.0
	return 1.0 + (c + 1.0) * u * u * u + c * u * u


## Centro e escala da nave como a ShipView a desenha (com a flutuação dela).
func _ship_xform(spread: float = 0.0) -> Transform2D:
	var bob := roundf(sin(float(view.get("_time")) * 1.6) * 2.0)
	var center := (size * 0.5 + Vector2(0.0, bob)).round()
	var z := float(view.zoom) * ListScreen.ShipView.fit(_art) * (1.0 + spread)
	return Transform2D(0.0, Vector2(z, z), 0.0, center)


## Holograma da peça (o mesmo da fase): afastado do casco no começo e encaixando; depois, o clarão e o apagar.
func _draw_holo() -> void:
	if _art.is_empty():
		return
	var solid_time := solid_at(level)
	var alpha := 0.0
	var spread := 0.0
	if _t < solid_time:
		var p := clampf((_t - HOLO_IN * 0.5) / maxf(0.01, solid_time - HOLO_IN * 0.5), 0.0, 1.0)
		spread = SPREAD * (1.0 - ease(p, 0.4))
		alpha = clampf(_t / HOLO_IN, 0.0, 1.0) / PowerFx.HOLO_ALPHA * (0.85 + 0.15 * sin(_t * 18.0))
	else:
		var f := clampf((_t - solid_time) / FLASH, 0.0, 1.0)
		if not calm:
			var col := Vector3.ONE.lerp(GOLD if _crown() else CYAN, f)
			_holo_mat.set_shader_parameter("holo_color", col)
		alpha = (1.0 - f) * (1.0 / PowerFx.HOLO_ALPHA if not calm else 0.6)
	if alpha <= 0.0:
		return
	PowerFx.draw_holo(_holo, _art, _ship_xform(spread), level - 1, level, minf(alpha, 1.0 / PowerFx.HOLO_ALPHA),
			calm)


## Linha de varredura descendo pela nave até a peça virar pintura, e as centelhas saindo da peça.
func _draw_fx() -> void:
	if _art.is_empty():
		return
	var xf := _ship_xform()
	var used: Rect2 = _art.get("used", Rect2(-24, -24, 48, 48))
	var tint := Color(GOLD.x, GOLD.y, GOLD.z) if _crown() else Color(CYAN.x, CYAN.y, CYAN.z)
	var solid_time := solid_at(level)
	if _t < solid_time:
		var p := clampf((_t - SCAN_FROM) / (solid_time - SCAN_FROM), 0.0, 1.0)
		var top := xf * used.position
		var bottom := xf * used.end
		var y := lerpf(top.y - 2.0, bottom.y + 2.0, ease(p, -1.6))
		var fade := clampf(_t / HOLO_IN, 0.0, 1.0) * (1.0 - p * 0.3)
		var x0 := top.x - 4.0
		var w := bottom.x - top.x + 8.0
		for i: int in range(6):
			var h := 3.0
			_fx.draw_rect(Rect2(x0, y - h * float(i + 1), w, h), Color(tint, 0.1 * fade * (1.0 - float(i) / 6.0)))
		_fx.draw_rect(Rect2(x0, y - 0.75, w, 1.5), Color(tint.lightened(0.5), 0.85 * fade))
	var s := (_t - solid_time) / SPARK_TIME
	if s < 0.0 or s >= 1.0:
		return
	var fade_out := 1.0 - s
	var reach := ease(s, 0.35)
	for sp: Dictionary in _sparks:
		var at: Vector2 = xf * (sp["from"] as Vector2)
		var dir: Vector2 = sp["dir"]
		var p2 := at + dir * float(sp["dist"]) * reach
		var col: Color = sp["color"]
		_fx.draw_line(p2 - dir * 3.0 * fade_out, p2, Color(col, fade_out), 1.2, true)
		_fx.draw_circle(p2, 0.6 + 0.9 * fade_out, Color(col.lightened(0.4), fade_out), true, -1.0, true)


## Centelhas de cada ponto da peça (as duas pontas nas peças em par; o centro da nave sem âncora).
func _spawn_sparks() -> void:
	var anchors := ShipLivery.anchors(view.ship)
	var points: Array[Vector2] = []
	if anchors.has(String(_part)):
		for mirror: bool in ([false] if _part in ShipLivery.CENTER else [false, true]):
			points.append(ShipLivery.point(_art, anchors[String(_part)], mirror))
	if points.is_empty():
		points.append((_art.get("used", Rect2(-24, -24, 48, 48)) as Rect2).get_center())
	var rng := RandomNumberGenerator.new()
	rng.seed = level * 7919
	var accent := ShipLivery.accent(view.ship, view.paint)
	var count := SPARKS if not calm else SPARKS / 2
	for p: Vector2 in points:
		for i: int in range(count):
			var a := TAU * (float(i) + rng.randf_range(-0.3, 0.3)) / float(count)
			var gold := _crown() or i % 3 == 0
			_sparks.append({"from": p, "dir": Vector2(cos(a), sin(a)), "dist": rng.randf_range(14.0, 30.0),
					"color": UiTheme.GOLD if gold else (accent if not calm else accent.darkened(0.1))})
