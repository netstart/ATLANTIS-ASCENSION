class_name HudSea
extends Control
## O Mar no HUD (1.42; .ai/09-plano-sensacao-de-progresso.md, item L; regras em SeaState): um ícone de onda pequeno
## logo à esquerda do multiplicador e, a cada degrau novo da missão, um aviso curto ("MAR AGITADO" … "FÚRIA DO MAR")
## com um som suave que sobe de tom com o degrau (fx_sea_rise, tools/mix_alert_audio.py).
## - Forma e cor mudam juntas (daltônicos leem pela forma): Calmo é uma linha quase lisa; Agitado, duas ondas baixas;
##   Revolto, três cristas pontudas; Tempestade, uma onda alta que quebra; Fúria, a onda que quebra com espuma e
##   respingos. Cores: cinza-azulado, ciano, ouro, coral e violeta.
## - O aviso só sai no maior degrau já visto na missão (depois de um dano o mar volta a subir sem repetir os avisos);
##   a Fúria sempre avisa. O som toca a cada subida, baixinho. Descer não avisa: o ícone muda e basta.
## - Lê só `sim.sea_state()` (sem evento, sem gancho no Game). Retrato: o ícone fica na faixa do placar, à esquerda
##   da vaga do multiplicador (a pílula some sem corrente; a vaga, não), e o aviso logo abaixo da faixa, encostado à
##   direita da pista (sem o Profundímetro), abaixo da faixa dos trechos quando ela está à vista. PC: o ícone na
##   segunda linha do painel do placar, à direita, e o aviso à esquerda dele, na mesma linha.
## - Movimento reduzido: sem pulso no ícone e sem o "salto" do aviso (só aparece e some).

const ICON := Vector2(16, 12)
const GAP := 4.0
const CALLOUT_SECONDS := 1.8
const COLORS: Array[Color] = [UiTheme.TEXT_DIM, UiTheme.CYAN, UiTheme.GOLD, UiTheme.CORAL, UiTheme.VIOLET]
## Tom do som de subida em cada degrau (Agitado a Fúria): terça, quinta, oitava e a décima acima.
const PITCH: Array[float] = [1.0, 1.0, 1.26, 1.5, 2.0]

var reduced := false
var icon: Control
var callout: Label
var _sim: Sim
var _state: int = SeaState.CALM
var _announced: int = SeaState.CALM
var _callout_left: float = 0.0
var _time: float = 0.0
var _pop: Tween
var _pill_rect := Rect2()
var _portrait := true


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon = HudKit.ignore(Control.new())
	icon.name = "SeaIcon"
	icon.custom_minimum_size = ICON
	icon.size = ICON
	icon.draw.connect(_draw_icon)
	add_child(icon)
	callout = UiTheme.heading("", UiTheme.SMALL_SIZE, COLORS[1])
	callout.name = "SeaCallout"
	callout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	callout.add_theme_color_override("font_outline_color", UiTheme.ABYSS)
	callout.add_theme_constant_override("outline_size", 3)
	callout.visible = false
	callout.z_index = 1
	add_child(callout)


func _ready() -> void:
	reduced = UiFx.reduced()


## Texto do aviso de um degrau (vazio no Calmo).
static func callout_text(state: int) -> String:
	match state:
		SeaState.CHOPPY:
			return TranslationServer.translate("hud.sea_choppy")
		SeaState.ROUGH:
			return TranslationServer.translate("hud.sea_rough")
		SeaState.STORM:
			return TranslationServer.translate("hud.sea_storm")
		SeaState.FURY:
			return TranslationServer.translate("hud.sea_fury")
	return ""


## Nome do estado (leitor de tela e testes): o mesmo texto do aviso, e "Calmo" no começo.
static func state_name(state: int) -> String:
	return TranslationServer.translate("hud.sea_calm") if state == SeaState.CALM else callout_text(state)


