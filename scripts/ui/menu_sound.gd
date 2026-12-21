class_name MenuSound
extends RefCounted
## Som dos menus (1.46): hover, abas, painéis, "mergulho" do JOGAR e o fundo sonoro que muda com a tela.
## Tudo tolera id inexistente: o som novo (ui_hover, ui_reveal, ui_dive...) é gerado à parte e, enquanto
## o arquivo não existe, cai no kenney_ui_* de sempre, sem registrar falta no AudioManager.
##
## Fundo sonoro: água corrente baixa (ambiente) em todos os menus; o pad de água funda entra como camada
## da música nas telas de profundidade (mapa, história, créditos); com um painel aberto a música fica
## abafada e um pouco mais baixa, e abre de novo ao fechar. A missão desliga tudo (leave).

const WATER := "rubberduck_water"
const PAD := "isaiah658_underwater_pad"
const WATER_DB := -17.0
const PAD_DB := -20.0
const PANEL_HZ := 1900.0
const PANEL_GAIN_DB := -3.0
const HOVER_DB := -14.0
## Telas com a camada de água funda.
const DEEP_SCREENS: Array[StringName] = [&"map", &"story", &"credits"]

## Os botões só estalam no hover enquanto os menus estão à vista (a missão não usa isto).
static var active: bool = false
static var _installed: bool = false
static var _screen: StringName = &""


## Hover dos botões do menu, pelo mouse ou pelo foco do controle (o toque não tem hover).
static func install(tree: SceneTree) -> void:
	if _installed:
		return
	_installed = true
	tree.node_added.connect(func(node: Node) -> void:
		if node is BaseButton:
			(node as BaseButton).mouse_entered.connect(func() -> void: hover(node as BaseButton))
			(node as BaseButton).focus_entered.connect(func() -> void:
				if FocusNav.pad:
					hover(node as BaseButton)))


## Primeiro id da lista que tem arquivo ("" se nenhum).
static func resolve(ids: Array[String]) -> String:
	for id: String in ids:
		if not AudioManager.variants(id).is_empty():
			return id
	return ""


## Toca o primeiro id que existe, na faixa de interface. Devolve se tocou.
static func play(ids: Array[String], pitch: float = 1.0, db: float = 0.0) -> bool:
	var id := resolve(ids)
	return not id.is_empty() and AudioManager.play(id, pitch, 0.02, db, "UI")


static func hover(button: BaseButton) -> void:
	if active and not button.disabled and button.is_visible_in_tree():
		play(["ui_hover", "kenney_ui_tab"], 1.25, HOVER_DB)


## Troca de aba: o tom sobe com a posição da aba na barra.
static func tab(index: int = 0) -> void:
	play(["ui_tab", "kenney_ui_tab"], 0.94 + 0.05 * float(clampi(index, 0, 6)))


## Painel que abre (cartão da missão, opções...) e fecha.
static func open_panel() -> void:
	play(["ui_reveal", "kenney_ui_click"], 1.1, -4.0)
	panel(true)


static func close_panel() -> void:
	play(["ui_close", "kenney_ui_back"], 1.0, -4.0)
	panel(false)


## JOGAR: o "mergulho", a revelação em tom grave, e a água que muda ao entrar na missão.
static func dive() -> void:
	play(["ui_dive", "ui_reveal", "kenney_ui_confirm"], 0.55)
	play(["kenney_ocean_shift"], 1.0, -6.0)


## Varredura de uma tela que chega por outra (aba vizinha): um sopro de água.
static func whoosh(forward: bool = true) -> void:
	play(["ui_whoosh", "kenney_ocean_shift"], 1.5 if forward else 1.3, -16.0)


## Ajuste do som de fundo por tela: o que deve tocar (para testes e para o `apply`).
static func profile(screen: StringName, panel_open: bool) -> Dictionary:
	var level := 0.55 if screen == &"boot" else 0.38
	return {
		"water": level,
		"layer": PAD if DEEP_SCREENS.has(screen) else "",
		"filter": PANEL_HZ if panel_open else AudioManager.MUFFLE_OPEN_HZ,
		"gain": PANEL_GAIN_DB if panel_open else 0.0,
	}


## Chamado a cada troca de tela de menu.
static func enter(screen: StringName) -> void:
	_screen = screen
	active = true
	_apply(profile(screen, false))


## Painel aberto (música abafada) ou fechado (aberta).
static func panel(open: bool) -> void:
	if active:
		_apply(profile(_screen, open))


static func _apply(p: Dictionary) -> void:
	AudioManager.set_ambience(WATER, float(p["water"]), WATER_DB)
	AudioManager.set_music_layer(String(p["layer"]), PAD_DB, 0.0, 1.5)
	AudioManager.set_music_filter(float(p["filter"]))
	AudioManager.set_music_gain(float(p["gain"]), 0.35)


## Missão: o som dos menus sai (a partida cuida do seu ambiente e da sua música).
static func leave() -> void:
	if not active:
		return
	active = false
	_screen = &""
	AudioManager.set_ambience(WATER, 0.0, WATER_DB)
	AudioManager.reset_music_fx(0.4)
