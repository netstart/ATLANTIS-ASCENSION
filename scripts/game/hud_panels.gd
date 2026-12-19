class_name HudPanels
extends Control
## Painéis modais do HUD da missão (saiu do GameHud na 1.42 para ele caber no limite de linhas): pausa, reviver depois
## da derrota e a oferta de bênçãos (plano mestre 4.11), todos de vidro no centro do campo com o véu escuro por trás
## (a ação congelada fica legível atrás). Os sinais sobem pelo GameHud, que repete os dele; os testes e o Game falam
## com o GameHud, que delega para cá.

signal revive_chosen(accept: bool)
signal blessing_chosen(index: int)
signal resume_pressed
signal restart_pressed
signal quit_pressed

## Campo na tela do HUD (GameHud.apply_layout).
var field := Rect2()

var _dim: ColorRect
var _offer_panel: PanelContainer
var _offer_title: Label
var _offer_buttons: Array[Button] = []
var _revive_panel: PanelContainer
var _revive_text: Label
var _revive_yes: Button
var _revive_no: Button
var _pause_panel: PanelContainer
var _pause_box: VBoxContainer
## Quadros em que os painéis ainda se reajustam (texto quebrado mede a altura só no quadro seguinte).
var _refit_frames: int = 0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim = ColorRect.new()
	_dim.color = Color(UiTheme.ABYSS, 0.6)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.visible = false
	add_child(_dim)
	_build_offer_panel()
	_build_revive_panel()
	_pause_panel = HudKit.glass(UiTheme.CYAN)
	_pause_box = HudKit.menu_box(_pause_panel, [["Resume", resume_pressed], ["Restart", restart_pressed],
			["Quit", quit_pressed]])
	add_child(_pause_panel)


## Painel das bênçãos: a fase congela até o jogador escolher 1 de 3.
func _build_offer_panel() -> void:
	_offer_panel = HudKit.glass(UiTheme.GOLD)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	_offer_panel.add_child(list)
	_offer_title = UiTheme.heading("", UiTheme.HEADING_SIZE, UiTheme.GOLD)
	_offer_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_offer_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(_offer_title)
	for i: int in range(3):
		var b := Button.new()
		b.name = "Blessing%d" % i
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 58)
		b.pressed.connect(func() -> void: blessing_chosen.emit(i))
		list.add_child(b)
		_offer_buttons.append(b)
	add_child(_offer_panel)


func _build_revive_panel() -> void:
	_revive_panel = HudKit.glass(UiTheme.CORAL)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	_revive_panel.add_child(list)
	_revive_text = UiTheme.heading("", UiTheme.HEADING_SIZE, UiTheme.CORAL)
	_revive_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_revive_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(_revive_text)
	_revive_yes = Button.new()
	_revive_yes.name = "Revive"
	_revive_yes.custom_minimum_size = Vector2(0, UiTheme.TOUCH_MIN + 10.0)
	UiTheme.style_primary(_revive_yes)
	_revive_yes.pressed.connect(func() -> void: revive_chosen.emit(true))
	list.add_child(_revive_yes)
	_revive_no = Button.new()
	_revive_no.name = "GiveUp"
	_revive_no.custom_minimum_size = Vector2(0, UiTheme.TOUCH_MIN)
	_revive_no.pressed.connect(func() -> void: revive_chosen.emit(false))
	list.add_child(_revive_no)
	add_child(_revive_panel)


func refresh_texts() -> void:
	_offer_title.text = tr("hud.blessing_title")
	(_pause_box.get_node("Title") as Label).text = tr("hud.paused")
	(_pause_box.get_node("Resume") as Button).text = tr("hud.resume")
	(_pause_box.get_node("Restart") as Button).text = tr("hud.restart")
	(_pause_box.get_node("Quit") as Button).text = tr("hud.quit")


## Novo campo (a tela ou a área segura mudaram): recentraliza o que estiver aberto.
func place(p_field: Rect2) -> void:
	field = p_field
	if _pause_panel.visible:
		set_paused(true)
	if _offer_panel.visible:
		_place_offer()
	refit()


# --- Reviver ---------------------------------------------------------------------------------

func show_revive() -> void:
	_revive_text.text = tr("hud.revive_title")
	_revive_yes.text = Iap.revive_text(SaveManager.data)
	_revive_no.text = tr("hud.give_up")
	var width := field.size.x - 32.0
	_revive_text.custom_minimum_size.x = width - 28.0
	_revive_panel.size.x = width
	_open(_revive_panel)
	refit()
	FocusNav.arm(_revive_yes)


func hide_revive() -> void:
	_revive_panel.visible = false
	_sync_dim()


func revive_visible() -> bool:
	return _revive_panel.visible


# --- Pausa -----------------------------------------------------------------------------------

func set_paused(paused: bool) -> void:
	if paused:
		_open(_pause_panel)
		_pause_panel.reset_size()
		_pause_panel.position = (field.get_center() - _pause_panel.size * 0.5).floor()
		(_pause_box.get_node("Resume") as Button).grab_focus()
	else:
		_pause_panel.visible = false
		_sync_dim()


# --- Bênçãos ---------------------------------------------------------------------------------

func show_offer(sim: Sim) -> void:
	var table: Dictionary = sim.tables.get("blessings", {})
	var module := not sim.offer.is_empty() and bool((table.get(sim.offer[0], {}) as Dictionary).get("abyss", false))
	_offer_title.text = tr("hud.module_title" if module else "hud.blessing_title")
	for i: int in range(_offer_buttons.size()):
		var b := _offer_buttons[i]
		b.visible = i < sim.offer.size()
		if b.visible:
			CommandKit.fill_offer(b, table.get(sim.offer[i], {}))
	_open(_offer_panel)
	_place_offer()
	refit()
	FocusNav.arm(_offer_buttons[0])


func hide_offer() -> void:
	_offer_panel.visible = false
	_sync_dim()


func offer_panel() -> Control:
	return _offer_panel


func offer_visible() -> bool:
	return _offer_panel.visible


func _place_offer() -> void:
	var width := field.size.x - 16.0
	for b: Button in _offer_buttons:
		b.custom_minimum_size.x = width - 28.0
	_offer_title.custom_minimum_size.x = width - 28.0
	_offer_panel.size = Vector2(width, 0)
	_offer_panel.reset_size()
	_offer_panel.size.x = width
	_offer_panel.position = (field.get_center() - _offer_panel.size * 0.5).floor()


# --- Ajuste ----------------------------------------------------------------------------------

## Painéis com texto quebrado medem a altura só depois que o contêiner dá a largura ao rótulo: encolhe-os de novo
## nos quadros seguintes (PanelContainer nunca encolhe sozinho) e recentraliza.
func refit() -> void:
	_refit_frames = 3
	_refit_now()


func _process(_delta: float) -> void:
	if _refit_frames > 0:
		_refit_frames -= 1
		_refit_now()


func _refit_now() -> void:
	for panel: Control in [_revive_panel, _offer_panel, _pause_panel]:
		if not panel.visible:
			continue
		var width := panel.size.x
		panel.reset_size()
		panel.size.x = maxf(width, panel.size.x)
		panel.position = (field.get_center() - panel.size * 0.5).floor()


func _open(panel: Control) -> void:
	var was := panel.visible
	panel.visible = true
	_sync_dim()
	if not was:
		UiFx.enter(panel)


## Véu escuro atrás de pausa, reviver e bênçãos.
func _sync_dim() -> void:
	_dim.visible = _pause_panel.visible or _revive_panel.visible or _offer_panel.visible
