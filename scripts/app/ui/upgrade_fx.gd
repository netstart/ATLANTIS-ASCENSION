class_name UpgradeFx
extends RefCounted
## Sensação de upgrade na Oficina: o "martelo" (referências: Sky Force Reloaded, Brawl Stars, Diablo, Hades).
##
## Evoluir a nave (HangarScreen._upgrade_ship) vira um golpe em quatro tempos, toda ela só apresentação (a compra e o
## débito acontecem antes, na Economy; nada espera a animação):
##   1. segurar o botão MELHORAR acende uma barra de carga e o preço cresce; soltar confirma (o toque é o golpe);
##   2. na hora do toque as moedas voam da carteira até a nave (Celebrate.coins_to) e o holograma da peça se monta
##      (HangarRise, que agora avisa o encaixe pelo sinal `solidified`);
##   3. no encaixe vem a martelada: som, tremida da nave, estouro do nível (tier 1 a 4), os números dos atributos
##      contam até o valor novo com setas verdes "+N" flutuando, a barra de PODER enche com um brilho correndo, a
##      carteira dá um pulo e a nave guarda 1 s de brilho (afterglow); nos marcos 5 e 10, faixa e clarão;
##   4. compras em sequência encadeiam: cada toque seguido sobe um pouco o tom e o tier (combo).
## Upgrades menores (arma secundária, asa) usam o mesmo vocabulário em escala 1 e 2.
## Sem dinheiro: tremida, som de recusa e o valor que falta pisca em coral. Com dinheiro, o botão respira.
## "Reduzir movimento": nada se mexe, só o estado final e os sons. Duração: até 1,6 s (2,6 s nos marcos).

## Combo: janela entre toques e teto de degraus.
const COMBO_WINDOW_MS := 1800
const COMBO_MAX := 8
const COMBO_PITCH := 0.045
## Marco comum da subida da nave (o 10 é o máximo).
const MILESTONE := 5
## Carga do botão ao segurar (s).
const CHARGE_TIME := 0.32
## Contagem dos atributos e subida das setas (s).
const COUNT_TIME := 0.5
const FLOAT_TIME := 0.9
const GLOW_TIME := 1.0
const POWER_TIME := 0.7
const GREEN := Color("7dffb0")

static var _combo: int = 0
static var _last_ms: int = -100000


# --- Combo, tier e som ----------------------------------------------------------------------------

## Registra um upgrade e devolve o degrau do combo (1 no primeiro; sobe a cada toque dentro da janela).
static func combo_step() -> int:
	var now := Time.get_ticks_msec()
	_combo = mini(_combo + 1, COMBO_MAX) if now - _last_ms <= COMBO_WINDOW_MS and _combo > 0 else 1
	_last_ms = now
	return _combo


static func combo_pitch(combo: int) -> float:
	return 1.0 + COMBO_PITCH * float(clampi(combo - 1, 0, COMBO_MAX - 1))


## Tier do estouro pelo nível novo da nave: 1 a 4 → 1, 5 a 7 → 2, 8 e 9 → 3, 10 → 4 (dourado).
static func tier_for_level(level: int) -> int:
	if level >= Economy.SHIP_MAX_LEVEL:
		return 4
	if level >= 8:
		return 3
	return 2 if level >= MILESTONE else 1


## O combo (4 toques seguidos ou mais) sobe um tier, até o 4.
static func tier_with_combo(base: int, combo: int) -> int:
	return mini(4, base + (1 if combo >= 4 else 0))


static func is_milestone(level: int) -> bool:
	return level == MILESTONE or level >= Economy.SHIP_MAX_LEVEL


## Toca `id` na faixa da interface se o arquivo existe (id que ainda não saiu do gerador de som não vira erro nem
## entra na lista de ausentes).
static func sound(id: String, pitch: float = 1.0, db: float = 0.0) -> bool:
	if AudioManager.variants(id).is_empty():
		return false
	return AudioManager.play(id, pitch, 0.0, db, "UI")


# --- Botão: carga, respiração e recusa ------------------------------------------------------------

