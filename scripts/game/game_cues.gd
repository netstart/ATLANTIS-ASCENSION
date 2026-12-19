class_name GameCues
extends RefCounted
## Sons, rádio, tremor e clarão de eventos da Sim que só leem a partida (separados da Game para ela caber no limite do
## gdlint): chefe partido e morto, fim de uma morte em curso, objetivos de fase, poder lançado e frente de clima. A
## Game guarda uma instância (tr() precisa de um objeto) e passa o que cada um usa; o tremor volta como valor.

## Poderes por nível (índice = nível): tremor da câmera, clarão, vibração (ms e força) e a música abaixada
## no supremo. A pausa de impacto do nível III é da Sim (Powers.SUPREME_HITSTOP).
const POWER_SHAKE: Array[float] = [0.0, 2.5, 4.5, 9.0]
const POWER_FLASH: Array[float] = [0.0, 0.12, 0.25, 0.55]
const POWER_BUZZ: Array[int] = [0, 25, 55, 140]
const POWER_BUZZ_AMP: Array[float] = [0.0, 0.35, 0.55, 1.0]
const POWER_DUCK_DB := -9.0
const POWER_DUCK_SECONDS := 1.8
## Atlante salvo: o sino quente sobe uma escala maior a partir de uma sexta abaixo (nada agudo; o último degrau é o
## tom original do sino).
const RESCUE_SCALE: Array[float] = [0.6, 0.675, 0.75, 0.8, 0.9, 1.0]


## Parte do chefe quebrando: estalo metálico, explosão média e um corpo grave, por prioridade (a rajada de
## mortes comuns usa os mesmos arquivos e não pode calar o chefe), e a cauda de destroços logo depois.
func boss_part(world: WorldView) -> void:
	AudioManager.play_priority("kenney_part_clamp", 0.6, 0.04, -8.0)
	AudioManager.play_priority("kenney_explosion_medium", 0.9, 0.05, -2.0)
	AudioManager.play_priority("kenney_explosion_big", 1.2, 0.05, -9.0)
	world.fx.later(0.16, AudioManager.play_priority.bind("kenney_explosion_small", 0.65, 0.05, -12.0))


## Morte do chefe (de fase e de meio de fase): estrondo agora, estouros no tempo da cadeia de explosões do
## WorldView (CombatFx.chain em 1,3 s), o estouro final grande em 1,35 s e a cauda de destroços. Tudo pelo
## relógio dos efeitos (fx.later): som e imagem andam juntos, mesmo na câmera lenta.
func boss_dead(world: WorldView) -> void:
	AudioManager.play_priority("kenney_explosion_big", 1.0, 0.0, -4.0)
	AudioManager.play_priority("faxcorp_deathboom", 1.0, 0.0, -6.0)
	for k: int in range(4):
		world.fx.later(0.3 + 0.3 * k, AudioManager.play_priority.bind("kenney_explosion_medium", 0.95 - 0.06 * k,
				0.05, -9.0))
	world.fx.later(1.35, AudioManager.play_priority.bind("kenney_explosion_big", 0.8, 0.0, -2.0))
	world.fx.later(1.35, AudioManager.play_priority.bind("kenney_bomb", 0.7, 0.0, -7.0))
	world.fx.later(1.6, AudioManager.play_priority.bind("kenney_explosion_small", 0.6, 0.05, -11.0))
	world.fx.later(1.75, AudioManager.play_priority.bind("kenney_part_clamp", 0.5, 0.05, -14.0))


## Fim de uma morte em curso (CombatFx.landed): o som e o tranco do impacto. No mar a explosão sai
## abafada (tom grave); no chão, cheia; o derretimento acaba num estouro pequeno. Devolve o tremor mínimo.
func death_landed(big: bool, kind: StringName) -> float:
	match kind:
		CombatFx.WATER:
			AudioManager.play("kenney_explosion_medium", 0.6, 0.06, -7.0 if big else -11.0)
			return 2.2 if big else 0.8
		CombatFx.SOLID:
			AudioManager.play("kenney_explosion_medium" if big else "kenney_explosion_small", 0.9, 0.08, -6.0)
			if big:
				AudioManager.play("kenney_explosion_big", 1.15, 0.06, -14.0)
			return 3.0 if big else 1.0
		_:
			AudioManager.play("kenney_explosion_small", 1.2, 0.08, -9.0)
			return 1.4 if big else 0.5


