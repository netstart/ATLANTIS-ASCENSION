"""Textos da 1.44 "Corrente Dourada" (.ai/09-plano-sensacao-de-progresso.md, item P; scripts/sim/sim_golden.gd,
scripts/game/hud_sections.gd e scripts/game/radio_reactions.gd): a fase bônus depois do chefe do meio da fase, um
cardume de peixes-luz dourados que nada no tempo da música e não fere. O jogo põe os títulos em caixa alta.
Ordem: pt_BR, en, es, de, fr, ru, id, ja, ko, zh_TW, zh_CN.
"""

STRINGS = {
    # Faixa que abre a corrente e a dica embaixo.
    "hud.golden_start": ["Corrente Dourada", "Golden Current", "Corriente Dorada", "Goldene Strömung",
                         "Courant doré", "Золотое течение", "Arus Emas", "黄金の海流", "황금 해류", "黃金洋流", "黄金洋流"],
    "hud.golden_hint": ["Acerte todo o cardume!", "Hit the whole school!", "¡Acierta a todo el cardumen!",
                        "Triff den ganzen Schwarm!", "Touchez tout le banc !", "Попади во всю стаю!",
                        "Tembak seluruh kawanan!", "群れを全部撃て！", "떼를 전부 맞혀라!", "擊中整個魚群！", "击中整个鱼群！"],
    # Fim: todos acertados; e a contagem (acertados de quantos).
    "hud.golden_perfect": ["Corrente perfeita", "Perfect current", "Corriente perfecta", "Perfekte Strömung",
                           "Courant parfait", "Идеальное течение", "Arus sempurna", "パーフェクト海流", "퍼펙트 해류",
                           "完美洋流", "完美洋流"],
    "hud.golden_count": ["%d de %d peixes-luz", "%d of %d lightfish", "%d de %d peces de luz", "%d von %d Lichtfischen",
                         "%d poissons-lumière sur %d", "Светорыбы: %d из %d", "%d dari %d ikan cahaya",
                         "光の魚 %d/%d", "빛물고기 %d/%d", "光之魚 %d/%d", "光之鱼 %d/%d"],
    "hud.golden_orichalcum": ["+%d oricalco", "+%d orichalcum", "+%d oricalco", "+%d Orichalkum", "+%d orichalque",
                              "+%d орихалка", "+%d orikalkum", "オリハルコン+%d", "오리하르콘 +%d", "山銅 +%d", "山铜 +%d"],
    # Contador ao vivo enquanto o cardume nada.
    "hud.golden_counter": ["Cardume %d/%d", "School %d/%d", "Cardumen %d/%d", "Schwarm %d/%d", "Banc %d/%d",
                           "Стая %d/%d", "Kawanan %d/%d", "群れ %d/%d", "떼 %d/%d", "魚群 %d/%d", "鱼群 %d/%d"],
    # O peixe no bestiário e nos registros.
    "enemy.golden_fish": ["Peixe-luz dourado", "Golden lightfish", "Pez de luz dorado", "Goldener Lichtfisch",
                          "Poisson-lumière doré", "Золотая светорыба", "Ikan cahaya emas", "黄金の光魚", "황금 빛물고기",
                          "金色光之魚", "金色光之鱼"],
    # Rádio na corrente perfeita: Thalassa (a partir do capítulo 2) e a voz da base.
    "dialogue.react_golden_perfect_thalassa": [
        "O cardume inteiro dançou com você. Atlântida ainda canta.", "The whole school danced with you. Atlantis still sings.",
        "Todo el cardumen bailó contigo. La Atlántida aún canta.", "Der ganze Schwarm hat mit dir getanzt. Atlantis singt noch.",
        "Tout le banc a dansé avec toi. L'Atlantide chante encore.", "Вся стая танцевала с тобой. Атлантида ещё поёт.",
        "Seluruh kawanan menari bersamamu. Atlantis masih bernyanyi.", "群れがみんな君と踊った。アトランティスはまだ歌っている。",
        "떼 전체가 너와 춤췄어. 아틀란티스는 아직 노래해.", "整個魚群都與你共舞。亞特蘭提斯仍在歌唱。",
        "整个鱼群都与你共舞。亚特兰蒂斯仍在歌唱。"],
    "dialogue.react_golden_perfect": [
        "Corrente perfeita! Nenhum peixe-luz escapou.", "Perfect current! Not one lightfish got away.",
        "¡Corriente perfecta! No escapó ni un pez de luz.", "Perfekte Strömung! Kein Lichtfisch ist entkommen.",
        "Courant parfait ! Pas un poisson-lumière n'a filé.", "Идеальное течение! Ни одна светорыба не ушла.",
        "Arus sempurna! Tak satu ikan cahaya pun lolos.", "パーフェクト海流！光の魚は一匹も逃げなかった。",
        "퍼펙트 해류! 빛물고기 하나도 놓치지 않았어.", "完美洋流！沒有一條光之魚溜走。", "完美洋流！没有一条光之鱼溜走。"],
}
