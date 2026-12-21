class_name PurchaseFx
extends RefCounted
## Emoção da compra (Loja): toda compra vira um pequeno momento de recompensa, no espírito da abertura de baú dos
## jogos de celular (suspense curto, estouro, selo). A LÓGICA nunca espera: quem chama grava a compra na hora e
## só depois pede a cena (`play`), que é puramente visual e roda por cima da tela já remontada.
##
## Linha do tempo de uma compra (normal ≤ 1,8 s; "reduzir movimento" fica só com som, faixa e selo):
##   0,00  som de compra (maior nas raridades altas) e o anel que enche em volta do botão (0,15 s);
##   0,15  a carteira pisca e as pérolas voam do botão até o item (ou do botão até a carteira, num pacote);
##   0,50  o item estala: faísca na cor da raridade, raios, tremida curta, clarão nas raridades altas, a faixa
##         "NOVO!" com o nome e a raridade e o som de revelação.
## Um toque (ou tecla) em qualquer lugar pula tudo o que é enfeite e mostra já a revelação. Cada compra nova
## encerra a anterior (no máximo uma cena por tela).
##
## O que gera os efeitos (faíscas, moedas voando, faixa, clarão) é `Celebrate`; aqui ficam o roteiro, o som por
## ids novos (que podem faltar: cai num som antigo) e os gestos do próprio botão (anel, tremida, recusa).

const CHARGE_SECONDS := 0.15
## Instante em que o item estala e a duração dos raios (a cena toda cabe em ≤ 1,8 s).
const REVEAL_AT := 0.5
const RAYS_SECONDS := 1.0
## Toques nos primeiros instantes não pulam a cena (um toque duplo no botão não a estraga).
const GRACE_SECONDS := 0.12
## Intervalo entre uma moeda e a seguinte que chegam (baú com várias recompensas).
const GAIN_STEP := 0.22
const PEARL_COLOR := Color("b57bff")
const META := &"purchase_run"


## Camada do efeito pela raridade: comum 1, rara 2, épica 3, lendária (e premium) 4.
static func tier_of(rarity: int) -> int:
	return clampi(rarity, CommandKit.COMMON, CommandKit.LEGENDARY) + 1


static func color_of(rarity: int) -> Color:
	return CommandKit.rarity_color(rarity)


## Toca `id` se o arquivo existe (os sons novos vêm de outro trabalho); senão toca `fallback` (vazio: silêncio).
static func sound(id: String, fallback: String = "kenney_ui_confirm", pitch: float = 1.0,
		volume_db: float = 0.0) -> bool:
	var use := id if not AudioManager.variants(id).is_empty() else fallback
	if use.is_empty():
		return false
	return AudioManager.play(use, pitch, 0.0, volume_db, "UI")


## Quantas moedas voam: cresce com o valor, sem encher a tela.
static func coin_count(amount: int) -> int:
	return clampi(3 + amount / 25, 3, 10)


## Pílula de moeda da barra do topo (a casca); null se não está à vista.
static func pill(from: Node, kind: String) -> Control:
	if from == null or not from.is_inside_tree():
		return null
	var node := from.get_tree().root.find_child("Pill_" + kind, true, false) as Control
	return node if node != null and node.is_visible_in_tree() else null


## "Estala": cresce e volta. Não faz nada com movimento reduzido.
static func pop(node: Control, peak: float = 1.25, seconds: float = 0.3) -> void:
	if node == null or not node.is_inside_tree() or UiFx.reduced():
		return
	node.pivot_offset = node.size * 0.5
	var tween := node.create_tween()
	tween.tween_property(node, "scale", Vector2.ONE * peak, seconds * 0.35) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "scale", Vector2.ONE, seconds * 0.65).set_trans(Tween.TRANS_SINE)


## Tremida do próprio botão por rotação (dentro de contêineres a posição é refeita pelo layout; a rotação não).
static func wobble(node: Control, degrees: float = 3.0, seconds: float = 0.3) -> void:
	if node == null or not node.is_inside_tree() or UiFx.reduced():
		return
	node.pivot_offset = node.size * 0.5
	var tween := node.create_tween()
	var step := seconds / 5.0
	for lean: float in [1.0, -1.0, 0.7, -0.5]:
		tween.tween_property(node, "rotation_degrees", degrees * lean, step)
	tween.tween_property(node, "rotation_degrees", 0.0, step)


