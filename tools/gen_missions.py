"""Gera data/stages/*.json (plano mestre 5): missões autorais montadas por "trechos".

Cada missão é uma lista de trechos com duração; o gerador soma os tempos. Trechos de ondas usam o
conjunto de inimigos do capítulo e um gerador pseudoaleatório com semente fixa por missão, então o
JSON gerado é sempre o mesmo. Os momentos de cada missão (Ocean Shift, corrente, vento, raios,
glifos, mini-chefe, chefe, bênçãos, registro) são escritos à mão em MISSIONS.

1.40 (plano 09, Pilar C e item I): toda missão (campanha, secretas e a Fossa Hadal) tem 4 trechos com nome
(Descida 0-20%, Escalada 20-50%, Virada 50-80%, Rompimento 80-100%; ops "section" e "checkpoint"). As ondas
saem de uma curva de intensidade (SECTION_CURVE) e do peso das ondas (TIERS: o trecho I só sorteia o peso 1),
com respiros no meio da Escalada, depois de cada chefe de meio de fase e antes do Rompimento. O Ocean Shift
mais perto do meio cai na fronteira Escalada → Virada, e cada missão ganha duas Muralhas (ops "wall_warn" e
"wall"), no fim da Virada e do Rompimento. As missões da s4 (abre com três Ocean Shifts) e as que terminam em
chefe seguem a mesma regra: a Descida da s4 fica sem ondas, e o Rompimento das de chefe termina com a fala, o
chefe e a saída depois da última Muralha. Os modos com roteiro montado na hora (Diário, Sobrevivência, Abismo
e Boss Rush, scripts/core/modes.gd) não têm trechos.

1.44 (plano 09, item P): depois do chefe intermediário de cada missão entra o op "golden_current" (a Corrente
Dourada, 12 s; add_golden), com o andamento da trilha e a coreografia do cardume; o resto do roteiro anda junto.

1.45 (plano 09, item S): toda m2 (c1m2 a c10m2) ganha a Bifurcação (add_fork; scripts/sim/sim_fork.gd): o op "fork"
abre os portões FORK_SECONDS s antes do trecho III, e o trecho III sai em dois ramos com a mesma duração, cada op
marcado "branch": "calm" (Corrente Calma: ondas mais leves) ou "deep" (Corrente Funda: as ondas de antes e uma Muralha
a mais). Os momentos fixos do trecho (chefes, falas, bênçãos, Ocean Shift) ficam sem marca e rodam nos dois.

Uso: python -I tools/gen_missions.py   (escreve data/stages/ e imprime um resumo)
"""
import importlib.util
import json
import pathlib
import random
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "data" / "stages"

# Conjuntos de ondas por capítulo: (inimigo, formação, quantidade, trajetória, parâmetros, extras).
POOLS = {
    1: [
        ("skiff", "line", 5, "straight", {"speed": 74}, {}),
        ("skiff", "column", 6, "sine", {"amp": 34, "freq": 0.5, "speed": 80}, {"interval": 12}),
        ("tide_wasp", "v", 5, "dive", {"side": 1, "amp": 70, "speed": 62}, {"mirror": True, "drop_last": "orb"}),
        ("tide_wasp", "line", 4, "stop_go", {"speed": 70, "stop_y": 140, "hold": 2.5}, {"spacing": 52}),
        ("squid_probe", "line", 3, "stop_go", {"speed": 60, "stop_y": 170, "hold": 2.0}, {"from_depth": True, "spacing": 70}),
        ("sentinel_buoy", "single", 1, "stop_go", {"speed": 40, "stop_y": 100, "hold": 6}, {}),
        ("trawler", "single", 1, "straight", {"speed": 26}, {}),
    ],
    2: [
        ("gold_lance", "line", 4, "stop_go", {"speed": 80, "stop_y": 120, "hold": 2.0}, {"spacing": 54}),
        ("prism_jelly", "line", 3, "sine", {"amp": 40, "freq": 0.25, "speed": 34}, {"spacing": 80}),
        ("coral_turret", "single", 1, "scroll", {"speed": 22}, {"y": -20}),
        ("skiff", "v", 7, "straight", {"speed": 82}, {}),
        ("squid_probe", "column", 4, "sine", {"amp": 50, "freq": 0.3, "speed": 70}, {"interval": 14, "from_depth": True}),
        ("tide_wasp", "v", 5, "dive", {"side": -1, "amp": 80, "speed": 66}, {"mirror": True, "drop_last": "orb"}),
        ("trawler", "single", 1, "straight", {"speed": 28}, {}),
    ],
    3: [
        ("herald", "single", 1, "stop_go", {"speed": 60, "stop_y": 110, "hold": 4}, {}),
        ("phalanx", "v", 5, "straight", {"speed": 60}, {}),
        ("volt_ray", "line", 2, "dive", {"side": 1, "amp": 60, "speed": 50}, {"mirror": True, "spacing": 90}),
        ("spark_swarm", "column", 10, "sine", {"amp": 70, "freq": 0.6, "speed": 110}, {"interval": 6}),
        ("gold_lance", "line", 4, "stop_go", {"speed": 85, "stop_y": 130, "hold": 2.0}, {"spacing": 54, "drop_last": "orb"}),
        ("prism_jelly", "line", 2, "sine", {"amp": 50, "freq": 0.2, "speed": 36}, {"spacing": 100}),
    ],
    4: [
        ("magma_larva", "line", 3, "stop_go", {"speed": 70, "stop_y": 150, "hold": 2.5}, {"spacing": 70, "from_depth": True}),
        ("hunter", "line", 2, "sine", {"amp": 60, "freq": 0.2, "speed": 40}, {"spacing": 110}),
        ("bulwark", "single", 1, "stop_go", {"speed": 40, "stop_y": 90, "hold": 5}, {}),
        ("tide_wasp", "v", 5, "dive", {"side": 1, "amp": 70, "speed": 70}, {"mirror": True, "drop_last": "orb"}),
        ("herald", "single", 1, "stop_go", {"speed": 60, "stop_y": 120, "hold": 4}, {}),
        ("spark_swarm", "column", 10, "sine", {"amp": 70, "freq": 0.6, "speed": 110}, {"interval": 6, "drop_last": "capsule"}),
    ],
    5: [
        ("sower", "single", 1, "stop_go", {"speed": 50, "stop_y": 140, "hold": 5}, {}),
        ("basilica", "single", 1, "scroll", {"speed": 20}, {"y": -40}),
        ("gold_lance", "line", 4, "stop_go", {"speed": 85, "stop_y": 120, "hold": 2.0}, {"spacing": 54, "drop_last": "orb"}),
        ("phalanx", "v", 5, "straight", {"speed": 62}, {"drop_last": "capsule"}),
        ("hunter", "line", 2, "sine", {"amp": 60, "freq": 0.2, "speed": 42}, {"spacing": 110}),
        ("skiff", "v", 7, "straight", {"speed": 86}, {}),
    ],
    6: [
        ("ice_fan", "line", 3, "sine", {"amp": 80, "freq": 0.5, "speed": 60}, {"spacing": 80}),
        ("judge", "single", 1, "stop_go", {"speed": 60, "stop_y": 110, "hold": 4}, {}),
        ("glass_siren", "single", 1, "stop_go", {"speed": 40, "stop_y": 130, "hold": 5}, {"from_depth": True}),
        ("tide_wasp", "v", 5, "dive", {"side": -1, "amp": 80, "speed": 70}, {"mirror": True, "drop_last": "orb"}),
        ("prism_jelly", "line", 3, "sine", {"amp": 40, "freq": 0.25, "speed": 36}, {"spacing": 80, "drop_last": "capsule"}),
    ],
    7: [
        ("aegis", "single", 1, "stop_go", {"speed": 45, "stop_y": 100, "hold": 5}, {}),
        ("nautilus", "single", 1, "sine", {"amp": 50, "freq": 0.15, "speed": 26}, {}),
        ("gold_lance", "line", 4, "stop_go", {"speed": 85, "stop_y": 130, "hold": 2.0}, {"spacing": 54, "drop_last": "orb"}),
        ("volt_ray", "line", 2, "dive", {"side": 1, "amp": 60, "speed": 50}, {"mirror": True, "spacing": 90}),
        ("phalanx", "v", 5, "straight", {"speed": 64}, {"drop_last": "capsule"}),
    ],
    8: [
        ("trireme", "single", 1, "scroll", {"speed": 18}, {"y": -40}),
        ("bulwark", "single", 1, "stop_go", {"speed": 40, "stop_y": 90, "hold": 5}, {}),
        ("hunter", "line", 2, "sine", {"amp": 60, "freq": 0.2, "speed": 44}, {"spacing": 110}),
        ("spark_swarm", "column", 12, "sine", {"amp": 80, "freq": 0.6, "speed": 115}, {"interval": 6, "drop_last": "capsule"}),
        ("ice_fan", "line", 3, "sine", {"amp": 80, "freq": 0.5, "speed": 62}, {"spacing": 80, "drop_last": "orb"}),
        ("squid_probe", "column", 4, "sine", {"amp": 50, "freq": 0.3, "speed": 72}, {"interval": 14, "from_depth": True}),
    ],
    9: [
        ("protocol_shard", "single", 1, "stop_go", {"speed": 55, "stop_y": 120, "hold": 4}, {}),
        ("protocol_shard", "line", 2, "sine", {"amp": 50, "freq": 0.2, "speed": 34}, {"spacing": 120}),
        ("herald", "single", 1, "stop_go", {"speed": 60, "stop_y": 110, "hold": 4}, {}),
        ("glass_siren", "single", 1, "stop_go", {"speed": 40, "stop_y": 130, "hold": 5}, {}),
        ("tide_wasp", "v", 5, "dive", {"side": 1, "amp": 80, "speed": 72}, {"mirror": True, "drop_last": "orb"}),
        ("spark_swarm", "column", 10, "sine", {"amp": 70, "freq": 0.6, "speed": 115}, {"interval": 6, "drop_last": "capsule"}),
    ],
    # Capítulo bônus (pós-lançamento): Fossa Hadal, criaturas das três facções que o Protocolo deixou no fundo.
    10: [
        ("nautilus", "single", 1, "sine", {"amp": 50, "freq": 0.15, "speed": 28}, {}),
        ("squid_probe", "column", 4, "sine", {"amp": 50, "freq": 0.3, "speed": 72}, {"interval": 14, "from_depth": True}),
        ("glass_siren", "single", 1, "stop_go", {"speed": 40, "stop_y": 130, "hold": 5}, {"from_depth": True}),
        ("prism_jelly", "line", 3, "sine", {"amp": 40, "freq": 0.25, "speed": 36}, {"spacing": 80, "drop_last": "capsule"}),
        ("protocol_shard", "single", 1, "stop_go", {"speed": 55, "stop_y": 120, "hold": 4}, {}),
        ("tide_wasp", "v", 5, "dive", {"side": -1, "amp": 80, "speed": 72}, {"mirror": True, "drop_last": "orb"}),
        ("magma_larva", "line", 3, "stop_go", {"speed": 70, "stop_y": 150, "hold": 2.5}, {"spacing": 70, "from_depth": True}),
    ],
}
XS = [0.25, 0.35, 0.5, 0.65, 0.75]
# Peso de cada onda dos conjuntos (1.40, plano 09, Pilar C), na ordem de POOLS: 1 básico, 2 médio, 3 pesado. O trecho
# I só sorteia do 1, o II entra com o 2 e o III e o IV misturam tudo. Fica fora das tuplas: escort() e objective_spec()
# escolhem nos conjuntos pela posição e não podem mudar.
TIERS = {
    1: [1, 1, 2, 2, 2, 3, 3],
    2: [2, 2, 3, 1, 1, 1, 3],
    3: [3, 2, 3, 1, 1, 2],
    4: [1, 2, 3, 1, 3, 2],
    5: [3, 3, 1, 2, 2, 1],
    6: [2, 3, 3, 1, 1],
    7: [3, 3, 1, 2, 1],
    8: [3, 3, 2, 1, 2, 1],
    9: [3, 2, 3, 3, 1, 1],
    10: [3, 1, 3, 2, 3, 1, 2],
}
# Maior peso sorteado em cada trecho (I, II, III, IV).
SECTION_TIER = (1, 2, 3, 3)
# Trechos de ondas esticados para cada missão durar de 2 a 5 min (plano mestre 5), já contando os chefes de meio
# de fase (o roteiro pausa enquanto eles lutam).
FILL_BASE = 1.15
FILL_SCALE = FILL_BASE
# Nas missões que terminam em chefe os trechos são mais curtos, mas com as mesmas ondas (mais densos).
DENSITY_BOOST = 1.0
# Passo entre ondas (s) na intensidade 1 e densidade 1 (o fill() uniforme de antes da 1.40).
WAVE_STEP = 3.6
HEAVY = ("trawler", "herald", "coral_turret")
MARKED = ("sentinel_buoy", "trawler", "coral_turret", "herald", "volt_ray", "basilica", "bulwark", "sower", "judge",
          "aegis", "nautilus", "trireme", "glass_siren")


