"""Textos da 1.41 "Sentir o poder" no HUD e no rádio (.ai/09-plano-sensacao-de-progresso.md, Pilar D e item J): a
legenda da cerimônia de nível, a Ascensão, a Sobrecarga, o bônus da cápsula com a esquadrilha cheia e as falas dos
Atlantes de escolta. O nome da arma vem de weapon.<id> (tools/i18n/ui.py).
Ordem: pt_BR, en, es, de, fr, ru, id, ja, ko, zh_TW, zh_CN.
"""

STRINGS = {
    # Cerimônia de nível (1 s no campo): "NÍVEL 3 · PULSAR"; o nome da arma entra em versalete no código.
    "hud.level_caption": ["NÍVEL %d · %s", "LEVEL %d · %s", "NIVEL %d · %s", "STUFE %d · %s", "NIVEAU %d · %s",
                          "УРОВЕНЬ %d · %s", "LEVEL %d · %s", "レベル %d · %s", "레벨 %d · %s", "等級 %d · %s",
                          "等级 %d · %s"],
    # Nível Ascensão (um acima do teto, só dentro da fase).
    "hud.ascension": ["ASCENSÃO", "ASCENSION", "ASCENSIÓN", "AUFSTIEG", "ASCENSION", "ВОЗНЕСЕНИЕ", "KENAIKAN",
                      "アセンション", "승천", "飛升", "飞升"],
    # Orbe com a arma no máximo: 1 s de tiro dourado.
    "hud.overdrive": ["SOBRECARGA", "OVERDRIVE", "SOBRECARGA", "ÜBERLADUNG", "SURCHARGE", "ПЕРЕГРУЗКА",
                      "LUAPAN DAYA", "オーバードライブ", "오버드라이브", "超載", "超载"],
    # Cápsula resgatada com a esquadrilha cheia: popup pequeno no campo (os pontos vêm logo abaixo).
    "hud.pod_bonus": ["+BÔNUS", "+BONUS", "+BONO", "+BONUS", "+BONUS", "+БОНУС", "+BONUS", "+ボーナス", "+보너스",
                      "+獎勵", "+奖励"],
    # Rádio: um Atlante resgatado entra na escolta e o último se sacrifica no lugar de um nível de arma.
    "hud.squad_join": ["Atlante na escolta! Voo com você.", "Atlantean on your wing! Flying with you.",
                       "¡Atlante en tu escolta! Vuelo contigo.", "Atlanter an deiner Seite! Ich fliege mit.",
                       "Atlante en escorte ! Je vole avec toi.", "Атлант в эскорте! Лечу с тобой.",
                       "Atlantis mengawal! Aku terbang bersamamu.", "アトランティス人が護衛に！一緒に飛ぶ。",
                       "아틀란티스인 호위 합류! 함께 날게요.", "亞特蘭提斯人加入護航！與你同飛。",
                       "亚特兰蒂斯人加入护航！与你同飞。"],
    "hud.squad_sacrifice": ["A escolta levou o tiro por você. Siga em frente!", "Your escort took the hit. Keep going!",
                            "La escolta recibió el golpe por ti. ¡Sigue!", "Die Eskorte fing den Treffer ab. Weiter!",
                            "L'escorte a encaissé à ta place. Continue !", "Эскорт принял удар на себя. Вперёд!",
                            "Pengawal menahan serangan untukmu. Terus maju!", "護衛が身代わりに。進め！",
                            "호위가 대신 맞았어요. 계속 가요!", "護航替你擋下了攻擊。繼續前進！", "护航替你挡下了攻击。继续前进！"],
}
