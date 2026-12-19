class_name ResultsClimb
extends PanelContainer
## A tela de resultado abre com a subida (1.43, plano .ai/09 Pilar G item 1): logo abaixo da faixa e antes do placar,
## o Profundímetro grande. O marcador sobe do nó da missão na Carta da Ascensão até o fim da fase (na derrota, até
## onde a nave caiu) em CLIMB segundos, os marcos conquistados acendem em sequência (chefes vencidos, cápsulas,
## clima, o fim), cada trecho fechado ganha a nota dele (C a SS) ao lado do trilho, e a frase "Você subiu 230 m"
## carimba na chegada. Na derrota, os traços "Quase lá" de antes desta partida (coral: onde caiu da última vez;
## dourado: o melhor) e um empurrão: quanto faltou. No Abismo Infinito, o contador de profundidade com o recorde.
##
## Só lê o resultado e o roteiro da missão (nada aqui muda a Sim nem o save). As mesmas regras de altura do HUD
## (AscensionChart, "%s m" com Locale.format_number). O leiaute é fixo desde o setup (a animação só redesenha o
## medidor e mexe em `modulate`/`scale` dos textos): os testes leem a tela 3 quadros depois de abrir.
## Sem subida para mostrar (summary vazio: modos de corrida, chefe sozinho, derrota sem sair do lugar) fica oculto.

## Subida do marcador (s) e o respiro depois da chegada, antes do placar (ResultsScreen soma os dois).
const CLIMB := 1.2
const SETTLE := 0.3
## Medidor: largura (altitudes à esquerda do trilho, notas à direita) e altura.
const GAUGE := Vector2(92, 138)
const RAIL_X := 52.0
const RAIL_W := 4.0
const PAD := 9.0
## O chefe "vencido" precisa ter ficado para trás: o relógio da fase para durante a luta.
const BOSS_EPS := 0.0005
## Abismo: tique a cada 5 profundidades (o Oricalco do modo vem de 5 em 5; Modes.apply_result).
const ABYSS_STEP := 5
const MILESTONES: Array[String] = ["miniboss", "boss", "weather", "capsule", "end"]
const COLORS := {"miniboss": UiTheme.VIOLET, "boss": UiTheme.CORAL, "weather": UiTheme.CYAN,
		"capsule": UiTheme.MINT, "end": UiTheme.GOLD}

## A subida desta partida (summary); vazio = painel oculto.
var info: Dictionary = {}
## Animação: 0 (marcador no começo) a 1 (chegou). Redesenha o medidor e acende os marcos ao passar.
var t: float = 1.0:
	set(value):
		t = clampf(value, 0.0, 1.0)
		_advance()
var _gauge: Control
var _title: Label
var _sentence: Label
var _sub: Label
var _chips: Label
var _playing := false
## Marcos e tiques já acesos nesta animação (o som sobe um tom a cada um).
var _lit: int = 0
var _lit_keys: Dictionary = {}
var _arrived := false
var _pulse_at: float = -1.0
var _pulse: float = 0.0:
	set(value):
		_pulse = value
		if _gauge != null:
			_gauge.queue_redraw()
var _tweens: Array[Tween] = []


func _init() -> void:
	name = "Climb"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := UiTheme.chamfer(Color(UiTheme.ABYSS, 0.45), Color(UiTheme.CYAN, 0.28), 1, 5)
	box.content_margin_left = 4
	box.content_margin_right = 10
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	add_theme_stylebox_override("panel", box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_gauge = Control.new()
	_gauge.name = "Gauge"
	_gauge.custom_minimum_size = GAUGE
	_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gauge.draw.connect(_draw_gauge)
	row.add_child(_gauge)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 3)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	_title = _wrap(UiTheme.heading("", UiTheme.SMALL_SIZE, UiTheme.CYAN))
	col.add_child(_title)
	_sentence = _wrap(UiTheme.heading("", UiTheme.HEADING_SIZE, UiTheme.WHITE))
	_sentence.name = "Sentence"
	col.add_child(_sentence)
	_sub = _wrap(UiTheme.label("", UiTheme.SMALL_SIZE, UiTheme.TEXT, true))
	col.add_child(_sub)
	_chips = _wrap(UiTheme.label("", UiTheme.SMALL_SIZE, UiTheme.TURQUOISE, true))
	col.add_child(_chips)