def wave(enemy, formation, count, path, params, x, **extra):
    ev = {"op": "wave", "enemy": enemy, "formation": formation, "count": count, "x": x, "path": path,
          "params": dict(params)}
    ev.update(extra)
    return ev


class Fill:
    """Trecho de ondas ainda sem ondas: o script() as sorteia depois de saber onde ele cai na missão (curva de
    intensidade e peso do trecho). A duração já sai aqui, igual à do fill() uniforme de antes."""

    def __init__(self, chapter: int, density: float, depth: bool, split: bool = False):
        self.chapter = chapter
        self.density = density
        self.depth = depth
        # Primeira parte de um trecho partido numa fronteira: o fim dela não é corte para os chefes de meio de fase
        # (eles seguem caindo onde caíam antes dos trechos).
        self.split = split


def fill(chapter: int, seconds: float, rng: random.Random, density: float = 1.0, depth: bool = False):
    """Trecho de ondas do capítulo (as ondas saem em script(), pela curva de intensidade)."""
    return seconds * FILL_SCALE, Fill(chapter, density, depth)


def pool_wave(chapter: int, rng: random.Random, max_tier: int, depth: bool) -> dict:
    """Uma onda sorteada do conjunto do capítulo, só entre as de peso até `max_tier`."""
    options = [w for w, tier in zip(POOLS[chapter], TIERS[chapter]) if tier <= max_tier]
    enemy, formation, count, path, params, extra = rng.choice(options)
    kw = dict(extra)
    if depth and "from_depth" not in kw and formation != "single":
        kw["from_depth"] = True
    x = rng.choice(XS) if formation in ("single", "column") else 0.5
    if "spacing" not in kw and formation in ("line", "v"):
        kw["spacing"] = 36
    if enemy in MARKED:
        kw.setdefault("marked", True)
    return wave(enemy, formation, count, path, params, x, **kw)


def beat(seconds, events):
    return seconds, [(round(t, 2), ev) for t, ev in events]


def dialogue(id_):
    return {"op": "dialogue", "id": id_}


MISSIONS = {
    "c1m1": dict(chapter=1, name="stage.c1m1", music="flow_tactical_combat", backdrop="ocean", scroll=22,
                 objective={"type": "log", "text_key": "objective.log"}, tutorial=True,
                 beats=lambda r: [beat(2, [(0.5, dialogue("c1m1_intro"))]), fill(1, 26, r, 0.8),
                                  beat(4, [(0.5, {"op": "blessing"})]), fill(1, 14, r, 0.9),
                                  beat(2, [(0.0, dialogue("c1m1_shift"))]),
                                  beat(10, [(0.0, {"op": "ocean_shift", "to": "ruins", "warn": 2.0, "duration": 8.0})]),
                                  fill(1, 18, r, 0.9, True), beat(3, [(0.0, {"op": "log", "x": 0.3})]),
                                  fill(1, 16, r, 1.0, True), beat(4, [(0.5, {"op": "blessing"})]),
                                  fill(1, 18, r, 1.1), beat(4, [(0.0, {"op": "end"})])]),
    "c1m2": dict(chapter=1, name="stage.c1m2", music="flow_tactical_combat", backdrop="ocean", scroll=24,
                 objective={"type": "miniboss_time", "seconds": 50, "text_key": "objective.miniboss_time"},
                 beats=lambda r: [fill(1, 24, r, 1.0), beat(4, [(0.5, {"op": "blessing"})]),
                                  beat(10, [(0.0, {"op": "ocean_shift", "to": "ruins", "warn": 2.0, "duration": 6.0})]),
                                  fill(1, 22, r, 1.1, True), beat(3, [(0.0, {"op": "log", "x": 0.7})]),
                                  fill(1, 18, r, 1.1), beat(4, [(0.5, {"op": "blessing"})]),
                                  beat(4, [(0.0, dialogue("c1m1_breath"))]),
                                  beat(3, [(0.0, {"op": "miniboss", "id": "tidebreaker"})]),
                                  fill(1, 10, r, 0.9), beat(4, [(0.0, {"op": "end"})])]),
    "c1m3": dict(chapter=1, name="stage.c1m3", music="flow_tactical_combat", backdrop="ocean", scroll=26,
                 objective={"type": "chain", "count": 40, "text_key": "objective.chain"},
                 beats=lambda r: [fill(1, 20, r, 1.1), beat(10, [(0.0, {"op": "ocean_shift", "to": "ruins", "warn": 2.0, "duration": 6.0})]),
                                  fill(1, 18, r, 1.2, True), beat(4, [(0.5, {"op": "blessing"})]),
                                  beat(8, [(0.0, {"op": "ocean_shift", "to": "flood", "warn": 2.0, "duration": 5.0})]),
                                  fill(1, 22, r, 1.25), beat(3, [(0.0, {"op": "log", "x": 0.5})]),
                                  beat(4, [(0.5, {"op": "blessing"})]), fill(1, 24, r, 1.3, True),
                                  beat(4, [(0.0, {"op": "end"})])]),
    "c2m1": dict(chapter=2, name="stage.c2m1", music="flow_tactical_combat", backdrop="atlantis", scroll=20,
                 objective={"type": "secret", "text_key": "objective.secret"},
                 secret={"glyphs": 3, "mission": "s1"},
                 beats=lambda r: [beat(2, [(0.5, dialogue("c2_intro"))]), fill(2, 20, r, 0.9),
                                  beat(8, [(0.0, {"op": "current", "dx": 1, "strength": 34, "duration": 8.0})]),
                                  fill(2, 14, r, 1.0), beat(4, [(0.5, {"op": "blessing"})]),
                                  beat(14, [(0.0, wave("glyph", "single", 1, "scroll", {"speed": 22}, 0.2, glyph=0, y=-20)),
                                            (4.0, wave("glyph", "single", 1, "scroll", {"speed": 22}, 0.8, glyph=1, y=-20)),
                                            (8.0, wave("glyph", "single", 1, "scroll", {"speed": 22}, 0.5, glyph=2, y=-20))]),
                                  fill(2, 18, r, 1.0), beat(8, [(0.0, {"op": "current", "dx": -1, "strength": 38, "duration": 8.0})]),
                                  beat(3, [(0.0, {"op": "log", "x": 0.4})]), beat(4, [(0.5, {"op": "blessing"})]),
                                  fill(2, 20, r, 1.1), beat(4, [(0.0, {"op": "end"})])]),
    "c2m2": dict(chapter=2, name="stage.c2m2", music="flow_tactical_combat", backdrop="atlantis", scroll=22,
                 objective={"type": "miniboss_time", "seconds": 55, "text_key": "objective.miniboss_time_coral"},
                 beats=lambda r: [fill(2, 26, r, 1.0), beat(4, [(0.5, {"op": "blessing"})]),
                                  beat(8, [(0.0, {"op": "current", "dx": 1, "strength": 40, "duration": 7.0})]),
                                  fill(2, 22, r, 1.15), beat(3, [(0.0, {"op": "log", "x": 0.6})]),
                                  beat(4, [(0.5, {"op": "blessing"})]), fill(2, 12, r, 1.0),
                                  beat(3, [(0.0, {"op": "miniboss", "id": "coral_guardian"})]),
                                  fill(2, 10, r, 1.0), beat(4, [(0.0, {"op": "end"})])]),
    "c2m3": dict(chapter=2, name="stage.c2m3", music="flow_tactical_combat", backdrop="atlantis", scroll=20,
                 objective={"type": "no_bomb", "text_key": "objective.no_bomb"},
                 beats=lambda r: [fill(2, 24, r, 1.1), beat(4, [(0.5, {"op": "blessing"})]),
                                  beat(10, [(0.0, {"op": "ocean_shift", "to": "ruins", "warn": 2.0, "duration": 6.0})]),
                                  fill(2, 22, r, 1.2, True), beat(3, [(0.0, {"op": "log", "x": 0.5})]),
                                  beat(4, [(0.5, {"op": "blessing"})]), beat(4, [(0.0, dialogue("c1m1_boss"))]),
                                  beat(2, [(0.0, {"op": "boss", "id": "kraken_engine"})]), beat(2, [(0.0, {"op": "end"})])]),
    "c3m1": dict(chapter=3, name="stage.c3m1", music="flow_tactical_combat", backdrop="storm", scroll=26,
                 objective={"type": "grazes", "count": 80, "text_key": "objective.grazes"},
                 beats=lambda r: [beat(2, [(0.5, dialogue("c3_intro"))]), fill(3, 20, r, 1.0),
                                  beat(10, [(0.0, {"op": "wind", "dx": 1, "strength": 30, "duration": 10.0}),
                                            (2.0, {"op": "lightning", "x": 0.3}), (5.0, {"op": "lightning", "x": 0.7})]),
                                  fill(3, 16, r, 1.1), beat(4, [(0.5, {"op": "blessing"})]),
                                  beat(10, [(0.0, {"op": "lightning", "x": 0.5}), (2.5, {"op": "lightning", "x": 0.2}),
                                            (2.5, {"op": "lightning", "x": 0.8}), (6.0, {"op": "lightning", "x": 0.5})]),
                                  fill(3, 18, r, 1.15), beat(3, [(0.0, {"op": "log", "x": 0.25})]),
                                  beat(4, [(0.5, {"op": "blessing"})]),
                                  beat(10, [(0.0, {"op": "wind", "dx": -1, "strength": 34, "duration": 10.0})]),
                                  fill(3, 16, r, 1.2), beat(4, [(0.0, {"op": "end"})])]),
    "c3m2": dict(chapter=3, name="stage.c3m2", music="flow_tactical_combat", backdrop="storm", scroll=26, stretch=1.1,
                 objective={"type": "miniboss_time", "seconds": 55, "text_key": "objective.miniboss_time_storm"},
                 beats=lambda r: [fill(3, 24, r, 1.1), beat(4, [(0.5, {"op": "blessing"})]),
                                  beat(10, [(0.0, {"op": "wind", "dx": 1, "strength": 34, "duration": 9.0}),
                                            (3.0, {"op": "lightning", "x": 0.4})]),
                                  fill(3, 20, r, 1.2), beat(3, [(0.0, {"op": "log", "x": 0.75})]),
                                  beat(4, [(0.5, {"op": "blessing"})]),
                                  beat(3, [(0.0, {"op": "miniboss", "id": "storm_eye"})]),
                                  fill(3, 10, r, 1.0), beat(4, [(0.0, {"op": "end"})])]),
    "c3m3s": dict(chapter=3, name="stage.c3m3s", music="flow_tactical_combat", backdrop="storm", scroll=28,
                  route="surface", objective={"type": "score", "count": 60000, "text_key": "objective.score"},
                  beats=lambda r: [fill(3, 26, r, 1.15), beat(4, [(0.5, {"op": "blessing"})]),
                                   beat(10, [(0.0, {"op": "wind", "dx": 1, "strength": 36, "duration": 10.0})]),
                                   fill(3, 24, r, 1.25), beat(3, [(0.0, {"op": "log", "x": 0.5})]),
                                   beat(4, [(0.5, {"op": "blessing"})]), fill(3, 22, r, 1.3),
                                   beat(4, [(0.0, {"op": "end"})])]),
    "c3m3a": dict(chapter=3, name="stage.c3m3a", music="flow_tactical_combat", backdrop="atlantis", scroll=24,
                  route="abyss", score_mult=1.5, stretch=1.15, objective={"type": "chain", "count": 50, "text_key": "objective.chain_50"},
                  beats=lambda r: [fill(2, 24, r, 1.3, True), beat(4, [(0.5, {"op": "blessing"})]),
                                   beat(8, [(0.0, {"op": "current", "dx": -1, "strength": 44, "duration": 8.0})]),
                                   fill(3, 24, r, 1.35, True), beat(3, [(0.0, {"op": "log", "x": 0.3})]),
                                   beat(4, [(0.5, {"op": "blessing"})]), fill(2, 22, r, 1.4, True),
                                   beat(4, [(0.0, {"op": "end"})])]),
    "s1": dict(chapter=2, name="stage.s1", music="flow_tactical_combat", backdrop="atlantis", scroll=18,
               weapon_lock="railgun", secret_mission=True, stretch=1.25, objective={"type": "log", "text_key": "objective.log"},
               beats=lambda r: [beat(2, [(0.5, dialogue("s1_intro"))]), fill(2, 34, r, 1.0, True),
                                beat(4, [(0.5, {"op": "blessing"})]), beat(3, [(0.0, {"op": "log", "x": 0.5})]),
                                fill(2, 34, r, 1.2, True), beat(4, [(0.0, {"op": "end"})])]),
}


