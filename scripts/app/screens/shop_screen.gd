class_name ShopScreen
extends ListScreen
## Loja (plano mestre 17): baú grátis a cada 6 h (em dobro com anúncio opcional), o Turbo, as pinturas (por
## Pérolas e, as de efeitos, também com dinheiro real) e a sub-aba Extras com as outras compras do catálogo
## (scripts/core/iap.gd): pacote inicial, "Apoiar a Halcyon", atalho da Tridente e pacote de revives. Nada de
## poder à venda, nada de energia, de baú pago aleatório ou de urgência falsa; cada cartão diz o que dá e o
## preço vem da Play (sem preço, o produto não aparece). Sem o plugin (desenvolvimento) a compra é simulada e
## uma tira discreta avisa que nada é cobrado. Steam: sem anúncio, sem Extras e sem o Turbo (incluídos).
##
## 1.15 (menus de comando): sub-abas em pílula no topo (Baú | Pinturas | Extras, PillTabs), o baú num
## cartão-destaque com o Duarte em pixel art ampliado (StoreBanner), seções em faixa chevron e as
## pinturas numa grade de ladrilhos (CommandKit.item_tile) com a raridade na cor da moldura e o estado
## sempre legível embaixo (Equipada, Possuída, preço em pérolas, quanto falta). Tocar num ladrilho abre o
## painel de detalhe (CommandSheet) com a prévia da própria nave pintada (com rastro, tiro e estouro, nas
## pinturas de efeitos) e a ação: Comprar (Pérolas ou Play) ou Equipar.
## Naves premium (Iap): seção própria no topo de Extras, com o pacote das três em destaque (quanto economiza) e
## um cartão por nave, cada um com a vitrine animada (PremiumShowcase), o selo Premium, o preço da Play e o
## aviso honesto: joga como uma nave do hangar, só o visual é exclusivo.
## Pacotes de Pérolas (Iap.PEARL_PACKS): sub-aba própria (Baú | Pinturas | Pérolas | Extras), aberta direto pelo "+"
## das Pérolas na barra do topo (NavShell). Grade de cartões (2 colunas no retrato, 4 no PC) com a pilha que cresce
## (tools/gen_pearl_packs.py), a quantidade grande, o "+X% bônus" em menta, o selo "Melhor valor" no maior e o preço
## da Play no botão. Só a moeda dos cosméticos: o texto diz que nada ali dá força. Some sem nada à venda (Steam).
## Pacotes de moedas de ouro (Iap.CREDIT_PACKS): sub-aba "Ouro", a mesma grade de cartões (coins_<n>.png,
## tools/gen_credit_packs.py) e o mesmo "+" da moeda de créditos na barra do topo. Ao contrário das Pérolas, estes
## VENDEM progressão: o texto do cartão diz que os créditos sobem níveis de nave. Some sem nada à venda (Steam).

const TAB_CHEST := &"chest"
const TAB_PAINTS := &"paints"
const TAB_SUPPORT := &"support"
const TAB_PEARLS := &"pearls"
const TAB_CREDITS := &"credits"
## Destaque dos pacotes de Pérolas (a cor da moeda na barra do topo); o maior vai em ouro.
const PEARL_ACCENT := Color("b57bff")
## Cor dos cartões de moedas de ouro (créditos); o maior vai em ouro cheio, os outros num ouro mais fundo.
const CREDIT_ACCENT := Color("e8a93c")
## Nós dos cartões por moeda (os de Pérolas mantêm os nomes antigos dos testes).
const PACK_NODES := {
	"pearls": {"packs": "PearlPacks", "section": "PearlsSection", "note": "PearlsNote"},
	"credits": {"packs": "CreditPacks", "section": "CreditsSection", "note": "CreditsNote"},
}
## Largura mínima de um cartão de pacote: 2 colunas no retrato (270), 4 quando cabe (PC).
const PACK_CELL := 118.0
## Largura mínima de cada coluna da grade de pinturas (pontos lógicos).
const CELL := 76.0
## Preço que ainda não dá: coral claro (lê bem sobre o vidro escuro).
const SHORT_COLOR := Color("ff8fa3")
## Cor de destaque de cada nave premium (a do brilho dela).
const PREMIUM_ACCENT := {"hippocampus": Color("ffc95a"), "nereid": Color("d79bff"), "amphitrite": Color("5cf2d6")}

## Sub-aba a abrir na próxima vez (o cartão do pacote inicial no resultado pede Extras).
static var next_tab: StringName = &""

var _tab: StringName = TAB_CHEST
var _tabs: PillTabs
var _sheet: CommandSheet
var _sheet_id: String = ""
var _shelves: Array[GridContainer] = []
var _packs: GridContainer
## Compras desta visita (pintura ou produto): ganham o selo "NOVO" e o brilho até equipar ou sair da tela.
var _fresh: Array[String] = []
## Última compra com pérolas feita no painel ({id, spent}); a cena roda depois que a tela remonta.
var _last_buy: Dictionary = {}
## Compras da Play em andamento: {done: Callable -> bool, make: Callable -> Dictionary}; a cena roda quando a
## Play confirma (a tela remonta por Iap.on_changed).
var _pending: Dictionary = {}


func title_key() -> String:
	return "hub.tab_shop"


func show_wallet() -> bool:
	return true


## No desktop (casca larga) a vitrine abre até perto da largura das barras.
func max_width() -> float:
	return 540.0 if NavShell.wide(safe) else 420.0


func _build() -> void:
	super()
	_tabs = PillTabs.new()
	_tabs.changed.connect(func(id: StringName) -> void:
		_tab = id
		_scroll.scroll_vertical = 0
		refill())
	add_child(_tabs)
	_sheet = CommandSheet.new()
	_sheet.closed.connect(_on_sheet_closed)
	add_child(_sheet)


func on_show(app: Node) -> void:
	_sheet.visible = false
	_sheet_id = ""
	_fresh.clear()
	if next_tab != &"":
		_tab = next_tab
		next_tab = &""
		_set_tabs()
	super(app)


func refresh_texts() -> void:
	if _tabs != null:
		_set_tabs()
	super()


func back() -> bool:
	if _sheet.is_open():
		_sheet.close()
		return true
	return super()


func layout_controls() -> Array[Control]:
	var out := super()
	if _sheet != null and _sheet.is_open():
		return _sheet.controls()
	if _tabs != null:
		out.append_array(_tabs.buttons())
	return out


func default_focus() -> Control:
	if _sheet.is_open():
		return FocusNav.first(_sheet)
	return super()