static func _wrap(node: Label) -> Label:
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


# --- Regras (puras: testes) -------------------------------------------------------------------


## A subida da partida, montada do resultado e do roteiro da missão (`mission`, já carregado; vazio no Abismo):
## {"kind": "climb" ou "abyss", ...}. Vazio quando não há subida para mostrar:
## - modos de corrida (Arcade, Boss Rush, Diário, Correntes, Sobrevivência, co-op): a corrida tem várias fases ou
##   nenhuma está na Carta; só a campanha e a Prática sobem a Carta, e o Abismo conta a profundidade;
## - missão sem subida (AscentRecord.tracks: chefe sozinho, revanche) ou fora da Carta;
## - derrota sem sair do lugar (progresso abaixo de AscentRecord.MIN_MARK).
## `ascent_before` e `abyss_before` são os traços e o recorde de antes desta partida (App._on_mission_finished);
## `cleared_before` diz se a fase já tinha sido vencida (vitórias de antes da 1.39 não têm traço gravado).
## Muralhas: as que ficaram abaixo do ponto alcançado foram atravessadas, e acendem também.
static func summary(result: Dictionary, mission: Dictionary) -> Dictionary:
	var mode := String(result.get("mode", ""))
	var before: Dictionary = result.get("ascent_before", {})
	if mode == "abyss":
		var depth := int(result.get("depth", 0))
		if depth <= 0:
			return {}
		var best := int(result.get("abyss_before", 0))
		var top := ceili(maxf(float(maxi(depth, best)) * 1.15, float(ABYSS_STEP)) / ABYSS_STEP) * ABYSS_STEP
		return {"kind": "abyss", "depth": depth, "best": best, "top": top, "record": best > 0 and depth > best,
				"reach": float(depth) / top}
	if mode not in ["", "practice"]:
		return {}
	var mission_id := StringName(String(result.get("mission", "")))
	var span := AscensionChart.span(mission_id)
	if span == Vector2.ZERO or not AscentRecord.tracks(mission):
		return {}
	var cleared := bool(result.get("cleared", false))
	var reach := 1.0 if cleared else clampf(float(result.get("progress", 0.0)), 0.0, 1.0)
	if reach < AscentRecord.MIN_MARK:
		return {}
	var start := AscensionChart.altitude(span.x)
	var here := AscensionChart.altitude(lerpf(span.x, span.y, reach))
	var length := float(mission.get("length_s", 0.0))
	var out := {"kind": "climb", "cleared": cleared, "reach": reach, "span": span, "start": start, "here": here,
			"end": AscensionChart.altitude(span.y), "meters": absi(here - start), "down": span.y < span.x,
			"best": 1.0 if bool(result.get("cleared_before", false)) else float(before.get("best", -1.0)),
			"last_death": float(before.get("last_death", -1.0)),
			"drones": int(result.get("drones", 0)), "marks": [], "sections": [], "walls": []}
	var bosses := int(result.get("bosses", -1))
	var boss_n := 0
	var starts: Array[float] = []
	# Bifurcação da m2 (1.45, SimFork): só o ramo que a partida rodou (sem escolha, o calmo, como o roteiro antigo).
	var fork := StringName(String(result.get("fork", "")))
	for ev: Variant in mission.get("events", []):
		var e := ev as Dictionary
		if not SimFork.runs(e, fork):
			continue
		var op := String(e.get("op", ""))
		var at := clampf(float(e.get("t", 0.0)) / length, 0.0, 1.0)
		if op == "section":
			starts.append(at)
		elif op == "wall":
			var wall_end := clampf(at + float(e.get("duration", 0.0)) / length, at, 1.0)
			(out["walls"] as Array).append({"from": at, "to": wall_end, "done": cleared or wall_end <= reach})
		elif op in MILESTONES:
			var done := cleared or at <= reach
			if op in ["miniboss", "boss"]:
				# Chefe vencido: os primeiros `bosses` da fase (Sim.bosses_killed), em ordem. Sem a contagem, o que
				# ficou para trás no relógio (que para durante a luta).
				done = cleared or (boss_n < bosses if bosses >= 0 else reach > at + BOSS_EPS)
				boss_n += 1
			elif op == "end":
				done = cleared
			(out["marks"] as Array).append({"at": at, "kind": op, "done": done})
	var grades: Array = result.get("section_grades", [])
	for i: int in range(starts.size()):
		var end := starts[i + 1] if i + 1 < starts.size() else 1.0
		(out["sections"] as Array).append({"from": starts[i], "to": end,
				"grade": int(grades[i]) if i < grades.size() else Grade.NONE})
	return out


