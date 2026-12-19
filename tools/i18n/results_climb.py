"""Textos da 1.43 "A tela de resultado abre com a subida" (.ai/09-plano-sensacao-de-progresso.md, Pilar G item 1).
O painel da subida (ResultsClimb) no alto do cartão do resultado. O número vem pronto ("230 m", como no
Profundímetro da partida); no Abismo Infinito, a profundidade inteira.
Ordem: pt_BR, en, es, de, fr, ru, id, ja, ko, zh_TW, zh_CN.
"""

STRINGS = {
    # Quanto a nave subiu na Carta nesta partida.
    "results.climb_up": ["Você subiu %s", "You climbed %s", "Subiste %s", "Du bist %s aufgestiegen",
                         "Vous êtes monté de %s", "Вы поднялись на %s", "Kamu naik %s", "%s上昇した！",
                         "%s 올라왔다!", "你上升了 %s", "你上升了 %s"],
    # Capítulo 10 (a Fossa Hadal desce): quanto a nave desceu.
    "results.climb_down": ["Você desceu %s", "You dove %s", "Descendiste %s", "Du bist %s abgetaucht",
                           "Vous êtes descendu de %s", "Вы погрузились на %s", "Kamu turun %s", "%s潜行した！",
                           "%s 내려갔다!", "你下潛了 %s", "你下潜了 %s"],
    # Derrota: quanto faltou até o fim da fase, com um empurrão para tentar de novo.
    "results.climb_left": ["Faltaram %s até a meta. Bora de novo!", "Just %s short of the goal. Go again!",
                           "Te faltaron %s para la meta. ¡Otra vez!", "Nur noch %s bis zum Ziel. Gleich nochmal!",
                           "Plus que %s avant le but. On y retourne !", "До цели оставалось %s. Ещё раз!",
                           "Kurang %s lagi ke tujuan. Ayo lagi!", "ゴールまであと%s。もう一度！",
                           "목표까지 %s 남았다. 다시 가자!", "離終點只差 %s，再來一次！", "离终点只差 %s，再来一次！"],
    # Derrota mais longe do que todas as tentativas anteriores.
    "results.climb_best": ["Seu melhor avanço nesta fase!", "Your best push on this stage yet!",
                           "¡Tu mejor avance en esta fase!", "Dein bester Vorstoß in dieser Mission!",
                           "Votre meilleure percée sur cette mission !", "Ваш лучший рывок в этой миссии!",
                           "Pencapaian terbaikmu di misi ini!", "このステージの自己ベスト到達！",
                           "이 스테이지 최고 기록 도달!", "本關最遠紀錄！", "本关最远纪录！"],
    # Derrota além de onde caiu da última vez (o traço coral "Quase lá").
    "results.climb_further": ["Mais longe que da última vez!", "Further than last time!",
                              "¡Más lejos que la última vez!", "Weiter als beim letzten Mal!",
                              "Plus loin que la dernière fois !", "Дальше, чем в прошлый раз!",
                              "Lebih jauh dari sebelumnya!", "前回より先へ！", "지난번보다 멀리!", "比上次更遠！",
                              "比上次更远！"],
    # Vitória numa fase que ainda não tinha sido vencida: a Carta ganha um trecho.
    "results.climb_first": ["Nova altura conquistada na Carta!", "New height claimed on the Chart!",
                            "¡Nueva altura conquistada en la Carta!", "Neue Höhe auf der Karte erobert!",
                            "Nouvelle hauteur conquise sur la Carte !", "Новая высота на Карте покорена!",
                            "Ketinggian baru di Peta direbut!", "海図に新たな高みを刻んだ！", "해도에 새 높이를 새겼다!",
                            "在海圖上奪下新高度！", "在海图上夺下新高度！"],
    # Atlantes da escolta que chegaram ao fim da fase (Sim.result()["drones"]).
    "results.climb_escort": ["Escolta atlante: %d", "Atlantean escort: %d", "Escolta atlante: %d",
                             "Atlantische Eskorte: %d", "Escorte atlante : %d", "Атлантский эскорт: %d",
                             "Pengawal Atlantis: %d", "アトランティスの護衛：%d", "아틀란티스 호위: %d",
                             "亞特蘭提斯護航：%d", "亚特兰蒂斯护航：%d"],
    # Abismo Infinito: a profundidade a que chegou e o recorde batido.
    "results.abyss_reached": ["Você chegou à profundidade %d", "You reached depth %d", "Llegaste a la profundidad %d",
                              "Du hast Tiefe %d erreicht", "Vous avez atteint la profondeur %d",
                              "Вы достигли глубины %d", "Kamu mencapai kedalaman %d", "深度%dに到達！", "깊이 %d 도달!",
                              "抵達深度 %d", "抵达深度 %d"],
    "results.abyss_record": ["Novo recorde de profundidade!", "New depth record!", "¡Nuevo récord de profundidad!",
                             "Neuer Tiefenrekord!", "Nouveau record de profondeur !", "Новый рекорд глубины!",
                             "Rekor kedalaman baru!", "深度の新記録！", "깊이 신기록!", "深度新紀錄！", "深度新纪录！"],
}
