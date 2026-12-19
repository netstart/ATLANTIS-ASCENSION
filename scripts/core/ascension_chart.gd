class_name AscensionChart
extends RefCounted
## Carta da Ascensão como régua (plano .ai/09, Pilar A): a fonte única de altura do jogo. O mapa (MapScreen)
## desenha os estratos e os nós com estas constantes; o Profundímetro da partida (HudDepthGauge) converte o
## progresso da fase numa altura da mesma Carta. Regras puras, sem nós nem autoloads.
##
## Coordenadas: y cresce PARA CIMA a partir do fundo do abismo (y = 0). Cada estrato tem STRATUM unidades; o 0 é
## o hadal (capítulo 10) e o 1 a 9 são os capítulos 1 a 9; o 10 (topo, sem nome) é o céu acima do Núcleo.
## A fase vai do y do nó da missão até o y do nó seguinte; o número mostrado é esse y vezes ALTITUDE_PER_UNIT
## (um fator único: nenhum número inventado por capítulo), em "m".

const STRATUM := 760.0
const STRATA := 11
const STRATUM_KEYS: Array[String] = ["map.chapter10", "map.chapter1", "map.chapter2", "map.chapter3", "map.chapter4",
		"map.chapter5", "map.chapter6", "map.chapter7", "map.chapter8", "map.chapter9", ""]
## Metros de altura por unidade da Carta (o mesmo para o mapa todo).
const ALTITUDE_PER_UNIT := 1.0
## Passo da fase quando o nó não tem seguinte na subida (o último de uma linha, as secretas): o vão típico entre
## dois nós da Carta.
const DEFAULT_STEP := 230.0


## Faixa da fase na Carta: Vector2(y do nó, y do fim da fase). Vazia (ZERO) para missões fora da Carta (Diário,
## Sobrevivência, Boss Rush, Abismo...). Com duas rotas à frente (superfície e abismo), vale a da superfície (a
## primeira na ordem da Carta): as duas ficam a ~20 unidades, a diferença nem aparece no número. O nó-ponte
## (c9m3 → c10m1, "bridge") não conta como seguinte: a fase termina um passo acima, no sentido da linha. O
## capítulo 10 desce (640 → 420 → 200), e o fim da 10-3 segue descendo, sem passar do fundo (y = 0).
static func span(mission_id: StringName) -> Vector2:
	var node := Economy.node(mission_id)
	if node.is_empty():
		return Vector2.ZERO
	var from := float(node["y"])
	for n: Dictionary in Economy.CAMPAIGN:
		if mission_id in (n["after"] as Array) and not bool(n.get("bridge", false)):
			return Vector2(from, float(n["y"]))
	var step := DEFAULT_STEP
	var after: Array = node["after"]
	if not after.is_empty():
		var prev := Economy.node(StringName(String(after[0])))
		if not prev.is_empty() and not bool(node.get("bridge", false)):
			step = from - float(prev["y"])
	return Vector2(from, maxf(0.0, from + step))


## y da Carta com a fase em `progress` (0 a 1) da missão; -1 fora da Carta.
static func y_at(mission_id: StringName, progress: float) -> float:
	var s := span(mission_id)
	if s == Vector2.ZERO:
		return -1.0
	return lerpf(s.x, s.y, clampf(progress, 0.0, 1.0))


## Altura em metros (inteira) de um y da Carta.
static func altitude(y: float) -> int:
	return roundi(y * ALTITUDE_PER_UNIT)


## Estrato (0 = hadal, 1 a 9 = capítulos, 10 = topo) de um y da Carta.
static func stratum(y: float) -> int:
	return clampi(floori(y / STRATUM), 0, STRATA - 1)


## Chave do nome do estrato ("map.chapterN"); vazia no topo sem nome.
static func stratum_key(y: float) -> String:
	return STRATUM_KEYS[stratum(y)]


## Só o nome do lugar de um "Capítulo 4 · Vulcões" já traduzido ("Vulcões"; ja e zh usam "・").
static func short_name(title: String) -> String:
	for sep: String in [" · ", "・"]:
		var at := title.rfind(sep)
		if at >= 0:
			return title.substr(at + sep.length()).strip_edges()
	return title
