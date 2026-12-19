class_name AscentPace
extends RefCounted
## Ritmo visual da subida (.ai/09-plano-sensacao-de-progresso.md, Pilar B2 e B3 e item M), só regras puras:
##   - fronteiras dos trechos: as ops {"op": "section", "index": 1..3} do roteiro em fração da fase (t / length_s,
##     a mesma conta de Sim.progress); sem elas, 20%, 50% e 80%;
##   - rolagem visual: no trecho IV o cenário acelera até SPRINT (SPRINT_REDUCED com "reduzir movimento") e, depois
##     de cada chefe intermediário, desacelera para DRIFT por DRIFT_S ("deriva"); a Sim não muda, só o desenho;
##   - rompimento: só na última missão do capítulo (cXm3, cXm3a, cXm3s), na saída vitoriosa (quando a nave arranca
##     para o topo, com a explosão do chefe final já passada e sem balas na tela), a paleta vai em BREACH_S para
##     a do capítulo seguinte (a da cX+1m1; o capítulo 10 sobe para o Atlântico de volta), com rompimento de
##     superfície na água ou de nuvem no céu;
##   - mistura de paletas para a transição: cores interpoladas e presas ao teto de brilho interpolado.
## Missões curtas (chefe avulso, revanche) e o Abismo Infinito não têm trechos, sprint nem rompimento.

const FALLBACK: Array[float] = [0.2, 0.5, 0.8]
const SPRINT := 1.6
const SPRINT_REDUCED := 1.25
const DRIFT := 0.45
const DRIFT_S := 2.0
## Quanto o multiplicador da rolagem anda por segundo (sem degrau).
const EASE_RATE := 0.5
const BREACH_S := 1.5
## Onde (na mistura já suavizada) o desenho do chão troca: no clarão do começo, que esconde a troca.
const SWAP_AT := 0.05
const MIN_LENGTH_S := 30.0
const FINAL_SURFACE := &"ocean"
const COLOR_KEYS: Array[String] = ["deep", "mid", "shoal", "lit", "foam", "accent"]

static var _target_cache: Dictionary = {}


## A missão tem arco de subida (trechos, sprint e rompimento)? Não no Abismo Infinito nem nas lutas avulsas.
static func has_ascent(mission: Dictionary) -> bool:
	return not bool(mission.get("abyss", false)) and float(mission.get("length_s", 0.0)) >= MIN_LENGTH_S


## Fronteiras dos trechos II, III e IV em fração da fase (crescentes). Ops `section` de índice 1 a 3; índice 0
## (começo) e repetidos são ignorados; sem as três, as de reserva.
static func section_bounds(mission: Dictionary) -> Array[float]:
	var length := float(mission.get("length_s", 0.0))
	var found: Array[float] = [-1.0, -1.0, -1.0]
	for ev: Variant in mission.get("events", []):
		var e := ev as Dictionary
		if e == null or String(e.get("op", "")) != "section" or length <= 0.0:
			continue
		var index := int(e.get("index", 0))
		if index >= 1 and index <= 3 and found[index - 1] < 0.0:
			found[index - 1] = clampf(float(e.get("t", 0.0)) / length, 0.0, 1.0)
	if found.has(-1.0):
		return FALLBACK.duplicate()
	found.sort()
	return found


## Capítulo da última missão do capítulo (cXm3, cXm3a, cXm3s) ou 0.
static func chapter_end(mission_id: String) -> int:
	var re := RegEx.create_from_string("^c(\\d+)m3[as]?$")
	var m := re.search(mission_id)
	return int(m.get_string(1)) if m != null else 0


## Cenário para onde a fase rompe na vitória (o da primeira missão do capítulo seguinte), ou &"" se não rompe.
static func breach_target(mission: Dictionary) -> StringName:
	if not has_ascent(mission):
		return &""
	var chapter := chapter_end(String(mission.get("id", "")))
	if chapter <= 0:
		return &""
	if not _target_cache.has(chapter):
		var next := Sim.load_mission(StringName("c%dm1" % (chapter + 1)))
		_target_cache[chapter] = StringName(String(next.get("backdrop", FINAL_SURFACE))) if not next.is_empty() \
				else FINAL_SURFACE
	return _target_cache[chapter]


## Rompimento de superfície (cenários com água: bolhas) ou de nuvem (céu, espaço, circuito).
static func breach_style(kind: StringName) -> StringName:
	return &"surface" if bool(OceanBackdrop.palette_of(kind).get("bubbles", true)) else &"cloud"


## Multiplicador-alvo da rolagem visual em `p` da fase: deriva depois do chefe intermediário, sprint no trecho IV.
static func target_mult(p: float, bounds: Array[float], drift_left: float, reduce_motion: bool) -> float:
	if drift_left > 0.0:
		return lerpf(1.0, DRIFT, 0.5) if reduce_motion else DRIFT
	if not bounds.is_empty() and p >= bounds[bounds.size() - 1] and p < 1.0:
		return SPRINT_REDUCED if reduce_motion else SPRINT
	return 1.0


## Paleta entre `a` e `b` em `u` (0 a 1): cores interpoladas e presas ao teto de brilho interpolado; o resto
## (padrão do chão, ruínas, partículas, algas) troca em SWAP_AT, ainda debaixo do clarão (sem pulo visível).
static func blend(a: Dictionary, b: Dictionary, u: float) -> Dictionary:
	var t := clampf(u, 0.0, 1.0)
	var out := (a if t < SWAP_AT else b).duplicate()
	var cap := lerpf(OceanBackdrop.luminance(a["lit"]), OceanBackdrop.luminance(b["lit"]), t)
	for key: String in COLOR_KEYS:
		var c := (a[key] as Color).lerp(b[key], t)
		# `lit` é o próprio teto; as outras ficam abaixo dele (accent e foam são luz: não entram no chão).
		out[key] = c if key in ["foam", "accent"] else OceanBackdrop.capped(c, cap)
	return out
