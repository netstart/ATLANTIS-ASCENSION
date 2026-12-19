class_name ResultsMastery
extends PanelContainer
## Maestria da arma no resultado (1.44, plano .ai/09 item K2; WeaponMastery): logo abaixo da subida, uma linha por
## arma que ganhou abates nesta partida (ou nesta corrida), com a barra do nível subindo do "antes" ao "depois" e o
## texto "340/500 → nível 4". Quando a barra passa de nível, o selo carimba, o tom sobe um semitom por nível e a
## linha diz o que o nível deu (rastro, som de impacto, cor). Aparece também na derrota: nenhuma partida é perdida.
##
## Só lê o resultado (App._on_mission_finished já somou no save; "mastery": [{"weapon", "before", "after"}]). O
## leiaute é fixo desde o setup (os textos finais já ficam no lugar; a animação só redesenha as barras, troca o
## número e mexe em `modulate`/`scale`): os testes leem a tela 3 quadros depois de abrir. Sem ganho, fica oculto.

## Subida das barras (s); a revelação do resultado segue depois de LEAD (a barra continua enchendo sob o placar).
const FILL := 1.1
const LEAD := 0.45
## Até duas armas (o cartão do resultado é estreito no retrato): as que subiram de nível primeiro, depois as de mais
## abates. A partida raramente usa mais de duas; a Oficina mostra as quatro.
const MAX_ROWS := 2
const BAR_HEIGHT := 7.0
const ICON := 16.0

## Linhas do resultado (rows_of); vazio = painel oculto.
var rows: Array[Dictionary] = []
## Animação: 0 (barra no "antes") a 1 (no "depois").
var t: float = 1.0:
	set(value):
		t = clampf(value, 0.0, 1.0)
		_advance()
var _title: Label
var _list: VBoxContainer
var _views: Array[Dictionary] = []
var _playing := false
var _tweens: Array[Tween] = []


func _init() -> void:
	name = "Mastery"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := UiTheme.chamfer(Color(UiTheme.ABYSS, 0.45), Color(UiTheme.GOLD, 0.26), 1, 5)
	box.content_margin_left = 8
	box.content_margin_right = 8
	box.content_margin_top = 5
	box.content_margin_bottom = 6
	add_theme_stylebox_override("panel", box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	_title = _wrap(UiTheme.heading("", UiTheme.SMALL_SIZE, UiTheme.GOLD))
	col.add_child(_title)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_list)


static func _wrap(node: Label) -> Label:
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


# --- Regras (puras: testes) -------------------------------------------------------------------


## Linhas do painel a partir do resultado: [{"weapon", "before", "after", "kills", "from", "to", "reward"}], a arma
## de mais abates primeiro, só as que ganharam algo. "reward" é a recompensa do nível mais alto alcançado agora
## (vazio se não subiu de nível).
static func rows_of(result: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for v: Variant in result.get("mastery", []):
		if not v is Dictionary:
			continue
		var g := v as Dictionary
		var weapon := StringName(String(g.get("weapon", "")))
		var before := maxi(0, int(g.get("before", 0)))
		var after := int(g.get("after", 0))
		if not weapon in WeaponMastery.WEAPONS or after <= before:
			continue
		var from := WeaponMastery.level_of(before)
		var to := WeaponMastery.level_of(after)
		out.append({"weapon": String(weapon), "before": before, "after": after, "kills": after - before,
				"from": from, "to": to, "reward": WeaponMastery.reward_at(to) if to > from else &""})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var up_a := int(a["to"]) > int(a["from"])
		var up_b := int(b["to"]) > int(b["from"])
		return up_a if up_a != up_b else int(a["kills"]) > int(b["kills"]))
	return out.slice(0, MAX_ROWS)


## Texto do progresso com a experiência `xp`: "340/500 → nível 4" ou, no 10, "Mestre · 24.950 abates".
static func progress_text(xp: int) -> String:
	var p := WeaponMastery.progress(xp)
	if bool(p["max"]):
		return TranslationServer.translate("mastery.max") % Locale.format_number(xp)
	return TranslationServer.translate("mastery.progress") % [Locale.format_number(int(p["into"])),
			Locale.format_number(int(p["need"])), int(p["next"])]


## Nota da linha: o nível novo e o que ele deu, ou só os abates da partida.
static func note_text(row: Dictionary) -> String:
	var reward := StringName(String(row.get("reward", "")))
	if reward == &"":
		return TranslationServer.translate("mastery.gained") % Locale.format_number(int(row["kills"]))
	var key := "mastery.reward_master" if reward == &"tint" and int(row["to"]) >= WeaponMastery.MAX_LEVEL \
			else "mastery.reward_" + String(reward)
	return "%s %s" % [TranslationServer.translate("mastery.level_up") % int(row["to"]), TranslationServer.translate(key)]


## Cor da arma (a do orbe que a dá na partida).
static func color_of(weapon: StringName) -> Color:
	return WorldView.ORB_TINTS.get(weapon, UiTheme.CYAN)


# --- Tela --------------------------------------------------------------------------------------


## Monta o painel (textos finais no lugar; a animação não mexe no leiaute).
func setup(result: Dictionary) -> void:
	_stop()
	rows = rows_of(result)
	visible = not rows.is_empty() and not bool(result.get("replay", false))
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_views.clear()
	if not visible:
		return
	_title.text = tr("mastery.title").to_upper()
	var bold := UiTheme.bold_font()
	for row: Dictionary in rows:
		_views.append(_build_row(row, bold))
	if bold != null:
		_title.add_theme_font_override("font", bold)
	t = 1.0