## "230 m", como no Profundímetro da partida.
static func meters_text(meters: int) -> String:
	return "%s m" % Locale.format_number(meters)


# --- Tela --------------------------------------------------------------------------------------


## Monta o painel para o resultado (o texto final já fica no lugar; a animação não mexe no leiaute).
func setup(result: Dictionary, mission: Dictionary) -> void:
	_stop()
	info = summary(result, mission)
	visible = not info.is_empty()
	t = 1.0
	if not visible:
		return
	_chips.text = ""
	if info["kind"] == "abyss":
		# O modo já está no subtítulo da tela, logo acima: aqui, sem título.
		_title.text = ""
		_sentence.text = tr("results.abyss_reached") % int(info["depth"])
		if bool(info["record"]):
			_sub.text = tr("results.abyss_record")
		else:
			_sub.text = tr("hud.depth_best") % int(info["best"]) if int(info["best"]) > 0 else ""
		_sub.add_theme_color_override("font_color", UiTheme.GOLD if bool(info["record"]) else UiTheme.TEXT_DIM)
	else:
		var span: Vector2 = info["span"]
		var key := AscensionChart.stratum_key(lerpf(span.x, span.y, float(info["reach"])))
		_title.text = AscensionChart.short_name(tr(key)).to_upper() if not key.is_empty() else tr("map.title").to_upper()
		var climbed := tr("results.climb_down") if bool(info["down"]) else tr("results.climb_up")
		_sentence.text = climbed % meters_text(int(info["meters"]))
		_sub.text = _sub_text()
		_sub.add_theme_color_override("font_color", UiTheme.GOLD if _sub_gold() else UiTheme.TEXT)
		if int(info["drones"]) > 0:
			_chips.text = tr("results.climb_escort") % int(info["drones"])
	_title.visible = not _title.text.is_empty()
	_sub.visible = not _sub.text.is_empty()
	_chips.visible = not _chips.text.is_empty()
	_sentence.add_theme_color_override("font_color", UiTheme.WHITE)
	var bold := UiTheme.bold_font()
	if bold != null:
		for node: Label in [_title, _sentence]:
			node.add_theme_font_override("font", bold)


## Vitória: a conquista nova na Carta (fase vencida pela primeira vez). Derrota: o que foi bom nesta tentativa
## (melhor avanço; mais longe que a última queda) e quanto faltou até a meta.
func _sub_text() -> String:
	var best := float(info["best"])
	var last := float(info["last_death"])
	var reach := float(info["reach"])
	if bool(info["cleared"]):
		return tr("results.climb_first") if best < 1.0 else ""
	var lines := PackedStringArray()
	if best >= AscentRecord.MIN_MARK and reach > best:
		lines.append(tr("results.climb_best"))
	elif last >= AscentRecord.MIN_MARK and reach > last:
		lines.append(tr("results.climb_further"))
	lines.append(tr("results.climb_left") % meters_text(absi(int(info["end"]) - int(info["here"]))))
	return "\n".join(lines)


func _sub_gold() -> bool:
	var reach := float(info["reach"])
	return bool(info["cleared"]) or (float(info["best"]) >= AscentRecord.MIN_MARK and reach > float(info["best"])) \
			or (float(info["last_death"]) >= AscentRecord.MIN_MARK and reach > float(info["last_death"]))


## Começa a subida (som de vaga subindo; os marcos tocam um tique cada, o tom subindo). Devolve a duração.
func play() -> float:
	_stop()
	if not visible:
		return 0.0
	_playing = true
	_lit = 0
	_lit_keys.clear()
	_arrived = false
	t = 0.0
	for node: Label in [_sentence, _sub, _chips]:
		node.modulate.a = 0.0
	AudioManager.play("fx_sea_rise", 0.8, 0.0, -6.0, "UI")
	var tween := create_tween()
	tween.tween_property(self, "t", 1.0, CLIMB).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tweens.append(tween)
	return CLIMB


