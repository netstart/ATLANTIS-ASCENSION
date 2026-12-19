"""Textos da 1.45 "Melhor momento no resultado" (.ai/09-plano-sensacao-de-progresso.md, item T; MomentCard).
O cartão do resultado mostra um clipe de ~4 s do maior feito da partida (MomentPicker) com uma legenda. Os números
chegam prontos: a corrente é inteira (%d) e a série de raspões vem em segundos com a vírgula ou o ponto do idioma (%s).
Ordem: pt_BR, en, es, de, fr, ru, id, ja, ko, zh_TW, zh_CN.
"""

STRINGS = {
    # Título do cartão.
    "best.title": ["Melhor momento", "Best moment", "Mejor momento", "Bester Moment", "Meilleur moment",
                   "Лучший момент", "Momen terbaik", "ベストシーン", "베스트 장면", "精彩瞬間", "精彩瞬间"],
    # Legendas, uma por tipo de feito.
    "best.chain": ["Maior corrente ×%d", "Best chain ×%d", "Mejor cadena ×%d", "Beste Kette ×%d",
                   "Meilleure chaîne ×%d", "Лучшая цепь ×%d", "Rantai terbaik ×%d", "最大チェイン ×%d",
                   "최대 체인 ×%d", "最高連鎖 ×%d", "最高连锁 ×%d"],
    "best.final_blow": ["Golpe final", "Final blow", "Golpe final", "Todesstoß", "Coup de grâce", "Решающий удар",
                        "Pukulan terakhir", "とどめの一撃", "결정타", "致命一擊", "致命一击"],
    "best.flawless": ["Golpe final sem dano", "Flawless final blow", "Golpe final sin daño", "Todesstoß ohne Schaden",
                      "Coup de grâce sans dégât", "Решающий удар без урона", "Pukulan terakhir tanpa luka",
                      "ノーダメージでとどめ", "무피해 결정타", "無傷致命一擊", "无伤致命一击"],
    "best.close_call": ["Golpe final por um fio", "Final blow by a hair", "Golpe final por un pelo",
                        "Todesstoß, haarscharf", "Coup de grâce de justesse", "Решающий удар на волоске",
                        "Pukulan terakhir, nyaris", "紙一重でとどめ", "아슬아슬한 결정타", "千鈞一髮的致命一擊",
                        "千钧一发的致命一击"],
    "best.boss": ["Chefe derrubado", "Boss down", "Jefe derribado", "Boss besiegt", "Boss abattu", "Босс повержен",
                  "Bos tumbang", "ボス撃破", "보스 격파", "擊敗頭目", "击败头目"],
    "best.graze": ["Raspão de %s s", "%s s graze streak", "Roce de %s s", "%s s Streifserie", "Frôlement de %s s",
                   "Касания %s с", "Serempet %s dtk", "%s秒のかすり", "%s초 그레이즈", "擦彈 %s 秒", "擦弹 %s 秒"],
    "best.wall": ["Muralha perfeita", "Perfect wall", "Muralla perfecta", "Perfekte Wall", "Muraille parfaite",
                  "Идеальная стена", "Tembok sempurna", "完璧な壁突破", "완벽한 장벽 돌파", "完美突破巨牆", "完美突破巨墙"],
    "best.golden": ["Corrente Dourada perfeita", "Perfect Golden Current", "Corriente Dorada perfecta",
                    "Perfekte Goldene Strömung", "Courant doré parfait", "Идеальное Золотое течение",
                    "Arus Emas sempurna", "完璧な黄金の海流", "완벽한 황금 해류", "完美黃金洋流", "完美黄金洋流"],
    # Botões do clipe: rever do começo e pular (para no quadro do auge).
    "best.replay": ["Rever", "Replay", "Repetir", "Nochmal", "Revoir", "Повтор", "Ulangi", "もう一度", "다시 보기",
                    "重播", "重播"],
    "best.skip": ["Pular", "Skip", "Saltar", "Überspringen", "Passer", "Пропустить", "Lewati", "スキップ", "건너뛰기",
                  "略過", "跳过"],
}

# "×48" e "3,2 s" não se partem no meio: espaço inquebrável antes do número e da unidade.
STRINGS["best.chain"] = [t.replace(" ×", "\u00a0×") for t in STRINGS["best.chain"]]
STRINGS["best.graze"] = [t.replace("%s s", "%s\u00a0s").replace("%s с", "%s\u00a0с").replace("%s dtk", "%s\u00a0dtk")
                         for t in STRINGS["best.graze"]]
