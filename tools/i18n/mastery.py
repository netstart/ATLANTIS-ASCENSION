"""Textos da 1.44 "Maestria da arma" (.ai/09-plano-sensacao-de-progresso.md, item K2; WeaponMastery).
O painel da maestria no resultado (ResultsMastery: a barra de cada arma subindo, "340/500 → nível 4") e a faixa da
Maestria na aba Armas da Oficina (MasteryStrip). Os números chegam prontos (Locale.format_number); o nome da arma é o
de sempre (weapon.<id>).
Ordem: pt_BR, en, es, de, fr, ru, id, ja, ko, zh_TW, zh_CN.
"""

STRINGS = {
    # Título do painel do resultado e da faixa da Oficina.
    "mastery.title": ["Maestria das armas", "Weapon mastery", "Maestría de armas", "Waffenmeisterschaft",
                      "Maîtrise des armes", "Мастерство оружия", "Penguasaan senjata", "武器熟練度", "무기 숙련도",
                      "武器熟練度", "武器熟练度"],
    # Progresso no nível: abates no nível / abates do nível → o próximo nível.
    "mastery.progress": ["%s/%s → nível %d", "%s/%s → level %d", "%s/%s → nivel %d", "%s/%s → Stufe %d",
                         "%s/%s → niveau %d", "%s/%s → уровень %d", "%s/%s → level %d", "%s/%s → Lv.%d",
                         "%s/%s → Lv.%d", "%s/%s → 等級 %d", "%s/%s → 等级 %d"],
    # Nível máximo: quantos abates a arma já tem.
    "mastery.max": ["Mestre · %s abates", "Master · %s kills", "Maestro · %s derribos", "Meister · %s Abschüsse",
                    "Maître · %s victimes", "Мастер · %s сбитых", "Master · %s tumbang", "マスター・撃墜 %s",
                    "마스터 · 격추 %s", "大師・擊墜 %s", "大师・击坠 %s"],
    # Nível curto (selo da arma).
    "mastery.level_short": ["Nv. %d", "Lv. %d", "Nv. %d", "St. %d", "Niv. %d", "Ур. %d", "Lv. %d", "Lv.%d", "Lv.%d",
                            "Lv.%d", "Lv.%d"],
    # A barra passou de nível no resultado.
    "mastery.level_up": ["Nível %d!", "Level %d!", "¡Nivel %d!", "Stufe %d!", "Niveau %d !", "Уровень %d!",
                         "Level %d!", "Lv.%d到達！", "Lv.%d 달성!", "達到等級 %d！", "达到等级 %d！"],
    # Abates desta partida com a arma.
    "mastery.gained": ["+%s abates", "+%s kills", "+%s derribos", "+%s Abschüsse", "+%s victimes", "+%s сбитых",
                       "+%s tumbang", "撃墜 +%s", "격추 +%s", "擊墜 +%s", "击坠 +%s"],
    # O que o nível novo deu (WeaponMastery.REWARDS).
    "mastery.reward_trail": ["Novo: rastro no tiro", "New: shot trail", "Nuevo: estela del disparo",
                             "Neu: Schussspur", "Nouveau : traînée du tir", "Новое: след выстрела",
                             "Baru: jejak tembakan", "新要素：弾の軌跡", "신규: 탄환 궤적", "新增：彈道光跡",
                             "新增：弹道光迹"],
    "mastery.reward_impact": ["Novo: som de impacto", "New: impact sound", "Nuevo: sonido de impacto",
                              "Neu: Treffersound", "Nouveau : son d'impact", "Новое: звук попадания",
                              "Baru: suara benturan", "新要素：命中音", "신규: 명중음", "新增：命中音效", "新增：命中音效"],
    "mastery.reward_tint": ["Nova cor do tiro", "New shot color", "Nuevo color del disparo", "Neue Schussfarbe",
                            "Nouvelle couleur de tir", "Новый цвет выстрела", "Warna tembakan baru", "新しい弾の色",
                            "새로운 탄환 색", "新的彈色", "新的弹色"],
    "mastery.reward_master": ["Cor de mestre!", "Master color!", "¡Color de maestro!", "Meisterfarbe!",
                              "Couleur de maître !", "Цвет мастера!", "Warna master!", "マスターカラー！",
                              "마스터 색상!", "大師配色！", "大师配色！"],
    # Faixa da Oficina: como a maestria sobe e o que dá.
    "mastery.hint": ["Cada abate fortalece a arma em uso: cor, rastro e som do tiro.",
                     "Every kill hones the weapon you carry: shot color, trail and sound.",
                     "Cada derribo mejora el arma que llevas: color, estela y sonido del disparo.",
                     "Jeder Abschuss schärft die Waffe in deiner Hand: Farbe, Spur und Klang des Schusses.",
                     "Chaque victime aguerrit l'arme portée : couleur, traînée et son du tir.",
                     "Каждый сбитый оттачивает оружие в руках: цвет, след и звук выстрела.",
                     "Setiap musuh tumbang mengasah senjatamu: warna, jejak, dan suara tembakan.",
                     "撃墜するたびに使用中の武器が磨かれる：弾の色・軌跡・音。",
                     "격추할 때마다 사용 중인 무기가 단련된다: 탄환 색, 궤적, 소리.",
                     "每次擊墜都會磨練手上的武器：彈色、光跡與音效。",
                     "每次击坠都会磨练手上的武器：弹色、光迹与音效。"],
}

# "→ nível 4" não se parte no meio: espaço inquebrável depois da seta e antes do número (a linha quebra antes da seta).
STRINGS["mastery.progress"] = [t.replace("→ ", "→\u00a0").replace(" %d", "\u00a0%d") for t in STRINGS["mastery.progress"]]