## Sub-abas fixas logo abaixo da faixa do título; a lista começa embaixo delas.
func _layout() -> void:
	super()
	if _tabs == null:
		return
	var y := (_ribbon.position.y + _ribbon.size.y if in_shell() else _scroll.position.y) + 6.0
	_tabs.position = Vector2(_scroll.position.x + 3.0, y)
	_tabs.size = Vector2(_width, UiTheme.TOUCH_MIN)
	var list_y := y + UiTheme.TOUCH_MIN + 4.0
	_scroll.position.y = list_y
	_scroll.size.y = maxf(0.0, safe.end.y - list_y)
	for shelf: GridContainer in _shelves:
		shelf.columns = _columns()
	if is_instance_valid(_packs):
		_packs.columns = _pack_columns()
	_sheet.position = Vector2.ZERO
	_sheet.size = size
	_sheet.place(safe)


func _set_tabs() -> void:
	var profile := SaveManager.data
	var items: Array[Dictionary] = [
		{"id": TAB_CHEST, "text": tr("store.tab_chest"),
				"notice": Notices.free_chest_ready(profile, int(Time.get_unix_time_from_system()))},
		{"id": TAB_PAINTS, "text": tr("store.tab_paints")}]
	if credits_visible(profile):
		items.append({"id": TAB_CREDITS, "text": tr("store.tab_credits")})
	elif _tab == TAB_CREDITS:
		_tab = TAB_CHEST
	if pearls_visible(profile):
		items.append({"id": TAB_PEARLS, "text": tr("store.tab_pearls")})
	elif _tab == TAB_PEARLS:
		_tab = TAB_CHEST
	if _support_visible(profile):
		items.append({"id": TAB_SUPPORT, "text": tr("store.tab_support")})
	elif _tab == TAB_SUPPORT:
		_tab = TAB_CHEST
	_tabs.set_tabs(items, _tab)


func _fill() -> void:
	_shelves.clear()
	var profile := SaveManager.data
	_flush_pending()
	var now := int(Time.get_unix_time_from_system())
	_tabs.set_notice(TAB_CHEST, Notices.free_chest_ready(profile, now))
	if Store.simulated():
		_test_strip()
	match _tab:
		TAB_PAINTS:
			_fill_paints(profile, false)
		TAB_SUPPORT:
			_fill_extras(profile)
		TAB_CREDITS:
			_fill_packs(profile, "credits")
		TAB_PEARLS:
			_fill_packs(profile, "pearls")
		_:
			_fill_chest(profile, now)
			if Turbo.shop_visible(profile):
				_fill_turbo(profile)
			_fill_paints(profile, true)


# --- Baú ---------------------------------------------------------------------------------------------

func _fill_chest(profile: Dictionary, now: int) -> void:
	var banner := StoreBanner.new(UiTheme.GOLD, tr("shop.chest"), "duarte", "smile")
	_list.add_child(banner)
	var wait := LiveOps.chest_wait(profile, now)
	for kind: String in ["credits", "pearls"]:
		banner.body.add_child(_reward(kind, int(LiveOps.CHEST_REWARD[kind])))
	text(banner.body, tr("store.chest_every") % (LiveOps.CHEST_SECONDS / 3600), UiTheme.TEXT, UiTheme.SMALL_SIZE)
	if wait > 0:
		var span := float(LiveOps.CHEST_SECONDS)
		bar(banner.actions, span - float(wait), span, UiTheme.GOLD)
		var left := text(banner.actions, tr("shop.chest_wait") % [wait / 3600, (wait % 3600) / 60], UiTheme.WHITE)
		left.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	var ready := badge(tr("store.chest_ready"), UiTheme.MINT, &"check")
	ready.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	banner.body.add_child(ready)
	var open := button(banner.actions, tr("shop.chest_open"), func() -> void:
		var snap := _snap(find_child("Chest", true, false) as Control)
		LiveOps.open_chest(SaveManager.data, now)
		SaveManager.save_profile()
		_queue_fx(_chest_spec(snap)), true, "Chest", true)
	open.custom_minimum_size.y = 44.0
	# Baú em dobro só com o anúncio carregado (sem ele o botão some; a tela volta quando ele carrega).
	Ads.on_ready_changed(refill)
	if Ads.can_show(profile):
		button(banner.actions, tr("shop.chest_double"), func() -> void:
			Ads.show_rewarded(SaveManager.data, func(granted: bool) -> void:
				if granted:
					LiveOps.open_chest(SaveManager.data, now, 2)
					SaveManager.save_profile()
					refill()), true, "ChestAd")


