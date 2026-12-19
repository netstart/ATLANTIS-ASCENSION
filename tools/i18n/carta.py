"""Textos da 1.43 "o mapa anda" (.ai/09-plano-sensacao-de-progresso.md, Pilar G3): a barra do capítulo no cartão da
missão ("Capítulo 3 · 2/3 · −2.690 m até a superfície"), montada em scripts/app/ui/chapter_bar.gd. O número vem com o
sinal (− abaixo, + acima) e no formato do Profundímetro ("%s m", com o separador de milhar do idioma).
Ordem: pt_BR, en, es, de, fr, ru, id, ja, ko, zh_TW, zh_CN.
"""

STRINGS = {
    # Capítulo · posição no capítulo ("2/3" ou "◎" na secreta) · distância até a superfície.
    "map.bar": ["%s · %s · %s", "%s · %s · %s", "%s · %s · %s", "%s · %s · %s", "%s · %s · %s", "%s · %s · %s",
                "%s · %s · %s", "%s・%s・%s", "%s · %s · %s", "%s・%s・%s", "%s・%s・%s"],
    "map.bar_chapter": ["Capítulo %d", "Chapter %d", "Capítulo %d", "Kapitel %d", "Chapitre %d", "Глава %d", "Bab %d",
                        "第%d章", "%d장", "第%d章", "第%d章"],
    # Abaixo do nível do mar (capítulos 1 a 6 e o 10): "−2.690 m".
    "map.bar_below": ["%s m até a superfície", "%s m to the surface", "%s m hasta la superficie",
                      "%s m bis zur Oberfläche", "%s m jusqu'à la surface", "%s m до поверхности",
                      "%s m menuju permukaan", "海面まで %s m", "수면까지 %s m", "距海面 %s m", "距海面 %s m"],
    # Acima do nível do mar (capítulos 7 a 9): "+140 m".
    "map.bar_above": ["%s m acima da superfície", "%s m above the surface", "%s m sobre la superficie",
                      "%s m über der Oberfläche", "%s m au-dessus de la surface", "%s m над поверхностью",
                      "%s m di atas permukaan", "海面から %s m", "수면 위 %s m", "海面上 %s m", "海面上 %s m"],
    "map.bar_at_surface": ["na superfície", "at the surface", "en la superficie", "an der Oberfläche", "à la surface",
                           "на поверхности", "di permukaan", "海面", "수면", "海面", "海面"],
}
