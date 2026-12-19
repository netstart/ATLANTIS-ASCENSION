class_name ForkRecord
extends RefCounted
## Lados da Bifurcação já feitos (1.45, plano .ai/09 item S; SimFork): no perfil, em "forks" = {id da m2:
## ["calm", "deep"]}, na ordem em que cada lado foi feito. Um lado conta como feito quando o trecho III dele é vencido
## (Sim.result "fork_done"), com ou sem a vitória da missão: quem viu o outro lado e caiu no trecho IV já sabe o que
## tem lá. A Carta (MapScreen) mostra os dois lados de cada m2. Regras puras sobre o perfil, sem autoloads; quem decide
## se a partida grava é o App (nunca em replay, bot nem na convidada do coop em rede), como o AscentRecord.

const BRANCHES: Array[StringName] = [SimFork.CALM, SimFork.DEEP]

static var _m2_pattern := RegEx.create_from_string("^c\\d+m2$")


## A missão tem Bifurcação? Toda m2 da campanha (c1m2 a c10m2; tools/gen_missions.py FORK_MISSIONS). Pela regra do
## id, sem abrir o roteiro (a Carta pergunta por todos os nós a cada vez que abre); os testes conferem que bate com o
## op "fork" dos roteiros (SimFork.has_fork).
static func forked(mission_id: String) -> bool:
	return _m2_pattern.search(mission_id) != null


## Lados feitos de uma missão (só os conhecidos, sem repetir, na ordem em que foram feitos).
static func sides(profile: Dictionary, mission_id: String) -> Array[StringName]:
	var out: Array[StringName] = []
	var forks: Variant = profile.get("forks", {})
	if typeof(forks) != TYPE_DICTIONARY:
		return out
	var row: Variant = (forks as Dictionary).get(mission_id, [])
	if typeof(row) != TYPE_ARRAY:
		return out
	for b: Variant in row:
		var branch := StringName(str(b))
		if branch in BRANCHES and not branch in out:
			out.append(branch)
	return out


## Fim de uma tentativa (Sim.result): grava o lado se o trecho III dele foi vencido. Devolve true se o lado é novo.
static func record(profile: Dictionary, result: Dictionary) -> bool:
	var branch := StringName(String(result.get("fork", "")))
	var mission_id := String(result.get("mission", ""))
	if not bool(result.get("fork_done", false)) or not branch in BRANCHES or mission_id.is_empty():
		return false
	var row := sides(profile, mission_id)
	if branch in row:
		return false
	row.append(branch)
	if typeof(profile.get("forks")) != TYPE_DICTIONARY:
		profile["forks"] = {}
	var stored: Array = []
	for b: StringName in row:
		stored.append(String(b))
	profile["forks"][mission_id] = stored
	return true


## "forks" de um save qualquer (migração): só dicionário de listas de lados conhecidos; o resto some.
static func clean(forks: Variant) -> Dictionary:
	var out := {}
	if typeof(forks) != TYPE_DICTIONARY:
		return out
	for id: Variant in forks:
		var row := sides({"forks": forks}, String(id))
		if not row.is_empty():
			var stored: Array = []
			for b: StringName in row:
				stored.append(String(b))
			out[String(id)] = stored
	return out
