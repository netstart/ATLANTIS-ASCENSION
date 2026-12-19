class_name MasteryStrip
extends PanelContainer
## Maestria das armas principais na aba Armas da Oficina (1.44; WeaponMastery): as quatro armas que a nave pega nos
## orbes da partida, cada uma com o nível, a barra do nível e "340/500 → nível 4" (no 10, "Mestre"). Em cima, uma
## linha diz como a maestria sobe e o que ela dá. Só lê o save; arma ainda sem abate aparece no nível 1, apagada.
## Duas colunas sempre: cabe em 270 de largura com os nomes mais longos (ru, fr) e no painel largo do PC.

const COLUMNS := 2
const BAR_HEIGHT := 5.0
const ICON := 14.0

var _grid: GridContainer


func _init(profile: Dictionary = {}) -> void:
	name = "Mastery"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := UiTheme.chamfer(Color(UiTheme.ABYSS, 0.45), Color(UiTheme.GOLD, 0.26), 1, 5)
	box.content_margin_left = 6
	box.content_margin_right = 6
	box.content_margin_top = 4
	box.content_margin_bottom = 6
	add_theme_stylebox_override("panel", box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	var title := _wrap(UiTheme.heading(tr("mastery.title").to_upper(), UiTheme.SMALL_SIZE, UiTheme.GOLD))
	title.name = "Title"
	col.add_child(title)
	var hint := _wrap(UiTheme.label(tr("mastery.hint"), UiTheme.SMALL_SIZE, UiTheme.TEXT_DIM))
	hint.name = "Hint"
	col.add_child(hint)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 6)
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_grid)
	var bold := UiTheme.bold_font()
	if bold != null:
		title.add_theme_font_override("font", bold)
	for weapon: StringName in WeaponMastery.WEAPONS:
		_grid.add_child(_chip(weapon, WeaponMastery.xp(profile, weapon), bold))


static func _wrap(node: Label) -> Label:
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


func _chip(weapon: StringName, xp: int, bold: Font) -> Control:
	var tint := ResultsMastery.color_of(weapon)
	var started := xp > 0
	var cell := VBoxContainer.new()
	cell.name = "Weapon_" + String(weapon)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_constant_override("separation", 2)
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.modulate.a = 1.0 if started else 0.6
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 4)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(head)
	var icon := TextureRect.new()
	icon.texture = SpriteBank.generated("pickups/orb_" + String(weapon))
	icon.custom_minimum_size = Vector2(ICON, ICON)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(icon)
	var label := _wrap(UiTheme.label(tr("weapon." + String(weapon)), UiTheme.SMALL_SIZE, UiTheme.WHITE))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(label)
	var badge := UiTheme.label(tr("mastery.level_short") % WeaponMastery.level_of(xp), UiTheme.SMALL_SIZE, tint)
	badge.name = "Level"
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(badge)
	if bold != null:
		label.add_theme_font_override("font", bold)
		badge.add_theme_font_override("font", bold)
	var bar := Control.new()
	bar.name = "Bar"
	bar.custom_minimum_size = Vector2(0, BAR_HEIGHT)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, bar.size)
		bar.draw_rect(r, Color(UiTheme.DEEP_BLUE, 0.9))
		var fill := WeaponMastery.fraction(xp)
		if fill > 0.0:
			bar.draw_rect(Rect2(r.position, Vector2(maxf(2.0, r.size.x * fill), r.size.y)), tint)
		bar.draw_rect(r, Color(tint, 0.55), false, 1.0))
	cell.add_child(bar)
	var progress := _wrap(UiTheme.label(ResultsMastery.progress_text(xp), UiTheme.SMALL_SIZE, UiTheme.TEXT))
	progress.name = "Progress"
	cell.add_child(progress)
	return cell


## Rótulos (testes de leiaute).
func labels() -> Array[Label]:
	var out: Array[Label] = []
	for node: Node in find_children("*", "Label", true, false):
		out.append(node as Label)
	return out
