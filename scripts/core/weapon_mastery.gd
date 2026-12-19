class_name WeaponMastery
extends RefCounted
## Maestria da arma (1.44, plano .ai/09 item K2; referência: as armas que sobem com o uso no Radiant Silvergun): cada
## abate com uma arma principal (data/weapons.json) soma 1 de experiência permanente àquela arma, guardada no save
## ("mastery": {"pulsar": 340, ...}). Dez níveis; o 10 leva muitas horas (NEEDS cresce ~1,6x por nível).
##
## Os níveis só vestem a arma, nunca mudam a partida (a Sim não os lê; o hash é o mesmo em qualquer nível):
## - rastro atrás do tiro nos níveis 2, 5 e 8 (BulletRenderer; no Laser, o halo do feixe engrossa);
## - som de impacto próprio nos níveis 3, 6 e 9 (power_mastery_hit1..3 no lugar do "hit" de sempre);
## - cor do halo do tiro nos níveis 4, 7 e 10 (o 10 é a cor de mestre). Só o halo aditivo e o rastro mudam: o núcleo
##   e o contorno da bala ficam os de sempre, e a cor fica na família da arma (tests/mastery_tests.gd: leitura).
## Quem conta: a partida de verdade (App: nem bot, nem replay, nem a convidada do coop em rede); o abate vai para a
## arma principal que a nave leva naquele passo (Scoring.credit), venha do tiro, do poder, da bomba ou da secundária.

const MAX_LEVEL := 10
## Abates para ir do nível N ao N+1 (N = 1..9). O 4º número é o "340/500 → nível 4" do plano.
const NEEDS: Array[int] = [150, 300, 500, 800, 1300, 2200, 3700, 6000, 10000]
## Armas principais, na ordem de data/weapons.json (a Oficina mostra nessa ordem).
const WEAPONS: Array[StringName] = [&"pulsar", &"laser", &"plasma", &"railgun"]
## O que cada nível dá (2 a 10): o resultado anuncia, a Oficina lista.
const REWARDS := {2: &"trail", 3: &"impact", 4: &"tint", 5: &"trail", 6: &"impact", 7: &"tint", 8: &"trail",
		9: &"impact", 10: &"tint"}
## Rastro: comprimento (unidades de jogo) e parte do halo por degrau (1 a 3): o alfa do rastro é o do halo vezes
## TRAIL_SHARE (some com o halo no efeito mínimo). A luz do rastro sai do próprio halo (glow): halo e rastro juntos
## nunca clareiam a água sob uma bala inimiga mais que o halo de sempre (teste de leitura, tests/mastery_tests.gd).
const TRAIL_LENGTH: Array[float] = [0.0, 9.0, 14.0, 20.0]
const TRAIL_SHARE: Array[float] = [0.0, 0.24, 0.31, 0.38]
const TRAIL_MAX_ALPHA := 0.35
## Halo do tiro por degrau de cor (1 a 3), por arma: cada degrau mais saturado ou mais longe no matiz (sem pastel: a
## luz é a do halo de sempre, glow, e um pastel com essa luz fica cinza). Cada cor fica a até HUE_SPAN graus do halo
## de sempre da arma (BulletKinds.PLAYER "glow"; no Laser, EnergyStream.CYAN_HALO) e nunca mais perto do matiz de uma
## bala inimiga que ele.
const TINTS := {
	&"pulsar": [Color(0.3, 0.6, 1.0), Color(0.2, 0.42, 1.0), Color(0.42, 0.38, 1.0)],
	&"laser": [Color(0.15, 0.45, 1.0), Color(0.1, 0.3, 1.0), Color(0.35, 0.3, 1.0)],
	&"plasma": [Color(0.92, 0.45, 1.0), Color(0.58, 0.4, 1.0), Color(1.0, 0.3, 0.95)],
	&"railgun": [Color(1.0, 0.32, 0.12), Color(1.0, 0.42, 0.12), Color(1.0, 0.3, 0.0)],
}
const HUE_SPAN := 35.0
## Águas de prova (cada canal) e alfas do halo (o do Laser e os do tiro) da conta da luz (glow).
const LIGHT_PROBES: Array[float] = [0.0, 0.22, 0.45]
const LIGHT_ALPHAS: Array[float] = [0.26, 0.6, 0.85]
## Tipos de bala do jogador (BulletKinds.PLAYER) de cada arma. O Laser não tem bala: é o EnergyStream.
const KINDS := {&"pulsar": [&"shot_pulsar", &"shot_back"], &"plasma": [&"plasma_s", &"plasma_l"],
		&"railgun": [&"rail"]}
