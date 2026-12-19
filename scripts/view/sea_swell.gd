class_name SeaSwell
extends Node2D
## O cenário reage ao Mar (1.42; .ai/09-plano-sensacao-de-progresso.md, item L; regras em SeaState): riscos de
## espuma e ondulação sobre a água, cada vez mais e mais largos de Calmo a Fúria. Só leitura (OceanBackdrop.apply lê
## `sim.sea_state()`); nada volta à partida.
## - Calmo não desenha nada (o cenário é o de antes). A força mostrada anda no máximo RATE por segundo, então a
##   troca de estado vira transição, sem salto.
## - Leitura das balas: a cor da espuma é a `foam` da paleta misturada à `lit` e presa à luminância de `lit` (o teto
##   de brilho do cenário, OceanBackdrop.capped); desenhada com alfa sobre água mais escura, fica sempre abaixo do
##   teto. tests/flow_tests.gd confere `colors()` de todas as paletas contra as balas (≥ 4,5:1).
## - Qualidade gráfica 0: desligado. Movimento reduzido: os riscos andam só com a rolagem, sem ondular.
## - Riscos sorteados por hash da linha de rolagem: iguais em qualquer aparelho. Só polylines curtas, sem shader.

## Força de cada estado (Calmo a Fúria) e quanto ela anda por segundo.
const STRENGTH: Array[float] = [0.0, 0.25, 0.5, 0.75, 1.0]
const RATE := 0.5
## Mistura da `foam` sobre a `lit` antes do teto de brilho.
const FOAM_MIX := 0.45
const STEP := 22.0
const ALPHA_MIN := 0.14
const ALPHA_MAX := 0.42

var field := Rect2(17, 114, 270, 450)
var view_size := Vector2(305, 678)
var offset: float = 0.0
var reduce_motion: bool = false
## Força mostrada agora (0 a 1).
var strength: float = 0.0
var _target: float = 0.0
var _color := Color(1, 1, 1)
var _time: float = 0.0


## Cor da espuma de uma paleta (já presa ao teto de brilho; testes de contraste).
static func colors(palette: Dictionary) -> Array[Color]:
	var lit: Color = palette["lit"]
	# A conta de OceanBackdrop.capped é aproximada (o sRGB tem deslocamento): repete até ficar no teto.
	var cap := OceanBackdrop.luminance(lit)
	var foam := lit.lerp(palette["foam"], FOAM_MIX)
	for k: int in range(8):
		if OceanBackdrop.luminance(foam) <= cap:
			break
		foam = OceanBackdrop.capped(foam, cap * 0.98)
	return [foam]


## Um quadro: estado do mar, rolagem visual e o que mais o cenário já sabe.
func apply(state: int, p_offset: float, palette: Dictionary, detail: int, p_reduce_motion: bool, delta: float) -> void:
	_target = STRENGTH[clampi(state, SeaState.CALM, SeaState.FURY)] if detail >= 1 else 0.0
	strength = move_toward(strength, _target, RATE * delta)
	offset = p_offset
	reduce_motion = p_reduce_motion
	if not reduce_motion:
		_time += delta
	_color = colors(palette)[0]
	visible = strength > 0.001
	if visible:
		queue_redraw()


func _draw() -> void:
	var c := Color(_color, lerpf(ALPHA_MIN, ALPHA_MAX, strength))
	var first := floori(-offset / STEP) - 1
	var last := first + ceili(view_size.y / STEP) + 2
	# Riscos por linha: de 1 (Agitado) a 4 (Fúria), em colunas sorteadas dentro do campo.
	var per_row := 1 + int(strength * 3.0 + 0.001)
	for i: int in range(first, last):
		var h := absi(hash(i * 6151 + 29))
		for k: int in range(per_row):
			var hk := absi(hash(h + k * 977))
			if float(hk % 100) >= 45.0 + 55.0 * strength:
				continue
			var x := field.position.x + float(hk % maxi(1, int(field.size.x)))
			var y := i * STEP + offset + float((hk >> 7) % int(STEP))
			_streak(Vector2(x, y), 6.0 + 18.0 * strength * (0.6 + 0.4 * float((hk >> 3) % 10) / 9.0),
					float(hk % 628) / 100.0, c)


## Risco de espuma: uma linha ondulada curta; a amplitude cresce com a força (a água encrespa).
func _streak(at: Vector2, length: float, phase: float, c: Color) -> void:
	var amp := 0.6 + 2.2 * strength
	var points := PackedVector2Array()
	for s: int in range(6):
		var t := s / 5.0
		var wave := sin(t * TAU + phase + _time * 2.4) * amp
		points.append(at + Vector2(length * (t - 0.5), wave))
	draw_polyline(points, c, 1.0)
	if strength >= 0.99:
		# Fúria: crista branca (a mesma cor, mais densa) na ponta do risco.
		draw_rect(Rect2(points[4] - Vector2(1.0, 1.0), Vector2(2.0, 1.0)), Color(c, minf(1.0, c.a * 1.6)))