def hazard(kind, xs, gap=2.5, width=26):
    """Colunas de perigo com aviso (raio, lava, gelo, detritos) em sequência."""
    return [(k * gap, {"op": "lightning", "kind": kind, "x": x, "width": width}) for k, x in enumerate(xs)]


def capsules(*xs):
    return [(k * 3.0, {"op": "capsule", "x": x}) for k, x in enumerate(xs)]


def glyphs(mission):
    return [(0.0, wave("glyph", "single", 1, "scroll", {"speed": 22}, 0.2, glyph=0, y=-20)),
            (4.0, wave("glyph", "single", 1, "scroll", {"speed": 22}, 0.8, glyph=1, y=-20)),
            (8.0, wave("glyph", "single", 1, "scroll", {"speed": 22}, 0.5, glyph=2, y=-20))]


def chapter_mission(ch, moment, extra=None, density=1.0, end=None, depth=False):
    """Missão comum: abertura, ondas, momento da fase, bênção, registro, ondas, (extra), bênção, fim."""
    def beats(r):
        out = [fill(ch, 20, r, density, depth), beat(4, [(0.5, {"op": "blessing"})]), beat(12, moment),
               fill(ch, 18, r, density * 1.1, depth), beat(3, [(0.0, {"op": "log", "x": 0.3 + 0.4 * r.random()})]),
               beat(6, capsules(0.3, 0.7)), fill(ch, 16, r, density * 1.15, depth)]
        if extra:
            out += extra(r)
        out += [beat(4, [(0.5, {"op": "blessing"})])]
        out += end(r) if end else [fill(ch, 14, r, density * 1.2, depth), beat(4, [(0.0, {"op": "end"})])]
        return out
    return beats


def boss_end(boss_id, line):
    return lambda r: [beat(4, [(0.0, dialogue(line))]), beat(2, [(0.0, {"op": "boss", "id": boss_id})]),
                      beat(2, [(0.0, {"op": "end"})])]


def mini_end(ch, boss_id):
    return lambda r: [beat(3, [(0.0, {"op": "miniboss", "id": boss_id})]), fill(ch, 10, r, 1.0),
                      beat(4, [(0.0, {"op": "end"})])]


## Trilha por capítulo (redesenho 1.6, .ai/05-pesquisa-redesign-ui-gameplay.md): cada mar com cara própria.
CHAPTER_MUSIC = {
    1: "flow_tactical_combat", 2: "fardifferent_temples", 3: "fardifferent_another_step_back",
    4: "bogart_cyber_power", 5: "bogart_neon_action", 6: "dancramp_cyber_side_scroller",
    7: "davidkbd_plasma_storm", 8: "davidkbd_orbital_assault", 9: "davidkbd_binary_chaos",
    10: "fardifferent_ritual",
}
BACKDROP = {4: "volcanic", 5: "city", 6: "ice", 7: "stratosphere", 8: "orbit", 9: "core"}
MOMENT = {
    4: hazard("lava", [0.2, 0.8, 0.5, 0.35, 0.65]),
    # Escolta atlante (scripts/sim/ally_escort.gd): dois cruzadores aliados voam ao lado da nave por 10 s.
    5: [(0.0, {"op": "escort", "duration": 10})],
    6: hazard("icefall", [0.3, 0.7, 0.5, 0.15, 0.85], gap=2.0, width=20),
    7: [(0.0, {"op": "gravity_breach", "dx": 1, "dy": 0, "strength": 30, "duration": 10})],
    8: hazard("debris", [0.25, 0.75, 0.5, 0.4, 0.6], gap=2.0, width=22),
    9: [(0.0, {"op": "gravity_breach", "dx": 0, "dy": 1, "strength": 34, "duration": 10, "flip": True})],
}


def add_chapter(ch, mini_id, boss=None, boss_line="", glyph_secret=""):
    music = "flow_tactical_combat"
    obj_route = {"type": "rescue", "count": 6, "text_key": "objective.rescue"}
    m1 = dict(chapter=ch, name=f"stage.c{ch}m1", music=music, backdrop=BACKDROP[ch], scroll=24,
              objective={"type": "secret", "text_key": "objective.secret"} if glyph_secret else
              {"type": "capsule_combo", "count": 4, "text_key": "objective.capsule_combo"},
              beats=chapter_mission(ch, MOMENT[ch], extra=(lambda r: [beat(14, glyphs(""))]) if glyph_secret else None))
    if glyph_secret:
        m1["secret"] = {"glyphs": 3, "mission": glyph_secret}
    MISSIONS[f"c{ch}m1"] = m1
    MISSIONS[f"c{ch}m2"] = dict(chapter=ch, name=f"stage.c{ch}m2", music=music, backdrop=BACKDROP[ch], scroll=24,
                                objective={"type": "miniboss_time", "seconds": 60,
                                           "text_key": f"objective.miniboss_{mini_id}"},
                                beats=chapter_mission(ch, MOMENT[ch], density=1.1, end=mini_end(ch, mini_id)))
    if ch == 9:
        MISSIONS["c9m3"] = dict(chapter=9, name="stage.c9m3", music=music, backdrop="core", scroll=22,
                                objective={"type": "boss_time", "seconds": 150, "text_key": "objective.boss_time"},
                                beats=chapter_mission(9, MOMENT[9], density=1.2, end=boss_end(boss, boss_line)))
        return
    end = boss_end(boss, boss_line) if boss else None
    for route, mult, dens, depth in (("s", 1.0, 1.15, False), ("a", 1.5, 1.35, True)):
        spec = dict(chapter=ch, name=f"stage.c{ch}m3{route}", music=music,
                    backdrop=BACKDROP[ch] if route == "s" else "atlantis", scroll=26,
                    route="surface" if route == "s" else "abyss",
                    objective=obj_route if route == "s" else {"type": "chain", "count": 50,
                                                              "text_key": "objective.chain_50"},
                    beats=chapter_mission(ch, MOMENT[ch], density=dens, end=end, depth=depth))
        if mult != 1.0:
            spec["score_mult"] = mult
        MISSIONS[f"c{ch}m3{route}"] = spec


