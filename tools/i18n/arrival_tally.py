"""Textos da 1.43 "chegada com contagem" (.ai/09-plano-sensacao-de-progresso.md, item R; scripts/game/arrival_tally.gd):
o painel que soma no placar, durante a subida da saída, o que a fase rendeu. Os nomes seguem os do HUD (Trecho,
Muralha, formação; tools/i18n/sections_hud.py). As notas dos trechos são letras (C a SS) e não se traduzem.
Ordem: pt_BR, en, es, de, fr, ru, id, ja, ko, zh_TW, zh_CN.
"""

STRINGS = {
    # Título do painel (o jogo põe em caixa alta).
    "tally.title": ["Chegada", "Arrival", "Llegada", "Ankunft", "Arrivée", "Прибытие", "Kedatangan", "到達", "도착",
                    "抵達", "抵达"],
    # Linhas: o bônus de cada trecho vencido, das Muralhas, das formações inteiras e das cápsulas de resgate.
    "tally.sections": ["Trechos", "Stretches", "Tramos", "Abschnitte", "Tronçons", "Участки", "Bagian", "区間", "구간",
                       "區段", "区段"],
    "tally.walls": ["Muralhas", "Walls", "Murallas", "Walls", "Murailles", "Стены", "Tembok", "壁", "장벽", "巨牆",
                    "巨墙"],
    "tally.formations": ["Formações", "Formations", "Formaciones", "Formationen", "Formations", "Строи", "Formasi",
                         "編隊", "편대", "編隊", "编队"],
    "tally.rescue": ["Resgate", "Rescue", "Rescate", "Rettung", "Sauvetage", "Спасение", "Penyelamatan", "救助", "구조",
                     "救援", "救援"],
    # Detalhes ao lado: Muralhas perfeitas (sem perder casco) de quantas, Atlantes resgatados e os que estão na escolta.
    "tally.perfect": ["%d/%d perfeitas", "%d/%d perfect", "%d/%d perfectas", "%d/%d perfekt", "%d/%d parfaites",
                      "%d/%d идеально", "%d/%d sempurna", "完璧 %d/%d", "완벽 %d/%d", "完美 %d/%d", "完美 %d/%d"],
    "tally.rescued": ["%d Atlantes", "%d Atlanteans", "%d atlantes", "%d Atlanter", "%d Atlantes", "атлантов: %d",
                      "%d Atlantean", "アトランティス人 %d", "아틀란티스인 %d", "亞特蘭提斯人 %d", "亚特兰蒂斯人 %d"],
    "tally.drones": ["%d na escolta", "%d escorting", "%d de escolta", "%d im Geleit", "%d en escorte",
                     "в эскорте: %d", "%d mengawal", "護衛 %d", "호위 %d", "護衛 %d", "护卫 %d"],
    # Última linha: as estrelas da missão e, quando o casco não foi tocado, o selo ao lado.
    "tally.stars": ["Estrelas", "Stars", "Estrellas", "Sterne", "Étoiles", "Звёзды", "Bintang", "スター", "별", "星級",
                    "星级"],
    "tally.flawless": ["Sem dano", "No damage", "Sin daño", "Ohne Schaden", "Sans dégâts", "Без урона",
                       "Tanpa luka", "ノーダメージ", "무피해", "無傷", "无伤"],
    # O placar que recebe a soma.
    "tally.total": ["Placar", "Score", "Puntuación", "Punkte", "Score", "Счёт", "Skor", "スコア", "점수", "分數", "分数"],
}
