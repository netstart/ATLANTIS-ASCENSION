class_name HudLives
extends HBoxContainer
## Casco no HUD da partida (GameHud): um ícone da nave por casco (ou um ícone e "×N" quando passa de MAX_ICONS).
## Perder pisca coral; ganhar pisca verde; o último casco fica coral. Só mexe nos ícones quando o casco muda.

const ICON := 15.0
const MAX_ICONS := 6

var reduced := false
var _icons: Array[TextureRect] = []
var _count: Label
var _shown: int = -1
var _max: int = -1


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 3)
	_count = UiTheme.heading("", UiTheme.SMALL_SIZE, UiTheme.TEXT)
	_count.visible = false
	add_child(_count)


## Uma vez por quadro. Devolve true quando os ícones foram refeitos (a largura mudou: o HUD reposiciona o topo).
func refresh(sim: Sim) -> bool:
	var hull := maxi(0, sim.player.hull)
	var max_hull := maxi(1, sim.player.max_hull)
	var rebuilt := false
	if max_hull != _max:
		_max = max_hull
		_rebuild(sim)
		_shown = -1
		rebuilt = true
	if hull == _shown:
		return rebuilt
	var lost := _shown > hull
	var gained := _shown >= 0 and hull > _shown
	var before := _shown
	_shown = hull
	if _count.visible:
		_count.text = "×%d" % hull
		_count.add_theme_color_override("font_color", UiTheme.CORAL if hull <= 1 else UiTheme.TEXT)
		return rebuilt
	for i: int in range(_icons.size()):
		var icon := _icons[i]
		var alive := i < hull
		icon.modulate = Color.WHITE if alive else Color(0.35, 0.45, 0.6, 0.35)
		if reduced:
			continue
		if lost and i >= hull and i < before:
			HudKit.flash_icon(icon, Color(2.0, 0.5, 0.6, 1.0), Color(0.35, 0.45, 0.6, 0.35))
		elif gained and alive and i >= before:
			HudKit.flash_icon(icon, Color(0.8, 2.0, 1.2, 1.0), Color.WHITE)
	# Último casco: o ícone que sobra fica coral (perigo).
	if hull == 1 and not _icons.is_empty():
		_icons[0].modulate = Color(1.0, 0.55, 0.62)
	return rebuilt


func _rebuild(sim: Sim) -> void:
	for icon: TextureRect in _icons:
		remove_child(icon)
		icon.queue_free()
	_icons.clear()
	var n := _max if _max <= MAX_ICONS else 1
	for i: int in range(n):
		var icon := HudKit.life_icon(HudKit.life_texture(sim), ICON)
		add_child(icon)
		_icons.append(icon)
	_count.visible = _max > MAX_ICONS
	move_child(_count, -1)