## Objetivos de fase (SimObjectives): aviso no rádio, sinos baixos e quentes no progresso, fanfarra curta no acerto e
## um baque grave na falha (o dono pediu sons sem agudo: tudo transposto para baixo e mais baixo de volume).
func objective(ev: Dictionary, hud: GameHud, world: WorldView, sim: Sim) -> void:
	var kind := StringName(String(ev.get("kind", "")))
	match StringName(ev["type"]):
		&"objective_warn":
			AudioManager.play("fx_sonar", 1.0, 0.0, -6.0)
			AudioManager.play("kenney_ascend_bell", 0.6, 0.0, -9.0)
			var text := tr("mini.intercept_warn")
			if kind == &"rescue":
				text = tr("mini.pod_warn") if bool(ev.get("pod", false)) else tr("mini.rescue_warn")
			elif kind == &"sabotage":
				text = tr("mini.sabotage_warn") % int(ev.get("total", 3))
			# O aviso sai do alto do campo quando os alvos entram (SimObjectives.WARN_FRAMES): não os cobre.
			hud.show_radio_text(text, UiTheme.GOLD, SimObjectives.WARN_FRAMES / 60.0)
		&"objective_progress":
			AudioManager.play("fx_orb", 0.75 + 0.05 * float(ev.get("done", 0)), 0.0, -6.0)
		&"objective_release":
			AudioManager.play("kenney_ocean_shift", 1.2, 0.0, -9.0)
		&"survivor":
			AudioManager.play("kenney_ascend_bell", RESCUE_SCALE[clampi(int(ev.get("done", 1)) - 1, 0, 5)], 0.0, -6.0)
			Settings.vibrate(12, 0.3, 0)
		&"survivor_lost":
			AudioManager.play("kenney_hit", 0.5, 0.0, -14.0)
		&"relic":
			AudioManager.play("kenney_medal", 0.8, 0.0, -4.0)
		&"reinforcements":
			AudioManager.play("fx_horn", 1.0, 0.0, -2.0)
		&"objective_end":
			var ok := bool(ev.get("ok", false))
			var text := tr("mini.intercept_ok") if ok else tr("mini.intercept_fail")
			if kind == &"rescue":
				text = tr("mini.rescue_end") % [int(ev["done"]), int(ev["total"])] if bool(ev.get("released", false)) \
						else tr("mini.rescue_escaped")
			elif kind == &"sabotage":
				text = tr("mini.sabotage_ok") if ok else tr("mini.sabotage_fail")
			hud.show_radio_text(text, UiTheme.GOLD if ok else UiTheme.CORAL)
			if ok:
				AudioManager.play("kenney_ui_confirm", 0.8, 0.0, -4.0)
				AudioManager.play("kenney_ascend_bell", 0.5, 0.0, -7.0)
				world.fx.popup(ev["pos"], roundi(SimObjectives.SUCCESS_POINTS * sim.scoring.point_mult), UiTheme.GOLD)
				Settings.vibrate(30, 0.4, 1)
			else:
				AudioManager.play("kenney_hit", 0.5, 0.0, -8.0)
				AudioManager.play("kenney_ocean_shift", 0.5, 0.0, -10.0)


## Poder lançado: o som do poder, tremor, clarão e vibração que crescem com o nível e a faixa com o nome
## (no Eco de Atlântida, também o poder ecoado). No supremo a música abaixa enquanto o golpe soa. Devolve o tremor.
func power(ev: Dictionary, sim: Sim, hud: GameHud, screen: ScreenFx) -> float:
	var id := StringName(String(ev.get("id", "")))
	var tier := clampi(int(ev.get("tier", 1)), 1, 3)
	var def: Dictionary = (sim.tables.get("powers", {}) as Dictionary).get(id, {})
	var tint := Color(String(def.get("color", "#ffffff")))
	AudioManager.play(String(def.get("sfx", "power_" + String(id))))
	Settings.vibrate(POWER_BUZZ[tier], POWER_BUZZ_AMP[tier], 1 if tier < 3 else 2)
	screen.flash(POWER_FLASH[tier], tint.lerp(Color.WHITE, 0.5))
	if tier >= 2:
		screen.shockwave(ev.get("pos", sim.player.pos), 0.01 * tier)
	var title := tr(String(def.get("name_key", "")))
	var echo := String(ev.get("echo", ""))
	if not echo.is_empty():
		title = "%s: %s" % [title, tr("power." + echo)]
	hud.show_power(title, tier, tint, SpriteBank.texture(String(def.get("icon", ""))))
	if tier >= 3:
		AudioManager.duck(POWER_DUCK_DB, POWER_DUCK_SECONDS)
	return POWER_SHAKE[tier]


## Frente de clima anunciada: aviso no rádio (coral se for severa) com o tempo que falta, e um som.
func weather(ev: Dictionary, hud: GameHud, sim: Sim) -> void:
	var def := sim.weather.def_of(StringName(String(ev.get("to", ""))))
	var label := tr(String(def.get("name_key", "")))
	var severe := bool(ev.get("severe", false))
	var key := "weather.front_severe" if severe else "weather.front"
	hud.show_radio_text(tr(key) % label, UiTheme.CORAL if severe else UiTheme.CYAN)
	AudioManager.play("kenney_ocean_shift", 0.6 if severe else 0.9, 0.0, -6.0 if severe else -10.0)
	if severe:
		Settings.vibrate(25, 0.3, 0)
