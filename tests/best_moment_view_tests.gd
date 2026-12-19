extends RefCounted
## Melhor momento no resultado (1.45, plano .ai/09 item T; MomentCard), a tela (as regras ficam em
## tests/best_moment_tests.gd):
## - tela (run_view): o cartão na vitória com clipe, oculto sem clipe, com clipe de outra partida e no replay; o clipe
##   arma na revelação e só toca quando o jogador rola até ele (270x480), com câmera lenta no auge; "Pular" para no
##   auge, "Rever" recomeça, acaba sozinho; reduzir movimento mostra o quadro do auge parado;
## - leiaute (run_layout_case): cada legenda em cada idioma, vitória e derrota, nas duas mãos, em cada caso de
##   tests/device_profiles.gd: cartão inteiro na rolagem, clipe no tamanho fixo, legenda sem corte, os dois textos do
##   botão cabendo.
## Os clipes de exemplo também servem às capturas (tests/screens_runner.gd --result=moment).
## Chamado por tests/integration_tests.gd.

const BestMomentTests := preload("res://tests/best_moment_tests.gd")
const LayoutTests := preload("res://tests/layout_tests.gd")
const DeviceProfiles := preload("res://tests/device_profiles.gd")
const ResultsClimbTests := preload("res://tests/results_climb_tests.gd")
const VIEW := Vector2(305, 678)
## A tela mais baixa: o cartão abaixo da dobra na revelação.
const SMALL := Vector2(270, 480)
const KINDS: Array[String] = ["chain", "final_blow", "flawless", "graze", "golden", "wall", "boss"]

static var _real: Dictionary = {}


# --- Clipes de exemplo ----------------------------------------------------------------------------


## Um clipe de verdade: o bot joga a 1-1 inteira (a 2-3 no golpe final) com o gravador (uma vez por processo e por
## tipo; ~3 s). `only`: só feitos desse tipo (as capturas de cada legenda mostram o feito dela); vazio = o melhor.
static func real_clip(only: String = "") -> MomentClip:
	if _real.has(only):
		return _real[only]
	# O golpe final pede um chefe final (duelo): a 1-1 só tem chefes intermediários; a 2-3 termina no Kraken.
	var sim := BestMomentTests.sim_of(&"c2m3" if only == "final_blow" else &"c1m1", 7)
	var rec := MomentRecorder.new()
	rec.setup(sim)
	if not only.is_empty():
		rec.picker = _OnlyPicker.new(StringName(only))
	var bot := BotPilot.new()
	while not sim.finished and sim.frame < 20000:
		sim.step(bot.decide(sim))
		rec.sample(sim)
		for ev: Dictionary in sim.take_events():
			rec.on_event(ev, sim)
	_real[only] = rec.finish()
	return _real[only]


## O clipe de verdade com a legenda de outro feito e o resultado de vitória que aponta para ele. `real`: o clipe do
## próprio feito na 1-1 do bot, quando ele acontece (capturas); senão o melhor da partida com a legenda trocada.
static func clip_of(kind: String, real: bool = false) -> MomentClip:
	var source: MomentClip = null
	if real:
		source = real_clip("final_blow" if kind == "flawless" else kind)
	if source == null:
		source = real_clip()
	var c := MomentClip.new()
	c.snaps = source.snaps
	c.events = source.events
	c.sprites = source.sprites
	c.ship_id = source.ship_id
	c.livery = source.livery
	c.cosmetic = source.cosmetic
	c.backdrop = source.backdrop
	c.field = source.field
	c.peak = source.peak
	c.score = source.score
	c.kind = StringName(kind) if kind != "flawless" else &"final_blow"
	c.flags = {"flawless": kind == "flawless"}
	c.value = source.value if source.kind == c.kind else (48 if kind == "chain" else (192 if kind == "graze" else 0))
	return c


static func result_for(clip: MomentClip, kind: String = "win") -> Dictionary:
	var r := ResultsClimbTests.sample(kind)
	if clip != null:
		r["moment"] = clip.summary()
	return r


# --- Tela ----------------------------------------------------------------------------------------


