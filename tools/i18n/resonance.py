"""Textos da 1.44 "Ressonância da fase" (.ai/09-plano-sensacao-de-progresso.md, item K1): a legenda curta de cada
nível de Ressonância no campo, em duas linhas ("RESSONÂNCIA 3" e, embaixo, "TIRO MAIS LARGO" em versalete no
código, para caber ao lado da pilha de botões em toda tela) e as quatro melhorias.
Ordem: pt_BR, en, es, de, fr, ru, id, ja, ko, zh_TW, zh_CN.
"""

STRINGS = {
    # Legenda de 1 s no campo: o nível (a melhoria que ele deu vem na linha de baixo).
    "hud.resonance_caption": ["RESSONÂNCIA %d", "RESONANCE %d", "RESONANCIA %d", "RESONANZ %d", "RÉSONANCE %d",
                              "РЕЗОНАНС %d", "RESONANSI %d", "共鳴 %d", "공명 %d", "共鳴 %d", "共鸣 %d"],
    # As melhorias, em ciclo (SimResonance.UPGRADES); a cadência recebe o número (5).
    "resonance.rate": ["+%d%% cadência", "+%d%% fire rate", "+%d%% cadencia", "+%d%% Feuerrate", "+%d %% de cadence",
                       "+%d%% скорострельности", "+%d%% laju tembak", "連射 +%d%%", "연사 +%d%%", "射速 +%d%%",
                       "射速 +%d%%"],
    "resonance.magnet": ["ímã maior", "bigger magnet", "imán mayor", "stärkerer Magnet", "aimant plus large",
                         "магнит сильнее", "magnet lebih kuat", "マグネット拡大", "자석 강화", "磁吸擴大", "磁吸扩大"],
    "resonance.width": ["tiro mais largo", "wider shot", "disparo más amplio", "breiterer Schuss", "tir plus large",
                        "выстрел шире", "tembakan lebih lebar", "射撃拡大", "사격 범위 확대", "射擊加寬", "射击加宽"],
    "resonance.chain": ["Corrente mais longa", "longer Chain", "Cadena más larga", "längere Kette", "Chaîne plus longue",
                        "Цепь дольше", "Rantai lebih lama", "チェイン延長", "체인 연장", "連鎖延長", "连锁延长"],
}