## Um quadro (GameHud.refresh): `pill` é a pílula do multiplicador, já posta no lugar mesmo escondida.
func refresh(sim: Sim, pill: Control, portrait: bool, delta: float) -> void:
	if sim != _sim:
		_sim = sim
		_state = sim.sea_state()
		_announced = _state
		_callout_left = 0.0
	_time += delta
	var now := sim.sea_state()
	if now != _state:
		var rose := now > _state
		_state = now
		icon.tooltip_text = state_name(now)
		if rose:
			AudioManager.play("fx_sea_rise", PITCH[now], 0.0, -8.0 if now < SeaState.FURY else -4.0)
			if now > _announced or now == SeaState.FURY:
				_announced = maxi(_announced, now)
				_announce(now)
		elif not reduced:
			icon.modulate = Color(1.6, 1.6, 1.6)
	if not reduced:
		icon.modulate = icon.modulate.lerp(Color.WHITE, clampf(delta * 6.0, 0.0, 1.0))
	var rect := Rect2(pill.position, pill.size)
	if rect != _pill_rect or portrait != _portrait:
		_pill_rect = rect
		_portrait = portrait
		_place()
	_tick_callout(delta)
	icon.queue_redraw()


## Ícone e aviso no lugar (a vaga da pílula muda com o layout; o aviso também desce sob a faixa dos trechos).
func _place() -> void:
	var hud := get_parent() as GameHud
	var r := _pill_rect
	if _portrait:
		icon.position = Vector2(r.position.x - GAP - ICON.x, r.position.y + floorf((r.size.y - ICON.y) * 0.5))
	else:
		# Painel do PC: a pílula no alto à direita; o ícone na segunda linha, alinhado à direita dela.
		icon.position = Vector2(r.end.x - ICON.x, r.position.y + 34.0)
	if hud != null and callout.visible:
		_place_callout(hud)


func _place_callout(hud: GameHud) -> void:
	callout.reset_size()
	var field: Rect2 = hud.layout.get("field", Rect2())
	var w := callout.size.x
	if _portrait:
		var gutter := hud.depth_gauge().gutter() if hud.depth_gauge() != null else 0.0
		var left := String(Settings.get_value("handedness")) == "left"
		var right := field.end.x - 4.0 - (0.0 if left else gutter)
		# A vaga da faixa dos trechos (GameHud a põe abaixo da faixa do placar e do alvo de toque da pausa).
		var strip := float(hud.sections().get("_base_top"))
		var top := maxf(maxf(icon.position.y + ICON.y + 4.0, (hud.layout.get("hud", Rect2()) as Rect2).end.y + 3.0), strip)
		var band := hud.sections().band()
		if band != null and band.is_visible_in_tree():
			# A faixa entra animada: as linhas de dentro podem passar do retângulo dela nos primeiros quadros.
			var bottom := band.get_global_rect().end.y
			for c: Node in band.find_children("*", "Control", true, false):
				if (c as Control).is_visible_in_tree():
					bottom = maxf(bottom, (c as Control).get_global_rect().end.y)
			top = maxf(top, bottom + 3.0 - global_position.y)
		callout.position = Vector2(maxf(field.position.x + 4.0, right - w), top)
	else:
		# Painel do PC: na mesma linha do ícone, à esquerda dele (as vidas ficam no começo da linha).
		callout.position = Vector2(icon.position.x - 6.0 - w, icon.position.y + floorf((ICON.y - callout.size.y) * 0.5))


func _announce(state: int) -> void:
	callout.text = callout_text(state)
	callout.add_theme_color_override("font_color", COLORS[state])
	callout.visible = true
	_callout_left = CALLOUT_SECONDS
	var hud := get_parent() as GameHud
	if hud != null:
		_place_callout(hud)
	callout.pivot_offset = Vector2(callout.size.x, callout.size.y * 0.5)
	if _pop != null and _pop.is_valid():
		_pop.kill()
	callout.scale = Vector2.ONE
	callout.modulate = Color.WHITE
	if not reduced:
		_pop = HudKit.pop(callout, null, 1.25, Color(1.5, 1.5, 1.5), Color.WHITE, 0.35)


func _tick_callout(delta: float) -> void:
	if _callout_left <= 0.0:
		return
	_callout_left -= delta
	var hud := get_parent() as GameHud
	if hud != null:
		_place_callout(hud)
	callout.modulate.a = clampf(_callout_left / 0.4, 0.0, 1.0)
	# O rótulo do Profundímetro dá a vez ao aviso enquanto encostar nele (roda depois do refresh dele no quadro).
	var depth := hud.depth_gauge() if hud != null else null
	if depth != null and depth.label.visible \
			and depth.label.get_global_rect().grow(2.0).intersects(callout.get_global_rect()):
		depth.label.visible = false
	if _callout_left <= 0.0:
		callout.visible = false


