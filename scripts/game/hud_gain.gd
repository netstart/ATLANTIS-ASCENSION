class_name HudGain
extends Control
## Ganho sentido durante a fase (plano .ai/09, Pilar F e item Q): uma linha pequena logo abaixo do placar (no PC, dentro
## do painel do placar) com
##   - as 4 estrelas ao vivo (LiveGain.stars): "concluir" sempre acesa em contorno (cheia na vitória); "sem dano" acesa
##     até o primeiro casco perdido, quando trinca com som de vidro e fica rachada; "abatidos marcados" com o contador
##     abatidos/surgidos; "objetivo" acende quando o objetivo da missão está cumprido;
##   - a bandeja do saque: oricalco, Pérolas de Maré e cápsulas resgatadas contando ao vivo, com a regra do resultado
##     (Economy.loot_gain: o número da bandeja é o que o resultado paga na vitória), e os achados da fase (cristal de
##     fragmento, página do diário, glifos) como ícones pequenos.
## Os itens que caem na tela (HudDrops) voam até aqui; o oricalco do núcleo só entra na bandeja quando ele chega.
## Também junta os Ecos de Estilo do trecho para o resumo da faixa de trecho vencido (HudSections), no lugar da frase
## no meio das balas (Pilar F4).
## Só na campanha (os modos não pagam a economia: a linha some). Lê a Sim a cada quadro e só troca texto e desenho
## quando um valor muda.

## Lado de uma estrela, vão entre elas, lado dos ícones da bandeja e vão entre os grupos.
const PIP := 9.0
const PIP_GAP := 2.0
const ICON := 9.0
const GROUP_GAP := 9.0
const SLOT_GAP := 6.0
const ROW_H := 12.0
## Cristal, página e glifos mostrados na bandeja (os mais novos).
const MAX_FOUND := 5
## Tique da bandeja: intervalo mínimo entre dois (s).
const TICK_GAP := 0.3
const DROP_SOUNDS := {&"fragment": "fx_drop_fragment", &"core": "fx_drop_core", &"page": "fx_drop_page",
		&"glyph": "fx_drop_page"}
## Vibração ao surgir: [ms, força, prioridade].
const DROP_BUZZ := {&"fragment": [60, 0.6, 1], &"core": [30, 0.45, 0], &"page": [20, 0.35, 0], &"glyph": [16, 0.3, 0]}
## Espera do item do chefe: sai do meio do estouro (CombatFx.chain).
const BOSS_DELAY := 0.6
## A bandeja relê o resultado ao menos a cada tantos passos (o multiplicador das pérolas pode mudar sem pérola nova).
const LOOT_EVERY := 30

var reduced := false
## Itens que caem (o GameHud cria e põe por baixo dos rótulos do HUD).
var drops: HudDrops

var _sim: Sim
var _profile: Dictionary = {}
var _rewards := false
var _fragments := false
var _fragment_dropped := false
## A saída da fase começou: o chefe que cai agora é o último do roteiro (o do cristal de fragmento).
var _outro := false
var _field := Rect2()
var _max_w: float = 200.0
var _stars: Array[bool] = [false, true, true, false]
var _cracked := false
var _crack_t: float = -1.0
var _marked: Label
var _icons: Array[TextureRect] = []
var _counts: Array[Label] = []
var _shown: Array[int] = [-1, -1, -1]
var _pops: Array[Tween] = [null, null, null]
## Oricalco a caminho (núcleos voando): sai do número mostrado até chegar.
var _held: int = 0
var _found: Array[StringName] = []
var _pip_x: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _found_x: float = 0.0
var _found_y: float = 0.0
var _kill_pos := Vector2.INF
var _tick_left: float = 0.0
var _echoes: Array[Dictionary] = []
var _last_closed := false
var _loot: Dictionary = {}
var _loot_key := Vector4i(-1, -1, -1, -1)
var _loot_frame: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_marked = _label(UiTheme.GOLD)
	var tex: Array[Texture2D] = [ListScreen.icon(&"orichalcum"), ListScreen.icon(&"pearls"),
			SpriteBank.generated("pickups/survivor")]
	for k: int in range(3):
		var icon := HudKit.ignore(TextureRect.new()) as TextureRect
		icon.texture = tex[k]
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.size = Vector2(ICON, ICON)
		add_child(icon)
		_icons.append(icon)
		_counts.append(_label(UiTheme.WHITE))


