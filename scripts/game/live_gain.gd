class_name LiveGain
extends RefCounted
## Regras do "ganho sentido durante a fase" (plano .ai/09, Pilar F e item Q), em funções puras sobre a Sim, para o
## HUD (HudGain) e os testes: o que a bandeja do saque mostra (a regra de Economy.loot_gain, a mesma do resultado),
## o estado ao vivo das 4 estrelas (o espelho de Sim.stars, que só vale com a missão vencida) e que item cai na tela
## em cada evento. Só lê; nada aqui muda a partida, o hash ou o replay.

## Estrelas (Sim.stars): concluir, sem perder casco, 100% dos marcados, objetivo.
enum Star { CLEAR, FLAWLESS, MARKED, OBJECTIVE }

## Oricalco de cada chefe derrubado (Sim.result: bosses_killed * 5).
const BOSS_ORICHALCUM := 5
## Ecos que acontecem com o campo já limpo (chefe final caído): continuam como frase no campo.
const FINALE_ECHOES: Array[String] = ["style.flawless", "style.close_call"]


## Bandeja do saque: {orichalcum, pearls, rescued} como o resultado vai pagar se a missão for vencida (o oricalco só
## vale na vitória; as pérolas valem sempre). Lê os números do próprio Sim.result (o mesmo dicionário que vai para
## Economy.apply_result), então qualquer regra nova da Sim (o multiplicador do Mar nas pérolas, por exemplo) já vem
## junto. `profile` é o perfil do começo da missão (os distritos abertos).
static func loot(sim: Sim, profile: Dictionary) -> Dictionary:
	return loot_of(sim.result(), profile)


static func loot_of(result: Dictionary, profile: Dictionary) -> Dictionary:
	var out := Economy.loot_gain(profile, int(result.get("orichalcum", 0)), int(result.get("pearls", 0)), true)
	out["rescued"] = int(result.get("rescued", 0))
	return out


## Oricalco que o último chefe derrubado somou à bandeja (o núcleo que cai da tela leva este tanto até ela).
static func boss_orichalcum(sim: Sim, profile: Dictionary) -> int:
	var raw := int(sim.result().get("orichalcum", 0))
	return int(Economy.loot_gain(profile, raw, 0, true)["orichalcum"]) \
			- int(Economy.loot_gain(profile, maxi(0, raw - BOSS_ORICHALCUM), 0, true)["orichalcum"])


## Chave barata do que mexe na bandeja (a bandeja só relê o resultado quando ela muda).
static func loot_key(sim: Sim) -> Vector4i:
	return Vector4i(sim.scoring.medals + sim.bosses_killed * 100003, sim.scoring.pearls, sim.objectives.orichalcum,
			sim.rescued)


## Objetivo da missão cumprido agora (o `match` de Sim.stars, sem exigir a vitória).
static func objective_met(sim: Sim) -> bool:
	var obj: Dictionary = sim.mission.get("objective", {})
	match StringName(String(obj.get("type", ""))):
		&"miniboss_time":
			return sim.miniboss_seconds >= 0.0 and sim.miniboss_seconds <= float(obj.get("seconds", 30.0))
		&"no_bomb":
			return sim.scoring.bombs_used == 0
		&"log":
			return sim.log_found
		&"grazes":
			return sim.scoring.grazes >= int(obj.get("count", 100))
		&"chain":
			return sim.scoring.max_chain >= int(obj.get("count", 40))
		&"secret":
			return sim.secret_found != &""
		&"score":
			return sim.scoring.score >= int(obj.get("count", 100000))
		&"rescue":
			return sim.rescued >= int(obj.get("count", 10))
		&"capsule_combo":
			return sim.max_capsule_combo >= int(obj.get("count", 5))
		&"boss_time":
			return sim.boss_seconds >= 0.0 and sim.boss_seconds <= float(obj.get("seconds", 90.0))
	return false


## Tipos de objetivo que objective_met conhece (o teste confere que toda missão usa um deles).
static func objective_types() -> Array[String]:
	return ["miniboss_time", "no_bomb", "log", "grazes", "chain", "secret", "score", "rescue", "capsule_combo",
			"boss_time"]


## Estado ao vivo das estrelas: aceso agora (a vitória ainda falta, menos na primeira, que só acende no fim).
## A dos marcados acende quando os já surgidos estão todos abatidos (o contador mostra quantos).
static func stars(sim: Sim) -> Array[bool]:
	return [sim.cleared, sim.scoring.hull_lost == 0, sim.scoring.marked_killed >= sim.scoring.marked_total,
			objective_met(sim)]


## As estrelas do resultado a partir do estado ao vivo (igual a Sim.stars: o teste confere).
static func final_stars(sim: Sim) -> Array[bool]:
	var live := stars(sim)
	return [sim.cleared, sim.cleared and live[Star.FLAWLESS], sim.cleared and live[Star.MARKED],
			sim.cleared and live[Star.OBJECTIVE]]


## A missão rende fragmentos de alguma aeronave ao ser vencida (Economy.gives_fragments)?
static func fragments_pending(profile: Dictionary, mission: StringName, ships: Array) -> bool:
	if profile.is_empty():
		return false
	for s: Variant in ships:
		if Economy.gives_fragments(profile, s as Dictionary, mission):
			return true
	return false


## Item que cai na tela por este evento (&"" nenhum): o chefe final de uma missão que rende fragmentos solta o cristal
## (&"fragment"), os outros chefes o núcleo de oricalco (&"core"); a página do diário (&"page") e cada glifo da
## missão secreta (&"glyph").
## `last`: é o último chefe do roteiro (last_boss) ou a saída da fase já começou.
static func drop_for(ev: Dictionary, fragments: bool, last: bool = false) -> StringName:
	match StringName(String(ev.get("type", ""))):
		&"boss_dead":
			return &"fragment" if fragments and (last or bool(ev.get("final", false))) else &"core"
		&"log":
			return &"page"
		&"glyph":
			return &"glyph"
	return &""


## Nenhum chefe (de meio ou final) por vir no roteiro da fase: o que cai agora é o último (o do cristal).
static func last_boss(sim: Sim) -> bool:
	for k: int in range(sim.stage.index, sim.stage.events.size()):
		if String((sim.stage.events[k] as Dictionary).get("op", "")) in ["miniboss", "boss"]:
			return false
	return true


## O Eco de Estilo vai para o resumo da faixa do trecho (em vez de competir com as balas no campo)? Só com os trechos
## da fase (revisão 11 da Sim) abertos e antes de o último fechar; os do fim (chefe final caído) seguem no campo.
static func echo_to_strip(c: Dictionary, sim: Sim, last_closed: bool) -> bool:
	return sim.stage.sections.enabled and sim.stage.sections.index >= 0 and not last_closed \
			and not String(c.get("key", "")) in FINALE_ECHOES