func _build_row(row: Dictionary, bold: Font) -> Dictionary:
	var weapon := StringName(String(row["weapon"]))
	var tint := color_of(weapon)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 5)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(head)
	var icon := TextureRect.new()
	icon.texture = SpriteBank.generated("pickups/orb_" + String(weapon))
	icon.custom_minimum_size = Vector2(ICON, ICON)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(icon)
	var name_label := _wrap(UiTheme.label(tr("weapon." + String(weapon)), UiTheme.FONT_SIZE, UiTheme.WHITE))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(name_label)
	var badge := UiTheme.label(tr("mastery.level_short") % int(row["to"]), UiTheme.SMALL_SIZE, tint)
	badge.name = "Level"
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(badge)
	if bold != null:
		name_label.add_theme_font_override("font", bold)
		badge.add_theme_font_override("font", bold)
	var bar := Control.new()
	bar.name = "Bar"
	bar.custom_minimum_size = Vector2(0, BAR_HEIGHT)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(bar)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(line)
	var progress := _wrap(UiTheme.label(progress_text(int(row["after"])), UiTheme.SMALL_SIZE, UiTheme.TEXT))
	progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(progress)
	var note := _wrap(UiTheme.label(note_text(row), UiTheme.SMALL_SIZE,
			UiTheme.GOLD if row["reward"] != &"" else UiTheme.TURQUOISE))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(note)
	var view := {"row": row, "bar": bar, "badge": badge, "progress": progress, "note": note, "level": int(row["to"]),
			"xp": int(row["after"]), "tint": tint, "flash": 0.0}
	bar.draw.connect(_draw_bar.bind(view))
	return view


## Começa a subida das barras (um sopro curto; cada nível passado toca o tom da maestria). Devolve a duração.
func play() -> float:
	_stop()
	if not visible:
		return 0.0
	for view: Dictionary in _views:
		view["level"] = int(view["row"]["from"])
		(view["note"] as Label).modulate.a = 0.0
	_playing = true
	t = 0.0
	AudioManager.play("kenney_ui_tab", 1.2, 0.0, -6.0, "UI")
	var tween := create_tween()
	tween.tween_property(self, "t", 1.0, FILL).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tweens.append(tween)
	return FILL


## Estado final na hora (toque, tecla, voltar, reduzir movimento), sem os tons que faltavam.
func finish() -> void:
	_stop()
	t = 1.0
	for view: Dictionary in _views:
		view["level"] = int(view["row"]["to"])
		view["flash"] = 0.0
		_set_level_text(view)
		for node: Control in [view["note"], view["badge"]]:
			(node as Control).modulate.a = 1.0
			(node as Control).scale = Vector2.ONE
		(view["bar"] as Control).queue_redraw()


func playing() -> bool:
	return _playing


## Rótulos do painel (testes de leiaute).
func labels() -> Array[Label]:
	var out: Array[Label] = [_title]
	for view: Dictionary in _views:
		out.append_array([view["badge"], view["progress"], view["note"]])
	return out


## Barras (testes): a experiência mostrada agora em cada linha.
func shown_xp() -> Array[int]:
	var out: Array[int] = []
	for view: Dictionary in _views:
		out.append(int(view["xp"]))
	return out


func _stop() -> void:
	_playing = false
	for tween: Tween in _tweens:
		if tween != null and tween.is_valid():
			tween.kill()
	_tweens.clear()


func _advance() -> void:
	for view: Dictionary in _views:
		var row: Dictionary = view["row"]
		var xp := roundi(lerpf(float(row["before"]), float(row["after"]), t))
		view["xp"] = xp
		(view["progress"] as Label).text = progress_text(xp)
		var level := WeaponMastery.level_of(xp)
		if _playing and level > int(view["level"]):
			view["level"] = level
			_level_up(view, level)
		(view["bar"] as Control).queue_redraw()
	if _playing and t >= 1.0:
		_playing = false
		for view: Dictionary in _views:
			_fade_in(view["note"] as Control)


## A barra passou de nível: o selo carimba, a barra pisca e o tom sobe um semitom por nível.
func _level_up(view: Dictionary, level: int) -> void:
	_set_level_text(view)
	AudioManager.play("power_mastery_up", pow(2.0, float(mini(level - 2, 12)) / 12.0), 0.0, -4.0, "UI")
	if UiFx.reduced():
		return
	var badge := view["badge"] as Control
	badge.pivot_offset = badge.size * 0.5
	badge.scale = Vector2.ONE * 1.8
	var tw := create_tween().set_parallel()
	tw.tween_property(badge, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var flash := func(v: float) -> void:
		view["flash"] = v
		(view["bar"] as Control).queue_redraw()
	tw.tween_method(flash, 1.0, 0.0, 0.45)
	_tweens.append(tw)


func _set_level_text(view: Dictionary) -> void:
	(view["badge"] as Label).text = tr("mastery.level_short") % int(view["level"])


func _fade_in(node: Control) -> void:
	var tw := create_tween()
	tw.tween_property(node, "modulate:a", 1.0, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tweens.append(tw)


func _draw_bar(view: Dictionary) -> void:
	var bar := view["bar"] as Control
	var r := Rect2(Vector2.ZERO, bar.size)
	var tint: Color = view["tint"]
	bar.draw_rect(r, Color(UiTheme.DEEP_BLUE, 0.9))
	var fill := WeaponMastery.fraction(int(view["xp"]))
	if fill > 0.0:
		var f := Rect2(r.position, Vector2(maxf(2.0, r.size.x * fill), r.size.y))
		bar.draw_rect(f, tint)
		bar.draw_rect(Rect2(f.position, Vector2(f.size.x, 2.0)), Color(1, 1, 1, 0.35))
	var flash := float(view["flash"])
	if flash > 0.0:
		bar.draw_rect(r, Color(1, 1, 1, 0.55 * flash))
	bar.draw_rect(r, Color(tint, 0.6), false, 1.0)