## Linha "moeda +N" do conteúdo do baú (ícone grande, número branco em negrito).
func _reward(kind: String, amount: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.tooltip_text = tr("currency." + kind)
	row.add_child(glyph(StringName(kind), Color.WHITE, 16))
	var value := UiTheme.label("+" + Locale.format_number(amount), 15, UiTheme.WHITE)
	_bold(value)
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(value)
	return row


# --- Pinturas ----------------------------------------------------------------------------------------

## Grade de pinturas. `featured`: só uma fileira das que ainda dá para comprar, com "Ver todas".
func _fill_paints(profile: Dictionary, featured: bool) -> void:
	var paints := _paints(profile)
	if featured:
		paints = paints.filter(func(p: Dictionary) -> bool: return not bool(p["owned"]) and not bool(p["rare"]))
		if paints.is_empty():
			return
		paints = paints.slice(0, _columns())
		_list.add_child(_section(tr("shop.cosmetics")))
	var shelf := GridContainer.new()
	shelf.name = "Paints"
	shelf.columns = _columns()
	shelf.add_theme_constant_override("h_separation", 6)
	shelf.add_theme_constant_override("v_separation", 10)
	shelf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_child(shelf)
	_shelves.append(shelf)
	for p: Dictionary in paints:
		_paint_cell(shelf, p, profile)
	if featured:
		button(_list, tr("store.see_all"), func() -> void: _tabs.button(TAB_PAINTS).pressed.emit(), true, "SeeAll")


## Pinturas na ordem da vitrine: a original, as de pérolas e por fim as raras. As raras que não se
## compram (apoiador, passe) só aparecem se a conta já tem ou se o build tem compra com dinheiro.
func _paints(profile: Dictionary) -> Array[Dictionary]:
	var equipped := String(profile["selected"].get("cosmetic", ""))
	var ship := String(profile["selected"]["ship"])
	var out: Array[Dictionary] = [{"id": "", "name": tr("shop.default_paint"), "tint": ship_tint(ship),
			"paint": Color(0, 0, 0, 0),
			"rarity": CommandKit.COMMON, "owned": true, "equipped": equipped.is_empty(), "rare": false, "price": 0,
			"how": ""}]
	for c: Variant in Store.cosmetics():
		var def := c as Dictionary
		var id := String(def["id"])
		var owned := Store.owned(profile, id)
		var rare := bool(def.get("supporter", false)) or bool(def.get("season", false))
		if rare and not owned and not Store.purchases_enabled():
			continue  # Sem compra com dinheiro (release sem Play Billing): pintura impossível de obter não aparece.
		out.append({"id": id, "name": tr("cosmetic." + id), "tint": Color(String(def.get("color", "#ffffff"))),
				"paint": Color(String(def.get("color", "#ffffff"))),
				"rarity": paint_rarity(def), "owned": owned, "equipped": owned and equipped == id, "rare": rare,
				"price": int(def.get("pearls", 0)), "how": tr("shop.supporter_only")
						if bool(def.get("supporter", false)) else tr("shop.season_only")})
	return out


## Raridade pela origem e pelo preço: as de apoiador e do passe são lendárias; as de pérolas sobem com o
## preço (até 40 comum, 60 rara, 90 ou mais épica).
static func paint_rarity(def: Dictionary) -> int:
	if bool(def.get("supporter", false)) or bool(def.get("season", false)):
		return CommandKit.LEGENDARY
	var price := int(def.get("pearls", 0))
	if price >= 90:
		return CommandKit.EPIC
	return CommandKit.RARE if price >= 60 else CommandKit.COMMON


## Ladrilho da pintura (a nave pintada), o nome e o estado embaixo, sempre em cor clara.
func _paint_cell(shelf: GridContainer, p: Dictionary, profile: Dictionary) -> void:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 3)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shelf.add_child(cell)
	var id := String(p["id"])
	var tile := CommandKit.item_tile(ShipIcon.texture(String(profile["selected"]["ship"]), p["paint"]), 0,
			int(p["rarity"]))
	tile.pixel_art = false
	tile.name = "Paint_" + (id if not id.is_empty() else "default")
	tile.custom_minimum_size = Vector2(CommandKit.TILE, 64.0)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.selected = bool(p["equipped"])
	tile.locked = bool(p["rare"]) and not bool(p["owned"])
	tile.tooltip_text = String(p["name"])
	if bool(p["owned"]) and _fresh.has(id):
		tile.material = UiGlint.material()  # Comprada agora: o reflexo do ouro passa por ela.
	tile.pressed.connect(func() -> void:
		AudioManager.play_ui("kenney_ui_click")
		_open(id))
	cell.add_child(tile)
	var name := UiTheme.label(String(p["name"]), UiTheme.SMALL_SIZE, UiTheme.WHITE, true)
	_bold(name)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_child(name)
	cell.add_child(_state_row(p, profile))


## Estado do ladrilho: Equipada (menta), Possuída, origem da rara (violeta) ou o preço com a pérola
## (branco; coral claro quando ainda não dá).
func _state_row(p: Dictionary, profile: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.name = "State"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 3)
	var color := UiTheme.TEXT
	var value := ""
	var kind := &""
	if bool(p["equipped"]):
		color = UiTheme.MINT
		value = tr("hangar.equipped")
		kind = &"check"
	elif bool(p["owned"]) and _fresh.has(String(p["id"])):
		color = UiTheme.GOLD
		value = tr("store.new")
		kind = &"star"
	elif bool(p["owned"]):
		value = tr("store.owned")
	elif bool(p["rare"]):
		color = UiTheme.VIOLET
		value = String(p["how"])
		kind = &"lock"
	else:
		var price := int(p["price"])
		color = UiTheme.WHITE if price <= int(profile["wallet"]["pearls"]) else SHORT_COLOR
		value = Locale.format_number(price)
		kind = &"pearls"
	if kind != &"":
		var g := glyph(kind, Color.WHITE if kind == &"pearls" else color, 11)
		g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(g)
	var l := UiTheme.label(value, UiTheme.SMALL_SIZE, color, kind == &"lock")
	_bold(l)
	l.name = "StateText"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if kind == &"lock":
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	return row


func _columns() -> int:
	return clampi(floori((_width + 6.0) / (CELL + 6.0)), 3, 6)


# --- Detalhe da pintura ------------------------------------------------------------------------------

func _open(id: String) -> void:
	_sheet_id = id
	_show_sheet()


func _show_sheet() -> void:
	var profile := SaveManager.data
	var p: Dictionary = {}
	for each: Dictionary in _paints(profile):
		if String(each["id"]) == _sheet_id:
			p = each
	if p.is_empty():
		_sheet.close()
		return
	var accent := CommandKit.rarity_color(int(p["rarity"]))
	var box := _sheet.open(String(p["name"]), accent)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(badge(_rarity_name(int(p["rarity"])), accent, &"diamond"))
	box.add_child(head)
	var ship := StringName(String(profile["selected"]["ship"]))
	var view := ship_view(String(ship), p["paint"], 2, false, Economy.ship_level(profile, ship))
	view.name = "PaintPreview"
	view.fx = Store.paint_fx(_sheet_id)
	box.add_child(view)
	var hint := text(box, tr("store.preview") if view.fx.is_empty() else tr("store.paint_gives"), UiTheme.TEXT_DIM,
			UiTheme.SMALL_SIZE)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var main: Button = null
	var id := _sheet_id
	# Ações numa linha: Fechar à esquerda, a ação principal (larga) à direita.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	if bool(p["equipped"]):
		var on := badge(tr("hangar.equipped"), UiTheme.MINT, &"check")
		on.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(on)
	elif bool(p["owned"]):
		main = _sheet_button(row, tr("hangar.equip"), func() -> void:
			_fresh.erase(id)
			Store.equip(SaveManager.data, id),
				"Equip_" + (id if not id.is_empty() else "default"), true)
	elif bool(p["rare"]):
		var how := text(box, String(p["how"]), UiTheme.VIOLET)
		how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		_play_buy(box, String(Store.cosmetic(_sheet_id).get("product", "")))
		main = _buy_button(box, row, p, profile)
	box.add_child(row)
	var close := _sheet_button(row, tr("store.close"), _sheet.close, "Close", false)
	row.move_child(close, 0)
	if FocusNav.pad:
		FocusNav.focus(main if main != null and not main.disabled else close)


