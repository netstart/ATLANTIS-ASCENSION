class_name SimFork
extends RefCounted
## Bifurcação no meio da fase (revisão 15 da Sim; plano .ai/09, item S): em toda m2, no fim do trecho II, a corrente se
## divide em dois portões no cenário e o jogador escolhe o trecho III só pela posição da nave.
##
## - Roteiro (tools/gen_missions.py): o op "fork" {duration, left, right} abre a janela `duration` s antes do trecho
##   III; "left"/"right" dizem que lado leva a que ramo (hoje Calma à esquerda e Funda à direita, mas o replay guarda o
##   op, então trocar depois não muda os antigos). Os ops do trecho III que mudam com o ramo levam "branch": "calm" ou
##   "deep" (ondas, a Muralha extra da Funda e o op "section" do trecho, com o nome de cada ramo); os momentos fixos
##   (chefes, falas, bênçãos, Ocean Shift) não levam e rodam nos dois. Os dois ramos têm a mesma duração: tudo depois
##   do trecho III é igual nos dois.
## - Regra da escolha: no passo do roteiro em que a linha dos portões passa pela nave (abertura + duration), vale a
##   metade do campo em que a nave está: x < meio é a esquerda, x > meio a direita. Exatamente no meio (a nave nasce lá
##   e quem não mexe fica lá) vale o padrão, a Corrente Calma. Co-op: a nave 1 decide; se ela estiver exatamente no
##   meio ou a ala concordar, dá no mesmo; a ala só decide quando a nave 1 está no meio (ala morta não vota). Assim a
##   equipe nunca empata: concordar sempre vale, discordar segue a nave 1.
## - Corrente Funda: pérolas ×DEEP_PEARLS no trecho III (SeaState.on_pearl). Calma: só ondas mais leves.
## - Op com "branch" antes da escolha (roteiro sem op "fork" ou op fora de ordem): decide ali mesmo pela posição.
## Tudo no passo do roteiro (o tempo da fase, parado enquanto um chefe luta): replays e o co-op em rede (passo travado)
## dão o mesmo resultado nas duas máquinas. Revisão ≤ 14: nada liga, os ops "fork" são ignorados e os com "branch"
## rodam só os do lado calmo, sem eventos (o roteiro novo numa partida de regras antigas nunca roda os dois lados).
##
## Estado lido pela visão: open(), branch, side, lean(sim) (o lado que a equipe escolheria agora), left_branch,
## right_branch, seconds_left(sim) e progress(sim).
## Eventos: &"fork_open" {duration, decide_frame, left, right}; &"fork_chosen" {branch, side (-1 esquerda, 1 direita,
## 0 padrão), default, pos}.

const REVISION := 15
const CALM := &"calm"
const DEEP := &"deep"
## Multiplicador das pérolas recolhidas na Corrente Funda (SeaState.on_pearl).
const DEEP_PEARLS := 1.5
## Trecho que o garfo escolhe (índice do SimSections: o III).
const SECTION := 2
## Limites de segurança do op (s).
const MIN_SECONDS := 1.0
const MAX_SECONDS := 10.0
const DEFAULT_SECONDS := 5.0

var enabled: bool = false
## Ramo escolhido (&"" antes da escolha ou sem garfo) e o lado (-1 esquerda, 1 direita, 0 padrão no meio).
var branch: StringName = &""
var side: int = 0
## Ramo de cada lado (do op "fork").
var left_branch: StringName = CALM
var right_branch: StringName = DEEP
## Passos do roteiro (StageScript.frame) da abertura e da passagem da linha (-1 = sem janela).
var start_frame: int = -1
var decide_frame: int = -1
var offered: bool = false


func setup(sim: Sim) -> void:
	enabled = SimRevision.of(sim.loadout) >= REVISION


## Janela aberta (portões à vista, linha ainda não passou)?
func open() -> bool:
	return decide_frame >= 0 and branch == &""


## Segundos até a linha passar (0 sem janela aberta).
func seconds_left(sim: Sim) -> float:
	return maxf(0.0, (decide_frame - sim.stage.frame) / 60.0) if open() else 0.0


