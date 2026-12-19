class_name ChapterBar
extends RefCounted
## Barra do capítulo no cartão da missão (1.43, plano .ai/09 Pilar G3): "Capítulo 3 · 2/3 · −2.690 m até a
## superfície". Tudo vem da Carta (AscensionChart): o capítulo e a posição nele, e a distância do y do nó até o
## nível do mar (AscensionChart.SURFACE_Y), na mesma régua e no mesmo formato ("%s m", Locale.format_number) da
## altura do Profundímetro. Acima do mar (capítulos 7 a 9) vira "+140 m acima da superfície"; no capítulo 10 o nó
## desce, e o número cresce em módulo. A secreta mostra "◎" no lugar de "2/3". Usada pelo cartão da Carta
## (MapScreen) e pelo da aba Campanha (MissionCard).

const SECRET_MARK := "◎"
## Sinal de menos tipográfico (U+2212), o mesmo comprimento do "+".
const MINUS := "−"


## Texto da barra; vazio fora da Carta.
static func text(mission_id: StringName) -> String:
	var step := AscensionChart.chapter_step(mission_id)
	if step == Vector3i.ZERO:
		return ""
	var node := Economy.node(mission_id)
	var offset := AscensionChart.surface_offset(float(node["y"]))
	var where := SECRET_MARK if step.y == 0 else "%d/%d" % [step.y, step.z]
	return TranslationServer.translate("map.bar") % [TranslationServer.translate("map.bar_chapter") % step.x, where,
			depth_text(offset)]


## "−2.690 m até a superfície", "+140 m acima da superfície" ou "na superfície" (0).
static func depth_text(offset: int) -> String:
	if offset < 0:
		return TranslationServer.translate("map.bar_below") % (MINUS + Locale.format_number(-offset))
	if offset > 0:
		return TranslationServer.translate("map.bar_above") % ("+" + Locale.format_number(offset))
	return TranslationServer.translate("map.bar_at_surface")