## Pintura com produto na Play: a compra com dinheiro real ao lado da de Pérolas (as duas dão o mesmo).
## Some sem preço da Play (produto ainda não criado no Console) e fora da Play/simulado.
func _play_buy(box: VBoxContainer, product: String) -> void:
	if product.is_empty() or not Iap.visible(SaveManager.data, product):
		return
	Iap.on_changed(_refresh_sheet)
	var status := Iap.status(product)
	var waiting := status == "busy" or status == "pending"
	if not status.is_empty():
		var says := {"busy": tr("store.turbo_busy"), "pending": tr("store.pending"),
				"canceled": tr("store.turbo_canceled"), "unavailable": tr("store.turbo_unavailable")}
		var line := text(box, String(says.get(status, tr("store.turbo_failed"))),
				UiTheme.GOLD if waiting else SHORT_COLOR, UiTheme.SMALL_SIZE)
		line.name = "PaintStatus"
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var price := Iap.price(product)
	var b := _sheet_button(box, tr("store.buy_price") % price if not price.is_empty() else tr("store.buy_money"),
			func() -> void:
				var paint := _sheet_id
				if Iap.buy(SaveManager.data, product):
					_fresh.append(paint)
					_last_buy = {"id": paint, "spent": 0}
				elif Iap.mode() == "play":
					_pending[product] = {"done": func() -> bool: return Store.owned(SaveManager.data, paint),
							"make": func() -> Dictionary: return _paint_spec(paint, 0, {})},
			"BuyPlay_" + product, false)
	b.disabled = waiting
	var or_line := text(box, tr("store.or_pearls"), UiTheme.TEXT_DIM, UiTheme.SMALL_SIZE)
	or_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _refresh_sheet() -> void:
	if _sheet != null and _sheet.is_open():
		refill()
		_show_sheet()


## Botão de compra: ouro com "Comprar", a pérola e o preço. Sem pérolas suficientes vira vidro com filete
## dourado e o texto continua claro (ouro sobre azul escuro), com "Faltam N" logo acima.
func _buy_button(box: VBoxContainer, row_box: HBoxContainer, p: Dictionary, profile: Dictionary) -> Button:
	var price := int(p["price"])
	var short := price - int(profile["wallet"]["pearls"])
	if short > 0:
		var miss := text(box, tr("store.short") % Locale.format_number(short), SHORT_COLOR)
		miss.name = "Missing"
		miss.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var id := String(p["id"])
	var b := _sheet_button(row_box, "", func() -> void:
		if Store.buy(SaveManager.data, id):
			_fresh.append(id)
			_last_buy = {"id": id, "spent": price}, "Buy_" + id, true)
	b.disabled = short > 0
	if short > 0:
		_deny_on(b, box.find_child("Missing", false, false) as Control)
	b.tooltip_text = tr("shop.buy") % [String(p["name"]), price]
	var ink := UiTheme.GOLD_DARK if short <= 0 else UiTheme.GOLD
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var word := UiTheme.label(tr("store.buy"), 14, ink)
	_bold(word)
	word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(word)
	var mark := glyph(&"pearls", Color.WHITE, 15)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mark)
	var value := UiTheme.label(Locale.format_number(price), 14, ink)
	_bold(value)
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(value)
	b.add_child(row)
	b.custom_minimum_size = Vector2(row.get_combined_minimum_size().x + 20.0, 44.0)
	return b


## Botão do painel: roda a ação, grava, remonta a tela e o próprio painel (Comprar vira Equipar).
func _sheet_button(box: Container, value: String, action: Callable, button_name: String,
		primary: bool) -> Button:
	var b := Button.new()
	b.name = button_name
	b.text = value
	b.custom_minimum_size = Vector2(0, UiTheme.TOUCH_MIN)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_stretch_ratio = 1.6 if primary else 1.0
	if primary:
		UiTheme.style_primary(b, 14)
		b.custom_minimum_size.y = 44.0
	b.pressed.connect(func() -> void:
		if button_name == "Close":
			action.call()
			return
		var buying := button_name.begins_with("Buy")
		var snap := _snap(b) if buying else {}
		if not buying:
			AudioManager.play_ui("kenney_ui_click")
		action.call()
		SaveManager.save_profile()
		refill()
		_show_sheet()
		if buying and _last_buy.is_empty():
			AudioManager.play_ui("kenney_ui_click")
		elif not _last_buy.is_empty():
			var made := _last_buy
			_last_buy = {}
			_queue_fx(_paint_spec(String(made["id"]), int(made["spent"]), snap)))
	box.add_child(b)
	return b


# --- Emoção da compra (PurchaseFx) -------------------------------------------------------------------

## Onde o botão está antes de a compra rodar (a remontagem o destrói): o centro e o retângulo globais.
func _snap(b: Control) -> Dictionary:
	if b == null or not b.is_inside_tree():
		return {}
	return {"from": Celebrate.global_center(b), "rect": b.get_global_rect()}


## A cena roda no quadro seguinte, com a tela já remontada e organizada (a compra já está gravada).
func _queue_fx(spec: Dictionary) -> void:
	if not is_inside_tree():
		return
	get_tree().process_frame.connect(func() -> void: PurchaseFx.play(self, spec), CONNECT_ONE_SHOT)


## Botão desabilitado por falta de pérolas: o toque nele recusa com som, tremida e o "Faltam N" piscando.
func _deny_on(b: Button, note: Control) -> void:
	b.gui_input.connect(func(event: InputEvent) -> void:
		var tap := (event is InputEventMouseButton and (event as InputEventMouseButton).pressed
				and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT) \
				or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed)
		var now := Time.get_ticks_msec()
		if tap and now - int(b.get_meta(&"deny_at", -1000)) > 250:
			b.set_meta(&"deny_at", now)
			PurchaseFx.deny(b, note))


## Pintura comprada: o item é o retrato dela no painel (ou o ladrilho), na cor da raridade.
func _paint_spec(id: String, spent: int, snap: Dictionary) -> Dictionary:
	var rarity := paint_rarity(Store.cosmetic(id))
	var spec := snap.duplicate()
	spec.merge({"color": PurchaseFx.color_of(rarity), "tier": PurchaseFx.tier_of(rarity), "spent": spent,
			"title": tr("cosmetic." + id), "subtitle": "%s · %s" % [tr("store.new"), _rarity_name(rarity)],
			"target": func() -> Control:
				var preview := _sheet.find_child("PaintPreview", true, false) as Control
				return preview if preview != null and _sheet.is_open() \
						else _list.find_child("Paint_" + id, true, false) as Control,
			"also": func() -> Control: return _list.find_child("Paint_" + id, true, false) as Control})
	return spec