add_chapter(4, "forge", glyph_secret="s2")
add_chapter(5, "architect", boss="sky_leviathan", boss_line="sky_leviathan_intro")
add_chapter(6, "ice_queen", glyph_secret="s3")
add_chapter(7, "steel_albatross", boss="poseidon_prime", boss_line="poseidon_intro")
add_chapter(8, "orbital_gate", glyph_secret="s4")
add_chapter(9, "orbital_gate", boss="leviathan_protocol", boss_line="protocol_intro")
# O capítulo 9 não tem mini-chefe próprio: a 9-2 é a travessia do núcleo, com Gravity Breach alternada.
MISSIONS["c9m2"] = dict(chapter=9, name="stage.c9m2", music="flow_tactical_combat", backdrop="core", scroll=26,
                        objective={"type": "grazes", "count": 120, "text_key": "objective.grazes_120"},
                        beats=chapter_mission(9, MOMENT[9], density=1.25,
                                              extra=lambda r: [beat(12, [(0.0, {"op": "gravity_breach", "dx": 1, "dy": 0,
                                                                                 "strength": 36, "duration": 10,
                                                                                 "flip": True})])]))
MISSIONS["s2"] = dict(chapter=4, name="stage.s2", music="flow_tactical_combat", backdrop="volcanic", scroll=20,
                      dark=True, secret_mission=True, stretch=1.5, objective={"type": "log", "text_key": "objective.log"},
                      beats=lambda r: [beat(2, [(0.5, dialogue("s2_intro"))]), fill(4, 30, r, 0.9),
                                       beat(4, [(0.5, {"op": "blessing"})]), beat(3, [(0.0, {"op": "log", "x": 0.6})]),
                                       fill(4, 30, r, 1.0), beat(4, [(0.0, {"op": "end"})])])
MISSIONS["s3"] = dict(chapter=6, name="stage.s3", music="flow_tactical_combat", backdrop="ice", scroll=20,
                      secret_mission=True, stretch=1.5, objective={"type": "log", "text_key": "objective.log"},
                      beats=lambda r: [beat(2, [(0.5, dialogue("s3_intro"))]),
                                       beat(1, [(0.0, {"op": "gravity_breach", "dx": 0, "dy": -1, "strength": 24,
                                                       "duration": 150})]),
                                       fill(6, 30, r, 0.9), beat(4, [(0.5, {"op": "blessing"})]),
                                       beat(3, [(0.0, {"op": "log", "x": 0.4})]), fill(6, 30, r, 1.0),
                                       beat(4, [(0.0, {"op": "end"})])])
MISSIONS["s4"] = dict(chapter=8, name="stage.s4", music="flow_tactical_combat", backdrop="atlantis", scroll=20,
                      secret_mission=True, stretch=1.2, objective={"type": "log", "text_key": "objective.log"},
                      beats=lambda r: [beat(2, [(0.5, dialogue("s4_intro"))])] + [
                          beat(16, [(0.0, {"op": "ocean_shift", "to": "ruins" if k % 2 == 0 else "flood", "warn": 2.0,
                                           "duration": 6.0}), (8.0, {"op": "capsule", "x": 0.3 + 0.1 * k})])
                          for k in range(3)] + [fill(8, 24, r, 1.0), beat(3, [(0.0, {"op": "log", "x": 0.5})]),
                                                beat(4, [(0.5, {"op": "blessing"})]), fill(8, 20, r, 1.1),
                                                beat(4, [(0.0, {"op": "end"})])])

# Capítulo 10 (bônus): Fossa Hadal. Escuridão com sonar, correntes e fontes térmicas; Pescador Abissal e a
# Matriarca Hadal. Abre depois da 9-3, com qualquer final.
HADAL = [(0.0, {"op": "current", "dx": 1, "strength": 30, "duration": 8.0}), (2.0, {"op": "lightning", "x": 0.3}),
         (5.0, {"op": "lightning", "x": 0.7}), (8.0, {"op": "lightning", "x": 0.5})]
MISSIONS["c10m1"] = dict(chapter=10, name="stage.c10m1", music="flow_tactical_combat", backdrop="hadal", scroll=20,
                         dark=True, objective={"type": "log", "text_key": "objective.log"},
                         beats=lambda r: [beat(2, [(0.5, dialogue("c10_intro"))]), fill(10, 22, r, 0.9),
                                          beat(4, [(0.5, {"op": "blessing"})]),
                                          beat(8, [(0.0, {"op": "ocean_shift", "to": "flood", "warn": 2.0,
                                                          "duration": 6.0})]),
                                          fill(10, 18, r, 1.0, True), beat(3, [(0.0, {"op": "log", "x": 0.6})]),
                                          beat(6, capsules(0.3, 0.7)), fill(10, 16, r, 1.1),
                                          beat(4, [(0.5, {"op": "blessing"})]), fill(10, 16, r, 1.15),
                                          beat(4, [(0.0, {"op": "end"})])])
MISSIONS["c10m2"] = dict(chapter=10, name="stage.c10m2", music="flow_tactical_combat", backdrop="hadal", scroll=22,
                         objective={"type": "miniboss_time", "seconds": 60,
                                    "text_key": "objective.miniboss_hadal_angler"},
                         beats=chapter_mission(10, HADAL, density=1.1, end=mini_end(10, "hadal_angler")))
MISSIONS["c10m3"] = dict(chapter=10, name="stage.c10m3", music="flow_tactical_combat", backdrop="hadal", scroll=22,
                         objective={"type": "boss_time", "seconds": 150, "text_key": "objective.boss_time"},
                         beats=chapter_mission(10, HADAL, density=1.2, end=boss_end("hadal_matriarch", "hadal_intro")))
# Quanto do tempo das muralhas sai das ondas do fim (build), quando a tentativa padrão não serve. Medido com
# tests/boss_timing.gd e a campanha da economia (bot, semente 7): na c3m2 a de 0,55 perde para o Olho da Tormenta.
MISSIONS["c3m2"]["shrink"] = (0.4,)


