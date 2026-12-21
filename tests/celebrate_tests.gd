extends RefCounted
## Testes da comemoração da interface (Celebrate): segura sem instância, tetos de partículas, modo reduzido
## desliga, a faixa dura o combinado e busy() volta a falso. Sem cena e sem autoloads.
## Chamados por tests/run_tests.gd.

var _check: Callable


func run_unit(check: Callable) -> void:
	_check = check
	var old := Celebrate.instance
	_test_null_instance()
	_test_limits()
	_test_quiet()
	_test_coins()
	_test_banner()
	_test_nodes()
	Celebrate.instance = old


func _make() -> Celebrate:
	var c := Celebrate.new()
	c._ready()
	return c


func _run(c: Celebrate, seconds: float) -> void:
	for k: int in range(int(seconds * 60.0)):
		c._process(1.0 / 60.0)


## Sem instância toda a API estática é inofensiva.
func _test_null_instance() -> void:
	Celebrate.instance = null
	Celebrate.burst(Vector2(10, 10), Color.CYAN, 3)
	Celebrate.coins_to(Vector2.ZERO, Vector2(100, 0), 5)
	Celebrate.flash(Color.WHITE)
	Celebrate.rays(Vector2.ZERO, Color.GOLD)
	Celebrate.banner("A", "B", Color.GOLD)
	Celebrate.shake(null)
	Celebrate.count_pop(null)
	Celebrate.shake(Control.new())
	var lonely := Label.new()
	Celebrate.count_pop(lonely)
	_check.call(Celebrate.global_center(null) == Vector2.ZERO, "Celebrate: sem instância e sem nó não quebra")
	lonely.free()


## Tetos de partículas, anéis, moedas e raios; tudo some e a camada dorme.
func _test_limits() -> void:
	var c := _make()
	Celebrate.instance = c
	_check.call(not c.busy() and not c.is_processing(), "Celebrate: parada não processa")
	for k: int in range(30):
		Celebrate.burst(Vector2(k, k), Color.CYAN, 1 + k % 4)
		Celebrate.rays(Vector2(k, 0), Color.GOLD, 0.5, 4)
		Celebrate.flash(Color.WHITE, 2.0, 0.2)
	_check.call(c.busy() and c.is_processing(), "Celebrate: burst acorda a camada")
	_check.call(c._sparks.size() <= Celebrate.MAX_SPARKS, "Celebrate: teto de faíscas (%d)" % c._sparks.size())
	_check.call(c._bursts.size() == Celebrate.MAX_BURSTS, "Celebrate: teto de explosões")
	_check.call(c._rays.size() == Celebrate.MAX_RAYS and c._flashes.size() == Celebrate.MAX_FLASHES,
			"Celebrate: teto de raios e clarões")
	_check.call(float(c._flashes[0]["strength"]) <= 1.0, "Celebrate: força do clarão limitada")
	c.free()
	var tiers := _make()
	Celebrate.instance = tiers
	Celebrate.burst(Vector2.ZERO, Color.CYAN, 1)
	var small := tiers._sparks.size()
	tiers._sparks.clear()
	Celebrate.burst(Vector2.ZERO, Color.CYAN, 3)
	_check.call(tiers._sparks.size() > small, "Celebrate: tier maior solta mais faíscas")
	_run(tiers, 2.0)
	_check.call(not tiers.busy() and not tiers.is_processing(), "Celebrate: tudo some e busy volta a falso")
	Celebrate.burst(Vector2.ZERO, Color.CYAN, 99)
	_check.call(tiers.busy(), "Celebrate: tier fora da faixa é limitado")
	tiers.free()


## Movimento reduzido liga o modo quieto: nada nasce.
func _test_quiet() -> void:
	var c := _make()
	Celebrate.instance = c
	c.debug_quiet = true
	Celebrate.burst(Vector2.ZERO, Color.CYAN, 4)
	Celebrate.coins_to(Vector2.ZERO, Vector2(50, 50), 8)
	Celebrate.flash(Color.WHITE)
	Celebrate.rays(Vector2.ZERO, Color.GOLD)
	_check.call(not c.busy() and not c.is_processing(), "Celebrate: reduzir movimento desliga os efeitos")
	Celebrate.banner("Nova nave", "Desbloqueada", Color.GOLD, 2)
	_check.call(c.busy() and c._band.visible, "Celebrate: a faixa (informação) continua, parada")
	_run(c, 0.1)
	_check.call(c._band.position.x == 0.0 and c._title.visible_characters == "Nova nave".length(),
			"Celebrate: faixa reduzida sem deslize e com o texto inteiro")
	_run(c, 2.0)
	_check.call(not c.busy(), "Celebrate: faixa reduzida termina")
	c.free()