## Estado final na hora, sem os sons que faltavam (toque, tecla, voltar, ou reduzir movimento).
func finish() -> void:
	_stop()
	_pulse = 0.0
	t = 1.0
	for node: Label in [_sentence, _sub, _chips]:
		node.modulate.a = 1.0
		node.scale = Vector2.ONE


func playing() -> bool:
	return _playing


func _stop() -> void:
	_playing = false
	for tween: Tween in _tweens:
		if tween != null and tween.is_valid():
			tween.kill()
	_tweens.clear()


## Posição do marcador (0 a 1 da fase) com a animação em `t`.
func shown() -> float:
	return float(info.get("reach", 0.0)) * t


func _advance() -> void:
	if _gauge != null:
		_gauge.queue_redraw()
	if not _playing or info.is_empty():
		return
	var p := shown()
	for key: Variant in _passed(p):
		if _lit_keys.has(key):
			continue
		_lit_keys[key] = true
		_lit += 1
		AudioManager.play("fx_tray_tick", pow(2.0, mini(2 * (_lit - 1), 14) / 12.0), 0.0, -8.0, "UI")
		_ping(float(key))
	if t >= 1.0 and not _arrived:
		_arrived = true
		_playing = false
		_arrive()


## Marcos acesos até `p`: a posição (0 a 1) de cada um, que serve de chave.
func _passed(p: float) -> Array[float]:
	var out: Array[float] = []
	if info["kind"] == "abyss":
		var depth := float(info["depth"])
		var top := float(info["top"])
		var d := ABYSS_STEP
		while d <= depth and d / top <= p + 0.0001:
			out.append(d / top)
			d += ABYSS_STEP
		return out
	for m: Dictionary in info["marks"]:
		if bool(m["done"]) and float(m["at"]) <= p + 0.0001:
			out.append(float(m["at"]))
	for s: Dictionary in info["sections"]:
		if int(s["grade"]) != Grade.NONE and float(s["to"]) <= p + 0.0001:
			out.append(float(s["to"]) - 0.00001)
	for w: Dictionary in info["walls"]:
		if bool(w["done"]) and float(w["to"]) <= p + 0.0001:
			out.append(float(w["to"]) + 0.00001)
	return out


func _ping(at: float) -> void:
	if UiFx.reduced():
		return
	_pulse_at = at
	_pulse = 1.0
	var tween := create_tween()
	tween.tween_property(self, "_pulse", 0.0, 0.4)
	_tweens.append(tween)


## Chegada: a frase carimba; a vitória toca o stinger; a derrota que foi mais longe (e o recorde do Abismo), o sonar
## do "Novo trecho!".
func _arrive() -> void:
	if info["kind"] == "abyss":
		if bool(info["record"]):
			AudioManager.play("fx_sonar", 1.6, 0.0, -4.0, "UI")
	elif bool(info["cleared"]):
		AudioManager.play("fx_stinger_major", 1.0, 0.0, -4.0, "UI")
	elif _sub_gold():
		AudioManager.play("fx_sonar", 1.6, 0.0, -4.0, "UI")
	_sentence.pivot_offset = _sentence.size * 0.5
	_sentence.scale = Vector2(1.25, 1.25)
	var tween := create_tween().set_parallel()
	tween.tween_property(_sentence, "modulate:a", 1.0, 0.12)
	tween.tween_property(_sentence, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_sub, "modulate:a", 1.0, 0.25).set_delay(0.12)
	tween.tween_property(_chips, "modulate:a", 1.0, 0.25).set_delay(0.18)
	_tweens.append(tween)


# --- Desenho ------------------------------------------------------------------------------------


func _top() -> float:
	return PAD + 4.0


func _bottom() -> float:
	return _gauge.size.y - PAD


func _y(at: float) -> float:
	return roundf(_bottom() - clampf(at, 0.0, 1.0) * (_bottom() - _top()))