## Barra de carga ao segurar: enche em CHARGE_TIME e o preço cresce; soltar (o `pressed` do botão) é o golpe.
static func charge(b: Button) -> void:
	var bar := ChargeBar.new()
	b.add_child(bar)
	b.move_child(bar, 0)
	b.button_down.connect(bar.start)
	b.button_up.connect(bar.stop)
	b.mouse_exited.connect(bar.stop)
	b.mouse_entered.connect(func() -> void: sound("ui_hover", 1.0, -8.0))


## Botão com upgrade possível: ponto de aviso do jogo e brilho que respira.
static func invite(b: Control) -> void:
	CommandKit.notice_dot(b)
	breathe(b)


## Brilho dourado pulsante e suave por cima do controle (parado em "reduzir movimento").
static func breathe(b: Control) -> void:
	var glow := Breath.new()
	b.add_child(glow)


## Recusa de compra: tremida, som e o valor que falta piscando em coral. `missing` é o texto "Faltam N moeda".
static func deny(b: Control, missing: String) -> void:
	sound("ui_deny")
	if not UiFx.reduced():
		Celebrate.shake(b, 3.0, 0.25)
		for node: Node in b.find_children("Price_*", "Label", true, false):
			var label := node as Label
			var tween := label.create_tween().set_loops(3)
			tween.tween_property(label, "modulate", Color(1.0, 0.3, 0.38), 0.07)
			tween.tween_property(label, "modulate", Color.WHITE, 0.09)
	if not missing.is_empty():
		float_text(b, missing, UiTheme.CORAL, b.get_global_rect().get_center() - Vector2(0.0, b.size.y * 0.5 + 6.0))


## Liga a recusa a um botão desabilitado (ele ainda recebe o toque no `gui_input`).
static func deny_on(b: Button, missing: String) -> void:
	b.gui_input.connect(func(ev: InputEvent) -> void:
		var tap := (ev is InputEventMouseButton or ev is InputEventScreenTouch) and ev.is_pressed()
		if tap and b.disabled:
			deny(b, missing))


## Texto que sobe e some sobre qualquer tela (fora do leiaute), centrado em `at` (global).
static func float_text(host: Control, text: String, color: Color, at: Vector2, size: int = 12) -> Label:
	var label := UiTheme.label(text, size, color)
	label.top_level = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_outline_color", Color(UiTheme.ABYSS, 0.95))
	label.add_theme_constant_override("outline_size", 4)
	var bold := UiTheme.bold_font()
	if bold != null:
		label.add_theme_font_override("font", bold)
	label.z_index = 50
	host.add_child(label)
	label.reset_size()
	label.global_position = at - label.size * 0.5
	if UiFx.reduced():
		label.get_tree().create_timer(FLOAT_TIME * 0.6).timeout.connect(label.queue_free)
		return label
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "global_position:y", at.y - label.size.y * 0.5 - 18.0, FLOAT_TIME) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, FLOAT_TIME * 0.45).set_delay(FLOAT_TIME * 0.55)
	tween.chain().tween_callback(label.queue_free)
	return label


# --- Barra de PODER -------------------------------------------------------------------------------

## Barra fina "PODER" da faixa de atributos: o fio enche até o poder atual (em relação ao da nave no nível máximo)
## e, quando a nave sobe, enche do valor antigo ao novo com um brilho correndo por cima.
static func power_bar(power: int, cap: int) -> PowerBar:
	var bar := PowerBar.new()
	bar.power = power
	bar.cap = maxi(cap, 1)
	bar.shown = float(power) / float(bar.cap)
	return bar


## Poder com a nave no nível `level` (o resto do perfil igual).
static func power_at(profile: Dictionary, ship: StringName, level: int) -> int:
	var next := {"selected": profile["selected"], "hangar": {"ship_levels": {String(ship): level},
			"modules": profile["hangar"]["modules"]}}
	return Economy.power(next)


