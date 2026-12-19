class_name AscentOverlay
extends Node2D
## Camada por cima do campo (z_index 1, como as algas) do ritmo da subida (.ai/09-plano-sensacao-de-progresso.md):
##   - linhas de velocidade no sprint do trecho IV (item M): riscos finos descendo só nas bordas do campo e nas
##     laterais, nunca no miolo, opacidade ≤ MAX_LINE_ALPHA; somem com "reduzir movimento" e no nível gráfico 0;
##   - rompimento (Pilar B3) na vitória da última missão do capítulo, em AscentPace.BREACH_S: um clarão curto
##     (bem mais fraco com "reduzir flashes") e a linha que desce pela tela, de espuma com gotas (superfície) ou a
##     borda de um banco de nuvens (céu); acima dela, a luz do cenário novo. Só retângulos.

const EDGE := 14.0
const MAX_LINE_ALPHA := 0.16
const FLASH := 0.32
const FLASH_REDUCED := 0.1

var field := Rect2(17, 114, 270, 450)
var view_size := Vector2(305, 678)
var detail: int = 2
var reduce_motion: bool = false
var reduce_flashes: bool = false
## Rolagem visual (as linhas descem com ela, rápidas).
var vscroll: float = 0.0
## Força do sprint (0 a 1).
var sprint: float = 0.0
var light := Color(0.7, 0.95, 1.0)
## Rompimento: progresso (−1 = nenhum), estilo, cor da luz nova e da água/nuvem.
var breach: float = -1.0
var style: StringName = &"surface"
var breach_light := Color(1, 1, 1)
var breach_body := Color(0, 0, 0)


func refresh() -> void:
	visible = breach >= 0.0 and breach < 1.0 or _lines_on()
	if visible:
		queue_redraw()


func _lines_on() -> bool:
	return sprint > 0.01 and not reduce_motion and detail >= 1


func _draw() -> void:
	if _lines_on():
		_speed_lines()
	if breach >= 0.0 and breach < 1.0:
		_breach()


func _speed_lines() -> void:
	var count := 10 if detail >= 2 else 5
	var col := Color(light, MAX_LINE_ALPHA * clampf(sprint, 0.0, 1.0))
	var span := view_size.y + 120.0
	for i: int in range(count * 2):
		var h := absi(hash(i * 4099 + 7))
		var right := i % 2 == 1
		var margin := field.position.x if not right else view_size.x - field.end.x
		# Metade na faixa da borda do campo, metade nas laterais (quando houver).
		var inside := (h >> 3) % 2 == 0 or margin < 12.0
		var x := float(h % int(EDGE)) if inside else -float((h >> 5) % maxi(1, int(minf(margin, 80.0))))
		x = (field.position.x + x) if not right else (field.end.x - 1.0 - x)
		var length := 18.0 + float((h >> 9) % 34)
		var speed := 2.4 + float((h >> 13) % 10) * 0.12
		var y := fposmod(vscroll * speed + float(h % 997), span) - 60.0
		draw_rect(Rect2(roundf(x), roundf(y), 1.0, length), col)


func _breach() -> void:
	var u := clampf(breach, 0.0, 1.0)
	var e := u * u * (3.0 - 2.0 * u)
	var line := lerpf(-24.0, view_size.y + 24.0, e)
	# Clarão curto no rompimento (sem piscar: sobe e cai uma vez só).
	var peak := FLASH_REDUCED if reduce_flashes else FLASH
	var flash := peak * clampf(1.0 - u / 0.3, 0.0, 1.0) * clampf(u / 0.04, 0.0, 1.0)
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, view_size), Color(breach_light, flash))
	# Acima da linha: a luz do cenário novo, sumindo no fim; abaixo: a água ou a nuvem que ficou para trás.
	draw_rect(Rect2(0.0, 0.0, view_size.x, maxf(0.0, line)), Color(breach_light, 0.12 * (1.0 - u)))
	draw_rect(Rect2(0.0, line, view_size.x, 18.0), Color(breach_body, 0.22 * (1.0 - u)))
	if style == &"surface":
		_waterline(line, u)
	else:
		_cloudline(line, u)


func _waterline(line: float, u: float) -> void:
	var fade := 1.0 - u * 0.6
	var seg := 6.0
	var n := int(view_size.x / seg) + 1
	for i: int in range(n):
		var x := i * seg
		var wave := sin(x * 0.09 + u * 9.0) * 2.0 + sin(x * 0.031 - u * 5.0) * 1.5
		draw_rect(Rect2(x, roundf(line + wave), seg, 2.0), Color(breach_light, 0.55 * fade))
		draw_rect(Rect2(x, roundf(line + wave) + 2.0, seg, 3.0), Color(breach_light, 0.18 * fade))
	# Gotas da espuma subindo acima da linha.
	if detail >= 1:
		for i: int in range(18 if detail >= 2 else 8):
			var h := absi(hash(i * 613 + 5))
			var x := float(h % maxi(1, int(view_size.x)))
			var rise := float((h >> 8) % 40) + 10.0
			var y := line - rise * (0.3 + u)
			var r := 1.0 + float((h >> 4) % 2)
			draw_rect(Rect2(roundf(x), roundf(y), r, r), Color(breach_light, 0.45 * fade))


func _cloudline(line: float, u: float) -> void:
	var fade := 1.0 - u * 0.6
	var seg := 10.0
	var n := int(view_size.x / seg) + 1
	for i: int in range(n):
		var h := absi(hash(i * 389 + 11))
		var puff := 6.0 + float(h % 14)
		var x := i * seg - 2.0
		draw_rect(Rect2(x, roundf(line - puff), seg + 4.0, puff + 6.0), Color(breach_light, 0.3 * fade))
		draw_rect(Rect2(x + 2.0, roundf(line - puff - 3.0), seg, 3.0), Color(breach_light, 0.16 * fade))
	# Fiapos acima da borda.
	if detail >= 1:
		for i: int in range(10 if detail >= 2 else 5):
			var h := absi(hash(i * 1013 + 3))
			var x := float(h % maxi(1, int(view_size.x)))
			var y := line - 30.0 - float((h >> 6) % 90) * (0.5 + u)
			draw_rect(Rect2(roundf(x), roundf(y), 16.0 + float((h >> 3) % 24), 2.0), Color(breach_light, 0.14 * fade))