## Baú grátis: a arca estoura em ouro e as recompensas voam, uma após a outra, até a carteira.
func _chest_spec(snap: Dictionary) -> Dictionary:
	var gains: Array[Dictionary] = []
	for kind: String in ["credits", "pearls"]:
		gains.append({"kind": kind, "amount": int(LiveOps.CHEST_REWARD[kind])})
	var spec := snap.duplicate()
	spec.merge({"color": UiTheme.GOLD, "tier": 2, "gains": gains, "title": tr("shop.chest"),
			"subtitle": tr("store.fx_chest"),
			"target": func() -> Control: return _list.find_child("Banner", true, false) as Control})
	return spec


## Compra com dinheiro (Iap): cartão `card` estala, com o selo do que chegou. `gain` {kind, amount}: pacote de moeda.
func _money_spec(snap: Dictionary, card: String, color: Color, tier: int, title: String, subtitle: String,
		gain: Dictionary = {}) -> Dictionary:
	var spec := snap.duplicate()
	var gains: Array[Dictionary] = []
	if not gain.is_empty():
		gains.append(gain)
	spec.merge({"color": color, "tier": tier, "gains": gains, "title": title, "subtitle": subtitle,
			"target": func() -> Control: return _list.find_child(card, true, false) as Control,
			"on_reveal": func() -> void: _flare(card)})
	return spec


## Compra com dinheiro de um cartão (`spec` do _iap_actions): grava na hora (simulado) ou espera a Play confirmar.
func _buy_money(spec: Dictionary) -> void:
	var id := String(spec["id"])
	var snap := _snap(find_child(String(spec["node"]) + "Buy", true, false) as Control)
	var premium := bool(spec.get("premium", false))
	var color: Color = spec.get("color", UiTheme.GOLD)
	var title := String(spec["title"])
	var subtitle := (tr("store.new") + " · " + tr("store.premium_badge")) if premium \
			else String(spec.get("owned", tr("store.owned")))
	var make := func(at: Dictionary) -> Dictionary:
		return _money_spec(at, String(spec.get("card", "")), color, 4 if premium else 3, title, subtitle)
	if Iap.buy(SaveManager.data, id):
		SaveManager.save_profile()
		_fresh.append(id)
		_queue_fx(make.call(snap) as Dictionary)
	elif Iap.mode() == "play":
		_pending[id] = {"done": func() -> bool: return Iap.owns(SaveManager.data, id) \
				or (id == Turbo.PRODUCT and Turbo.owned(SaveManager.data)),
				"make": func() -> Dictionary: return make.call({}) as Dictionary}
		_fresh.append(id)


## Compra de um pacote de moeda: a pilha estoura, o número "+N" aparece e as moedas voam até a carteira.
func _buy_pack(id: String, kind: String, tier: int, qty: int, accent: Color) -> void:
	var snap := _snap(find_child("PackBuy_" + id, true, false) as Control)
	var before := int(SaveManager.data["wallet"][kind])
	var make := func(at: Dictionary) -> Dictionary:
		return _money_spec(at, "Pack_" + id, accent, tier, "+%s %s" % [Locale.format_number(qty),
				tr("currency." + kind)], tr("store.fx_wallet"), {"kind": kind, "amount": qty})
	if Iap.buy(SaveManager.data, id):
		SaveManager.save_profile()
		_queue_fx(make.call(snap) as Dictionary)
	elif Iap.mode() == "play":
		_pending[id] = {"done": func() -> bool: return int(SaveManager.data["wallet"][kind]) > before,
				"make": func() -> Dictionary: return make.call({}) as Dictionary}


## Acende o fundo do cartão e a vitrine dele.
func _flare(card: String) -> void:
	var node := _list.find_child(card, true, false)
	if node == null:
		return
	var back := node.find_child("Backdrop", true, false) as StoreBanner.Backdrop
	if back != null:
		back.flare()
	var showcase := node.find_child("Showcase", true, false) as PremiumShowcase
	if showcase != null:
		showcase.celebrate()


## Roda as cenas das compras da Play que acabaram de ser confirmadas (e esquece as canceladas).
func _flush_pending() -> void:
	for key: String in _pending.keys():
		var entry: Dictionary = _pending[key]
		if (entry["done"] as Callable).call():
			_pending.erase(key)
			_queue_fx(((entry["make"] as Callable).call() as Dictionary))
		else:
			var status := Iap.status(key)
			if not status.is_empty() and status != "busy" and status != "pending":
				_pending.erase(key)


func _on_sheet_closed() -> void:
	var tile := _list.find_child("Paint_" + (_sheet_id if not _sheet_id.is_empty() else "default"), true, false)
	_sheet_id = ""
	if tile != null and FocusNav.pad:
		FocusNav.focus(tile as Control)


func _rarity_name(rarity: int) -> String:
	return [tr("store.rarity_common"), tr("store.rarity_rare"), tr("store.rarity_epic"),
			tr("store.rarity_legendary")][clampi(rarity, 0, 3)]


# --- Extras (compras com dinheiro real, Iap) ---------------------------------------------------------

## A sub-aba aparece quando há algo do catálogo para mostrar (à venda ou já da conta).
static func _support_visible(profile: Dictionary) -> bool:
	for id: String in [Iap.STARTER, Iap.SUPPORT, Iap.REMOVE_ADS, Iap.SHIP_SHORTCUT, Iap.REVIVE_PACK] + _premium_ids():
		if _extra_visible(profile, id):
			return true
	return false


## Produtos premium na ordem da vitrine: o pacote primeiro, depois cada nave.
static func _premium_ids() -> Array[String]:
	var out: Array[String] = []
	if not Iap.product(Iap.PREMIUM_FLEET).is_empty():
		out.append(Iap.PREMIUM_FLEET)
	for ship: String in Iap.premium_ships():
		out.append(Iap.premium_product(ship))
	return out


## O atalho da Tridente some para quem já a liberou pelos fragmentos (não daria nada).
static func _extra_visible(profile: Dictionary, id: String) -> bool:
	if not Iap.visible(profile, id):
		return false
	var ship := String(Iap.product(id).get("ship", ""))
	return ship.is_empty() or Iap.owns(profile, id) or not (profile["unlocked"]["ships"] as Array).has(ship)