## Som do impacto por degrau (0 = o "hit" de sempre).
const HIT_SOUNDS: Array[String] = ["hit", "power_mastery_hit1", "power_mastery_hit2", "power_mastery_hit3"]
const HIT_TRIM_DB := -2.5

## Luzes já calculadas (glow; a conta leva alguns milissegundos e a partida só pede ao montar a cena).
static var _glows := {}


# --- Curva ------------------------------------------------------------------------------------------

## Experiência total para chegar ao nível (1 = 0).
static func threshold(level: int) -> int:
	var total := 0
	for i: int in range(clampi(level, 1, MAX_LEVEL) - 1):
		total += NEEDS[i]
	return total


static func level_of(xp: int) -> int:
	var level := 1
	while level < MAX_LEVEL and xp >= threshold(level + 1):
		level += 1
	return level


## {"level", "into" (abates dentro do nível), "need" (do nível ao próximo; 0 no 10), "next", "max"}.
static func progress(xp: int) -> Dictionary:
	var level := level_of(maxi(0, xp))
	if level >= MAX_LEVEL:
		return {"level": level, "into": maxi(0, xp) - threshold(MAX_LEVEL), "need": 0, "next": MAX_LEVEL, "max": true}
	return {"level": level, "into": xp - threshold(level), "need": NEEDS[level - 1], "next": level + 1, "max": false}


## Fração do nível (0 a 1; 1 no nível máximo).
static func fraction(xp: int) -> float:
	var p := progress(xp)
	return 1.0 if bool(p["max"]) else float(p["into"]) / float(p["need"])


# --- Save -------------------------------------------------------------------------------------------

static func xp(profile: Dictionary, weapon: StringName) -> int:
	return int((profile.get("mastery", {}) as Dictionary).get(String(weapon), 0))


## Nível de cada arma ({"pulsar": 3, ...}, String -> int): vai na carga da partida para a vista vestir o tiro.
static func levels(profile: Dictionary) -> Dictionary:
	var out := {}
	for w: StringName in WEAPONS:
		out[String(w)] = level_of(xp(profile, w))
	return out


## Soma os abates de uma partida (Sim.result()["weapon_kills"]) no save. Devolve o ganho de cada arma que subiu,
## a de mais abates primeiro: [{"weapon", "before", "after"}]. Arma desconhecida e contagem <= 0 não contam.
static func add(profile: Dictionary, weapon_kills: Dictionary) -> Array[Dictionary]:
	if not profile.get("mastery") is Dictionary:
		profile["mastery"] = {}
	var store: Dictionary = profile["mastery"]
	var out: Array[Dictionary] = []
	for w: StringName in WEAPONS:
		var kills := int(weapon_kills.get(String(w), 0))
		if kills <= 0:
			continue
		var before := int(store.get(String(w), 0))
		store[String(w)] = before + kills
		out.append({"weapon": String(w), "before": before, "after": before + kills})
	return _sorted(out)


## Junta os ganhos de várias fases da mesma corrida (Arcade, Sobrevivência...): o "antes" é o da primeira fase em
## que a arma subiu e o "depois", o da última.
static func merge(gains: Array[Dictionary], more: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for g: Dictionary in gains:
		out.append(g.duplicate())
	for g: Dictionary in more:
		var found := false
		for o: Dictionary in out:
			if o["weapon"] == g["weapon"]:
				o["after"] = g["after"]
				found = true
		if not found:
			out.append(g.duplicate())
	return _sorted(out)


static func _sorted(gains: Array[Dictionary]) -> Array[Dictionary]:
	gains.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["after"]) - int(a["before"]) > int(b["after"]) - int(b["before"]))
	return gains


# --- O que cada nível veste -------------------------------------------------------------------------

## Degrau (0 a 3) de uma recompensa (&"trail", &"impact" ou &"tint") num nível: quantos níveis até ele a deram.
static func step(level: int, reward: StringName) -> int:
	var n := 0
	for at: int in REWARDS:
		if at <= level and REWARDS[at] == reward:
			n += 1
	return n