## Pisca três vezes (o "Faltam N").
static func blink(node: CanvasItem, seconds: float = 0.6) -> void:
	if node == null or not node.is_inside_tree() or UiFx.reduced():
		return
	var tween := node.create_tween()
	var step := seconds / 6.0
	for i: int in range(3):
		tween.tween_property(node, "modulate:a", 0.2, step)
		tween.tween_property(node, "modulate:a", 1.0, step)


## Compra recusada (faltam pérolas): som seco, o botão treme, o "Faltam N" pisca e a carteira dá um solavanco.
static func deny(button: Control, note: CanvasItem = null) -> void:
	sound("ui_deny", "kenney_ui_back")
	wobble(button)
	blink(note)
	pop(pill(button, "pearls"), 1.12, 0.25)


## Roda a cena de uma compra por cima de `host` (a tela). `spec`:
##   from: Vector2   centro global do botão apertado (de onde partem as pérolas);
##   rect: Rect2     retângulo global do botão (o anel);
##   target: Callable  devolve o Control do item comprado, já na tela remontada (pode devolver null);
##   also: Callable  segundo Control que estala junto (o ladrilho na grade);
##   title, subtitle: String  a faixa (título vazio: sem faixa);
##   color: Color, tier: int  cor e camada dos efeitos;
##   spent: int      pérolas gastas (carteira pisca e elas voam até o item);
##   gains: Array    moedas que chegam, [{"kind": "credits", "amount": 100}, ...]: voam do botão até a carteira,
##                   uma após a outra (pacote e baú);
##   on_reveal: Callable  extra no estalo (a vitrine e o fundo do cartão acendem);
##   shake: Control  o que treme (padrão: a tela).
## Devolve a cena (para os testes pularem), ou null fora da árvore.
static func play(host: Control, spec: Dictionary) -> Run:
	if host == null or not host.is_inside_tree():
		return null
	if host.has_meta(META):
		var old: Variant = host.get_meta(META)
		if old is Run and is_instance_valid(old):
			(old as Run).skip()
	var run := Run.new()
	host.add_child(run)
	host.set_meta(META, run)
	var tier := int(spec.get("tier", 1))
	run.add(0.0, _begin.bind(host, spec, tier), true)
	run.add(CHARGE_SECONDS, _fly.bind(host, spec), false)
	var gains: Array = spec.get("gains", [])
	for i: int in range(gains.size()):
		run.add(CHARGE_SECONDS + GAIN_STEP * float(i), _gain.bind(host, spec, gains[i] as Dictionary), false)
	run.add(REVEAL_AT, _reveal.bind(host, spec, tier, run), true)
	return run


static func _begin(host: Control, spec: Dictionary, tier: int) -> void:
	sound("ui_buy_big" if tier >= 3 else "ui_buy")
	var rect: Rect2 = spec.get("rect", Rect2())
	if rect.size.x > 1.0 and not UiFx.reduced():
		var ring := Ring.new()
		ring.color = spec.get("color", UiTheme.GOLD)
		host.add_child(ring)
		ring.start(rect)


static func _fly(host: Control, spec: Dictionary) -> void:
	var spent := int(spec.get("spent", 0))
	if spent <= 0 or UiFx.reduced():
		return
	pop(pill(host, "pearls"), 1.3)
	var target := _resolve(spec, "target")
	if target != null:
		Celebrate.coins_to(spec.get("from", Vector2.ZERO), Celebrate.global_center(target), coin_count(spent),
				ListScreen.icon(&"pearls"), PEARL_COLOR)


static func _gain(host: Control, spec: Dictionary, gain: Dictionary) -> void:
	var kind := String(gain.get("kind", "credits"))
	var wallet := pill(host, kind)
	if wallet == null or UiFx.reduced():
		return
	Celebrate.coins_to(spec.get("from", Vector2.ZERO), Celebrate.global_center(wallet),
			coin_count(int(gain.get("amount", 0))), ListScreen.icon(StringName(kind)),
			spec.get("color", UiTheme.GOLD))
	pop(wallet, 1.3)


