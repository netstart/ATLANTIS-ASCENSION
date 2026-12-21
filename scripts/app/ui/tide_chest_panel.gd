class_name TideChestPanel
extends PanelContainer
## Arca da Maré na tela de resultado (TideChest), abertura em três tempos (≤ 3 s no total):
##   1. TREME: o carretel passa os símbolos cada vez mais devagar, com um tique que desce de tom, e a arca treme
##      cada vez mais forte;
##   2. RACHA: uma fenda de luz abre no meio da arca (0,3 s) e o clarão cresce;
##   3. EXPLODE: faíscas, raios e tremida na cor da nota (o Tesouro de Atlântida estoura em ouro, com clarão de
##      tela) e as recompensas surgem uma a uma, cada uma com um tique mais agudo que o anterior.
## Um toque pula para o fim (finish); "reduzir movimento" fica só com sons e o texto.

## Intervalo do primeiro e do último tique do carretel (s): a desaceleração cria a expectativa.
const TICK_FIRST := 0.045
const TICK_LAST := 0.2
## Tempo da fenda de luz e o intervalo entre uma recompensa e a seguinte.
const CRACK_TIME := 0.3
const PRIZE_STEP := 0.18
## Inclinação máxima da arca tremendo (graus).
const SHAKE_DEGREES := 2.6

var chest: Dictionary = {}
var _title: Label
var _reel: Label
var _prizes: HFlowContainer
var _crack: Crack
var _spin: Tween
var _shake: Tween


func _init() -> void:
	name = "TideChest"
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	_title = _centered(UiTheme.label("", UiTheme.SMALL_SIZE, UiTheme.TEXT_DIM))
	col.add_child(_title)
	_reel = _centered(UiTheme.heading("", UiTheme.HEADING_SIZE, UiTheme.WHITE))
	_reel.custom_minimum_size = Vector2(200, 0)
	col.add_child(_reel)
	_prizes = HFlowContainer.new()
	_prizes.name = "Prizes"
	_prizes.alignment = FlowContainer.ALIGNMENT_CENTER
	_prizes.add_theme_constant_override("h_separation", 14)
	_prizes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_prizes)
	_crack = Crack.new()
	add_child(_crack)


func setup(p_chest: Dictionary) -> void:
	chest = p_chest
	visible = not chest.is_empty()
	if not visible:
		return
	var tier := int(chest.get("tier", 0))
	var tint := tier_color(tier)
	var box := UiTheme.chamfer(Color(tint, 0.12), Color(tint, 0.75), 1, 6)
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 4
	box.content_margin_bottom = 6
	box.shadow_color = Color(tint, 0.25 if bool(chest.get("jackpot", false)) else 0.12)
	box.shadow_size = 10
	add_theme_stylebox_override("panel", box)
	_title.text = tr("chest.title") % tr("chest." + TideChest.TIERS[tier])
	_title.add_theme_color_override("font_color", tint.lightened(0.15))
	_build_prizes()
	_show_final()


## Bronze, prata e ouro (as cores das notas C, B e S).
static func tier_color(tier: int) -> Color:
	return [Grade.color(Grade.C), Grade.color(Grade.B), Grade.color(Grade.S)][clampi(tier, 0, 2)]


static func symbol_text(symbol: StringName) -> String:
	match symbol:
		&"pearls":
			return TranslationServer.translate("currency.pearls")
		&"orichalcum":
			return TranslationServer.translate("currency.orichalcum")
		&"jackpot":
			return "★ " + TranslationServer.translate("chest.jackpot")
	return TranslationServer.translate("currency.credits")


static func prize_text(p_chest: Dictionary) -> String:
	var parts := PackedStringArray()
	for kind: String in ["credits", "pearls", "orichalcum"]:
		var amount := int(p_chest.get(kind, 0))
		if amount > 0:
			parts.append("%s +%s" % [TranslationServer.translate("currency." + kind), Locale.format_number(amount)])
	return "   ".join(parts)


## Uma etiqueta por prêmio ("Créditos +100"), para surgirem uma a uma.
func _build_prizes() -> void:
	for child: Node in _prizes.get_children():
		_prizes.remove_child(child)
		child.queue_free()
	for kind: String in ["credits", "pearls", "orichalcum"]:
		var amount := int(chest.get(kind, 0))
		if amount <= 0:
			continue
		var l := UiTheme.label("%s +%s" % [tr("currency." + kind), Locale.format_number(amount)], UiTheme.FONT_SIZE,
				UiTheme.GOLD)
		l.name = "Prize_" + kind
		_prizes.add_child(l)


## Começa invisível; treme, racha e explode (carretel, fenda de luz, recompensas uma a uma).
func spin() -> void:
	if not visible:
		return
	_kill()
	for l: Node in _prizes.get_children():
		(l as Label).modulate.a = 0.0
	var reel: Array = chest.get("reel", [])
	_spin = create_tween()
	var n := reel.size()
	var span := 0.0
	for i: int in range(n):
		var u := i / maxf(1.0, n - 1.0)
		var wait := lerpf(TICK_FIRST, TICK_LAST, u * u)
		span += wait
		_spin.tween_callback(_tick.bind(reel[i], i, n))
		_spin.tween_interval(wait)
	_tremble(span)
	_spin.tween_callback(_split)
	_spin.tween_interval(CRACK_TIME)
	_spin.tween_callback(_land)
	for i: int in range(_prizes.get_child_count()):
		_spin.tween_callback(_reveal_prize.bind(i))
		_spin.tween_interval(PRIZE_STEP)


## Estado final, sem animação (toque para pular, movimento reduzido).
func finish() -> void:
	_kill()
	_show_final()