func _draw_gauge() -> void:
	if info.is_empty():
		return
	var font := get_theme_default_font()
	var fs := UiTheme.scaled(UiTheme.SMALL_SIZE)
	var x := RAIL_X
	var top := _top()
	var bottom := _bottom()
	var p := shown()
	var py := _y(p)
	_gauge.draw_rect(Rect2(x - RAIL_W * 0.5, top, RAIL_W, bottom - top), Color(UiTheme.CYAN, 0.18))
	_gauge.draw_rect(Rect2(x - RAIL_W * 0.5, py, RAIL_W, bottom - py), Color(UiTheme.CYAN, 0.85))
	if info["kind"] == "climb":
		# Muralha: coral até ser atravessada; depois, ouro.
		for w: Dictionary in info["walls"]:
			var y0 := _y(float(w["from"]))
			var y1 := _y(float(w["to"]))
			var crossed := bool(w["done"]) and float(w["to"]) <= p + 0.0001
			_gauge.draw_rect(Rect2(x - RAIL_W * 0.5 - 1.0, y1, RAIL_W + 2.0, maxf(1.0, y0 - y1)),
					Color(UiTheme.GOLD, 0.85) if crossed else Color(UiTheme.CORAL, 0.4))
	var half := RAIL_W * 0.5 + 5.0
	if info["kind"] == "abyss":
		_draw_abyss(font, fs, p, half)
	else:
		_draw_climb(font, fs, p, half)
	if _pulse > 0.0 and _pulse_at >= 0.0:
		_gauge.draw_arc(Vector2(x, _y(_pulse_at)), 5.0 + 9.0 * (1.0 - _pulse), 0.0, TAU, 20,
				Color(UiTheme.WHITE, _pulse), 1.5, true)
	# A nave: triângulo claro com contorno escuro, como no HUD (um pouco maior).
	var c := Vector2(x, py)
	_gauge.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(8, 6), c + Vector2(-8, 6)]),
			Color(UiTheme.ABYSS, 0.9))
	_gauge.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -5), c + Vector2(5, 4), c + Vector2(-5, 4)]),
			UiTheme.WHITE)


func _draw_climb(font: Font, fs: int, p: float, half: float) -> void:
	var x := RAIL_X
	var best := float(info["best"])
	var last := float(info["last_death"])
	if best >= AscentRecord.MIN_MARK and best < 1.0:
		_gauge.draw_line(Vector2(x - half, _y(best)), Vector2(x + half, _y(best)), UiTheme.GOLD, 2.0)
	if last >= AscentRecord.MIN_MARK:
		_gauge.draw_line(Vector2(x - half, _y(last)), Vector2(x + half, _y(last)), UiTheme.CORAL, 2.0)
	for s: Dictionary in info["sections"]:
		var from := float(s["from"])
		if from > 0.01:
			_gauge.draw_line(Vector2(x - half + 1.0, _y(from)), Vector2(x + half - 1.0, _y(from)),
					Color(UiTheme.WHITE, 0.55), 1.0)
		var mid := _y((from + float(s["to"])) * 0.5)
		var grade := int(s["grade"])
		if grade != Grade.NONE and float(s["to"]) <= p + 0.0001:
			_text(font, Grade.letter(grade), Vector2(x + 9.0, mid), fs + 1, Grade.color(grade), false, true)
		else:
			_gauge.draw_circle(Vector2(x + 12.0, mid), 1.5, Color(UiTheme.TEXT_DIM, 0.5))
	for m: Dictionary in info["marks"]:
		var at := float(m["at"])
		_mark(Vector2(x, _y(at)), String(m["kind"]), bool(m["done"]) and at <= p + 0.0001, 4.0)
	# Altitudes: começo embaixo e fim em cima (apagadas) e a da nave, que anda com ela.
	var span: Vector2 = info["span"]
	var here := AscensionChart.altitude(lerpf(span.x, span.y, p))
	var py := _y(p)
	var ends := [[_bottom(), int(info["start"])], [_top(), int(info["end"])]]
	for pair: Array in ends:
		if absf(float(pair[0]) - py) > float(fs) + 2.0:
			_text(font, meters_text(int(pair[1])), Vector2(x - 9.0, float(pair[0])), fs, UiTheme.TEXT_DIM, true)
	_text(font, meters_text(here), Vector2(x - 9.0, py), fs, UiTheme.WHITE, true, true)