## Atributos da nave para a contagem da subida (dano em %, casco, peças e Poder).
static func ship_snapshot(profile: Dictionary, ship: StringName) -> Dictionary:
	var level := Economy.ship_level(profile, ship)
	var bonus := Economy.ship_bonus(level)
	return {"level": level, "damage": roundi(float(bonus["damage"]) * 100.0), "hull": int(bonus["hull"]),
			"parts": ShipLivery.parts_at(level).size(), "power": Economy.power(profile)}


# --- Subida da nave -------------------------------------------------------------------------------

## Começa o martelo da nave. `req`: ship, level (novo), before e after ({damage, hull, parts, power}), cost.
## Chamada logo depois da Oficina remontar (os nós novos já existem; o leiaute assenta no quadro seguinte).
static func ship(host: Control, req: Dictionary) -> void:
	var level := int(req["after"]["level"])
	var combo := combo_step()
	var run := ShipRun.new()
	run.host = host
	run.level = level
	run.combo = combo
	run.tier = tier_with_combo(tier_for_level(level), combo)
	run.pitch = combo_pitch(combo)
	run.before = req["before"]
	run.after = req["after"]
	run.cost = int(req.get("cost", 0))
	run.name = "UpgradeRun"
	host.add_child(run)
	run.start()


## Upgrade menor (arma secundária, asa): moedas até o ícone do cartão, golpe, estouro e números que pulam.
## `tier` 1 ou 2; `cost` 0 não solta moedas (equipar).
static func small(host: Control, tier: int, cost: int) -> void:
	var combo := combo_step()
	var pitch := combo_pitch(combo)
	await host.get_tree().process_frame
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	var icon := host.find_child("DetailIcon", true, false) as Control
	var reduced := UiFx.reduced()
	if icon != null and cost > 0 and not reduced:
		coins(host, icon, mini(6, 2 + tier * 2))
	sound("ui_upgrade", pitch)
	if icon == null or reduced:
		return
	var at := Celebrate.global_center(icon)
	Celebrate.shake(icon, 2.5 + float(tier), 0.22)
	Celebrate.burst(at, UiTheme.GOLD if tier > 1 else UiTheme.CYAN, mini(tier_with_combo(tier, combo), 2))
	for node: Node in host.find_children("StatAfter", "Label", true, false):
		Celebrate.count_pop(node as Label)


## Moedas da carteira até `to` (a Celebrate toca ui_coin_fly_1..3 a cada chegada).
static func coins(host: Control, to: Control, count: int) -> void:
	Celebrate.coins_to(wallet_point(host), Celebrate.global_center(to), count, null, UiTheme.GOLD)


## Ponto da carteira na tela (a pílula de créditos da barra de cima; senão o alto do painel).
static func wallet_point(host: Control) -> Vector2:
	var pill := wallet_pill(host)
	if pill != null:
		return Celebrate.global_center(pill)
	return host.get_global_rect().position + Vector2(host.size.x * 0.8, 20.0)


static func wallet_pill(host: Control) -> Control:
	for node: Node in host.get_tree().root.find_children("*", "Button", true, false):
		if node is NavShell.CurrencyPill and (node as NavShell.CurrencyPill).kind == "credits" \
				and (node as Control).is_visible_in_tree():
			return node as Control
	return null