## Moedas: teto, escalonadas, chegam e viram pop; depois nada fica vivo.
func _test_coins() -> void:
	var c := _make()
	Celebrate.instance = c
	Celebrate.coins_to(Vector2(10, 300), Vector2(250, 20), 100)
	_check.call(c._coins.size() == Celebrate.MAX_COINS, "Celebrate: teto de moedas (%d)" % c._coins.size())
	_check.call(float(c._coins[3]["t"]) < float(c._coins[2]["t"]), "Celebrate: moedas com atraso escalonado")
	_run(c, 0.3)
	_check.call(c._pops.is_empty() or c._pops.size() <= Celebrate.MAX_POPS, "Celebrate: pops com teto")
	_run(c, 0.7)
	_check.call(not c._pops.is_empty(), "Celebrate: moeda que chega vira pop")
	_run(c, 3.0)
	_check.call(not c.busy() and not c.is_processing(), "Celebrate: moedas terminam e busy volta a falso")
	var end := Vector2(250, 20)
	var coin := {"from": Vector2(0, 100), "ctrl": Vector2(100, -50), "to": end}
	_check.call(Celebrate._coin_pos(coin, 1.0).is_equal_approx(end) and Celebrate._coin_pos(coin, 0.0) == Vector2(0, 100),
			"Celebrate: a moeda parte da origem e chega na carteira")
	c.free()


## Faixa: entra, segura 1,3 s, sai; o toque dispensa; a faixa nova substitui a antiga.
func _test_banner() -> void:
	var c := _make()
	Celebrate.instance = c
	Celebrate.banner("Ascensão", "Capítulo 2", Color.GOLD, 4)
	_check.call(c.busy() and c._band.visible and c.is_processing(), "Celebrate: faixa acorda")
	_run(c, 0.1)
	_check.call(c._band.position.x < 0.0, "Celebrate: faixa entra deslizando")
	_check.call(c._title.visible_characters < "Ascensão".length(), "Celebrate: letras surgindo")
	_run(c, Celebrate.BANNER_IN + Celebrate.BANNER_HOLD * 0.5)
	_check.call(c.busy() and c._band.position.x == 0.0 and c._title.visible_characters == "Ascensão".length(),
			"Celebrate: faixa parada e inteira no meio")
	_run(c, Celebrate.BANNER_HOLD * 0.5 + Celebrate.BANNER_OUT + 0.2)
	_check.call(not c.busy() and not c._band.visible and not c.is_processing(), "Celebrate: faixa some sozinha")
	Celebrate.banner("Ouro", "", Color.GOLD, 1)
	_check.call(not c._sub.visible, "Celebrate: sem subtítulo some a linha")
	_run(c, Celebrate.BANNER_IN + 0.1)
	var tap := InputEventMouseButton.new()
	tap.pressed = true
	c._input(tap)
	_run(c, Celebrate.BANNER_OUT + 0.1)
	_check.call(not c.busy(), "Celebrate: o toque dispensa a faixa")
	c.free()


## Nós fora da árvore não quebram; o centro de um controle solto é zero.
func _test_nodes() -> void:
	var c := _make()
	Celebrate.instance = c
	var control := Control.new()
	control.size = Vector2(40, 20)
	_check.call(Celebrate.global_center(control) == Vector2.ZERO, "Celebrate: controle fora da árvore devolve zero")
	var label := Label.new()
	Celebrate.count_pop(label)
	Celebrate.shake(label, 6.0, 0.2)
	_check.call(label.scale == Vector2.ONE and label.position == Vector2.ZERO, "Celebrate: nó fora da árvore fica quieto")
	label.free()
	control.free()
	c.free()