## Parte da janela já andada (0 na abertura, 1 na passagem da linha); -1 sem janela aberta.
func progress(sim: Sim) -> float:
	if not open():
		return -1.0
	return clampf((sim.stage.frame - start_frame) / float(maxi(1, decide_frame - start_frame)), 0.0, 1.0)


func on_event(sim: Sim, ev: Dictionary) -> void:
	if not enabled or offered or branch != &"":
		return
	offered = true
	var l := StringName(String(ev.get("left", CALM)))
	var r := StringName(String(ev.get("right", DEEP)))
	if l in [CALM, DEEP] and r in [CALM, DEEP] and l != r:
		left_branch = l
		right_branch = r
	var duration := clampf(float(ev.get("duration", DEFAULT_SECONDS)), MIN_SECONDS, MAX_SECONDS)
	start_frame = sim.stage.frame
	decide_frame = start_frame + roundi(duration * 60.0)
	sim.emit(&"fork_open", {"duration": duration, "decide_frame": decide_frame, "left": String(left_branch),
			"right": String(right_branch)})


## Todo passo do roteiro, antes dos ops do passo: a linha passa no passo dela.
func step(sim: Sim) -> void:
	if enabled and open() and sim.stage.frame >= decide_frame:
		_decide(sim)


## O op roda neste ramo? Ops sem "branch" sempre rodam.
func admits(sim: Sim, ev: Dictionary) -> bool:
	var tag := StringName(String(ev.get("branch", "")))
	if tag == &"":
		return true
	if not enabled:
		return tag == CALM
	if branch == &"":
		_decide(sim)
	return tag == branch


## Lado em que a equipe está agora: -1 esquerda, 1 direita, 0 exatamente no meio (vale o padrão).
func lean(sim: Sim) -> int:
	var lead := vote(sim.player.pos.x, sim.field.x) if sim.player.alive else 0
	if lead != 0 or sim.wing == null or not sim.wing.alive:
		return lead
	return vote(sim.wing.pos.x, sim.field.x)


## Ramo de um lado (0 = o padrão, a Corrente Calma).
func branch_for(p_side: int) -> StringName:
	if p_side < 0:
		return left_branch
	return right_branch if p_side > 0 else CALM


## Pérola recolhida agora vale ×DEEP_PEARLS? (Corrente Funda, dentro do trecho III.)
func deep_now(sim: Sim) -> bool:
	return enabled and branch == DEEP and sim.stage.sections.index == SECTION


## O trecho III do ramo escolhido foi vencido (o SimSections fechou a nota dele)?
func done(sim: Sim) -> bool:
	return enabled and branch != &"" and sim.stage.sections.grades.size() > SECTION


## Partes do hash do estado (SimHash), só com o garfo ligado.
func hash_parts(parts: PackedStringArray) -> void:
	if enabled:
		parts.append("f%d:%d:%s" % [decide_frame, side, branch])


## Voto de uma nave: a metade do campo em que ela está (0 exatamente no meio).
static func vote(x: float, field_w: float) -> int:
	var mid := field_w * 0.5
	if x < mid:
		return -1
	return 1 if x > mid else 0


## O op roda no ramo `chosen`? Para quem lê o roteiro fora da Sim (medidor, rádio, resultado): sem escolha (&""),
## só os sem "branch" e os do lado calmo, como numa partida de revisão antiga.
static func runs(ev: Dictionary, chosen: StringName) -> bool:
	var tag := String(ev.get("branch", ""))
	return tag.is_empty() or tag == String(chosen if chosen != &"" else CALM)


## A missão tem Bifurcação (op "fork" no roteiro)?
static func has_fork(mission: Dictionary) -> bool:
	for ev: Variant in mission.get("events", []):
		if String((ev as Dictionary).get("op", "")) == "fork":
			return true
	return false


func _decide(sim: Sim) -> void:
	side = lean(sim)
	branch = branch_for(side)
	if decide_frame < 0:
		decide_frame = sim.stage.frame
	sim.emit(&"fork_chosen", {"branch": String(branch), "side": side, "default": side == 0, "pos": sim.player.pos})