static func _reveal(host: Control, spec: Dictionary, tier: int, run: Run) -> void:
	var color: Color = spec.get("color", UiTheme.GOLD)
	var target := _resolve(spec, "target")
	var at: Vector2 = Celebrate.global_center(target) if target != null else spec.get("from", Vector2.ZERO)
	Celebrate.burst(at, color, tier)
	if not run.skipped and not UiFx.reduced():
		Celebrate.rays(at, color, RAYS_SECONDS, tier)
		Celebrate.shake(spec.get("shake", host) as Control, 1.5 + float(tier), 0.25)
		if tier >= 3:
			Celebrate.flash(color, 0.3 + 0.08 * float(tier), 0.35)
		pop(target, 1.18, 0.35)
		pop(_resolve(spec, "also"), 1.12, 0.35)
	var extra: Variant = spec.get("on_reveal")
	if extra is Callable and (extra as Callable).is_valid():
		(extra as Callable).call()
	var title := String(spec.get("title", ""))
	if not title.is_empty():
		Celebrate.banner(title, String(spec.get("subtitle", "")), color, tier)
	sound("ui_reveal", "kenney_medal" if tier >= 3 else "kenney_pearl", 1.0 + 0.05 * float(tier))


static func _resolve(spec: Dictionary, key: String) -> Control:
	var maker: Variant = spec.get(key)
	if maker is Callable and (maker as Callable).is_valid():
		var node: Variant = (maker as Callable).call()
		if node is Control and is_instance_valid(node) and (node as Control).is_inside_tree():
			return node as Control
	return null


## A cena: passos com hora marcada, um toque pula. Passos `must` (revelação) rodam mesmo pulados.
class Run:
	extends Node

	var skipped: bool = false
	var finished: bool = false
	var _steps: Array[Dictionary] = []
	var _t: float = 0.0
	var _next: int = 0

	func _init() -> void:
		name = "PurchaseRun"

	func add(at: float, action: Callable, must: bool) -> void:
		_steps.append({"at": at, "do": action, "must": must})
		_steps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["at"]) < float(b["at"]))

	func _process(delta: float) -> void:
		var parent := get_parent() as CanvasItem
		if parent != null and not parent.is_visible_in_tree():
			_finish()  # A tela saiu de vista: a cena morre calada.
			return
		_t += delta
		while _next < _steps.size() and float(_steps[_next]["at"]) <= _t:
			var action := _steps[_next]["do"] as Callable
			_next += 1
			action.call()
		if _next >= _steps.size():
			_finish()

	func _input(event: InputEvent) -> void:
		if finished or _t < GRACE_SECONDS:
			return
		var tap := (event is InputEventMouseButton and (event as InputEventMouseButton).pressed) \
				or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed) \
				or (event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed) \
				or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo)
		if tap:
			skip()

	## Pula o enfeite: só o que é `must` ainda acontece (a revelação, sem raios).
	func skip() -> void:
		if finished:
			return
		skipped = true
		while _next < _steps.size():
			var step := _steps[_next]
			_next += 1
			if bool(step["must"]):
				(step["do"] as Callable).call()
		_finish()

	func _finish() -> void:
		finished = true
		set_process(false)
		set_process_input(false)
		queue_free()

	func elapsed() -> float:
		return _t


## Anel que enche em volta do botão apertado (0,15 s) e some num piscar.
class Ring:
	extends Control

	var color := UiTheme.GOLD
	var progress: float = 0.0:
		set(value):
			progress = value
			queue_redraw()
	var fade: float = 1.0:
		set(value):
			fade = value
			queue_redraw()

	func _init() -> void:
		name = "ChargeRing"
		top_level = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func start(rect: Rect2) -> void:
		global_position = rect.position
		size = rect.size
		var tween := create_tween()
		tween.tween_property(self, "progress", 1.0, CHARGE_SECONDS)
		tween.tween_property(self, "fade", 0.0, 0.12)
		tween.tween_callback(queue_free)

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size).grow(2.0)
		var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end,
				Vector2(rect.position.x, rect.end.y), rect.position]
		var total := 2.0 * (rect.size.x + rect.size.y)
		var left := total * progress
		draw_rect(rect, Color(color, 0.22 * (1.0 - progress) * fade))
		for i: int in range(4):
			var a: Vector2 = corners[i]
			var b: Vector2 = corners[i + 1]
			var length := a.distance_to(b)
			var part := minf(left, length)
			if part <= 0.0:
				break
			draw_line(a, a.lerp(b, part / length), Color(color.lightened(0.35), 0.95 * fade), 3.0, true)
			left -= part