func _draw_abyss(font: Font, fs: int, p: float, half: float) -> void:
	var x := RAIL_X
	var top := float(info["top"])
	var d := ABYSS_STEP
	while d < top:
		var at := d / top
		var lit := at <= p + 0.0001
		_gauge.draw_line(Vector2(x - half + 1.0, _y(at)), Vector2(x + half - 1.0, _y(at)),
				Color(UiTheme.GOLD if lit else UiTheme.WHITE, 0.9 if lit else 0.4), 1.0 + (1.0 if lit else 0.0))
		d += ABYSS_STEP
	var best := int(info["best"])
	if best > 0:
		_gauge.draw_line(Vector2(x - half, _y(best / top)), Vector2(x + half, _y(best / top)), UiTheme.GOLD, 2.0)
	var py := _y(p)
	if absf(_bottom() - py) > float(fs) + 2.0:
		_text(font, "0", Vector2(x - 9.0, _bottom()), fs, UiTheme.TEXT_DIM, true)
	_text(font, str(roundi(p * top)), Vector2(x - 9.0, py), fs + 2, UiTheme.WHITE, true, true)


## Texto centrado na vertical em `at`: à esquerda do ponto (`right` alinhado) ou à direita dele.
func _text(font: Font, text: String, at: Vector2, fs: int, color: Color, right: bool, bold: bool = false) -> void:
	var f := UiTheme.bold_font() if bold and UiTheme.bold_font() != null else font
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var y := clampf(at.y, float(fs) * 0.5, _gauge.size.y - float(fs) * 0.5)
	var pos := Vector2(at.x - w if right else at.x, roundf(y + f.get_ascent(fs) * 0.5 - f.get_descent(fs) * 0.5))
	_gauge.draw_string_outline(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, UiTheme.ABYSS)
	_gauge.draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


## Ícone do marco (os mesmos do Profundímetro da partida): vazio antes, cheio depois de conquistado.
func _mark(c: Vector2, kind: String, done: bool, r: float) -> void:
	var color: Color = COLORS.get(kind, UiTheme.WHITE)
	var pts: PackedVector2Array
	match kind:
		"miniboss":
			pts = PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
		"boss":
			pts = PackedVector2Array([c + Vector2(-r, r * 0.7), c + Vector2(-r, -r * 0.6), c + Vector2(-r * 0.4, 0),
					c + Vector2(0, -r), c + Vector2(r * 0.4, 0), c + Vector2(r, -r * 0.6), c + Vector2(r, r * 0.7)])
		"weather":
			pts = PackedVector2Array([c + Vector2(0, -r * 1.2), c + Vector2(r * 0.8, r * 0.1), c + Vector2(r * 0.5, r * 0.8),
					c + Vector2(-r * 0.5, r * 0.8), c + Vector2(-r * 0.8, r * 0.1)])
		"capsule":
			_gauge.draw_circle(c, r + 1.0, Color(UiTheme.ABYSS, 0.8))
			_gauge.draw_arc(c, r * 0.8, 0.0, TAU, 14, color, 1.0 + (1.0 if done else 0.0), true)
			return
		_:
			pts = PackedVector2Array([c + Vector2(-r * 1.3, -r * 0.45), c + Vector2(r * 1.3, -r * 0.45),
					c + Vector2(r * 1.3, r * 0.45), c + Vector2(-r * 1.3, r * 0.45)])
	var shadow := PackedVector2Array()
	for q: Vector2 in pts:
		shadow.append(c + (q - c) * 1.35)
	_gauge.draw_colored_polygon(shadow, Color(UiTheme.ABYSS, 0.8))
	if done:
		_gauge.draw_colored_polygon(pts, color)
	else:
		var loop := pts.duplicate()
		loop.append(pts[0])
		_gauge.draw_polyline(loop, color, 1.0, true)


# --- Leitura (testes) ---------------------------------------------------------------------------


## Rótulos do painel (leiaute: cabem e não se tocam).
func labels() -> Array[Label]:
	return [_title, _sentence, _sub, _chips]


func sentence() -> Label:
	return _sentence


## y do marcador no medidor (coordenadas do medidor).
func marker_y() -> float:
	return _y(shown())


func gauge() -> Control:
	return _gauge


func lit() -> int:
	return _lit