func run_view(host: Node, check: Callable) -> void:
	var app := App.new()
	host.add_child(app)
	await host.get_tree().process_frame
	LayoutTests.fit(app, SMALL)
	var reduce: Variant = Settings.get_value("reduce_motion")
	Settings.set_value("reduce_motion", false)
	var clip := real_clip()
	check.call(clip != null and not clip.is_empty() and clip.frames() > 0,
			"Melhor momento: a 1-1 do bot rende um clipe (%s)" % (clip.summary() if clip != null else {}))
	if clip == null:
		app.queue_free()
		return
	check.call(MomentCard.caption(clip) != "" and MomentCard.play_seconds(clip) <= 6.0
			and MomentCard.play_seconds(clip) > float(clip.frames()) / 60.0,
			"Melhor momento: o clipe toca em %.1f s, com câmera lenta no auge" % MomentCard.play_seconds(clip))
	check.call(is_equal_approx(MomentCard.speed_at(clip.peak, clip.peak), MomentCard.SLOW)
			and is_equal_approx(MomentCard.speed_at(clip.peak, clip.peak - 100), 1.0)
			and is_equal_approx(MomentCard.speed_at(clip.peak, clip.peak + 80), 1.0),
			"Melhor momento: câmera lenta só perto do auge")
	app.last_moment = clip
	app.last_result = result_for(clip)
	app.go(&"results")
	await LayoutTests.settle(host)
	var screen := app.screen(&"results")
	var card := screen.find_child("BestMoment", true, false) as MomentCard
	check.call(card != null and card.visible and card.clip == clip and not card.playing(),
			"Melhor momento: cartão na vitória, parado até a revelação chegar nele")
	var grid := screen.get("_grid") as Control
	check.call(card.get_index() == grid.get_index() + 1, "Melhor momento: logo abaixo dos números da partida")
	var frames := 0
	while not card.playing() and not card.armed() and frames < 6 * 60:
		await host.get_tree().process_frame
		frames += 1
	# Em 270x480 o cartão fica abaixo da dobra quando a revelação chega nele: o clipe espera o jogador rolar.
	var scroll := screen.get("_scroll") as ScrollContainer
	check.call(card.armed() and not card.playing() and not card.in_view() and bool(screen.get("_revealing")),
			"Melhor momento: fora da vista a revelação só arma o clipe (depois de %d quadros; %.0f%% à vista)"
			% [frames, card.seen_fraction() * 100.0])
	for k: int in range(20):
		await host.get_tree().process_frame
	check.call(card.armed() and not card.playing() and not card.played(), "Melhor momento: armado não toca escondido")
	scroll.ensure_control_visible(card)
	for k: int in range(3):
		await host.get_tree().process_frame
	check.call(card.in_view() and card.playing() and not card.armed(),
			"Melhor momento: rolou até o cartão, o clipe toca (%.0f%% à vista)" % (card.seen_fraction() * 100.0))
	check.call(card.action().text == TranslationServer.translate("best.skip"), "Melhor momento: 'Pular' enquanto toca")
	screen.call("_finish_reveal")
	for k: int in range(30):
		await host.get_tree().process_frame
	var mid := card.view().frame
	card.action().emit_signal("pressed")
	check.call(not card.playing() and is_equal_approx(card.view().frame, float(clip.peak))
			and card.action().text == TranslationServer.translate("best.replay"),
			"Melhor momento: 'Pular' (no passo %.0f) para no quadro do auge" % mid)
	card.action().emit_signal("pressed")
	check.call(card.playing() and card.view().frame <= float(clip.start_frame()) + 0.5,
			"Melhor momento: 'Rever' recomeça do primeiro quadro")
	var left := 0
	while card.playing() and left < 8 * 60:
		await host.get_tree().process_frame
		left += 1
	check.call(not card.playing() and is_equal_approx(card.view().frame, float(clip.peak)),
			"Melhor momento: o clipe acaba sozinho (%d quadros) e volta ao auge" % left)
	# Sem clipe, com clipe de outra partida ou no replay: oculto.
	for r: Dictionary in [result_for(null), _other(clip), _replayed(clip)]:
		app.go(&"map")
		await LayoutTests.settle(host)
		app.last_result = r
		app.go(&"results")
		await LayoutTests.settle(host)
		check.call(not card.visible, "Melhor momento: oculto sem clipe desta partida (%s)" % r.get("moment", {}))
	# Reduzir movimento: só o quadro do auge, sem botão e sem tocar.
	Settings.set_value("reduce_motion", true)
	app.go(&"map")
	await LayoutTests.settle(host)
	app.last_result = result_for(clip)
	app.go(&"results")
	await LayoutTests.settle(host)
	check.call(card.visible and not card.playing() and not card.action().visible
			and is_equal_approx(card.view().frame, float(clip.peak)),
			"Melhor momento: reduzir movimento mostra o quadro do auge parado")
	Settings.set_value("reduce_motion", reduce)
	app.queue_free()
	await host.get_tree().process_frame