## Pacote inicial, Apoiar, atalho de nave e pacote de revives: o que cada um dá, o preço da Play e o
## estado, sem pacote surpresa, sem porcentagem e sem relógio. "Restaurar compras" no fim, com cobrança real.
func _fill_extras(profile: Dictionary) -> void:
	_fill_premium(profile)
	if _extra_visible(profile, Iap.STARTER):
		_product_card(profile, {"id": Iap.STARTER, "node": "Starter", "color": UiTheme.GOLD,
				"title": tr("store.starter"), "speaker": "duarte", "desc": tr("store.starter_desc"),
				"extra": func(body: VBoxContainer) -> void:
					_gift(body, "tint_supporter")
					_gift(body, Iap.STARTER_PAINT)})
	if _extra_visible(profile, Iap.SUPPORT):
		_product_card(profile, {"id": Iap.SUPPORT, "node": "Support", "color": UiTheme.VIOLET,
				"title": tr("shop.support"), "speaker": "thalassa", "desc": tr("shop.support_desc"),
				"owned": tr("shop.support_thanks"), "extra": func(body: VBoxContainer) -> void:
					_gift(body, "tint_supporter")})
	if _extra_visible(profile, Iap.REMOVE_ADS):
		_product_card(profile, {"id": Iap.REMOVE_ADS, "node": "RemoveAds", "color": UiTheme.CYAN,
				"title": tr("store.remove_ads"), "speaker": "mare", "desc": tr("store.remove_ads_desc")})
	if _extra_visible(profile, Iap.SHIP_SHORTCUT):
		_ship_card(profile)
	if _extra_visible(profile, Iap.REVIVE_PACK):
		var charges := Iap.revive_charges(profile)
		_product_card(profile, {"id": Iap.REVIVE_PACK, "node": "Revive", "color": UiTheme.CORAL,
				"title": tr("store.revive_pack"), "speaker": "farol", "desc": tr("store.revive_desc"),
				"note": tr("store.revive_note"), "extra": func(body: VBoxContainer) -> void:
					var have := text(body, tr("store.revive_have") % charges, UiTheme.GOLD, UiTheme.SMALL_SIZE)
					have.name = "ReviveCharges"
					_bold(have)})
	if Iap.mode() == "play":
		var restore := button(_list, tr("store.restore"), Iap.restore, true, "Restore")
		restore.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE)


## Atalho de nave lateral: a nave, quantos fragmentos já tem e que ela continua saindo jogando.
func _ship_card(profile: Dictionary) -> void:
	var ship := String(Iap.product(Iap.SHIP_SHORTCUT)["ship"])
	var need := 0
	for row: Variant in DB.rows("ships"):
		if String((row as Dictionary)["id"]) == ship:
			need = int((row as Dictionary).get("fragments", 0))
	var have := mini(int((profile["hangar"]["fragments"] as Dictionary).get(ship, 0)), need)
	_product_card(profile, {"id": Iap.SHIP_SHORTCUT, "node": "Ship", "color": UiTheme.TURQUOISE,
			"title": tr("store.ship_shortcut") % tr("ship." + ship), "speaker": "mare",
			"desc": tr("store.ship_desc"), "extra": func(body: VBoxContainer) -> void:
				_gift_row(body, ShipIcon.texture(ship), tr("ship." + ship), UiTheme.TURQUOISE).name = "ShipGift"
				text(body, tr("store.ship_fragments") % [have, need], UiTheme.TEXT, UiTheme.SMALL_SIZE)})


## Ladrilho do que a compra dá (a pintura na própria nave) com o nome em ouro.
func _gift(body: VBoxContainer, cosmetic: String) -> void:
	var ship := String(SaveManager.data["selected"]["ship"])
	var row := _gift_row(body, ShipIcon.texture(ship, paint_of(cosmetic)), tr("cosmetic." + cosmetic), UiTheme.GOLD)
	row.name = "Gift_" + cosmetic


func _gift_row(body: VBoxContainer, texture: Texture2D, value: String, color: Color) -> HBoxContainer:
	var gift := HBoxContainer.new()
	gift.add_theme_constant_override("separation", 6)
	var swatch := CommandKit.item_tile(texture, 0, CommandKit.LEGENDARY)
	swatch.focus_mode = Control.FOCUS_NONE
	swatch.pixel_art = false
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	swatch.custom_minimum_size = Vector2(44, 44)
	gift.add_child(swatch)
	var gift_name := UiTheme.label(value, UiTheme.SMALL_SIZE, color, true)
	_bold(gift_name)
	gift_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gift_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	gift.add_child(gift_name)
	body.add_child(gift)
	return gift


## Cartão de uma compra com dinheiro real (Iap; simulada no desenvolvimento): o que faz, o que dá
## (`extra` monta no corpo), o preço da Play (sem preço ainda, "Comprar"), o estado (Ativo, abrindo a
## Play, pendente, erro) e, com `restore`, "Restaurar compras" no próprio cartão. Se refaz quando a Play
## responde (Iap.on_changed). Os nós levam o prefixo `node` (TurboBuy, SupportOwned...).
func _product_card(profile: Dictionary, spec: Dictionary) -> StoreBanner:
	Iap.on_changed(refill)
	var id := String(spec["id"])
	var node := String(spec["node"])
	var banner := StoreBanner.new(spec["color"], String(spec["title"]), String(spec["speaker"]),
			String(spec.get("mood", "smile")))
	banner.name = node + "Banner"
	spec["card"] = banner.name
	_list.add_child(banner)
	text(banner.body, String(spec["desc"]), UiTheme.WHITE)
	if spec.has("extra"):
		(spec["extra"] as Callable).call(banner.body)
	_iap_actions(banner.actions, profile, spec)
	return banner


