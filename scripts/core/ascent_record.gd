class_name AscentRecord
extends RefCounted
## Fantasma "Quase lá" do Profundímetro (plano .ai/09, Pilar A): por missão e por modo (chave de
## Replay.key_for: "c3m2", "second_tide_c3m2"...), o melhor progresso da fase e o da última derrota, no perfil
## em "ascent" = {chave: {"best": 0..1, "last_death": 0..1 ou -1}}. Regras puras sobre o perfil, sem autoloads.
## Quem decide se a partida grava é o App (nunca em replay, bot nem na convidada do coop em rede).

## Progresso abaixo disto não vira traço (a nave mal saiu do lugar).
const MIN_MARK := 0.02


## A missão tem subida para medir? Precisa de duração e de ondas: o Abismo Infinito não tem fim (o recorde dele é a
## profundidade) e as lutas de um chefe só (Boss Rush, revanche) são uma porta, não um caminho.
static func tracks(mission: Dictionary) -> bool:
	if bool(mission.get("abyss", false)) or float(mission.get("length_s", 0.0)) <= 0.0:
		return false
	for ev: Variant in mission.get("events", []):
		if String((ev as Dictionary).get("op", "")) == "wave":
			return true
	return false


## Chave da missão no modo ("" e "practice" são a campanha).
static func key(mission_id: String, mode: String) -> String:
	return Replay.key_for(mission_id, mode)


## {"best", "last_death"} da chave (-1 = ainda sem traço).
static func read(profile: Dictionary, k: String) -> Dictionary:
	var row: Dictionary = (profile.get("ascent", {}) as Dictionary).get(k, {})
	return {"best": float(row.get("best", -1.0)), "last_death": float(row.get("last_death", -1.0))}


## Fim de uma tentativa: vencer põe o melhor em 1 e apaga o traço da derrota (a última tentativa não morreu);
## perder grava onde caiu e sobe o melhor se passou dele.
static func record(profile: Dictionary, k: String, progress: float, cleared: bool) -> void:
	if k.is_empty():
		return
	if not profile.has("ascent"):
		profile["ascent"] = {}
	var p := 1.0 if cleared else clampf(progress, 0.0, 1.0)
	var row := read(profile, k)
	row["best"] = maxf(float(row["best"]), p)
	row["last_death"] = -1.0 if cleared else (p if p >= MIN_MARK else -1.0)
	profile["ascent"][k] = row
