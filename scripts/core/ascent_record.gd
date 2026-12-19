class_name AscentRecord
extends RefCounted
## Fantasma "Quase lá" do Profundímetro (plano .ai/09, Pilar A): por missão e por modo (chave de
## Replay.key_for: "c3m2", "second_tide_c3m2"...), o melhor progresso da fase e o da última derrota, no perfil
## em "ascent" = {chave: {"best": 0..1, "last_death": 0..1 ou -1}}. Regras puras sobre o perfil, sem autoloads.
## Quem decide se a partida grava é o App (nunca em replay, bot nem na convidada do coop em rede).
## Parciais (1.40, item H do plano): o placar em cada fronteira de trecho, "splits" = [4 números, -1 = sem], da
## tentativa de referência. Sem Fantasma, o HUD compara o trecho com elas.

## Progresso abaixo disto não vira traço (a nave mal saiu do lugar).
const MIN_MARK := 0.02
## Trechos por missão (Pilar C): quatro parciais.
const SECTIONS := 4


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
	# As parciais (record_splits) moram na mesma linha: ficam.
	var stored: Dictionary = (profile["ascent"] as Dictionary).get(k, {})
	if stored.has("splits"):
		row["splits"] = stored["splits"]
	profile["ascent"][k] = row


## Parciais guardadas da chave: SECTIONS placares (-1 = trecho ainda sem parcial).
static func splits(profile: Dictionary, k: String) -> Array[int]:
	return row_splits((profile.get("ascent", {}) as Dictionary).get(k, {}))


## Parciais de uma linha do perfil (ou da memória que os testes e capturas passam ao Game).
static func row_splits(row: Dictionary) -> Array[int]:
	var out: Array[int] = []
	var saved: Array = row.get("splits", []) if typeof(row.get("splits")) == TYPE_ARRAY else []
	for i: int in range(SECTIONS):
		out.append(int(saved[i]) if i < saved.size() else -1)
	return out


## Fim de uma tentativa: as parciais dela (`run`, -1 onde não chegou) viram a referência se ela foi mais longe
## (mais trechos fechados) ou, com os mesmos trechos, se fechou o último deles com mais pontos. Assim a régua é
## sempre uma tentativa inteira, como o recorde pessoal de um cronômetro de speedrun.
static func record_splits(profile: Dictionary, k: String, run: Array[int]) -> bool:
	if k.is_empty():
		return false
	var reached := _reached(run)
	if reached == 0:
		return false
	var old := splits(profile, k)
	var old_reached := _reached(old)
	if reached < old_reached or (reached == old_reached and run[reached - 1] <= old[old_reached - 1]):
		return false
	if not profile.has("ascent"):
		profile["ascent"] = {}
	var row: Dictionary = (profile["ascent"] as Dictionary).get(k, {})
	var saved: Array = []
	for i: int in range(SECTIONS):
		saved.append(run[i] if i < run.size() else -1)
	row["splits"] = saved
	profile["ascent"][k] = row
	return true


## Trechos fechados em seguida desde o primeiro.
static func _reached(run: Array[int]) -> int:
	var n := 0
	while n < mini(run.size(), SECTIONS) and run[n] >= 0:
		n += 1
	return n


## Diferença do placar para a referência no trecho (null quando não há com quem comparar).
static func split_delta(score: int, reference: int) -> Variant:
	return null if reference < 0 else score - reference