func _label(color: Color) -> Label:
	var l := UiTheme.label("0", UiTheme.SMALL_SIZE, color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_outline_color", UiTheme.ABYSS)
	l.add_theme_constant_override("outline_size", 3)
	var tab := HudKit.tabular_font()
	if tab != null:
		l.add_theme_font_override("font", tab)
	add_child(l)
	return l


## Começo da missão: `rewards` é falso fora da campanha (a linha some). `profile` é o perfil do começo (distritos e
## aeronaves); `ships` as linhas de data/ships.json.
func setup(sim: Sim, profile: Dictionary, rewards: bool, ships: Array) -> void:
	_sim = sim
	_profile = profile
	_rewards = rewards and not profile.is_empty()
	_fragments = _rewards and LiveGain.fragments_pending(profile, sim.mission_id, ships)
	visible = _rewards
	_cracked = sim.scoring.hull_lost > 0
	_fragment_dropped = false
	_outro = sim.outro.active()
	refresh(sim, 0.0)


## Lugar da linha (canto de cima à esquerda) e a largura que ela pode usar (passa disso, a bandeja desce uma linha).
func place(at: Vector2, max_width: float, field: Rect2) -> void:
	position = at.floor()
	_max_w = max_width
	_field = field
	_arrange()


## Base da linha (o que fica abaixo dela no alto do campo começa daqui); `fallback` quando ela não aparece.
func bottom(fallback: float) -> float:
	return position.y + size.y if visible else fallback


## `y` empurrado para `gap` abaixo da linha, se ela aparece e chega lá.
func below(y: float, gap: float) -> float:
	return maxf(y, position.y + size.y + gap) if visible else y


# --- Quadro a quadro -------------------------------------------------------------------------

func refresh(sim: Sim, delta: float) -> void:
	_sim = sim
	_tick_left -= delta
	if _crack_t >= 0.0:
		_crack_t += delta
		if _crack_t > 0.45:
			_crack_t = -1.0
		queue_redraw()
	if not visible:
		return
	var stars := LiveGain.stars(sim)
	if not _cracked and not stars[LiveGain.Star.FLAWLESS]:
		_crack()
	if stars != _stars:
		_stars = stars
		queue_redraw()
	var marked := "%d/%d" % [sim.scoring.marked_killed, sim.scoring.marked_total]
	var relayout := false
	if marked != _marked.text or _marked.visible != (sim.scoring.marked_total > 0):
		_marked.text = marked
		_marked.visible = sim.scoring.marked_total > 0
		relayout = true
	# Relê o resultado só quando algo da bandeja mudou (ou a cada LOOT_EVERY passos, pelo multiplicador do Mar).
	var key := LiveGain.loot_key(sim)
	if key != _loot_key or sim.frame - _loot_frame >= LOOT_EVERY or _loot.is_empty():
		_loot_key = key
		_loot_frame = sim.frame
		_loot = LiveGain.loot(sim, _profile)
	var values: Array[int] = [int(_loot["orichalcum"]) - _held, int(_loot["pearls"]), int(_loot["rescued"])]
	for k: int in range(3):
		if values[k] == _shown[k]:
			continue
		var rose := _shown[k] >= 0 and values[k] > _shown[k]
		_shown[k] = values[k]
		_counts[k].text = Locale.format_number(values[k])
		relayout = true
		if rose:
			_bump(k)
	if relayout:
		_arrange()


## Trinca da estrela "sem dano" (o primeiro casco perdido): som de vidro e os cacos (sem eles com "reduzir movimento").
func _crack() -> void:
	_cracked = true
	_crack_t = -1.0 if reduced else 0.0
	AudioManager.play_priority("fx_glass_crack", 1.0, 0.04, -5.0)
	queue_redraw()


## O número `k` (0 oricalco, 1 pérolas, 2 cápsulas) subiu: pulso dourado e, nas pérolas, o tique da bandeja.
func _bump(k: int) -> void:
	if k == 1:
		_tick()
	if reduced:
		return
	var l := _counts[k]
	l.pivot_offset = l.size * 0.5
	_pops[k] = HudKit.pop(l, _pops[k], 1.35, Color(1.0, 0.9, 0.55), Color.WHITE, 0.3)


func _tick(pitch: float = 1.0) -> void:
	if _tick_left > 0.0:
		return
	_tick_left = TICK_GAP
	AudioManager.play("fx_tray_tick", pitch, 0.03, -10.0)


## Posições das estrelas, do contador, dos ícones e dos números (só na troca de valor ou de lugar).
func _arrange() -> void:
	var x := 0.0
	for i: int in range(4):
		_pip_x[i] = x + PIP * 0.5
		x += PIP + PIP_GAP
		if i == LiveGain.Star.MARKED and _marked.visible:
			_marked.reset_size()
			_marked.position = Vector2(x - 1.0, floorf((ROW_H - _marked.size.y) * 0.5))
			x += _marked.size.x + PIP_GAP
	var loot_w := 0.0
	for k: int in range(3):
		_counts[k].reset_size()
		loot_w += ICON + 1.0 + _counts[k].size.x + SLOT_GAP
	loot_w += _found.size() * (ICON + 1.0)
	var wrap := x + GROUP_GAP + loot_w > _max_w
	var lx := 0.0 if wrap else x + GROUP_GAP
	var ly := ROW_H if wrap else 0.0
	for k: int in range(3):
		_icons[k].position = Vector2(lx, ly + floorf((ROW_H - ICON) * 0.5))
		lx += ICON + 1.0
		_counts[k].position = Vector2(lx, ly + floorf((ROW_H - _counts[k].size.y) * 0.5))
		lx += _counts[k].size.x + SLOT_GAP
	_found_x = lx
	_found_y = ly + ROW_H * 0.5
	size = Vector2(maxf(x, lx + _found.size() * (ICON + 1.0)), ly + ROW_H)
	queue_redraw()


func _draw() -> void:
	var cy := ROW_H * 0.5
	for i: int in range(4):
		_draw_pip(i, Vector2(_pip_x[i], cy))
	for k: int in range(_found.size()):
		HudDrops.paint(self, _found[k], Vector2(_found_x + ICON * 0.5 + k * (ICON + 1.0), _found_y), ICON * 0.5)
	if _crack_t >= 0.0:
		# Cacos da estrela trincada voando para fora.
		var c := Vector2(_pip_x[LiveGain.Star.FLAWLESS], cy)
		var u := _crack_t / 0.45
		for k: int in range(4):
			var dir := Vector2.from_angle(-PI * 0.5 + TAU * k / 4.0 + 0.4)
			var p := c + dir * (3.0 + 9.0 * u)
			var shard := PackedVector2Array([p, p + dir.rotated(1.9) * 2.5, p + dir.rotated(-1.9) * 2.5])
			draw_colored_polygon(shard, Color(0.85, 0.95, 1.0, 1.0 - u))


## Estrela `i`: cheia em ouro quando acesa; contorno quando apagada (a de concluir, contorno em ouro); rachada quando o
## "sem dano" se perdeu.
func _draw_pip(i: int, c: Vector2) -> void:
	var pts := _star_points(c, PIP * 0.5)
	var closed := pts + PackedVector2Array([pts[0]])
	var lit := _stars[i]
	if i == LiveGain.Star.FLAWLESS and _cracked:
		draw_colored_polygon(pts, Color(0.45, 0.52, 0.62, 0.75))
		draw_polyline(closed, Color(UiTheme.ABYSS, 0.9), 1.0)
		draw_polyline(PackedVector2Array([c + Vector2(-1.5, -3.5), c + Vector2(0.5, -0.5), c + Vector2(-1.0, 1.0),
				c + Vector2(1.5, 3.5)]), Color(1, 1, 1, 0.9), 1.0)
		return
	if lit:
		draw_colored_polygon(pts, UiTheme.GOLD)
		draw_polyline(closed, Color(UiTheme.ABYSS, 0.9), 1.0)
	else:
		draw_colored_polygon(pts, Color(UiTheme.ABYSS, 0.55))
		draw_polyline(closed, UiTheme.GOLD if i == LiveGain.Star.CLEAR else Color(UiTheme.TEXT_DIM, 0.9), 1.0)


static func _star_points(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k: int in range(10):
		pts.append(c + Vector2.from_angle(-PI * 0.5 + PI * k / 5.0) * (r if k % 2 == 0 else r * 0.45))
	return pts


# --- Eventos da Sim (o Game repassa) ---------------------------------------------------------

func on_event(ev: Dictionary, sim: Sim) -> void:
	var type := StringName(String(ev.get("type", "")))
	if type == &"kill":
		_kill_pos = ev.get("pos", Vector2.INF)
		return
	if type == &"section_clear" and int(ev.get("index", 0)) >= AscentRecord.SECTIONS - 1:
		_last_closed = true
	if type == &"outro":
		_outro = true
	if type == &"glyph_reset" and _found.has(&"glyph"):
		# Ordem errada: os glifos da série se perdem (a Sim zera a sequência).
		_found = _found.filter(func(k: StringName) -> bool: return k != &"glyph")
		_arrange()
	if not _rewards or drops == null:
		return
	var kind := LiveGain.drop_for(ev, _fragments and not _fragment_dropped, _outro or LiveGain.last_boss(sim))
	if kind == &"":
		return
	var at: Vector2 = _kill_pos if kind == &"glyph" else ev.get("pos", Vector2.INF)
	if at == Vector2.INF:
		at = Vector2(sim.field.x * 0.5, sim.field.y * 0.3)
	var amount := 0
	if kind == &"core":
		amount = LiveGain.boss_orichalcum(sim, _profile)
		_held += amount
	elif kind == &"fragment":
		_fragment_dropped = true
	var delay := BOSS_DELAY if type == &"boss_dead" else 0.0
	var slot := 0 if kind == &"core" else -1
	drops.drop(kind, _field.position + at, _slot_point.bind(slot), _landed.bind(kind, amount), delay)
	if delay > 0.0:
		get_tree().create_timer(delay).timeout.connect(_announce.bind(kind))
	else:
		_announce(kind)


## Som e vibração do item que surgiu.
func _announce(kind: StringName) -> void:
	AudioManager.play_priority(String(DROP_SOUNDS[kind]), 1.25 if kind == &"glyph" else 1.0, 0.0,
			-9.0 if kind == &"glyph" else -4.0)
	var buzz: Array = DROP_BUZZ[kind]
	Settings.vibrate(int(buzz[0]), float(buzz[1]), int(buzz[2]))


## Ponto de chegada na tela do HUD: o ícone do oricalco (`slot` 0) ou a vaga do próximo achado (-1).
func _slot_point(slot: int) -> Vector2:
	if slot >= 0:
		return _icons[slot].get_global_rect().get_center()
	return global_position + Vector2(_found_x + ICON * 0.5 + mini(_found.size(), MAX_FOUND - 1) * (ICON + 1.0), _found_y)


func _landed(kind: StringName, amount: int) -> void:
	_tick(1.0 if kind == &"core" else 1.2)
	if kind == &"core":
		_held = maxi(0, _held - amount)
		if _sim != null:
			refresh(_sim, 0.0)
		return
	_found.append(kind)
	while _found.size() > MAX_FOUND:
		_found.pop_front()
	_arrange()


# --- Ecos de Estilo no resumo do trecho ------------------------------------------------------

## O Eco vai para o resumo do trecho (não aparece no campo)? Guarda-o para take_echoes.
func absorb_echo(c: Dictionary, sim: Sim) -> bool:
	if not LiveGain.echo_to_strip(c, sim, _last_closed):
		return false
	_echoes.append(c)
	return true


## Ecos do trecho que fechou (a faixa de trecho vencido pede) e zera para o próximo.
func take_echoes() -> Array[Dictionary]:
	var out := _echoes.duplicate()
	_echoes.clear()
	return out


# --- Leitura (testes) ------------------------------------------------------------------------

func cracked() -> bool:
	return _cracked


func stars_shown() -> Array[bool]:
	return _stars.duplicate()


## Números mostrados agora: [oricalco, pérolas, cápsulas].
func shown() -> Array[int]:
	return _shown.duplicate()


func found() -> Array[StringName]:
	return _found.duplicate()


func held() -> int:
	return _held