## Pulo de escala (a carteira "recebe" o débito).
static func pop(node: Control, strength: float = 0.16) -> void:
	if UiFx.reduced() or not node.is_inside_tree():
		return
	node.pivot_offset = node.size * 0.5
	var tween := node.create_tween()
	tween.tween_property(node, "scale", Vector2.ONE * (1.0 + strength), 0.09).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(node, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Valor de uma pílula de atributo (o último rótulo dela).
static func chip_value(chip: Node) -> Label:
	var labels := chip.find_children("*", "Label", true, false)
	return labels[labels.size() - 1] as Label if not labels.is_empty() else null


## Texto do atributo para o valor `v` na posição `index` da faixa (dano %, casco, peças).
static func stat_text(index: int, v: int, parts_total: int) -> String:
	match index:
		0:
			return "+%d%%" % v
		1:
			return "+%d" % v
	return "%d/%d" % [v, parts_total]


## Execução do martelo da nave (um nó por upgrade, filho da tela; some em 3 s).
class ShipRun:
	extends Node

	var host: Control
	var level: int = 2
	var combo: int = 1
	var tier: int = 1
	var pitch: float = 1.0
	var before: Dictionary = {}
	var after: Dictionary = {}
	var cost: int = 0
	var _view: Control
	var _chips: Control
	var _bar: PowerBar
	var _impact: bool = false
	var _tweens: Array[Tween] = []

	func start() -> void:
		_view = host.find_child("HeroShip", true, false) as Control
		_chips = host.find_child("Stats", true, false) as Control
		_bar = host.find_child("PowerBar", true, false) as PowerBar
		var reduced := UiFx.reduced()
		# Atributos e barra recomeçam nos valores antigos, para contar até os novos no encaixe.
		if not reduced:
			_stat_values(before)
			if _bar != null:
				_bar.shown = float(before["power"]) / float(_bar.cap)
				_bar.refresh()
		_begin.call_deferred()
		get_tree().create_timer(3.0).timeout.connect(queue_free)

	func _begin() -> void:
		if not is_instance_valid(host) or not host.is_inside_tree():
			return
		var rise := host.find_child("HangarRise", true, false) as HangarRise
		if rise != null and not rise.solid():
			rise.solidified.connect(_hit)
			rise.tree_exiting.connect(_snap)
		if UiFx.reduced():
			_hit.call_deferred(false)
		elif rise == null or rise.solid():
			_hit(true)
		if _view != null and is_instance_valid(_view) and not UiFx.reduced():
			UpgradeFx.coins(host, _view, mini(9, 3 + int(level * 0.5) + (2 if cost > 5000 else 0)))
			var pill := UpgradeFx.wallet_pill(host)
			if pill != null:
				UpgradeFx.pop(pill, 0.2)

	## O encaixe: a martelada. `heavy` falso (pulou ou reduzir movimento): só o estado final e o som.
	func _hit(heavy: bool = true) -> void:
		if _impact or not is_instance_valid(host) or not host.is_inside_tree():
			return
		_impact = true
		var max_level := level >= Economy.SHIP_MAX_LEVEL
		if not (max_level and UpgradeFx.sound("ui_upgrade_max", pitch)):
			UpgradeFx.sound("ui_upgrade", pitch)
		if not heavy or UiFx.reduced():
			_snap()
			return
		var gold := max_level or tier >= 3
		var color := UiTheme.GOLD if gold else UiTheme.CYAN
		if _view != null and is_instance_valid(_view):
			var at := Celebrate.global_center(_view)
			Celebrate.shake(_view, 3.0 + float(tier) * 1.6, 0.25)
			Celebrate.burst(at, color, tier)
			if tier >= 3:
				Celebrate.rays(at, UiTheme.GOLD, 1.2, tier)
			_afterglow(gold)
		if UpgradeFx.is_milestone(level):
			Celebrate.flash(UiTheme.GOLD if max_level else UiTheme.CYAN, 0.7 if max_level else 0.4,
					0.5 if max_level else 0.35)
			_banner(max_level)
		_count_stats()
		if _bar != null and is_instance_valid(_bar):
			_bar.play(float(after["power"]) / float(_bar.cap), UpgradeFx.POWER_TIME)
			_floating(_bar, "▲ +%s" % Locale.format_number(int(after["power"]) - int(before["power"])), 0.2)

	func _banner(max_level: bool) -> void:
		if max_level:
			Celebrate.banner(host.tr("upgrade.max") % level, host.tr("hangar.ascended"), UiTheme.GOLD, 4)
		else:
			var part := String(ShipLivery.part_at(level))
			Celebrate.banner(host.tr("upgrade.milestone") % level, host.tr("livery." + part), UiTheme.CYAN, 2)

	## A nave guarda um brilho que se apaga em 1 s.
	func _afterglow(gold: bool) -> void:
		var tint := Color(1.7, 1.45, 0.95) if gold else Color(1.15, 1.5, 1.7)
		_view.modulate = tint
		var tween := _view.create_tween()
		tween.tween_property(_view, "modulate", Color.WHITE, UpgradeFx.GLOW_TIME).set_trans(Tween.TRANS_SINE)
		_tweens.append(tween)

	## Os números da faixa contam até o valor novo, cada um com a seta "+N" verde, e pulam no fim.
	func _count_stats() -> void:
		if _chips == null or not is_instance_valid(_chips):
			return
		var keys := ["damage", "hull", "parts"]
		var parts_total := ShipLivery.parts().size()
		for i: int in range(mini(keys.size(), _chips.get_child_count())):
			var label := UpgradeFx.chip_value(_chips.get_child(i))
			var from := int(before[keys[i]])
			var to := int(after[keys[i]])
			if label == null:
				continue
			var text_of := func(v: int) -> String: return UpgradeFx.stat_text(i, v, parts_total)
			if to == from:
				label.text = text_of.call(to)
				continue
			var tween := label.create_tween()
			tween.tween_method(func(v: float) -> void: label.text = text_of.call(roundi(v)), float(from), float(to),
					UpgradeFx.COUNT_TIME).set_delay(0.06 * float(i)).set_trans(Tween.TRANS_QUAD) \
					.set_ease(Tween.EASE_OUT)
			tween.tween_callback(Celebrate.count_pop.bind(label))
			_tweens.append(tween)
			_floating(label, "▲ +%d%s" % [to - from, "%" if i == 0 else ""], 0.06 * float(i))

	func _floating(node: Control, text: String, delay: float) -> void:
		var at := node.get_global_rect().get_center() - Vector2(0.0, node.size.y * 0.5 + 4.0)
		host.get_tree().create_timer(delay).timeout.connect(func() -> void:
			if is_instance_valid(host):
				UpgradeFx.float_text(host, text, UpgradeFx.GREEN, at, 11))

	func _stat_values(values: Dictionary) -> void:
		if _chips == null:
			return
		var keys := ["damage", "hull", "parts"]
		var parts_total := ShipLivery.parts().size()
		for i: int in range(mini(keys.size(), _chips.get_child_count())):
			var label := UpgradeFx.chip_value(_chips.get_child(i))
			if label != null:
				label.text = UpgradeFx.stat_text(i, int(values[keys[i]]), parts_total)

	## Estado final na hora (pulou, reduzir movimento, ou a cerimônia acabou).
	func _snap() -> void:
		for tween: Tween in _tweens:
			if tween.is_valid():
				tween.kill()
		_tweens.clear()
		if _chips != null and is_instance_valid(_chips):
			_stat_values(after)
		if _bar != null and is_instance_valid(_bar):
			_bar.shown = float(after["power"]) / float(_bar.cap)
			_bar.glint = -1.0
			_bar.refresh()
		if _view != null and is_instance_valid(_view):
			_view.modulate = Color.WHITE


## Fio de carga sobre o botão: enche da esquerda para a direita enquanto o toque segura, e o preço cresce.
class ChargeBar:
	extends Control

	var _fill: float = 0.0
	var _tween: Tween

	func _init() -> void:
		name = "Charge"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func start() -> void:
		_kill()
		if UiFx.reduced():
			_fill = 1.0
			queue_redraw()
		else:
			_tween = create_tween()
			_tween.tween_method(_set_fill, _fill, 1.0, UpgradeFx.CHARGE_TIME * (1.0 - _fill) + 0.01) \
					.set_trans(Tween.TRANS_SINE)
		_scale_prices(1.14)

	func stop() -> void:
		_kill()
		_fill = 0.0
		queue_redraw()
		_scale_prices(1.0)

	func _kill() -> void:
		if _tween != null and _tween.is_valid():
			_tween.kill()

	func _set_fill(v: float) -> void:
		_fill = v
		queue_redraw()

	func _scale_prices(value: float) -> void:
		if UiFx.reduced():
			return
		for node: Node in get_parent().find_children("Price_*", "Label", true, false):
			var label := node as Label
			label.pivot_offset = label.size * 0.5
			var tween := label.create_tween()
			tween.tween_property(label, "scale", Vector2.ONE * value, 0.1).set_trans(Tween.TRANS_QUAD)

	func _draw() -> void:
		if _fill <= 0.0:
			return
		var r := Rect2(Vector2(2.0, size.y - 6.0), Vector2((size.x - 4.0) * _fill, 4.0))
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * _fill, size.y)), Color(1, 1, 1, 0.14 * _fill))
		draw_rect(r, Color(UiTheme.GOLD_DARK, 0.9))
		draw_rect(Rect2(r.position, Vector2(r.size.x, 1.5)), Color(1, 1, 1, 0.7))


