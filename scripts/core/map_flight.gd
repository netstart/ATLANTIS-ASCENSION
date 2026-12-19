class_name MapFlight
extends RefCounted
## "O mapa anda" (1.43, plano .ai/09 Pilar G2): regras puras do voo da Carta, sobre o perfil do save. Na volta
## para a Carta, os nós abertos que o jogador ainda não viu abrir (perfil "seen.nodes") ganham a cena: a câmera
## enquadra o nó vencido, a nave voa dele até o nó novo com rastro e o nó novo acende. Uma vez por nó: o plano
## marca todos como vistos assim que é feito (pular ou sair no meio não repete).
##
## Escolhas:
##   - vários nós novos de uma vez (vitórias pela aba Campanha sem abrir a Carta): voa só até o mais novo (o de
##     Economy.next_mission, senão o mais alto) e os outros ficam vistos em silêncio;
##   - dois nós novos do mesmo vencido (as rotas Superfície e Abismo depois da cX-m2): voa até o primeiro na
##     ordem da Carta (a Superfície) e acende os dois;
##   - nó sem antecessor vencido (a 1-1 no perfil novo, as secretas abertas por glifos) e a ponte 9-3 → 10-1 (6.800
##     unidades abaixo, sem rota desenhada): sem voo, só acende.

## Duração do voo pelo tamanho do salto: FLY_MIN_S no salto curto (até SHORT_HOP unidades da Carta: os saltos dentro
## de um capítulo medem de 227 a 247) até FLY_MAX_S no longo (LONG_HOP, a troca de capítulo 3-3 Abismo → 4-1), em linha
## reta entre os dois; a nave acelera e freia (suave nas pontas) no MapScreen. O x do nó conta na largura do campo
## (FIELD_W), o mesmo jeito que o mapa abre a rota na tela. Depois, a pausa da câmera no nó vencido e o acender.
const FLY_MIN_S := 0.9
const FLY_MAX_S := 2.0
const SHORT_HOP := 250.0
const LONG_HOP := 330.0
const FIELD_W := 270.0
const HOLD_S := 0.45
const LIGHT_S := 1.0


## Nós da Carta abertos e ainda não vistos, na ordem da Carta.
static func pending(profile: Dictionary) -> Array[StringName]:
	var seen: Array = seen_list(profile)
	var out: Array[StringName] = []
	for n: Dictionary in Economy.CAMPAIGN:
		if not seen.has(String(n["id"])) and Economy.mission_unlocked(profile, n["id"]):
			out.append(StringName(n["id"]))
	return out


## Todos os nós abertos agora (a migração do save marca estes como vistos: quem já jogava não vê voos antigos).
static func open_nodes(profile: Dictionary) -> Array:
	var out: Array = []
	for n: Dictionary in Economy.CAMPAIGN:
		if Economy.mission_unlocked(profile, n["id"]):
			out.append(String(n["id"]))
	return out


## Lista "seen.nodes" do perfil (criada se faltar).
static func seen_list(profile: Dictionary) -> Array:
	if not profile.has("seen"):
		profile["seen"] = {}
	var seen: Dictionary = profile["seen"]
	if not seen.has("nodes"):
		seen["nodes"] = []
	return seen["nodes"]


## Marca os nós como vistos (sem repetir).
static func mark_seen(profile: Dictionary, ids: Array[StringName]) -> void:
	var seen := seen_list(profile)
	for id: StringName in ids:
		if not seen.has(String(id)):
			seen.append(String(id))


## Tamanho do salto entre dois nós (unidades da Carta, com o x na largura do campo).
static func hop(from: StringName, to: StringName) -> float:
	var a := Economy.node(from)
	var b := Economy.node(to)
	if a.is_empty() or b.is_empty():
		return 0.0
	return Vector2((float(b["x"]) - float(a["x"])) * FIELD_W, float(b["y"]) - float(a["y"])).length()


## Segundos de voo entre dois nós: de FLY_MIN_S (salto curto) a FLY_MAX_S (salto longo).
static func fly_seconds(from: StringName, to: StringName) -> float:
	return lerpf(FLY_MIN_S, FLY_MAX_S, clampf(inverse_lerp(SHORT_HOP, LONG_HOP, hop(from, to)), 0.0, 1.0))


## Plano da cena para os nós `news` (de pending): {"to": nó que acende e recebe a nave, "from": nó vencido de onde
## a nave sai (&"" = sem voo), "seconds": duração do voo (fly_seconds), "light": nós que acendem}. Vazio sem nada
## novo. `last` é a última missão jogada (App.last_result), que desempata o nó de partida quando há dois vencidos (as
## rotas antes da cX+1-1).
static func plan(profile: Dictionary, news: Array[StringName], last: StringName = &"") -> Dictionary:
	if news.is_empty():
		return {}
	var to := news[news.size() - 1]
	var best := -INF
	var next := Economy.next_mission(profile)
	for id: StringName in news:
		var n := Economy.node(id)
		if id == next:
			to = id
			break
		if n["kind"] != &"secret" and float(n["y"]) > best:
			best = float(n["y"])
			to = id
	var node := Economy.node(to)
	var from := &""
	if not bool(node.get("bridge", false)) and node["kind"] != &"secret":
		for prev: Variant in node["after"]:
			if Economy.cleared(profile, StringName(prev)) and (from == &"" or StringName(prev) == last):
				from = StringName(prev)
	var light: Array[StringName] = [to]
	if from != &"":
		for id: StringName in news:
			if id != to and (Economy.node(id)["after"] as Array).has(from):
				light.append(id)
	var seconds := fly_seconds(from, to) if from != &"" else 0.0
	return {"to": to, "from": from, "seconds": seconds, "light": light}
