class_name ShipReveal
extends Control
## Cerimônia de aeronave nova (uma vez por nave, perfil "seen.reveals"): a tela escurece, a silhueta preta da nave
## aparece, raios de luz, clarão e a nave se revela com impacto; faixa "NOVA NAVE", o nome e os três poderes
## surgindo um a um, com ícone. Dura no máximo DURATION; tocar, clicar ou apertar qualquer botão pula. Só enfeite:
## a nave já é do jogador e o save já foi gravado antes de a cerimônia começar (a lógica nunca espera por ela).
## "Reduzir movimento": sem tela escura em fade, raios, clarão nem tremida; um cartão estático por um instante.

signal finished

## Duração total (segundos), do primeiro quadro ao fim do fade de saída.
const DURATION := 2.4
const REDUCED_TIME := 1.2

var ship_id: String = ""

var _name_key: String = ""

var _tween: Tween
var _done: bool = false
var _dim: ColorRect
var _view: ListScreen.ShipView
var _name: Label
var _powers: Array[Control] = []


## Primeira nave aberta cuja cerimônia ainda não passou ("" se nenhuma). Prefere as que não são premium: as premium
## da Steam entram na conta de uma vez e não merecem fila de cerimônias.
static func pending(profile: Dictionary) -> String:
	var seen: Array = (profile.get("seen", {}) as Dictionary).get("reveals", [])
	var first := ""
	for ship: Variant in profile["unlocked"]["ships"]:
		var id := String(ship)
		if seen.has(id):
			continue
		if not _is_premium(id):
			return id
		if first.is_empty():
			first = id
	return first


static func _is_premium(id: String) -> bool:
	for row: Variant in DB.rows("ships"):
		if String((row as Dictionary)["id"]) == id:
			return (row as Dictionary).has("premium")
	return false


## Todas as naves abertas passam a ter a cerimônia feita (só a primeira pendente toca). Devolve se mudou algo.
static func mark_done(profile: Dictionary) -> bool:
	if not profile.has("seen"):
		profile["seen"] = {}
	var seen: Array = (profile["seen"] as Dictionary).get("reveals", [])
	var changed := false
	for ship: Variant in profile["unlocked"]["ships"]:
		if not seen.has(String(ship)):
			seen.append(String(ship))
			changed = true
	profile["seen"]["reveals"] = seen
	return changed


## Cor e nível dos efeitos pela raridade da nave (comum e rara: 3; épica e lendária: 4).
static func tier_of(rarity: int) -> int:
	return 4 if rarity >= CommandKit.LEGENDARY else 3


func start(id: String, def: Dictionary) -> void:
	ship_id = id
	_name_key = String(def["name_key"])
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	focus_mode = Control.FOCUS_ALL
	var rarity := ShipsScreen.ship_rarity(def)
	var color := CommandKit.rarity_color(rarity)
	var calm := UiFx.reduced()
	_dim = ColorRect.new()
	_dim.name = "Dim"
	_dim.color = Color(0.0, 0.01, 0.03, 0.9 if calm else 0.0)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(col)
	_view = ListScreen.ShipView.new()
	_view.ship = StringName(id)
	_view.zoom = 3
	_view.dim = not calm
	_view.modulate = Color.WHITE if calm else Color.BLACK
	_view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(_view)
	var title := UiTheme.heading(tr("ships.new_ship"), 14)
	title.add_theme_color_override("font_color", color)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.modulate.a = 1.0 if calm else 0.0
	col.add_child(title)
	_name = UiTheme.heading(tr(String(def["name_key"])), 20)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.modulate.a = 1.0 if calm else 0.0
	col.add_child(_name)
	var table := DB.table("powers")
	for tier: int in [1, 2, 3]:
		var power: Dictionary = table.get(StringName("%s_%d" % [id, tier]), {})
		if power.is_empty():
			continue
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := TextureRect.new()
		icon.texture = SpriteBank.texture(String(power.get("icon", "")))
		icon.custom_minimum_size = Vector2(24, 24)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
		var label := UiTheme.label(tr(String(power.get("name_key", ""))), 13,
				UiTheme.GOLD if tier >= 3 else UiTheme.WHITE)
		row.add_child(label)
		row.name = "Power_%d" % tier
		row.modulate.a = 1.0 if calm else 0.0
		col.add_child(row)
		_powers.append(row)
	# Entra no ar um quadro depois, com o tamanho já resolvido (centros e escalas dependem do layout).
	await get_tree().process_frame
	if _done or not is_inside_tree():
		return
	_view.pivot_offset = _view.size * 0.5
	if calm:
		_sfx("ui_reveal")
		_tween = create_tween()
		_tween.tween_interval(REDUCED_TIME)
		_tween.tween_callback(_finish)
		return
	_play(color, rarity)


func _play(color: Color, rarity: int) -> void:
	var tier := tier_of(rarity)
	var at := Celebrate.global_center(_view)
	_view.scale = Vector2(0.8, 0.8)
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_dim, "color:a", 0.9, 0.25)
	_tween.tween_property(_view, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(func() -> void:
		_sfx("ui_unlock")
		Celebrate.rays(at, color, 1.0, tier)).set_delay(0.2)
	# Clarão e revelação com impacto.
	_tween.tween_callback(func() -> void:
		_sfx("ui_reveal")
		Celebrate.flash(Color.WHITE, 0.8, 0.3)
		_view.dim = false
		_view.modulate = Color.WHITE
		_view.scale = Vector2(1.3, 1.3)
		_view.queue_redraw()
		Celebrate.burst(at, color, tier)
		Celebrate.shake(_view, 6.0, 0.25)
		Celebrate.banner(tr("ships.new_ship"), tr(_name_key), color, tier)).set_delay(0.8)
	_tween.tween_property(_view, "scale", Vector2.ONE, 0.2).set_delay(0.82).set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)
	_tween.tween_property(_name, "modulate:a", 1.0, 0.2).set_delay(0.95)
	for i: int in _powers.size():
		var row := _powers[i]
		var start_at := 1.15 + 0.25 * i
		_tween.tween_property(row, "modulate:a", 1.0, 0.18).set_delay(start_at)
		_tween.tween_callback(func() -> void:
			_sfx("ui_hover")
			row.pivot_offset = row.size * 0.5
			row.scale = Vector2(1.2, 1.2)
			create_tween().tween_property(row, "scale", Vector2.ONE, 0.15)).set_delay(start_at)
	_tween.tween_callback(_finish).set_delay(DURATION - 0.15)


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and (event as InputEventMouseButton).pressed) \
			or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed) \
			or (event is InputEventKey and (event as InputEventKey).pressed):
		accept_event()
		_finish()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
		get_viewport().set_input_as_handled()
		_finish()


## Fecha já (fim natural ou toque para pular).
func _finish() -> void:
	if _done:
		return
	_done = true
	if _tween != null and _tween.is_valid():
		_tween.kill()
	finished.emit()
	var out := create_tween()
	out.tween_property(self, "modulate:a", 0.0, 0.12)
	out.tween_callback(queue_free)


## Toca o som por id; id sem arquivo (sons gerados à parte) fica mudo, sem erro.
static func _sfx(id: String) -> void:
	AudioManager.play_ui(id)
