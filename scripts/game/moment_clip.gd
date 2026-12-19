class_name MomentClip
extends RefCounted
## O clipe do melhor momento (1.45, plano .ai/09 item T): ~4 s do estado da visão em volta do auge (PRE passos
## antes, POST depois), amostrado a cada STEP passos durante a fase pelo MomentRecorder. Só posições e tipos do que
## se vê (nave, inimigos, chefe, balas) e os estouros da janela; nada da Sim, nada que vá para o save.
## O MomentView desenha; o MomentCard (resultado) mostra.

## Um retrato da visão num passo. Os arrays de balas são fatias nativas dos pools (até os tetos do gravador).
class Snap:
	extends RefCounted
	var frame: int = 0
	var scroll: float = 0.0
	var chain: int = 0
	var player := Vector2.ZERO
	var alive: bool = true
	var blink: bool = false
	var bank: float = 0.0
	var thrust: bool = false
	## Ala do co-op (Vector2.INF sem ala).
	var wing := Vector2.INF
	## Chefe (Vector2.INF sem chefe): sprite (índice em MomentClip.sprites), escala e cor.
	var boss := Vector2.INF
	var boss_sprite: int = -1
	var boss_scale: float = 1.0
	var boss_tint := Color.WHITE
	var e_pos := PackedVector2Array()
	## Identidade do inimigo (id da instância) para interpolar entre dois retratos.
	var e_id := PackedInt64Array()
	var e_sprite := PackedInt32Array()
	var e_depth := PackedFloat32Array()
	var e_scale := PackedFloat32Array()
	var e_tint := PackedColorArray()
	var eb_pos := PackedVector2Array()
	var eb_vel := PackedVector2Array()
	var eb_kind := PackedInt32Array()
	var pb_pos := PackedVector2Array()
	var pb_vel := PackedVector2Array()
	var pb_kind := PackedInt32Array()

	## Bytes dos dados (aproximado: os arrays nativos mais um teto fixo pelo objeto).
	func bytes() -> int:
		return 160 + e_pos.size() * (8 + 8 + 4 + 4 + 4 + 16) + (eb_pos.size() + pb_pos.size()) * (8 + 8 + 4)


## Tipo do momento (MomentPicker): &"chain", &"final_blow", &"boss", &"graze", &"wall", &"golden".
var kind: StringName = &""
var score: float = 0.0
## Passo do auge e o valor do feito (corrente; passos da série de raspões).
var peak: int = 0
var value: int = 0
var flags: Dictionary = {}
var snaps: Array[Snap] = []
## Estouros e acertos da janela: {frame, type ("kill", "boss", "hit"), pos, big, points}.
var events: Array[Dictionary] = []
## Sprites dos inimigos e do chefe (Snap.e_sprite e boss_sprite apontam aqui).
var sprites: Array[StringName] = []
var ship_id: StringName = &"falcon"
var livery: int = 1
var cosmetic: String = ""
var backdrop: StringName = &"ocean"
var field := Vector2(270, 450)


func is_empty() -> bool:
	return snaps.is_empty()


func start_frame() -> int:
	return snaps[0].frame if not snaps.is_empty() else peak


func end_frame() -> int:
	return snaps[-1].frame if not snaps.is_empty() else peak


## Duração em passos (do primeiro ao último retrato).
func frames() -> int:
	return end_frame() - start_frame()


## Índice do retrato mais perto do auge.
func peak_index() -> int:
	return index_at(peak)


## Último retrato com frame <= f (0 antes do começo).
func index_at(f: float) -> int:
	var lo := 0
	var hi := snaps.size() - 1
	if hi < 0:
		return -1
	while lo < hi:
		var mid := (lo + hi + 1) / 2
		if float(snaps[mid].frame) <= f:
			lo = mid
		else:
			hi = mid - 1
	return lo


func bytes() -> int:
	var n := 0
	for s: Snap in snaps:
		n += s.bytes()
	return n + events.size() * 64


## Resumo para o resultado (sem os retratos).
func summary() -> Dictionary:
	return {"kind": String(kind), "score": score, "peak": peak, "value": value, "flags": flags.duplicate()}
