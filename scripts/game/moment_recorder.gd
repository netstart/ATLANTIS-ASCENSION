class_name MomentRecorder
extends RefCounted
## Gravador do melhor momento (1.45, plano .ai/09 item T; opção A do plano): durante a fase guarda num anel os
## últimos RING passos do *estado da visão* (MomentClip.Snap, um retrato a cada STEP passos) e, quando um feito
## (MomentPicker) passa do melhor da partida, copia a janela PRE antes do auge a POST depois para o clipe.
##
## Por que não rebobinar o replay (opção B): medido no PC sem desenho, a Sim gasta 0,13 a 0,22 ms por passo; chegar ao
## fim de uma fase de 5 min (18.000 passos) levaria 2,3 a 3,9 s no PC e ~10 a 16 s num Android 4x mais lento, longe
## do teto de 1,5 s. O anel custa só fatias nativas dos pools por retrato e cabe no teto de memória (MAX_BYTES).
##
## Só lê a Sim (posições, tipos, corrente e eventos): não muda a partida, o hash nem o replay. O Game chama
## `sample` depois de cada passo (o turbo dá vários por quadro; a pausa e o hitstop, nenhum), `on_event` com cada
## evento (o auge é o "frame" do evento, não o passo de agora) e `finish` no fim.

## Um retrato a cada STEP passos (30 por segundo); o MomentView interpola e extrapola as balas pela velocidade.
const STEP := 2
## Janela do clipe em volta do auge: 2,5 s antes e 1,5 s depois.
const PRE := 150
const POST := 90
## Anel: a janela inteira mais a folga dos eventos que chegam alguns passos depois (lidos no quadro, não no passo).
const RING := 300
## Teto de balas por retrato (as primeiras do pool: o desenho do clipe é uma lembrança, não a Sim).
const MAX_ENEMY_BULLETS := 768
const MAX_PLAYER_BULLETS := 192
const MAX_ENEMIES := 96
## Teto de memória do anel mais o clipe guardado (8 MB; o pior caso com os tetos acima fica abaixo de 5 MB).
const MAX_BYTES := 8 * 1024 * 1024
const GOLD_TINT := Color(1.0, 0.86, 0.4)

var enabled: bool = true
var picker := MomentPicker.new()
var best: MomentClip
var _ring: Array[MomentClip.Snap] = []
var _head: int = 0
var _events: Array[Dictionary] = []
var _pending: Dictionary = {}
var _best_info: Dictionary = {}
var _sprites: Array[StringName] = []
var _sprite_index: Dictionary = {}
var _meta: Dictionary = {}
var _finished: bool = false


## Liga o gravador a uma partida (a nave, a pintura e o cenário vão para o clipe).
func setup(sim: Sim) -> void:
	_ring.clear()
	_ring.resize(RING / STEP)
	_head = 0
	_events.clear()
	_pending = {}
	_best_info = {}
	best = null
	_finished = false
	picker = MomentPicker.new()
	_meta = {"ship": StringName(String(sim.player.ship.get("id", "falcon"))),
			"livery": clampi(int(sim.loadout.get("ship_level", 1)), 1, 10),
			"cosmetic": String(sim.loadout.get("cosmetic", "")),
			"backdrop": StringName(String(sim.mission.get("backdrop", "ocean"))), "field": sim.player.field}


## Depois de cada passo da Sim.
func sample(sim: Sim) -> void:
	if not enabled or _finished:
		return
	_offer(picker.chain(sim.frame, sim.scoring.chain))
	if sim.frame % STEP == 0:
		_ring[_head] = snap(sim)
		_head = (_head + 1) % _ring.size()
	if not _pending.is_empty() and sim.frame >= int(_pending["peak"]) + POST:
		_commit()
	if not _events.is_empty() and sim.frame - int(_events[0]["frame"]) > RING:
		_prune(sim.frame - RING)


## Cada evento da Sim (lido no quadro, depois dos passos).
func on_event(ev: Dictionary, sim: Sim) -> void:
	if not enabled or _finished:
		return
	_offer(picker.observe(ev, sim.scoring.hull_lost, sim.player.hull))
	# Eventos sem "frame" (os testes injetam alguns) contam no passo atual.
	var frame := int(ev.get("frame", sim.frame))
	match StringName(String(ev.get("type", ""))):
		&"kill", &"golden_hit":
			_events.append({"frame": frame, "type": "kill", "pos": ev.get("pos", Vector2.ZERO),
					"big": bool(ev.get("big", false)), "points": int(ev.get("points", 0))})
		&"boss_dead":
			_events.append({"frame": frame, "type": "boss", "pos": ev.get("pos", Vector2.ZERO), "big": true,
					"points": 0})
		&"player_hit":
			_events.append({"frame": frame, "type": "hit", "pos": ev.get("pos", Vector2.ZERO), "big": false,
					"points": 0})


