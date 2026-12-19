class_name MomentPicker
extends RefCounted
## Melhor momento da partida (1.45, plano .ai/09 item T): a regra que escolhe, entre os feitos da partida, qual
## vira o clipe do resultado. Pura: lê só eventos da Sim (com o "frame" de cada um) e a corrente de cada passo,
## sem nós e sem autoloads; não muda a partida, o hash nem o replay.
##
## Cada candidato é {kind, score, peak, value, flags}. `peak` é o passo do auge (o clipe vai de PRE antes a POST
## depois). A nota compara feitos de natureza diferente numa escala só, em que 100 é "um feito grande":
## - golpe final no chefe final: 100, +40 sem dano na partida, +25 por um fio (1 segmento de casco);
## - chefe de ato ou intermediário derrubado: 60;
## - corrente: 2,5 por abate na corrente (x16 = 40, x40 = 100, x64 = 160); só a partir de CHAIN_MIN;
## - raspão em série (raspões com intervalo de até GRAZE_GAP passos): 32 por segundo de série (3,2 s ≈ 100); só a
##   partir de GRAZE_MIN_FRAMES e GRAZE_MIN_COUNT;
## - eventos simples (SIMPLE): muralha perfeita 85, Corrente Dourada perfeita 105. O auge da Corrente Dourada é o
##   último peixe acertado (o "golden_end" chega depois do cardume sumir: um auge nele mostraria a água vazia).
## Abaixo de MIN_SCORE nada é notável (sem clipe). No empate fica o mais antigo (só uma nota maior troca).
## Tipos de evento desconhecidos são ignorados (a Sim pode ganhar eventos novos sem quebrar a regra).

const MIN_SCORE := 40.0
const FINAL_BLOW := 100.0
const FLAWLESS_BONUS := 40.0
const CLOSE_CALL_BONUS := 25.0
const BOSS_BLOW := 60.0
const CHAIN_MIN := 16
const PER_CHAIN := 2.5
const GRAZE_GAP := 40
const GRAZE_MIN_FRAMES := 90
const GRAZE_MIN_COUNT := 10
const PER_GRAZE_SECOND := 32.0
## Eventos que valem um momento por si: tipo -> {kind, score, need (campo que precisa ser verdadeiro, ou vazio),
## anchor (o auge é o último evento desse tipo antes deste, quando houver; vazio = o próprio evento)}.
const SIMPLE := {
	&"wall_clear": {"kind": &"wall", "score": 85.0, "need": "perfect", "anchor": &""},
	&"golden_end": {"kind": &"golden", "score": 105.0, "need": "perfect", "anchor": &"golden_hit"},
}

var _chain_best: int = 0
var _graze_first: int = -1
var _graze_last: int = -1
var _graze_count: int = 0
## Último passo de cada tipo de evento que serve de âncora (SIMPLE.anchor).
var _anchors: Dictionary = {}


## Um evento da Sim. `hull_lost` e `hull`: o casco perdido na partida e o casco agora (golpe final sem dano ou por um
## fio). Devolve o candidato ou {} quando o evento não é um feito.
func observe(ev: Dictionary, hull_lost: int = 1, hull: int = 2) -> Dictionary:
	var type := StringName(String(ev.get("type", "")))
	var frame := int(ev.get("frame", 0))
	match type:
		&"boss_dead":
			if not bool(ev.get("final", false)):
				return _candidate(&"boss", BOSS_BLOW, frame, 0, {})
			var flags := {"flawless": hull_lost == 0, "close_call": hull_lost > 0 and hull == 1}
			var score := FINAL_BLOW + (FLAWLESS_BONUS if flags["flawless"] else 0.0) \
					+ (CLOSE_CALL_BONUS if flags["close_call"] else 0.0)
			return _candidate(&"final_blow", score, frame, 0, flags)
		&"graze":
			if _graze_last < 0 or frame - _graze_last > GRAZE_GAP:
				_graze_first = frame
				_graze_count = 0
			_graze_last = frame
			_graze_count += 1
			var span := _graze_last - _graze_first
			if span >= GRAZE_MIN_FRAMES and _graze_count >= GRAZE_MIN_COUNT:
				return _candidate(&"graze", span / 60.0 * PER_GRAZE_SECOND, frame, span, {"count": _graze_count})
		&"player_hit":
			_graze_last = -1
			_graze_count = 0
	if type == &"golden_hit":
		_anchors[type] = frame
	if SIMPLE.has(type):
		var rule: Dictionary = SIMPLE[type]
		var need := String(rule["need"])
		var anchor: StringName = rule["anchor"]
		var peak := int(_anchors.get(anchor, frame)) if anchor != &"" else frame
		_anchors.erase(anchor)
		if need.is_empty() or bool(ev.get(need, false)):
			return _candidate(rule["kind"], float(rule["score"]), peak, 0, {})
	return {}


## A corrente depois de um passo. Cada novo recorde da partida a partir de CHAIN_MIN é um candidato com o auge
## nesse passo (a maior corrente fica com o último abate que a fez crescer).
func chain(frame: int, value: int) -> Dictionary:
	if value <= _chain_best:
		return {}
	_chain_best = value
	if value < CHAIN_MIN:
		return {}
	return _candidate(&"chain", value * PER_CHAIN, frame, value, {})


## O candidato `a` é melhor que `b` (b vazio perde para qualquer um; empate fica com b, o mais antigo).
static func better(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty():
		return false
	return b.is_empty() or float(a["score"]) > float(b["score"])


## Escolhe o melhor de uma lista de candidatos (na ordem em que aconteceram).
static func best_of(candidates: Array) -> Dictionary:
	var out := {}
	for c: Dictionary in candidates:
		if better(c, out):
			out = c
	return out


## Fluxo sintético inteiro (testes): eventos com "frame" e, opcionalmente, {"type": "chain", "value": n}.
static func pick(events: Array, hull_lost: int = 1, hull: int = 2) -> Dictionary:
	var picker := MomentPicker.new()
	var found: Array = []
	for ev: Dictionary in events:
		var c := picker.chain(int(ev.get("frame", 0)), int(ev.get("value", 0))) if String(ev.get("type", "")) == "chain" \
				else picker.observe(ev, hull_lost, hull)
		if not c.is_empty():
			found.append(c)
	return best_of(found)


func _candidate(kind: StringName, score: float, peak: int, value: int, flags: Dictionary) -> Dictionary:
	if score < MIN_SCORE:
		return {}
	return {"kind": kind, "score": score, "peak": peak, "value": value, "flags": flags}