## Ações de uma compra com dinheiro real: o selo de já comprada, ou o estado (abrindo a Play, pendente, erro), o
## botão com o preço da Play, "Restaurar compras" (com `restore`) e a nota honesta embaixo.
func _iap_actions(actions: VBoxContainer, profile: Dictionary, spec: Dictionary) -> void:
	var id := String(spec["id"])
	var node := String(spec["node"])
	if Iap.owns(profile, id) or (id == Turbo.PRODUCT and Turbo.owned(profile)):
		var on := badge(String(spec.get("owned", tr("store.owned"))), UiTheme.MINT, &"check")
		on.name = node + "Owned"
		on.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		actions.add_child(on)
		if _fresh.has(id):
			# Comprado agora: o selo dourado "NOVO" com o reflexo do ouro, ao lado do "Possuída".
			var fresh := badge(tr("store.new"), UiTheme.GOLD, &"star")
			fresh.name = node + "New"
			fresh.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			for label: Node in fresh.find_children("*", "Label", true, false):
				(label as Label).material = UiGlint.material()
			actions.add_child(fresh)
		return
	var status := Iap.status(id)
	var waiting := status == "busy" or status == "pending"
	if not status.is_empty():
		var says := {"busy": tr("store.turbo_busy"), "pending": String(spec.get("pending", tr("store.pending"))),
				"canceled": tr("store.turbo_canceled"), "unavailable": tr("store.turbo_unavailable")}
		var line := text(actions, String(says.get(status, tr("store.turbo_failed"))),
				UiTheme.GOLD if waiting else SHORT_COLOR, UiTheme.SMALL_SIZE)
		line.name = node + "Status"
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var price := Iap.price(id)
	var label := String(spec.get("buy", tr("store.buy_price"))) % price if not price.is_empty() \
			else String(spec.get("buy_plain", tr("store.buy")))
	var buy := button(actions, label, func() -> void: _buy_money(spec), not waiting, node + "Buy", true)
	buy.custom_minimum_size.y = 44.0
	if bool(spec.get("restore", false)) and Iap.mode() == "play":
		var restore := button(actions, tr("store.restore"), Iap.restore, status != "busy", node + "Restore")
		restore.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE)
	var honest := text(actions, String(spec.get("note", tr("store.support_note"))), UiTheme.TEXT,
			UiTheme.SMALL_SIZE)
	honest.name = node + "Note"
	honest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


# --- Naves premium (Iap) -----------------------------------------------------------------------------

## Seção "Naves premium": o pacote das três em ouro (com a economia em relação às avulsas) e um cartão por nave.
## Some inteira sem nada à venda nem comprado (Steam, release sem a Play, produtos sem preço).
func _fill_premium(profile: Dictionary) -> void:
	var ids := _premium_ids().filter(func(id: String) -> bool: return _extra_visible(profile, id))
	if ids.is_empty():
		return
	Iap.on_changed(refill)
	var head := _section(tr("store.premium_section"))
	head.name = "PremiumSection"
	_list.add_child(head)
	for id: String in ids:
		var ships := Iap.ships_of(id)
		if id == Iap.PREMIUM_FLEET:
			_premium_card(profile, id, "PremiumFleet", tr("store.premium_fleet"), UiTheme.GOLD, ships,
					[tr("store.premium_fleet_desc")])
		else:
			var ship := ships[0]
			var kit := ""
			for row: Variant in DB.rows("ships"):
				if String((row as Dictionary)["id"]) == ship:
					kit = String((row as Dictionary).get("kit", ""))
			_premium_card(profile, id, "Premium_" + ship, tr("ship." + ship),
					PREMIUM_ACCENT.get(ship, UiTheme.GOLD), ships,
					[tr("store.premium_lore_" + ship), tr("store.premium_kit") % tr("ship." + kit)])