def _mid_module():
    spec = importlib.util.spec_from_file_location("gen_bosses_mid", ROOT / "tools" / "gen_bosses_mid.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


MID = _mid_module()
# Chefe intermediário do capítulo, na ordem de gen_bosses_mid.mids().
MID_OF = {1: "harpoon_trawler", 2: "pearl_oracle", 3: "thunder_manta", 4: "magma_crab", 5: "spire_warden",
          6: "frost_serpent", 7: "storm_carrier", 8: "satellite_hydra", 9: "protocol_sentinel", 10: "abyss_jelly"}
# Onde entram os chefes de meio de fase (fração do roteiro), na ordem de prioridade: o chefe intermediário
# primeiro (toda fase tem um), depois as duas elites.
BOSS_MARKS = ((0.5, "mid"), (0.25, "elite_a"), (0.75, "elite_b"))
# Distância mínima (fração do roteiro) entre dois chefes, e de um chefe ao fim da fase.
BOSS_GAP = 0.1
# Um corte entre trechos de ondas vale mais que o meio de um trecho (a onda em curso termina antes do chefe).
INSIDE_FILL_COST = 0.06


def place_bosses(chapter: int, events: list, cuts: list, length: float) -> None:
    """Põe o chefe intermediário perto de 1/2 do roteiro e as elites perto de 1/4 e 3/4, longe dos chefes que a
    missão já tem e do fim. Prefere os cortes entre trechos de ondas; se não houver um livre, entra entre duas
    ondas. O roteiro pausa enquanto o chefe luta, então o que vem depois só começa quando ele cai."""
    first, second = MID.elites_of(chapter)
    ids = {"mid": f"mid_{MID_OF[chapter]}", "elite_a": f"elite_{first}_c{chapter}",
           "elite_b": f"elite_{second}_c{chapter}"}
    taken = [e["t"] / length for e in events if e["op"] in ("boss", "miniboss")] + [1.0]
    # Ritmo de 2 a 5,5 min: com chefe de ato, só o chefe intermediário; com o mini-chefe do capítulo, ele e uma elite.
    own = {e["op"] for e in events if e["op"] in ("boss", "miniboss")}
    marks = BOSS_MARKS[:1] if "boss" in own else BOSS_MARKS[:2] if own else BOSS_MARKS
    inside = sorted({e["t"] for e in events if e["op"] == "wave" and e.get("enemy") != "glyph" and not e.get("wall")}
                    - set(cuts))
    for mark, kind in marks:
        options = [(c, 0.0) for c in cuts] + [(c, INSIDE_FILL_COST) for c in inside]
        options = [o for o in options if all(abs(o[0] / length - x) >= BOSS_GAP for x in taken)]
        if not options:
            continue
        cut = min(options, key=lambda o: abs(o[0] / length - mark) + o[1])[0]
        taken.append(cut / length)
        events.append({"op": "miniboss", "id": ids[kind], "t": round(cut - 0.05, 2)})
        for k in range(2 if kind == "mid" else 1):
            events.append(dict(escort(chapter, k), t=round(cut - 0.6 + 0.2 * k, 2)))
    events.sort(key=lambda e: e["t"])


def escort(chapter: int, k: int) -> dict:
    """Escolta que entra com o chefe: a primeira formação de 4+ naves do capítulo (o chefe intermediário traz
    duas, em lados opostos)."""
    enemy, formation, count, path, params, extra = [w for w in POOLS[chapter]
                                                    if w[1] in ("line", "v", "column") and w[2] >= 4][0]
    kw = {key: v for key, v in extra.items() if key not in ("drop_last",)}
    kw.setdefault("spacing", 36)
    x = (0.3, 0.7)[k] if formation == "column" else 0.5
    return wave(enemy, formation, count, path, params, x, escort=True, **kw)


# Missões que já terminam em chefe têm os trechos de ondas mais curtos (a luta do fim já é longa).
BOSS_MISSION_FILL = 0.85


# Trechos (1.40, plano 09, Pilar C): quatro por missão, cada um com o nome em section.<missão>.<1..4> (i18n). Começo de
# cada um em fração da fase; a fronteira que cair dentro de um momento fixo (fala, bênção, perigo...) vai para a borda
# mais perto dele, e a que cair num trecho de ondas o parte em dois.
SECTION_STARTS = (0.0, 0.2, 0.5, 0.8)
# Curva de intensidade (ondas por segundo, relativa à densidade da missão) no começo e no fim de cada trecho: Descida,
# Escalada, Virada e Rompimento.
SECTION_CURVE = ((0.6, 0.8), (0.8, 1.1), (1.0, 1.3), (1.3, 1.3))
# Respiro (s sem ondas): no meio da Escalada, depois de cada chefe de meio de fase e antes do Rompimento.
BREATHER = 2.5
# Muralha (plano 09, item I): onda densa autoral no pico da Virada (WALL_SECONDS[0]) e do Rompimento ([1]). Entra no
# roteiro como um momento próprio, no fim do último trecho de ondas de cada um: o aviso (op "wall_warn"; a Sim toca a
# trompa e a faixa), WALL_WARN s de calma, o op "wall" e uma formação a cada WALL_STEP s, só dos pesos 1 e 2 do
# capítulo. A da Virada termina com o respiro de antes do Rompimento. Cada missão fica ~25 s mais longa.
WALL_SECONDS = (9.0, 10.0)
WALL_WARN = 3.0
WALL_STEP = 1.0
# Folga depois da última onda da muralha (a vista fecha a faixa "muralha rompida").
WALL_AFTER = 0.5
# Quanto do tempo das muralhas sai das ondas do fim, nas tentativas de build() (1 = todo, 0 = a missão alonga).
SHRINKS = (1.0, 0.85, 0.7, 0.55, 0.4, 0.25, 0.0)
# Ondas (s) do trecho IV antes do fecho com o chefe da própria missão, e a menor Virada (s) antes dele.
OWN_FINALE_LEAD = 6.0
MIN_VIRADA = 12.0
# Trechos de ondas que encolhem para dar o tempo das muralhas: os que começam depois desta fração do meio da fase.
LATE_FILLS = 0.9
# Ops de trecho num instante só deles: o roteiro ordena por tempo (sort_custom não é estável) e o trecho precisa
# abrir antes da primeira onda dele.
SECTION_OPS = ("section", "checkpoint", "wall_warn", "wall", "golden_current", "fork")

# Corrente Dourada (1.44, plano 09 item P; scripts/sim/sim_golden.gd): GOLDEN_LEAD s depois do chefe intermediário
# (o roteiro só anda depois que ele cai) abre uma janela de GOLDEN_SECONDS s sem ondas. Se o jogador venceu o trecho
# II sem perder casco, um cardume de peixes-luz dourados nada nela (coreografia de data/golden_currents.json, no
# andamento da trilha); senão, é só um respiro. Tudo depois do chefe anda GOLDEN_LEAD + GOLDEN_SECONDS s, e o respiro
# de depois do chefe (add_breathers) fica para depois da corrente.
GOLDEN_SECONDS = 12.0
GOLDEN_LEAD = 1.0
GOLDEN_PATTERNS = [row["id"] for row in json.loads((ROOT / "data" / "golden_currents.json").read_text(encoding="utf-8"))]
MUSIC_TRACKS = json.loads((ROOT / "data" / "music.json").read_text(encoding="utf-8"))["tracks"]
# Andamento do cardume: o BPM medido da trilha levado para GOLDEN_TEMPO (as coreografias foram feitas para ele) pelo
# primeiro fator que cabe; trilha sem grade de tempo estável (data/music.json "grid") usa GOLDEN_FALLBACK_BPM.
GOLDEN_TEMPO = (96.0, 144.0)
GOLDEN_FACTORS = (1.0, 2.0, 1.5, 0.75, 0.5)
GOLDEN_FALLBACK_BPM = 120.0


def _segments_at(segs: list, at: float) -> tuple:
    """Índice do pedaço que contém `at` e o começo dele."""
    t = 0.0
    for k, (seconds, _) in enumerate(segs):
        if at < t + seconds:
            return k, t
        t += seconds
    return len(segs) - 1, t - segs[-1][0]


def _cut(segs: list, at: float) -> tuple:
    """Fronteira em `at`: parte o trecho de ondas ali ou, num momento fixo, vai para a borda mais perto dele.
    Devolve os pedaços e o instante da fronteira."""
    k, t0 = _segments_at(segs, at)
    seconds, body = segs[k]
    if isinstance(body, Fill):
        if at - t0 < 0.5 or t0 + seconds - at < 0.5:
            edge = t0 if at - t0 < t0 + seconds - at else t0 + seconds
            return segs, round(edge, 2)
        first = Fill(body.chapter, body.density, body.depth, True)
        return segs[:k] + [(at - t0, first), (t0 + seconds - at, body)] + segs[k + 1:], round(at, 2)
    edge = t0 if at - t0 <= t0 + seconds - at else t0 + seconds
    return segs, round(edge, 2)


def _move_shift(segs: list, length: float) -> list:
    """O Ocean Shift mais perto do meio vai para a fronteira Escalada → Virada (sem passar por outro Ocean Shift)."""
    def has_shift(body):
        return not isinstance(body, Fill) and any(ev["op"] == "ocean_shift" for _, ev in body)
    starts, t = [], 0.0
    for seconds, body in segs:
        starts.append(t)
        t += seconds
    shifts = [k for k, (_, body) in enumerate(segs) if has_shift(body)]
    if not shifts:
        return segs
    k = min(shifts, key=lambda i: abs(starts[i] - length * SECTION_STARTS[2]))
    moved = segs[k]
    rest = segs[:k] + segs[k + 1:]
    # Limites: o fim do Ocean Shift anterior e o começo do seguinte, na linha do tempo sem ele.
    before = [i for i in shifts if i < k]
    after = [i for i in shifts if i > k]
    low = starts[before[-1]] + segs[before[-1]][0] if before else 0.0
    high = starts[after[0]] - moved[0] if after else length - moved[0]
    rest, at = _cut(rest, min(max(length * SECTION_STARTS[2], low), high))
    t, index = 0.0, len(rest)
    for i, (seconds, _) in enumerate(rest):
        if abs(t - at) < 0.01:
            index = i
            break
        t += seconds
    return rest[:index] + [moved] + rest[index:]


def _insert_walls(segs: list, bounds: list) -> tuple:
    """Muralhas: a da Virada logo antes do Rompimento (com o respiro), a do Rompimento depois do último trecho de
    ondas dele antes do chefe da própria missão (e da bênção e da fala que o anunciam). Devolve os pedaços e as
    fronteiras novas."""
    starts, t = [], 0.0
    for seconds, _ in segs:
        starts.append(t)
        t += seconds
    at_iv = next((k for k, st in enumerate(starts) if abs(st - bounds[3]) < 0.01), len(segs))
    # O chefe (ou mini-chefe) da própria missão é o fecho do Rompimento: a muralha vem antes dele.
    own = [k for k in range(at_iv, len(segs)) if not isinstance(segs[k][1], Fill)
           and any(ev["op"] in ("boss", "miniboss") for _, ev in segs[k][1])]
    end = own[0] if own else len(segs)
    last_iv = max((k for k in range(at_iv, end) if isinstance(segs[k][1], Fill)), default=end - 1 if own else at_iv - 1)
    fills = [body for _, body in segs if isinstance(body, Fill)]
    host_iii = next((segs[k][1] for k in range(at_iv - 1, -1, -1) if isinstance(segs[k][1], Fill)), fills[0])
    host_iv = segs[last_iv][1] if last_iv >= at_iv and isinstance(segs[last_iv][1], Fill) else host_iii
    wall_iii = wall_beat(host_iii, WALL_SECONDS[0], BREATHER)
    wall_iv = wall_beat(host_iv, WALL_SECONDS[1], 0.0)
    out = segs[:at_iv] + [wall_iii] + segs[at_iv:last_iv + 1] + [wall_iv] + segs[last_iv + 1:]
    return out, bounds[:3] + [round(bounds[3] + wall_iii[0], 2)]


def _own_finale(segs: list):
    """Começo do fecho da própria missão (o último chefe ou mini-chefe escrito em MISSIONS, com a bênção e a fala
    logo antes dele); None se ela não tem."""
    t, starts = 0.0, []
    for seconds, _ in segs:
        starts.append(t)
        t += seconds
    own = [k for k, (_, body) in enumerate(segs) if not isinstance(body, Fill)
           and any(ev["op"] in ("boss", "miniboss") for _, ev in body)]
    if not own:
        return None
    k = own[-1]
    while k > 0 and not isinstance(segs[k - 1][1], Fill):
        k -= 1
    return starts[k]


def _section_of(t: float, bounds: list) -> int:
    return max(k for k, b in enumerate(bounds) if t >= b - 1e-6)


def _intensity(t: float, bounds: list, length: float) -> float:
    k = _section_of(t, bounds)
    end = bounds[k + 1] if k + 1 < len(bounds) else length
    a, b = SECTION_CURVE[k]
    return a + (b - a) * min(1.0, max(0.0, (t - bounds[k]) / max(1.0, end - bounds[k])))


def script(mission_id: str, spec: dict, scale: float, shrink: float = 1.0) -> tuple:
    """Roteiro da missão: os momentos fixos de MISSIONS e as ondas pela curva de intensidade dos 4 trechos. Devolve
    os eventos, os cortes entre trechos de ondas (onde os chefes de meio de fase preferem entrar), as fronteiras dos
    trechos, os trechos de ondas (começo, fim) e a duração."""
    global FILL_SCALE, DENSITY_BOOST
    FILL_SCALE = FILL_BASE * spec.get("stretch", 1.0) * scale
    DENSITY_BOOST = 1.0 / scale
    rng = random.Random(f"atlantis:{mission_id}")
    segs = list(spec["beats"](rng))
    length = sum(seconds for seconds, _ in segs)
    # As muralhas entram depois (_insert_walls): os trechos de ondas da segunda metade encolhem até a metade para
    # dar o tempo delas (a primeira metade, onde caem os objetivos de fase e o ensino, fica igual) e o que faltar
    # alonga a missão. As frações dos trechos miram a duração final.
    wall_iii = WALL_WARN + WALL_SECONDS[0] + WALL_AFTER + BREATHER
    walls = wall_iii + WALL_WARN + WALL_SECONDS[1] + WALL_AFTER
    t, late = 0.0, []
    for k, (seconds, body) in enumerate(segs):
        if isinstance(body, Fill) and t >= length * SECTION_STARTS[2] * LATE_FILLS:
            late.append(k)
        t += seconds
    late_time = sum(segs[k][0] for k in late)
    cut = min(walls, late_time * 0.5) * shrink
    segs = [(seconds * (1.0 - cut / late_time), body) if k in late else (seconds, body)
            for k, (seconds, body) in enumerate(segs)]
    final = length - cut + walls
    segs = _move_shift(segs, final)
    bounds = [0.0]
    own = _own_finale(segs)
    for frac in SECTION_STARTS[1:]:
        target = final * frac - (wall_iii if frac == SECTION_STARTS[3] else 0.0)
        if frac == SECTION_STARTS[3] and own is not None and bounds[2] + MIN_VIRADA <= own - OWN_FINALE_LEAD < target:
            # O chefe da própria missão fecha o Rompimento: o trecho IV começa antes dele, com ondas. Se não sobrar
            # Virada antes dele (chefe perto do meio), ele fica no fim da Virada.
            target = own - OWN_FINALE_LEAD
        shift_at = None
        if frac == SECTION_STARTS[2]:
            t = 0.0
            for seconds, body in segs:
                if not isinstance(body, Fill) and any(ev["op"] == "ocean_shift" for _, ev in body):
                    shift_at = t if shift_at is None or abs(t - target) < abs(shift_at - target) else shift_at
                t += seconds
        if shift_at is not None:
            bounds.append(round(shift_at, 2))
        else:
            segs, at = _cut(segs, target)
            bounds.append(at)
    segs, bounds = _insert_walls(segs, bounds)
    length = sum(seconds for seconds, _ in segs)
    fills = [(seconds, body) for seconds, body in segs if isinstance(body, Fill)]
    base = sum(seconds * body.density for seconds, body in fills) / max(1e-6, sum(s for s, _ in fills))
    events, cuts, spans = [], [], []
    t = 0.0
    for seconds, body in segs:
        if isinstance(body, Fill):
            out = []
            w = t
            while w < t + seconds - 1.0:
                sec = _section_of(w, bounds)
                ev = pool_wave(body.chapter, rng, SECTION_TIER[sec], body.depth)
                out.append(dict(ev, t=round(w, 2)))
                step = WAVE_STEP / (base * _intensity(w, bounds, length) * DENSITY_BOOST)
                w += step * (1.3 if ev["enemy"] in HEAVY else 1.0)
            events += out
            spans.append((round(t, 2), round(t + seconds, 2), body))
            if len(out) > 2 and not body.split:
                cuts.append(round(t + seconds, 2))
        else:
            for dt, ev in body:
                events.append(dict(ev, t=round(t + dt, 2)))
        t += seconds
    return events, cuts, bounds, spans, t


def golden_bpm(track: str) -> tuple:
    """Andamento do cardume (pulsos por minuto) e se ele cai na grade da trilha."""
    info = MUSIC_TRACKS.get(track, {})
    if info.get("grid"):
        for factor in GOLDEN_FACTORS:
            bpm = float(info["bpm"]) * factor
            if GOLDEN_TEMPO[0] <= bpm < GOLDEN_TEMPO[1]:
                return round(bpm, 3), True
    return GOLDEN_FALLBACK_BPM, False


def add_golden(mission_id: str, music: str, events: list, bounds: list, length: float) -> float:
    """Corrente Dourada depois do chefe intermediário ("mid_*"): empurra o resto do roteiro (e as fronteiras dos
    trechos) até o primeiro op depois do chefe cair no fim da janela (a janela engole o respiro de BREATHER s que
    add_breathers já abriu ali: sem dois respiros seguidos e sem alongar a fase à toa) e põe o op golden_current na
    folga. Devolve a duração nova."""
    mid = next((e for e in events if e["op"] == "miniboss" and e["id"].startswith("mid_")), None)
    if mid is None:
        return length
    at = mid["t"]
    after = [e["t"] for e in events if e["t"] > at] + [b for b in bounds if b > at]
    gap = min(min(after) - at, BREATHER) if after else 0.0
    shift = round(GOLDEN_LEAD + GOLDEN_SECONDS - gap, 2)
    for e in events:
        if e["t"] > at:
            e["t"] = round(e["t"] + shift, 2)
    bounds[:] = [round(b + shift, 2) if b > at else b for b in bounds]
    bpm, grid = golden_bpm(music)
    pattern = GOLDEN_PATTERNS[sum(map(ord, mission_id)) % len(GOLDEN_PATTERNS)]
    events.append({"op": "golden_current", "duration": GOLDEN_SECONDS, "bpm": bpm, "grid": grid, "pattern": pattern,
                   "t": round(at + GOLDEN_LEAD, 2)})
    events.sort(key=lambda e: e["t"])
    return round(length + shift, 2)


def golden_spans(events: list) -> list:
    """Janela (começo, fim) de cada Corrente Dourada."""
    return [(e["t"], e["t"] + e["duration"]) for e in events if e["op"] == "golden_current"]


def _drop_waves(events: list, start: float, end: float) -> None:
    """Tira as ondas comuns do sorteio em [start, end) (glifos, escoltas e a muralha ficam)."""
    events[:] = [e for e in events if not (e["op"] == "wave" and start <= e["t"] < end and e.get("enemy") != "glyph"
                                           and not e.get("escort") and not e.get("wall"))]


def add_breathers(events: list, bounds: list) -> None:
    """Respiros: meio da Escalada, depois de cada chefe de meio de fase e antes do Rompimento."""
    mid = round((bounds[1] + bounds[2]) * 0.5, 2)
    _drop_waves(events, mid, mid + BREATHER)
    for e in [e for e in events if e["op"] == "miniboss"]:
        _drop_waves(events, e["t"] + 0.01, e["t"] + 0.01 + BREATHER)
    _drop_waves(events, bounds[3] - BREATHER, bounds[3])


def wall_beat(body: Fill, seconds: float, tail: float) -> tuple:
    """Momento da muralha: aviso, WALL_WARN s de calma e as formações dos pesos 1 e 2 do capítulo de `body`, uma a
    cada WALL_STEP s, alternando os lados; `tail` s vazios no fim."""
    forms = [w for w, tier in zip(POOLS[body.chapter], TIERS[body.chapter]) if tier <= 2 and w[1] != "single"]
    items = [(0.0, {"op": "wall_warn"}), (WALL_WARN, {"op": "wall", "duration": seconds})]
    k = 0
    while k * WALL_STEP < seconds - 0.5:
        enemy, formation, count, path, params, extra = forms[k % len(forms)]
        kw = {key: v for key, v in extra.items() if key != "drop_last"}
        if body.depth and formation != "single":
            kw["from_depth"] = True
        if "spacing" not in kw and formation in ("line", "v"):
            kw["spacing"] = 36
        x = (0.25, 0.75)[k % 2] if formation == "column" else 0.5
        items.append((WALL_WARN + 0.05 + k * WALL_STEP, wave(enemy, formation, count, path, dict(params), x, wall=True,
                                                             **kw)))
        k += 1
    return WALL_WARN + seconds + WALL_AFTER + tail, items


def wall_spans(events: list) -> list:
    """Trechos (começo, fim) ocupados pelas ondas das muralhas, com a folga do fim."""
    return [(e["t"], e["t"] + e["duration"] + WALL_AFTER) for e in events if e["op"] == "wall"]


def add_sections(mission_id: str, events: list, bounds: list) -> None:
    """Ops "section" (começo de cada trecho, com o nome) e "checkpoint" (fronteiras)."""
    for k, b in enumerate(bounds):
        events.append({"op": "section", "index": k, "name_key": f"section.{mission_id}.{k + 1}", "t": b})
        if k > 0:
            events.append({"op": "checkpoint", "t": b})


def unique_times(events: list) -> None:
    """Cada op de trecho num instante só dele: o "section" um pouco antes do que já estava lá (abre antes da primeira
    onda do trecho), os outros um pouco depois."""
    # Instantes ocupados e por quais ramos da Bifurcação ("" = op sem ramo, roda nos dois): ops de ramos diferentes
    # nunca rodam juntos e podem dividir o instante.
    taken = {}

    def clash(t: float, branch: str) -> bool:
        return t in taken and ("" in taken[t] or not branch or branch in taken[t])

    for e in events:
        if e["op"] not in SECTION_OPS:
            # O trecho I abre em 0: o que começava junto vem logo depois.
            e["t"] = max(e["t"], 0.02)
            taken.setdefault(e["t"], set()).add(e.get("branch", ""))
    for e in sorted((e for e in events if e["op"] in SECTION_OPS), key=lambda e: (e["t"], SECTION_OPS.index(e["op"]))):
        t = e["t"]
        step = -0.01 if e["op"] == "section" else 0.01
        while clash(t, e.get("branch", "")):
            t = round(t + step, 2)
        e["t"] = max(0.0, t)
        taken.setdefault(e["t"], set()).add(e.get("branch", ""))
    events.sort(key=lambda e: e["t"])


# Bifurcação (1.45, plano 09 item S; scripts/sim/sim_fork.gd): em toda m2 o op "fork" abre os portões FORK_SECONDS s
# antes do trecho III (a linha passa pela nave FORK_LEAD s antes do op "section" dele, que já sai com o ramo
# escolhido). Lados fixos: Calma à esquerda, Funda à direita (o op guarda, o replay também).
FORK_MISSIONS = tuple(f"c{ch}m2" for ch in range(1, 11))
FORK_SECONDS = 5.0
FORK_LEAD = 0.1
FORK_SIDES = {"left": "calm", "right": "deep"}
# Corrente Funda: Muralha extra de DEEP_WALL_SECONDS s (aviso de WALL_WARN s antes e WALL_AFTER s de folga) no maior
# vão do trecho III sem momento fixo, a pelo menos FORK_CLEAR s do começo dele; se o maior vão não couber, o trecho
# III cresce o que falta nos dois ramos (tudo depois dele anda junto: os ramos têm sempre a mesma duração).
DEEP_WALL_SECONDS = 7.0
FORK_CLEAR = 2.0
# Folga (s) entre a muralha extra e um momento fixo, antes e depois.
FORK_MARGIN = 1.0
# Corrente Calma: as ondas do trecho III com peso até CALM_TIER, uma de cada CALM_DROP a menos, e o tempo que o trecho
# cresceu (se cresceu) com ondas leves a cada CALM_STEP s.
CALM_TIER = 2
CALM_DROP = 3
CALM_STEP = WAVE_STEP * 1.5
# Ops que não deixam a muralha extra passar por cima (com a duração deles, se tiverem). Bênção, registro, cápsula e
# clima não bloqueiam: a bênção fixa nem roda na campanha (Ressonância, revisão 14) e os coletáveis caem durante a
# muralha como caem durante as ondas.
FORK_BLOCKERS = {"boss", "miniboss", "dialogue", "ocean_shift", "lightning", "gravity_breach", "current", "wind",
                 "escort", "golden_current", "end"}


def _plain_wave(e: dict) -> bool:
    """Onda comum do sorteio (fora glifo, escolta, muralha e mar): é ela que muda de ramo."""
    return (e["op"] == "wave" and e.get("enemy") != "glyph" and not e.get("escort") and not e.get("wall")
            and not str(e.get("enemy", "")).startswith("sea_"))


def _fork_blocks(events: list) -> list:
    """Trechos (começo, fim) ocupados por momentos fixos, para a muralha extra não passar por cima."""
    spans = []
    for e in events:
        if e["op"] in FORK_BLOCKERS or e["op"] == "wave" and (e.get("escort") or e.get("enemy") == "glyph"):
            end = e["t"] + float(e.get("warn", 0.0)) + float(e.get("duration", 0.0))
            if e["op"] in ("boss", "miniboss"):
                end += BREATHER
            spans.append((e["t"] - FORK_MARGIN, end + FORK_MARGIN))
    spans += [(a - WALL_WARN - FORK_MARGIN, b + FORK_MARGIN) for a, b in wall_spans(events)]
    return spans


def fork_slot(events: list, start: float, end: float) -> tuple:
    """Maior vão livre de [start, end) (empate: o primeiro): (começo, fim)."""
    blocks = sorted((max(a, start), min(b, end)) for a, b in _fork_blocks(events) if b > start and a < end)
    best, t = (start, start), start
    for a, b in blocks + [(end, end)]:
        if a - t > best[1] - best[0] + 1e-6:
            best = (t, a)
        t = max(t, b)
    return best


def add_fork(mission_id: str, spec: dict, events: list, length: float) -> float:
    """Bifurcação da m2: op "fork" e os dois ramos do trecho III (mesma duração). Devolve a duração nova."""
    chapter = spec["chapter"]
    starts = sorted(e["t"] for e in events if e["op"] == "section")
    b2, b3 = starts[2], starts[3]
    need = WALL_WARN + DEEP_WALL_SECONDS + WALL_AFTER
    slot = fork_slot(events, b2 + FORK_CLEAR, b3)
    grow = round(max(0.0, need - (slot[1] - slot[0])), 2)
    if grow > 0.0:
        # O trecho III cresce no fim do vão: tudo dali em diante (o resto do trecho, o IV e o fim) anda junto.
        for e in events:
            if e["t"] >= slot[1] - 1e-6:
                e["t"] = round(e["t"] + grow, 2)
        length = round(length + grow, 2)
    wall_at = round(slot[0], 2)
    plain = sorted((e for e in events if _plain_wave(e) and b2 <= e["t"] < b3 + grow), key=lambda e: e["t"])
    events[:] = [e for e in events if not any(e is w for w in plain)]
    calm_rng = random.Random(f"atlantis:{mission_id}:calm")
    for k, w in enumerate(plain):
        if not wall_at <= w["t"] < wall_at + need:
            events.append(dict(w, branch="deep"))
        if k % CALM_DROP != CALM_DROP - 1:
            events.append(dict(pool_wave(chapter, calm_rng, CALM_TIER, False), t=w["t"], branch="calm"))
    t = slot[1] + 0.5
    while t < slot[1] + grow - 1.0:
        events.append(dict(pool_wave(chapter, calm_rng, CALM_TIER, False), t=round(t, 2), branch="calm"))
        t += CALM_STEP
    _, items = wall_beat(Fill(chapter, 1.0, False), DEEP_WALL_SECONDS, 0.0)
    for dt, ev in items:
        events.append(dict(ev, t=round(wall_at + dt, 2), branch="deep"))
    for e in [e for e in events if e["op"] == "section" and e["index"] == 2]:
        events.remove(e)
        for branch, suffix in (("calm", "c"), ("deep", "d")):
            events.append(dict(e, name_key=f"section.{mission_id}.3{suffix}", branch=branch))
    events.append(dict({"op": "fork", "duration": FORK_SECONDS}, **FORK_SIDES, t=round(b2 - FORK_SECONDS - FORK_LEAD, 2)))
    events.sort(key=lambda e: e["t"])
    return length


# Clima de cada missão (1.13 "Céu e Mar Vivos", scripts/sim/weather.gd): estado inicial e frentes. Cada frente é
# (âncora, estado): a âncora é a fração do roteiro ou "before:<chefe>" (6 s antes dele entrar). O estado precisa ser
# do meio do cenário (água, céu ou vácuo). Ordem de ensino: a primeira frente que mexe na nave (a ressaca da 1-2)
# vem depois de duas missões de clima só visual, e todo clima severo entra com 3 s de aviso.
WEATHER = {
    "c1m1": ("calm", [(0.3, "plankton"), (0.85, "calm")]),
    "c1m2": ("calm", [(0.35, "surge"), (0.62, "calm")]),
    "c1m3": ("plankton", [(0.4, "silt"), (0.72, "calm")]),
    "c2m1": ("calm", [(0.25, "thermocline"), (0.7, "plankton")]),
    "c2m2": ("plankton", [(0.3, "surge"), (0.6, "calm")]),
    "c2m3": ("calm", [(0.3, "storm_above"), ("before:kraken_engine", "calm")]),
    "c3m1": ("clouds", [(0.15, "rain"), (0.38, "storm"), (0.72, "clouds")]),
    "c3m2": ("rain", [(0.2, "storm"), ("before:storm_eye", "eye"), (0.88, "rain")]),
    "c3m3s": ("rain", [(0.12, "storm"), (0.6, "rain"), (0.75, "storm"), (0.93, "clear")]),
    "c3m3a": ("storm_above", [(0.45, "surge"), (0.8, "calm")]),
    "c4m1": ("clear", [(0.25, "ash"), (0.8, "clear")]),
    "c4m2": ("ash", [(0.55, "clouds")]),
    "c4m3s": ("clouds", [(0.3, "ash"), (0.75, "clouds")]),
    "c4m3a": ("calm", [(0.3, "vents"), (0.75, "calm")]),
    "c5m1": ("clouds", [(0.35, "rain"), (0.8, "clouds")]),
    "c5m2": ("rain", [(0.3, "storm"), (0.65, "clouds")]),
    "c5m3s": ("clouds", [(0.3, "storm"), ("before:sky_leviathan", "eye")]),
    "c5m3a": ("plankton", [(0.4, "thermocline"), (0.7, "plankton")]),
    "c6m1": ("snow", [(0.6, "clear")]),
    "c6m2": ("snow", [(0.3, "blizzard"), (0.62, "snow")]),
    "c6m3s": ("snow", [(0.2, "blizzard"), (0.55, "snow"), (0.7, "blizzard"), (0.9, "snow")]),
    "c6m3a": ("calm", [(0.3, "thermocline"), (0.75, "calm")]),
    "c7m1": ("clear", [(0.3, "jetstream"), (0.65, "clouds")]),
    "c7m2": ("clouds", [(0.25, "jetstream"), (0.7, "clear")]),
    "c7m3s": ("clouds", [(0.2, "jetstream"), (0.45, "clouds"), (0.62, "jetstream"), ("before:poseidon_prime", "clear")]),
    "c7m3a": ("calm", [(0.35, "abyssal"), (0.8, "calm")]),
    "c8m1": ("vacuum", [(0.35, "solar"), (0.7, "vacuum")]),
    "c8m2": ("vacuum", [(0.2, "solar"), (0.6, "vacuum")]),
    "c8m3s": ("vacuum", [(0.25, "solar"), (0.55, "vacuum"), (0.7, "solar"), (0.92, "vacuum")]),
    "c8m3a": ("calm", [(0.3, "abyssal"), (0.78, "calm")]),
    "c10m1": ("abyssal", [(0.5, "vents"), (0.85, "abyssal")]),
    "c10m2": ("abyssal", [(0.3, "vents"), (0.65, "abyssal")]),
    "c10m3": ("abyssal", [(0.3, "vents"), ("before:hadal_matriarch", "calm")]),
    "s1": ("abyssal", [(0.5, "calm")]),
    "s2": ("ash", []),
    "s3": ("snow", [(0.5, "blizzard"), (0.8, "snow")]),
    "s4": ("plankton", [(0.4, "surge"), (0.75, "plankton")]),
}
SEVERE = {"storm", "blizzard", "jetstream", "surge", "silt", "storm_above", "solar"}


def add_weather(mission_id: str, out: dict, length: float) -> None:
    """Estado inicial e eventos {"op": "weather"} da missão (aviso de 3 s no severo, 2 s nos outros)."""
    if mission_id not in WEATHER:
        return
    start, fronts = WEATHER[mission_id]
    out["weather"] = start
    for anchor, to in fronts:
        if isinstance(anchor, str):
            boss = anchor.split(":", 1)[1]
            t = next(e["t"] for e in out["events"] if e["op"] in ("boss", "miniboss") and e["id"] == boss) - 6.0
        else:
            t = anchor * length
        for g0, g1 in golden_spans(out["events"]):
            # Clima não muda dentro da Corrente Dourada (o severo empurra a nave): a frente vem logo depois dela.
            if g0 - 3.5 <= t <= g1:
                t = g1 + 0.5
        severe = to in SEVERE
        out["events"].append({"op": "weather", "to": to, "warn": 3.0 if severe else 2.0,
                              "ramp": 5.0 if severe else 4.0, "t": round(max(0.5, t), 2)})
    out["events"].sort(key=lambda e: e["t"])


# Objetivos de fase (scripts/sim/sim_objectives.gd, revisão 4 da Sim): 2 metas curtas nos capítulos 1 a 3 e 3 do 4 em
# diante, sempre com um resgate. Ficam em "objectives" (fora de "events": o roteiro e os replays antigos não mudam) e
# entram só em trechos de ondas: longe de chefes, perigos, falas, bênçãos, registros, cápsulas e glifos.
# Sem chão (céu e espaço) a jaula vira a cápsula-prisão à deriva.
GROUNDLESS = {"stratosphere", "orbit", "core"}
OBJECTIVE_BLOCKERS = {"boss", "miniboss", "lightning", "gravity_breach", "escort", "capsule", "ocean_shift", "current",
                      "wind", "blessing", "module", "dialogue", "end"}
# Folga (s de fase) entre um objetivo e qualquer bloqueio, e entre dois objetivos.
OBJECTIVE_MARGIN = 1.5
# Chegada da escolta atlante (s de fase) sem objetivo começando em cima, como os dois prédios de antes (t e t + 1).
ESCORT_ARRIVAL = 1.0
OBJECTIVE_GAP = 4.0
# Começo mais cedo (o objetivo da missão fica 5 s na tela) e espaço livre antes do fim.
OBJECTIVE_FIRST = 10.0
OBJECTIVE_TAIL = 8.0
# Aviso antes dos alvos (SimObjectives.WARN_FRAMES) e a altura de campo usada na conta da travessia.
OBJECTIVE_WARN = 1.5
OBJECTIVE_FIELD = 480.0


def objective_spec(kind: str, chapter: int, backdrop: str, rng: random.Random) -> dict:
    """Parâmetros de um objetivo: tudo sobe com o capítulo (a vida dos alvos já sobe com a curva da Sim)."""
    step = chapter - 1
    if kind == "rescue":
        return {"type": "rescue", "count": 3 + step // 3, "x": rng.choice([0.3, 0.5, 0.7]),
                "speed": round(40 + 1.5 * chapter, 1), "pod": backdrop in GROUNDLESS}
    if kind == "sabotage":
        enemy, formation, count, path, params, extra = max(
            (w for w in POOLS[chapter] if w[1] != "single" and w[2] >= 3), key=lambda w: (w[1] != "column", w[2]))
        kw = {k: v for k, v in extra.items() if k not in ("drop_last", "interval", "from_depth", "spacing")}
        # Reforço: a maior formação do capítulo, numa linha só (a coluna nasceria toda no mesmo ponto), com uma nave a
        # mais.
        return {"type": "sabotage", "count": 3, "seconds": round(13 - 0.3 * step, 1),
                "reinforce": wave(enemy, "v" if formation == "v" else "line", min(count + 1, 6), path, params, 0.5,
                                  spacing=40, **kw)}
    return {"type": "intercept", "x": rng.choice([0.25, 0.75]), "speed": 70 + 4 * chapter,
            "hold": round(3.6 - 0.15 * step, 2)}


def objective_seconds(o: dict) -> float:
    """Quanto tempo de fase o objetivo ocupa, do aviso ao fim (a jaula atravessa o campo; o farol tem prazo)."""
    if o["type"] == "rescue":
        return OBJECTIVE_WARN + OBJECTIVE_FIELD / o["speed"]
    if o["type"] == "sabotage":
        return OBJECTIVE_WARN + o["seconds"] + 1.0
    return OBJECTIVE_WARN + 100.0 / o["speed"] + o["hold"] + 280.0 / (1.5 * o["speed"])


def _objective_slot(o: dict, busy: list, placed: list, length: float, aim: float):
    """Começo livre mais perto de `aim`: sem bloqueio no trecho (com folga) e longe dos objetivos já postos."""
    dur = objective_seconds(o)
    best = None
    t = OBJECTIVE_FIRST
    while t + dur <= length - OBJECTIVE_TAIL:
        free = all(b1 < t - OBJECTIVE_MARGIN or b0 > t + dur + OBJECTIVE_MARGIN for b0, b1 in busy)
        apart = all(t + dur + OBJECTIVE_GAP <= p or t >= p + d + OBJECTIVE_GAP for p, d in placed)
        if free and apart and (best is None or abs(t - aim) < abs(best - aim)):
            best = t
        t = round(t + 0.5, 2)
    return best


def add_objectives(mission_id: str, spec: dict, out: dict) -> None:
    chapter = spec["chapter"]
    rng = random.Random(f"objectives:{mission_id}")
    length = out["length_s"]
    # Bloqueios são trechos (começo, fim): a escolta atlante ocupa a chegada dos cruzadores (ESCORT_ARRIVAL); os
    # outros, só o instante.
    busy = [(e["t"], e["t"] + (ESCORT_ARRIVAL if e["op"] == "escort" else 0.0)) for e in out["events"]
            if e["op"] in OBJECTIVE_BLOCKERS or e["op"] == "wave" and (e.get("enemy") == "glyph" or e.get("escort"))]
    # A muralha (1.40) ocupa do aviso ao fim: nenhum objetivo começa nem passa por ela.
    busy += wall_spans(out["events"])
    # A Corrente Dourada (1.44) também: ela é um respiro.
    busy += golden_spans(out["events"])
    kinds = ["rescue"] + rng.sample(["sabotage", "intercept"], 2)
    want = 3 if chapter >= 4 else 2
    placed = []
    # Cada vaga tenta o tipo da vez; se ele não couber em trecho livre, os outros (o mais curto, a interceptação,
    # pode repetir).
    for n in range(want):
        for kind in kinds + ["intercept"]:
            o = objective_spec(kind, chapter, out["backdrop"], rng)
            at = _objective_slot(o, busy, placed, length, length * (n + 1) / (want + 1))
            if at is not None:
                placed.append((at, objective_seconds(o)))
                out.setdefault("objectives", []).append(dict(o, t=at))
                kinds.remove(kind) if kind in kinds else None
                break
    out.get("objectives", []).sort(key=lambda o: o["t"])


# Mar (revisão 8 da Sim): nas missões de água sobem submarinos e passam navios na superfície, abaixo da nave. Só os
# mísseis teleguiados (o lançador automático do mar, a secundária, as salvas) e as explosões de área os ferem. Entram
# depois do roteiro, dos objetivos e do clima, com um sorteio próprio: nada do que já existia muda de lugar. Uma onda a
# cada 10 a 15 s de fase, longe de chefes (o navio cruza o campo em ~20 s e precisa sair antes da luta), de objetivos e
# do fim (a fase só termina com o campo vazio).
SEA_BACKDROPS = {"ocean", "atlantis", "hadal"}
SEA_FIRST = 12.0
SEA_GAP = (10.0, 15.0)
SEA_BOSS_CLEAR = 22.0
SEA_TAIL = 30.0
SEA_WAVES = (
    ("sea_submarine", 1, {"speed": 34}, {"from_depth": True}),
    ("sea_submarine", 2, {"speed": 34}, {"from_depth": True, "spacing": 110}),
    ("sea_warship", 1, {"speed": 28}, {"y": -28}),
)


def add_sea(mission_id: str, out: dict) -> None:
    if out["backdrop"] not in SEA_BACKDROPS:
        return
    rng = random.Random(f"sea:{mission_id}")
    length = out["length_s"]
    bosses = [e["t"] for e in out["events"] if e["op"] in ("boss", "miniboss")]
    goals = [(o["t"], objective_seconds(o)) for o in out.get("objectives", [])]
    walls = wall_spans(out["events"])
    golden = golden_spans(out["events"])
    t = SEA_FIRST
    while t <= length - SEA_TAIL:
        # Um instante só dela: o roteiro ordena por tempo (sort_custom não é estável) e os empates mudariam replays.
        taken = {e["t"] for e in out["events"]}
        near_boss = any(t - 2.0 <= b <= t + SEA_BOSS_CLEAR for b in bosses)
        near_goal = any(g - 2.0 <= t <= g + d + 1.0 for g, d in goals)
        near_wall = any(a - 2.0 <= t <= b for a, b in walls)
        # O navio cruza o campo em ~20 s: nenhum entra a tempo de atirar dentro da Corrente Dourada.
        near_golden = any(a - SEA_BOSS_CLEAR <= t <= b for a, b in golden)
        clear = round(t, 2) not in taken and not near_boss and not near_goal and not near_wall and not near_golden
        if clear:
            enemy, count, params, extra = rng.choice(SEA_WAVES)
            formation = "line" if count > 1 else "single"
            x = 0.5 if count > 1 else rng.choice([0.25, 0.4, 0.6, 0.75])
            out["events"].append(dict(wave(enemy, formation, count, "scroll", params, x, **extra), t=round(t, 2)))
            t += rng.uniform(*SEA_GAP)
        else:
            t = round(t + 1.0, 2)
    out["events"].sort(key=lambda e: e["t"])


def build(mission_id: str, spec: dict) -> dict:
    """Monta a missão. As muralhas tiram tempo das ondas do fim (SHRINKS, do mais ao menos); a primeira montagem
    que ainda cabe os objetivos da fase (o resgate e ao menos mais um) fica. Missão curta e cheia de momentos
    escritos, então, fica mais longa em vez de perder um objetivo."""
    for shrink in spec.get("shrink", SHRINKS):
        out = _build(mission_id, spec, shrink)
        kinds = [o["type"] for o in out.get("objectives", [])]
        if "rescue" in kinds and len(kinds) >= 2:
            break
    return out


def _build(mission_id: str, spec: dict, shrink: float) -> dict:
    events, cuts, bounds, spans, t = script(mission_id, spec, 1.0, shrink)
    if any(e["op"] in ("boss", "miniboss") for e in events):
        events, cuts, bounds, spans, t = script(mission_id, spec, BOSS_MISSION_FILL, shrink)
    place_bosses(spec["chapter"], events, cuts, t)
    add_breathers(events, bounds)
    music = CHAPTER_MUSIC.get(spec["chapter"], spec["music"])
    t = add_golden(mission_id, music, events, bounds, t)
    add_sections(mission_id, events, bounds)
    if mission_id in FORK_MISSIONS:
        t = add_fork(mission_id, spec, events, t)
    out = {"id": mission_id, "chapter": spec["chapter"], "name_key": spec["name"], "music": music,
           "scroll_speed": spec["scroll"], "backdrop": spec["backdrop"], "seed_salt": sum(map(ord, mission_id)),
           "objective": spec["objective"], "length_s": round(t, 1), "events": events}
    for key in ("secret", "route", "score_mult", "weapon_lock", "tutorial", "secret_mission", "dark"):
        if key in spec:
            out[key] = spec[key]
    add_weather(mission_id, out, t)
    add_objectives(mission_id, spec, out)
    add_sea(mission_id, out)
    unique_times(out["events"])
    return out


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    for mission_id, spec in MISSIONS.items():
        data = build(mission_id, spec)
        target = OUT / f"{mission_id}.json"
        target.write_text(json.dumps(data, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8", newline="\n")
        waves = sum(1 for e in data["events"] if e["op"] == "wave")
        goals = ", ".join(f"{o['type']}@{o['t']}" for o in data.get("objectives", []))
        print(f"{mission_id}: {data['length_s']} s de fase, {waves} ondas, {len(data['events'])} eventos; {goals}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