func spinning() -> bool:
	return _spin != null and _spin.is_valid() and _spin.is_running()


## Tempo 1: a arca treme com força crescente enquanto o carretel gira (rotação: dentro de contêineres a
## posição é refeita pelo layout, a rotação não).
func _tremble(seconds: float) -> void:
	if UiFx.reduced() or not is_inside_tree():
		return
	pivot_offset = size * 0.5
	_shake = create_tween()
	_shake.tween_method(func(u: float) -> void:
		rotation_degrees = sin(u * u * 90.0) * SHAKE_DEGREES * (0.15 + 0.85 * u), 0.0, 1.0, seconds)
	_shake.tween_property(self, "rotation_degrees", 0.0, 0.05)


## Tempo 2: a fenda de luz abre no meio da arca, com um estalo.
func _split() -> void:
	_crack.tint = tier_color(int(chest.get("tier", 0))).lightened(0.35)
	_crack.open(CRACK_TIME)
	PurchaseFx.sound("ui_reveal", "kenney_ui_confirm", 0.8, -4.0)


func _tick(symbol: Variant, i: int, n: int) -> void:
	_reel.text = symbol_text(StringName(String(symbol)))
	_reel.add_theme_color_override("font_color", UiTheme.WHITE)
	AudioManager.play("kenney_ui_tab", 1.4 - 0.4 * i / maxf(1.0, n - 1.0), 0.0, -6.0, "UI")


## Tempo 3: a arca explode (faíscas, raios, tremida; o Tesouro também com clarão) e o símbolo final cai no lugar.
func _land() -> void:
	_show_final()
	for l: Node in _prizes.get_children():
		(l as Label).modulate.a = 0.0
	_reel.pivot_offset = _reel.size * 0.5
	_reel.scale = Vector2.ONE * 1.5
	var t := create_tween()
	t.tween_property(_reel, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var tier := int(chest.get("tier", 0))
	var jackpot := bool(chest.get("jackpot", false))
	if is_inside_tree():
		var color := UiTheme.GOLD if jackpot else tier_color(tier)
		var at := Celebrate.global_center(self)
		var fx_tier := 4 if jackpot else clampi(tier + 2, 2, 3)
		Celebrate.burst(at, color, fx_tier)
		Celebrate.rays(at, color, 1.0, fx_tier)
		Celebrate.shake(self, 3.0 + float(tier), 0.25)
		if jackpot:
			Celebrate.flash(UiTheme.GOLD, 0.5, 0.4)
	if jackpot:
		AudioManager.play_ui("fx_power_up")
		AudioManager.play("kenney_medal", 1.5, 0.0, 0.0, "UI")
		if UiSpark.instance != null and is_inside_tree():
			UiSpark.instance.ripple(get_global_transform_with_canvas() * (size * 0.5), UiTheme.GOLD)
	else:
		AudioManager.play("kenney_pearl", 1.0 + 0.15 * int(chest.get("tier", 0)), 0.0, 0.0, "UI")


## Uma recompensa surge (sobe e acende) com um tique mais agudo que o da anterior.
func _reveal_prize(i: int) -> void:
	if i >= _prizes.get_child_count():
		return
	var l := _prizes.get_child(i) as Label
	l.modulate.a = 1.0
	AudioManager.play("kenney_ui_tab", 1.0 + 0.22 * float(i), 0.0, 0.0, "UI")
	if UiFx.reduced():
		return
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2.ONE * 1.6
	create_tween().tween_property(l, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _show_final() -> void:
	var last: Array = chest.get("reel", [&"credits"])
	_reel.text = symbol_text(StringName(String(last[-1] if not last.is_empty() else &"credits")))
	var jackpot := bool(chest.get("jackpot", false))
	_reel.add_theme_color_override("font_color", UiTheme.GOLD if jackpot else tier_color(int(chest.get("tier", 0)))
			.lightened(0.3))
	_reel.scale = Vector2.ONE
	rotation_degrees = 0.0
	_crack.close()
	for l: Node in _prizes.get_children():
		(l as Label).modulate.a = 1.0
		(l as Label).scale = Vector2.ONE


func _kill() -> void:
	if _spin != null and _spin.is_valid():
		_spin.kill()
	_spin = null
	if _shake != null and _shake.is_valid():
		_shake.kill()
	_shake = null


static func _centered(node: Label) -> Label:
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return node


## Fenda de luz no meio da arca: um raio em zigue-zague de cima a baixo, que abre e acende o fundo.
class Crack:
	extends Control

	var tint := UiTheme.GOLD
	var amount: float = 0.0:
		set(value):
			amount = value
			queue_redraw()

	func _init() -> void:
		name = "Crack"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func open(seconds: float) -> void:
		if UiFx.reduced():
			return
		visible = true
		var tween := create_tween()
		tween.tween_property(self, "amount", 1.0, seconds).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

	func close() -> void:
		amount = 0.0
		visible = false

	func _draw() -> void:
		if amount <= 0.0 or size.y <= 4.0:
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color(tint, 0.30 * amount))
		var points := PackedVector2Array()
		var steps := 7
		for i: int in range(steps + 1):
			var u := float(i) / float(steps)
			var jag := (-1.0 if i % 2 == 0 else 1.0) * size.x * 0.035 * float(mini(i, steps - i) + 1)
			points.append(Vector2(size.x * 0.5 + jag * (1.0 if i > 0 and i < steps else 0.0), size.y * u))
		draw_polyline(points, Color(tint, 0.35 * amount), 8.0 * amount, true)
		draw_polyline(points, Color(1, 1, 0.92, 0.95 * amount), 2.5 * amount, true)