## Cartão premium: fundo e faixa na cor da nave, selo Premium (e a economia no pacote), a vitrine, as linhas de
## texto e as ações da compra (preço da Play, estado, "Na sua frota").
func _premium_card(profile: Dictionary, id: String, node: String, title: String, accent: Color,
		ships: Array[String], lines: Array) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = node + "Card"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var back := StoreBanner.Backdrop.new()
	back.accent = accent
	back.rays = true
	card.add_child(back)
	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 12)
	pad.add_theme_constant_override("margin_top", 10)
	pad.add_theme_constant_override("margin_bottom", 12)
	card.add_child(pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(col)
	var strip := StoreBanner.Strip.new()
	strip.accent = accent
	strip.set_text(title)
	col.add_child(strip)
	var tags := HFlowContainer.new()
	tags.add_theme_constant_override("h_separation", 6)
	tags.add_theme_constant_override("v_separation", 4)
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(tags)
	var mark := badge(tr("store.premium_badge"), UiTheme.GOLD, &"diamond")
	mark.name = node + "Badge"
	tags.add_child(mark)
	if id == Iap.PREMIUM_FLEET and not Iap.owns(profile, id):
		var save := Iap.fleet_savings()
		if save > 0:
			var deal := badge(tr("store.premium_save") % save, UiTheme.MINT, &"star")
			deal.name = node + "Save"
			tags.add_child(deal)
	col.add_child(PremiumShowcase.new(ships, accent))
	for line: Variant in lines:
		var l := text(col, String(line), UiTheme.WHITE)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var actions := VBoxContainer.new()
	actions.name = "Actions"
	actions.add_theme_constant_override("separation", 6)
	col.add_child(actions)
	var back_owned := _fresh.has(id) and Iap.owns(profile, id)
	back.seal = back_owned
	_iap_actions(actions, profile, {"id": id, "node": node, "owned": tr("store.premium_owned"),
			"note": tr("store.premium_note"), "card": card.name, "title": title, "color": accent, "premium": true})
	_list.add_child(card)
	return card


# --- Pacotes de moeda (Pérolas e moedas de ouro, Iap) -----------------------------------------------

## A sub-aba Pérolas aparece quando algum pacote de Pérolas está à venda (simulado, ou na Play com preço).
static func pearls_visible(profile: Dictionary) -> bool:
	return _packs_visible(profile, Iap.pearl_packs())


## A sub-aba Ouro aparece quando algum pacote de moedas de ouro (créditos) está à venda.
static func credits_visible(profile: Dictionary) -> bool:
	return _packs_visible(profile, Iap.credit_packs())


static func _packs_visible(profile: Dictionary, ids: Array[String]) -> bool:
	for id: String in ids:
		if Iap.visible(profile, id):
			return true
	return false


func _pack_columns() -> int:
	return 4 if _width + 6.0 >= 4.0 * (PACK_CELL + 6.0) else 2


## Vitrine de uma moeda (`kind` "pearls" ou "credits"): faixa da seção, a frase do que ela compra, a grade de
## cartões e a nota embaixo. As Pérolas são só cosméticas; as moedas de ouro vendem progressão (níveis de nave).
func _fill_packs(profile: Dictionary, kind: String) -> void:
	Iap.on_changed(refill)
	var nodes: Dictionary = PACK_NODES[kind]
	var ids := Iap.pearl_packs() if kind == "pearls" else Iap.credit_packs()
	var head := _section(tr("store.%s_section" % kind))
	head.name = String(nodes["section"])
	_list.add_child(head)
	var intro := text(_list, tr("store.%s_intro" % kind), UiTheme.TEXT, UiTheme.SMALL_SIZE)
	intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_packs = GridContainer.new()
	_packs.name = String(nodes["packs"])
	_packs.columns = _pack_columns()
	_packs.add_theme_constant_override("h_separation", 6)
	_packs.add_theme_constant_override("v_separation", 14)
	_packs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_child(_packs)
	var tier := 0
	for id: String in ids:
		tier += 1
		if Iap.visible(profile, id):
			_pack_card(id, tier, kind)
	var note := text(_list, tr("store.%s_note" % kind), UiTheme.TEXT_DIM, UiTheme.SMALL_SIZE)
	note.name = String(nodes["note"])
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## Cartão de um pacote: selo "Melhor valor" pendurado na borda de cima (só o maior), a pilha, a quantidade grande
## com a moeda, o bônus em menta, o estado da Play e o botão com o preço da Play.
func _pack_card(id: String, tier: int, kind: String) -> void:
	var pearls := kind == "pearls"
	var def := Iap.product(id)
	var best := bool(def.get("best", false))
	var accent := UiTheme.GOLD if best else (PEARL_ACCENT if pearls else CREDIT_ACCENT)
	var card := PanelContainer.new()
	card.name = "Pack_" + id
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var back := StoreBanner.Backdrop.new()
	back.accent = accent
	back.rays = tier >= 3
	card.add_child(back)
	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 8)
	card.add_child(pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(col)
	if best:
		_ribbon_badge(card, tr("store.pearls_best"))
	var art := TextureRect.new()
	art.name = "PackArt"
	art.texture = load("res://assets/art/generated/shop/%s_%d.png" % ["pearls" if pearls else "coins",
			clampi(tier, 1, 4)]) as Texture2D
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.custom_minimum_size = Vector2(0, 66.0)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(art)
	var amount := HBoxContainer.new()
	amount.alignment = BoxContainer.ALIGNMENT_CENTER
	amount.add_theme_constant_override("separation", 4)
	amount.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := glyph(StringName(kind), Color.WHITE, 16)
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	amount.add_child(g)
	var qty := int(def.get("pearls", 0)) + int(def.get("credits", 0))
	var value := UiTheme.label(Locale.format_number(qty), 20, UiTheme.WHITE)
	_bold(value)
	value.name = "PackAmount"
	amount.add_child(value)
	col.add_child(amount)
	var bonus := int(def.get("bonus", 0))
	var extra := UiTheme.label(tr("store.pearls_bonus") % bonus if bonus > 0 else " ", UiTheme.SMALL_SIZE,
			UiTheme.MINT)
	_bold(extra)
	extra.name = "PackBonus"
	extra.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(extra)
	var status := Iap.status(id)
	var waiting := status == "busy" or status == "pending"
	if not status.is_empty():
		var says := {"busy": tr("store.turbo_busy"), "pending": tr("store.pending"),
				"canceled": tr("store.turbo_canceled"), "unavailable": tr("store.turbo_unavailable")}
		var line := text(col, String(says.get(status, tr("store.turbo_failed"))),
				UiTheme.GOLD if waiting else SHORT_COLOR, UiTheme.SMALL_SIZE)
		line.name = "PackStatus"
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var price := Iap.price(id)
	var buy := button(col, price if not price.is_empty() else tr("store.buy"), func() -> void:
		_buy_pack(id, kind, tier, qty, accent), not waiting, "PackBuy_" + id, true)
	buy.custom_minimum_size.y = 40.0
	buy.tooltip_text = tr("store.%s_buy" % kind) % [Locale.format_number(qty),
			price if not price.is_empty() else tr("store.buy")]
	_packs.add_child(card)


## Selo em ouro cheio (texto escuro) centrado sobre a borda de cima do cartão, metade para fora (fora do fluxo:
## não empurra o conteúdo).
func _ribbon_badge(card: PanelContainer, value: String) -> void:
	var mark := PanelContainer.new()
	var box := UiTheme.pill_box(UiTheme.GOLD)
	box.bg_color = UiTheme.GOLD
	box.border_color = UiTheme.GOLD.lightened(0.35)
	mark.add_theme_stylebox_override("panel", box)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.add_child(glyph(&"star", UiTheme.GOLD_DARK, 10))
	var l := UiTheme.label(value, UiTheme.SMALL_SIZE, UiTheme.GOLD_DARK)
	_bold(l)
	row.add_child(l)
	mark.add_child(row)
	var layer := Control.new()
	layer.name = "Ribbon"
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(layer)
	mark.name = "PackBest"
	layer.add_child(mark)
	var place := func() -> void:
		mark.size = mark.get_combined_minimum_size()
		mark.position = Vector2(floorf((layer.size.x - mark.size.x) * 0.5), -floorf(mark.size.y * 0.5) - 1.0)
	layer.resized.connect(place)
	mark.minimum_size_changed.connect(place)


# --- Turbo -------------------------------------------------------------------------------------------

## Turbo (compra única com dinheiro real na Google Play; simulada no desenvolvimento): o cartão do Baú,
## com "Restaurar compras" quando a cobrança é real.
func _fill_turbo(profile: Dictionary) -> void:
	_product_card(profile, {"id": Turbo.PRODUCT, "node": "Turbo", "color": UiTheme.CYAN, "title": tr("store.turbo"),
			"speaker": "mare", "mood": "alert", "desc": tr("store.turbo_desc"), "owned": tr("store.turbo_owned"),
			"pending": tr("store.turbo_pending"), "buy": tr("store.turbo_buy"), "buy_plain": tr("store.turbo_buy_plain"),
			"restore": true, "extra": func(body: VBoxContainer) -> void:
				_bold(text(body, tr("store.turbo_speeds"), UiTheme.CYAN, UiTheme.SMALL_SIZE))})


# --- Peças -------------------------------------------------------------------------------------------

## Faixa de seção em chevron (CommandKit.ribbon) dentro da lista.
func _section(value: String) -> Control:
	var r := CommandKit.ribbon(value)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return r


## Tira discreta da versão de teste (o texto completo fica no balão de ajuda).
func _test_strip() -> void:
	var strip := PanelContainer.new()
	strip.name = "TestStrip"
	var box := UiTheme.chamfer(Color(UiTheme.CORAL, 0.08), Color(UiTheme.CORAL, 0.35), 1, 4)
	box.content_margin_top = 3
	box.content_margin_bottom = 3
	box.content_margin_left = 8
	box.content_margin_right = 8
	strip.add_theme_stylebox_override("panel", box)
	strip.tooltip_text = tr("shop.simulated")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot := glyph(&"diamond", UiTheme.CORAL, 8)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(dot)
	var l := UiTheme.label(tr("store.test_strip"), UiTheme.SMALL_SIZE, Color("ffb3c0"), true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	strip.add_child(row)
	_list.add_child(strip)