## Recompensa nova de um nível (vazio no 1).
static func reward_at(level: int) -> StringName:
	return REWARDS.get(level, &"")


## Nível de uma arma na carga (Economy.loadout "mastery"; o JSON do replay e do coop traz números como float).
static func level_in(loadout: Dictionary, weapon: StringName) -> int:
	return clampi(int((loadout.get("mastery", {}) as Dictionary).get(String(weapon), 1)), 1, MAX_LEVEL)


## Cor do halo da arma no nível (`base` até o primeiro degrau de cor).
static func tint(weapon: StringName, level: int, base: Color) -> Color:
	var k := step(level, &"tint")
	var list: Array = TINTS.get(weapon, [])
	return base if k <= 0 or list.is_empty() else list[mini(k, list.size()) - 1]


## Luz do halo da arma no nível: a cor do degrau (tint), escurecida até que o halo com o rastro (`share` do alfa do
## halo, somados na tela) nunca deixe a água mais clara que o halo de sempre, em toda água escura e em todo alfa de
## halo (LIGHT_PROBES, LIGHT_ALPHAS). A maestria muda o matiz, não a luz sob as balas inimigas.
static func glow(weapon: StringName, level: int, base: Color, share: float) -> Color:
	var key := "%s/%d/%s/%.3f" % [weapon, step(level, &"tint"), base.to_html(), share]
	if not _glows.has(key):
		_glows[key] = _fit(tint(weapon, level, base), base, share)
	return _glows[key]


static func _fit(c: Color, base: Color, share: float) -> Color:
	if _dimmer(c, base, 1.0 + share):
		return c
	var lo := 0.0
	var hi := 1.0
	for i: int in range(14):
		var mid := (lo + hi) * 0.5
		if _dimmer(Color(c.r * mid, c.g * mid, c.b * mid), base, 1.0 + share):
			lo = mid
		else:
			hi = mid
	return Color(c.r * lo, c.g * lo, c.b * lo)


## A luz `c` (com ganho) sobre cada água de prova fica no máximo tão clara quanto a luz `base`.
static func _dimmer(c: Color, base: Color, gain: float) -> bool:
	for a: float in LIGHT_ALPHAS:
		for r: float in LIGHT_PROBES:
			for g: float in LIGHT_PROBES:
				for b: float in LIGHT_PROBES:
					var mine := Color(minf(r + c.r * a * gain, 1.0), minf(g + c.g * a * gain, 1.0),
							minf(b + c.b * a * gain, 1.0))
					var old := Color(minf(r + base.r * a, 1.0), minf(g + base.g * a, 1.0), minf(b + base.b * a, 1.0))
					if luminance(mine) > luminance(old) + 0.0001:
						return false
	return true


## Luminância relativa (WCAG) de uma cor sRGB.
static func luminance(c: Color) -> float:
	return 0.2126 * _linear(c.r) + 0.7152 * _linear(c.g) + 0.0722 * _linear(c.b)


static func _linear(v: float) -> float:
	return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)


## Som do acerto da arma em uso.
static func hit_sound(loadout: Dictionary, weapon: StringName) -> String:
	return HIT_SOUNDS[step(level_in(loadout, weapon), &"impact")]


## Volume do acerto (dB): os da maestria têm o cristal na região média, que soa mais alta que o baque do "hit" com o
## mesmo pico; HIT_TRIM_DB os iguala ao "hit" no ouvido (RMS ~1 dB acima e brilho ~0,5 kHz acima).
static func hit_volume(sound: String, base: float) -> float:
	return base if sound == HIT_SOUNDS[0] else base + HIT_TRIM_DB


## Visual de cada tipo de bala do jogador pela carga: {tipo: {"glow": Color, "trail": 0..3}} (só os que mudam; a luz
## do halo já descontada a do rastro, glow).
static func bullet_looks(loadout: Dictionary) -> Dictionary:
	var out := {}
	for weapon: StringName in KINDS:
		var level := level_in(loadout, weapon)
		if level <= 1:
			continue
		for kind: StringName in KINDS[weapon]:
			var base: Color = BulletKinds.PLAYER[BulletKinds.player_index(kind)].get("glow", Color.WHITE)
			var trail := step(level, &"trail")
			out[kind] = {"glow": glow(weapon, level, base, TRAIL_SHARE[trail]), "trail": trail}
	return out