## Estado mostrado (testes).
func shown_state() -> int:
	return _state


## Controles à vista (testes de layout).
func controls() -> Array[Control]:
	var out: Array[Control] = [icon]
	if callout.visible:
		out.append(callout)
	return out


# --- Ícone ---------------------------------------------------------------------------------------

func _draw_icon() -> void:
	var c := COLORS[_state]
	var w := ICON.x
	var h := ICON.y
	var base := h - 2.0
	# Pulso suave nos dois de cima (sem movimento reduzido).
	var beat := 0.0 if reduced or _state < SeaState.STORM else 0.5 + 0.5 * sin(_time * (5.0 if _state == SeaState.FURY
			else 3.0))
	# Fundo escuro (o ícone passa por cima de inimigos e balas no topo do campo).
	icon.draw_rect(Rect2(-1.0, -1.0, w + 2.0, h + 2.0), Color(UiTheme.ABYSS, 0.6))
	icon.draw_rect(Rect2(0.0, base + 1.0, w, 1.0), Color(c, 0.35))
	for p: PackedVector2Array in shape_lines(_state, ICON, beat):
		icon.draw_polyline(p, c, 1.6 if _state >= SeaState.STORM else 1.2, true)
	if _state == SeaState.FURY:
		for k: int in range(3):
			var at := Vector2(w * (0.55 + 0.15 * k), 2.0 + 1.5 * k - beat)
			icon.draw_circle(at, 0.9, Color(UiTheme.WHITE, 0.9))


## Linhas de cada estado em `size` (pontos da onda): a forma muda de verdade de um estado para o outro, não só a
## cor. Estática e pura (testes comparam as formas). `beat` (0 a 1) só ergue a crista da Tempestade e da Fúria.
static func shape_lines(state: int, size: Vector2, beat: float = 0.0) -> Array[PackedVector2Array]:
	var w := size.x
	var base := size.y - 2.0
	var out: Array[PackedVector2Array] = []
	match state:
		SeaState.CALM:
			out.append(_wave(w, base - 1.0, 0.6, 1.0, 9))
		SeaState.CHOPPY:
			out.append(_wave(w, base - 1.0, 1.4, 2.0, 13))
			out.append(_wave(w, base - 5.0, 1.0, 2.0, 13))
		SeaState.ROUGH:
			var p := PackedVector2Array()
			for k: int in range(7):
				p.append(Vector2(w * k / 6.0, base - (5.0 if k % 2 == 1 else 0.5)))
			out.append(p)
			out.append(_wave(w, base - 8.0, 0.8, 3.0, 13))
		_:
			# Onda que quebra: sobe pela esquerda, crista alta e o caracol voltando por cima.
			var top := 1.0 - beat
			var curl := PackedVector2Array([Vector2(0.0, base), Vector2(w * 0.25, base - 2.0),
					Vector2(w * 0.45, base - 6.0), Vector2(w * 0.6, top + 1.0), Vector2(w * 0.78, top),
					Vector2(w * 0.92, top + 2.0), Vector2(w * 0.86, top + 4.5), Vector2(w * 0.74, top + 4.0)])
			out.append(curl)
			out.append(PackedVector2Array([Vector2(w * 0.62, base), Vector2(w, base - 1.5)]))
			if state == SeaState.FURY:
				# Fúria: uma segunda onda quebrando atrás, mais baixa (os respingos vêm em _draw_icon).
				out.append(PackedVector2Array([Vector2(0.0, base - 4.0), Vector2(w * 0.15, base - 7.0),
						Vector2(w * 0.3, base - 8.0), Vector2(w * 0.38, base - 6.0)]))
	return out


static func _wave(w: float, y: float, amp: float, cycles: float, points: int) -> PackedVector2Array:
	var p := PackedVector2Array()
	for k: int in range(points):
		var t := k / float(points - 1)
		p.append(Vector2(w * t, y - amp * sin(TAU * cycles * t)))
	return p
