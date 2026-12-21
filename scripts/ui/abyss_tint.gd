class_name AbyssTint
extends RefCounted
## Cor do mar por capítulo e por hora (1.46): o fundo vivo dos menus fica mais fundo e mais frio a cada
## capítulo que o jogador sobe e muda de leve com a hora do aparelho (amanhecer morno, meio-dia claro,
## entardecer âmbar, noite azul). Regras puras: o AbyssBackdrop só mistura o resultado nas cores do humor.

## Do raso (capítulo 1) ao fim da campanha (CampaignTrail.CHAPTERS): turquesa, azul, índigo, violeta, brasa.
const DEPTH_RAMP: Array[Color] = [
	Color("1fb8c4"), Color("2f7fe0"), Color("4b55d8"), Color("8a4fd6"), Color("d65a7a"),
]
const DEPTH_MIX := 0.30
const HOUR_MIX := 0.16
## Hora do dia (0..24) para teste; < 0 usa o relógio do aparelho.
static var hour_override: float = -1.0


## Cor do capítulo (1..CHAPTERS), interpolada na rampa.
static func chapter_color(chapter: int) -> Color:
	var t := clampf(float(chapter - 1) / float(maxi(1, CampaignTrail.CHAPTERS - 1)), 0.0, 1.0)
	var at := t * float(DEPTH_RAMP.size() - 1)
	var i := mini(int(at), DEPTH_RAMP.size() - 2)
	return DEPTH_RAMP[i].lerp(DEPTH_RAMP[i + 1], at - float(i))


## Cor da luz da hora e o brilho (0,78 de noite a 1,0 ao meio-dia).
static func hour_light(hour: float) -> Dictionary:
	var h := fposmod(hour, 24.0)
	var stops: Array = [
		[0.0, Color("27408f"), 0.78], [5.5, Color("3a5aa8"), 0.82], [7.0, Color("ffb27a"), 0.94],
		[11.0, Color("bff4ff"), 1.0], [16.0, Color("d9f0ff"), 1.0], [18.5, Color("ff9a52"), 0.94],
		[20.5, Color("4a3f9e"), 0.84], [24.0, Color("27408f"), 0.78],
	]
	for i: int in range(stops.size() - 1):
		var a: Array = stops[i]
		var b: Array = stops[i + 1]
		if h <= float(b[0]):
			var w := (h - float(a[0])) / (float(b[0]) - float(a[0]))
			return {"color": (a[1] as Color).lerp(b[1] as Color, w), "light": lerpf(float(a[2]), float(b[2]), w)}
	return {"color": stops[0][1], "light": 0.78}


static func current_hour() -> float:
	if hour_override >= 0.0:
		return hour_override
	var t := Time.get_datetime_dict_from_system()
	return float(t["hour"]) + float(t["minute"]) / 60.0


## Mistura a cor do humor (água de cima, abismo, destaque) com o capítulo e a hora.
static func apply(base: Array, chapter: int, hour: float) -> Array:
	if chapter <= 0:
		return base.duplicate()
	var deep := chapter_color(chapter)
	var sun := hour_light(hour)
	var out: Array = []
	for i: int in range(base.size()):
		var c: Color = base[i]
		# O destaque (i = 2) só pega um toque do capítulo; a água de cima e o abismo pegam mais.
		var k := DEPTH_MIX * (0.4 if i == 2 else 1.0)
		c = c.lerp(deep, k)
		if i < 2:
			c = c.lerp(sun["color"] as Color, HOUR_MIX)
			c = Color(c.r * float(sun["light"]), c.g * float(sun["light"]), c.b * float(sun["light"]), c.a)
		out.append(c)
	return out
