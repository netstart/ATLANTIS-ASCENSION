class_name SeaState
extends RefCounted
## O Mar (1.42; .ai/09-plano-sensacao-de-progresso.md, item L; revisão 13 da Sim): o `rank` escondido vira cinco
## estados à vista, Calmo → Agitado → Revolto → Tempestade → Fúria, e cada degrau multiplica as pérolas recolhidas
## (×1, ×1,1, ×1,2, ×1,3, ×1,5). O rank só punia; com a recompensa ele vira risco escolhido.
##
## Limiares medidos com o bot (80 partidas, todas as missões, sementes 7 e 11, dificuldade normal): o rank começa em
## 0,3 e sobe devagar (0,002/s) até a arma chegar ao nível 3; daí sobe 0,02/s e encosta no teto (1,0) em ~30 s. Cada
## dano tira 0,25 e cada Maré Alta soma 0,1. O bot passou 41% do tempo de 0,3 a 0,5, 17% de 0,5 ao teto e 41% no
## teto; por isso o teto sozinho não basta para a Fúria (seria metade da partida de quem não apanha):
##   - Calmo       rank < 0,5 (o começo da fase e a dificuldade Brisa, que não tem rank);
##   - Agitado     0,5 ≤ rank < 0,75 (~12 s depois do nível 3);
##   - Revolto     0,75 ≤ rank < teto (um dano no teto cai aqui);
##   - Tempestade  rank no teto (≥ 0,999);
##   - Fúria       90 s seguidos no teto, sem nenhum dano (o bot, que quase não apanha, chegou em 41 de 80
##                 partidas e passou 9% do tempo nela; quem leva um tiro a cada minuto nunca chega).
## Os estados não mexem na dificuldade: as balas seguem o rank como antes (SimCurve). Determinístico: pérolas em
## quartos inteiros, sem arredondamento de ponto flutuante. Revisão ≤ 12: sempre Calmo, sem eventos, pérolas cruas.
## Evento na troca: sea_state {state, prev, pos}.

const CALM := 0
const CHOPPY := 1
const ROUGH := 2
const STORM := 3
const FURY := 4
const SINCE_REV := 13
## Rank mínimo de Agitado, Revolto e Tempestade (o último é o teto, com folga para o clampf).
const RISE: Array[float] = [0.5, 0.75, 0.999]
## Passos seguidos no teto até a Fúria (90 s).
const FURY_FRAMES := 90 * 60
## Décimos de pérola por pérola recolhida em cada estado: ×1, ×1,1, ×1,2, ×1,3, ×1,5 (a Fúria com o salto à vista).
## Medido com o bot: a carteira sobe ×1,2 na média (com ×1,25 a ×2 subia ×1,47: inflação demais na moeda premium).
const TENTHS: Array[int] = [10, 11, 12, 13, 15]
const IDS: Array[StringName] = [&"calm", &"choppy", &"rough", &"storm", &"fury"]

## Regras do Mar ligadas (revisão da carga ≥ 13).
var enabled: bool = false
var state: int = CALM
## Maior estado alcançado na missão (resultado e o HUD só anuncia degrau novo).
var peak: int = CALM
## Passos seguidos com o rank no teto (zera com o dano, que tira 0,25 do rank).
var at_max: int = 0
## Pérolas recolhidas em décimos, já com o multiplicador do estado em que cada uma foi pega.
var tenths: int = 0


func setup(sim: Sim) -> void:
	enabled = SimRevision.of(sim.loadout) >= SINCE_REV


## Estado pelo rank e pelos passos seguidos no teto (puro; os testes usam direto).
static func state_for(rank: float, frames_at_max: int) -> int:
	if rank >= RISE[2]:
		return FURY if frames_at_max >= FURY_FRAMES else STORM
	if rank >= RISE[1]:
		return ROUGH
	return CHOPPY if rank >= RISE[0] else CALM


## Multiplicador das pérolas num estado.
static func mult(s: int) -> float:
	return TENTHS[clampi(s, CALM, FURY)] / 10.0


## Depois da atualização do rank no fim do passo (Sim.step): conta o teto e emite a troca de estado.
func step(sim: Sim) -> void:
	if not enabled:
		return
	at_max = at_max + 1 if sim.rank >= RISE[2] else 0
	var next := state_for(sim.rank, at_max)
	if next != state:
		sim.emit(&"sea_state", {"state": next, "prev": state, "pos": sim.player.pos})
		state = next
		peak = maxi(peak, next)


## Uma pérola recolhida (Sim.collect): vale os décimos do estado de agora. `deep`: dentro da Corrente Funda (revisão
## 15, SimFork.deep_now), ×1,5 por cima do estado, arredondado para baixo (décimos inteiros: 15, 16, 18, 19 e 22).
func on_pearl(deep: bool = false) -> void:
	tenths += floori(TENTHS[state] * SimFork.DEEP_PEARLS) if deep else TENTHS[state]


## Pérolas da recompensa (Sim.result, "pearls"): os décimos arredondados para baixo; antes da revisão 13, as cruas.
func pearls(raw: int) -> int:
	return floori(tenths / 10.0) if enabled else raw


## Partes do hash da Sim (SimHash), só na revisão 13 ou mais (os hashes antigos não mudam).
func hash_parts(parts: PackedStringArray) -> void:
	if enabled:
		parts.append("m%d:%d:%d" % [state, at_max, tenths])