## Fim da partida (vitória, derrota ou saída): o feito pendente fecha com o que houver depois do auge.
func finish() -> MomentClip:
	if not _finished:
		if not _pending.is_empty():
			_commit()
		_finished = true
		_ring.clear()
		_events.clear()
	return best


## Bytes do anel e do clipe (os retratos do clipe que ainda estão no anel contam uma vez).
func bytes() -> int:
	var seen := {}
	var n := 0
	for s: MomentClip.Snap in _ring:
		if s != null:
			seen[s.get_instance_id()] = true
			n += s.bytes()
	if best != null:
		for s: MomentClip.Snap in best.snaps:
			if not seen.has(s.get_instance_id()):
				n += s.bytes()
		n += best.events.size() * 64
	return n


## Retrato da visão agora.
func snap(sim: Sim) -> MomentClip.Snap:
	var s := MomentClip.Snap.new()
	s.frame = sim.frame
	s.scroll = sim.scroll
	s.chain = sim.scoring.chain
	var pl := sim.player
	s.player = pl.pos
	s.alive = pl.alive
	s.blink = pl.invuln > 0
	s.bank = pl.last_move.x
	s.thrust = pl.last_move.y < -0.3
	if sim.wing != null and sim.wing.alive:
		s.wing = sim.wing.pos
	var b := sim.boss
	if b != null:
		s.boss = b.pos
		s.boss_sprite = _sprite(StringName(String(b.def.get("sprite", ""))))
		s.boss_scale = float(b.def.get("scale", 1.0))
		s.boss_tint = Color(String(b.def.get("tint", "#ffffff")))
	var n := mini(sim.enemies.size(), MAX_ENEMIES)
	s.e_pos.resize(n)
	s.e_id.resize(n)
	s.e_sprite.resize(n)
	s.e_depth.resize(n)
	s.e_scale.resize(n)
	s.e_tint.resize(n)
	for i: int in range(n):
		var e: SimEnemy = sim.enemies[i]
		s.e_pos[i] = e.pos
		s.e_id[i] = e.get_instance_id()
		s.e_sprite[i] = _sprite(e.sprite)
		s.e_depth[i] = e.depth
		s.e_scale[i] = float(e.def.get("scale", 1.0))
		s.e_tint[i] = GOLD_TINT if e.golden else Color(String(e.def.get("tint", "#ffffff")))
	var eb := sim.enemy_bullets
	var ne := mini(eb.count, MAX_ENEMY_BULLETS)
	s.eb_pos = eb.pos.slice(0, ne)
	s.eb_vel = eb.vel.slice(0, ne)
	s.eb_kind = eb.kind.slice(0, ne)
	var pb := sim.player_bullets
	var np := mini(pb.count, MAX_PLAYER_BULLETS)
	s.pb_pos = pb.pos.slice(0, np)
	s.pb_vel = pb.vel.slice(0, np)
	s.pb_kind = pb.kind.slice(0, np)
	return s


func _sprite(id: StringName) -> int:
	var at: Variant = _sprite_index.get(id)
	if at != null:
		return int(at)
	_sprites.append(id)
	_sprite_index[id] = _sprites.size() - 1
	return _sprites.size() - 1


## Um candidato novo: fica pendente se for o melhor ainda não fechado (o pior que ele nunca venceria a partida).
func _offer(c: Dictionary) -> void:
	if c.is_empty() or not MomentPicker.better(c, _best_info):
		return
	if MomentPicker.better(c, _pending):
		_pending = c


## Fecha o pendente: se ainda vence o melhor, copia a janela do anel para o clipe.
func _commit() -> void:
	var c := _pending
	_pending = {}
	if not MomentPicker.better(c, _best_info):
		return
	var peak := int(c["peak"])
	var from := peak - PRE
	var to := peak + POST
	var clip := MomentClip.new()
	for k: int in range(_ring.size()):
		var s: MomentClip.Snap = _ring[(_head + k) % _ring.size()]
		if s != null and s.frame >= from and s.frame <= to:
			clip.snaps.append(s)
	if clip.snaps.is_empty():
		return
	for ev: Dictionary in _events:
		if int(ev["frame"]) >= from and int(ev["frame"]) <= to:
			clip.events.append(ev)
	clip.kind = c["kind"]
	clip.score = float(c["score"])
	clip.peak = peak
	clip.value = int(c["value"])
	clip.flags = c["flags"]
	clip.sprites = _sprites.duplicate()
	clip.ship_id = _meta.get("ship", &"falcon")
	clip.livery = int(_meta.get("livery", 1))
	clip.cosmetic = String(_meta.get("cosmetic", ""))
	clip.backdrop = _meta.get("backdrop", &"ocean")
	clip.field = _meta.get("field", Vector2(270, 450))
	best = clip
	_best_info = c


func _prune(before: int) -> void:
	while not _events.is_empty() and int(_events[0]["frame"]) < before:
		_events.pop_front()
