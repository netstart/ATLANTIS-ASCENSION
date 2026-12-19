"""Textos da 1.40 "Trechos com nome" no HUD (.ai/09-plano-sensacao-de-progresso.md, Pilar C e itens H e I): a faixa
do trecho vencido, o "+FORMAÇÃO" e a Muralha. Os nomes dos trechos ficam em tools/i18n/sections.py.
Ordem: pt_BR, en, es, de, fr, ru, id, ja, ko, zh_TW, zh_CN.
"""

STRINGS = {
    # Trecho vencido: a parte abatida das naves do trecho (a nota e o bônus vêm ao lado, montados no código).
    "hud.section_kills": ["%d%% abatidos", "%d%% downed", "%d%% derribados", "%d%% abgeschossen", "%d%% abattus",
                          "сбито %d%%", "%d%% ditembak", "撃墜率 %d%%", "격추율 %d%%", "擊墜率 %d%%", "击坠率 %d%%"],
    # Formação inteira destruída: popup pequeno no ponto onde caiu a última nave.
    "hud.formation": ["+FORMAÇÃO", "+FORMATION", "+FORMACIÓN", "+FORMATION", "+FORMATION", "+СТРОЙ",
                      "+FORMASI", "+編隊", "+편대", "+編隊", "+编队"],
    # Muralha (onda densa do pico dos trechos III e IV): aviso 3 s antes e o fim sem perder vida.
    "hud.wall_warn": ["Muralha à frente", "Wall ahead", "Muralla adelante", "Wall voraus", "Muraille en vue",
                      "Стена впереди", "Tembok di depan", "壁が迫る", "장벽 접근", "巨牆逼近", "巨墙逼近"],
    "hud.wall_clear": ["Muralha rompida", "Wall broken", "Muralla rota", "Wall durchbrochen", "Muraille brisée",
                       "Стена прорвана", "Tembok jebol", "壁を突破", "장벽 돌파", "突破巨牆", "突破巨墙"],
}