## Brilho dourado que pulsa devagar em volta do botão (a "respiração" do upgrade disponível).
class Breath:
	extends Control

	func _init() -> void:
		name = "Breath"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		modulate.a = 0.55

	func _ready() -> void:
		if UiFx.reduced():
			return
		var tween := create_tween().set_loops()
		tween.tween_property(self, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE)
		tween.tween_property(self, "modulate:a", 0.2, 1.1).set_trans(Tween.TRANS_SINE)

	func _draw() -> void:
		for i: int in range(3):
			var g := float(i) * 1.5
			draw_rect(Rect2(Vector2(-g, -g), size + Vector2.ONE * g * 2.0), Color(UiTheme.GOLD, 0.2 - 0.06 * float(i)),
					false, 1.5)


## "PODER": fio com o poder atual sobre o poder da nave no nível máximo; enche com um brilho que corre.
class PowerBar:
	extends HBoxContainer

	var power: int = 0
	var cap: int = 1
	## Fração desenhada (0 a 1) e posição do brilho (0 a 1; negativo = sem brilho).
	var shown: float = 0.0
	var glint: float = -1.0
	var _track: Control
	var _tween: Tween

	func _init() -> void:
		name = "PowerBar"
		add_theme_constant_override("separation", 5)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var title := UiTheme.label(TranslationServer.translate("command.power").to_upper(), UiTheme.SMALL_SIZE,
				UiTheme.GOLD)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(title)
		_track = Control.new()
		_track.name = "Track"
		_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_track.custom_minimum_size = Vector2(24.0, 7.0)
		_track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_track.draw.connect(_draw_track)
		add_child(_track)

	func refresh() -> void:
		if _track != null:
			_track.queue_redraw()

	## Enche até `to` (fração) em `seconds`; o brilho cruza o fio uma vez.
	func play(to: float, seconds: float) -> void:
		if _tween != null and _tween.is_valid():
			_tween.kill()
		if UiFx.reduced():
			shown = to
			refresh()
			return
		_tween = create_tween().set_parallel()
		_tween.tween_method(func(v: float) -> void:
			shown = v
			refresh(), shown, to, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tween.tween_method(func(v: float) -> void:
			glint = v
			refresh(), 0.0, 1.2, seconds + 0.2)
		_tween.chain().tween_callback(func() -> void:
			glint = -1.0
			refresh())

	func _draw_track() -> void:
		var r := Rect2(Vector2.ZERO, _track.size)
		_track.draw_rect(r, Color(UiTheme.DEEP_BLUE, 0.9))
		var fill := clampf(shown, 0.0, 1.0)
		var w := maxf(2.0, r.size.x * fill) if fill > 0.0 else 0.0
		if w > 0.0:
			_track.draw_rect(Rect2(r.position, Vector2(w, r.size.y)), UiTheme.GOLD)
			_track.draw_rect(Rect2(r.position, Vector2(w, 2.0)), Color(1, 1, 1, 0.45))
		if glint >= 0.0 and w > 0.0:
			var gx := minf(r.size.x * glint, w)
			_track.draw_rect(Rect2(Vector2(maxf(0.0, gx - 7.0), 0.0), Vector2(minf(7.0, gx), r.size.y)),
					Color(1, 1, 1, 0.75 * (1.0 - clampf(glint - 1.0, 0.0, 0.2) / 0.2)))
		_track.draw_rect(r, Color(UiTheme.GOLD, 0.55), false, 1.0)