static func _other(clip: MomentClip) -> Dictionary:
	var r := result_for(clip)
	r["moment"]["peak"] = clip.peak + 1
	return r


static func _replayed(clip: MomentClip) -> Dictionary:
	var r := result_for(clip)
	r["replay"] = true
	return r


# --- Leiaute -------------------------------------------------------------------------------------


## Um caso de tests/device_profiles.gd: cada idioma, cada legenda (a mais longa de cada tipo) e as duas mãos.
func run_layout_case(host: Node, check: Callable, c: Dictionary) -> void:
	var view: Vector2 = c["view"]
	var safe := DeviceProfiles.safe_rect(view, c["insets"])
	DeviceProfiles.simulate_insets(c["insets"])
	var hand: Variant = Settings.get_value("handedness")
	for lang: String in c["langs"]:
		Locale.set_language(lang, false)
		var app := App.new()
		host.add_child(app)
		await host.get_tree().process_frame
		LayoutTests.fit(app, view)
		for kind: String in KINDS:
			for side: String in ["right", "left"]:
				Settings.set_value("handedness", side)
				var clip := clip_of(kind)
				app.last_moment = clip
				app.last_result = result_for(clip, "win" if side == "right" else "fail")
				app.go(&"results")
				await LayoutTests.settle(host)
				var screen := app.screen(&"results")
				screen.call("_finish_reveal")
				var card := screen.find_child("BestMoment", true, false) as MomentCard
				var scroll := screen.get("_scroll") as ScrollContainer
				scroll.ensure_control_visible(card)
				await host.get_tree().process_frame
				await host.get_tree().process_frame
				var tag := "Layout melhor momento %s %s %s [%s]" % [kind, side, lang, c["label"]]
				_check_card(card, scroll, safe, check, tag)
				LayoutTests.check_screen(screen, safe, check, tag, app.shell())
		app.queue_free()
		await host.get_tree().process_frame
	Settings.set_value("handedness", hand)
	LayoutTests.finish()


static func _check_card(card: MomentCard, scroll: ScrollContainer, safe: Rect2, check: Callable, tag: String) -> void:
	check.call(card != null and card.visible, "%s: cartão à vista" % tag)
	if card == null or not card.visible:
		return
	var box := card.get_global_rect()
	check.call(scroll.get_global_rect().grow(0.5).encloses(box), "%s: cartão dentro da rolagem (%s)" % [tag, box])
	var clip_box := card.find_child("Clip", true, false) as Control
	var controls: Array[Control] = [clip_box, card.caption_label(), card.action()]
	for control: Control in controls:
		check.call(box.grow(0.5).encloses(control.get_global_rect()), "%s: %s dentro do cartão" % [tag, control.name])
	check.call(clip_box.size.is_equal_approx(MomentCard.CLIP_SIZE), "%s: quadro do clipe %s" % [tag, clip_box.size])
	check.call(card.caption_label().text == MomentCard.caption(card.clip) and not card.caption_label().text.is_empty(),
			"%s: legenda '%s'" % [tag, card.caption_label().text])
	# Os dois textos do botão cabem (ele troca entre "Pular" e "Rever").
	var button := card.action()
	var font := button.get_theme_font("font")
	var size := button.get_theme_font_size("font_size")
	var pad := button.get_minimum_size().x - font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	for key: String in ["best.skip", "best.replay"]:
		var need := font.get_string_size(TranslationServer.translate(key), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + pad
		check.call(need <= button.size.x + 0.5, "%s: '%s' cabe no botão (%.0f > %.0f)" % [tag,
				TranslationServer.translate(key), need, button.size.x])
	LayoutTests.check_screen_controls(controls, safe, check, tag)


## Só aceita feitos de um tipo (as capturas de cada legenda).
class _OnlyPicker:
	extends MomentPicker
	var _only: StringName

	func _init(only: StringName) -> void:
		_only = only

	func observe(ev: Dictionary, hull_lost: int = 1, hull: int = 2) -> Dictionary:
		var c := super.observe(ev, hull_lost, hull)
		return c if c.get("kind", &"") == _only else {}

	func chain(frame: int, value: int) -> Dictionary:
		var c := super.chain(frame, value)
		return c if c.get("kind", &"") == _only else {}
