"""Gera a arte própria do projeto (MIT) em assets/art/generated/ (plano mestre 8; catálogo, seção 4).

Balas inimigas com contorno escuro e núcleo claro (leitura em qualquer fundo), tiros do jogador,
coletáveis (orbes de arma, medalha, pérola), peças do Kraken Engine e efeitos (faísca, anel, brilho,
feixe). Tudo desenhado aqui pixel a pixel, offline (a regra "nada de laço por pixel em GDScript"
vale para o jogo em tempo de execução, não para esta ferramenta).

Também registra cada arquivo em assets/asset_index.json (licença "atlantis_generated", origem
tools/gen_sprites.py), que o tools/sync_assets.py preserva.
Uso: python -I tools/gen_sprites.py
"""
import hashlib
import json
import math
import pathlib
import struct
import sys
import zlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "art" / "generated"
LICENSE_ID = "atlantis_generated"
SOURCE = "tools/gen_sprites.py"

OUTLINE = (21, 18, 22, 255)
WHITE = (244, 251, 255, 255)
PALETTE = {
    "cyan": ((63, 243, 255), (22, 140, 170)),
    "gold": ((255, 214, 92), (196, 126, 24)),
    "violet": ((196, 120, 255), (112, 52, 190)),
    "coral": ((255, 104, 108), (178, 42, 58)),
    "blue": ((92, 156, 255), (36, 78, 196)),
}


def png(width: int, height: int, pixels: list) -> bytes:
    raw = b"".join(b"\x00" + bytes(c for px in pixels[y * width:(y + 1) * width] for c in px)
                   for y in range(height))

    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)

    header = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")


def canvas(w: int, h: int) -> list:
    return [(0, 0, 0, 0)] * (w * h)


def orb(size: int, color: str) -> list:
    """Bola com contorno de 1 px, corpo saturado, borda interna escura e núcleo branco."""
    light, dark = PALETTE[color]
    px = canvas(size, size)
    c = (size - 1) / 2.0
    r = size / 2.0
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c, y - c)
            if d > r - 0.2:
                continue
            if d > r - 1.2:
                px[y * size + x] = OUTLINE
            elif d > r - 2.2:
                px[y * size + x] = (*dark, 255)
            elif d < r * 0.38:
                px[y * size + x] = WHITE
            else:
                px[y * size + x] = (*light, 255)
    return px


def capsule(w: int, h: int, light: tuple, dark: tuple, outline: bool) -> list:
    px = canvas(w, h)
    cx = (w - 1) / 2.0
    for y in range(h):
        for x in range(w):
            # Elipse vertical.
            nx = (x - cx) / (w / 2.0)
            ny = (y - (h - 1) / 2.0) / (h / 2.0)
            d = nx * nx + ny * ny
            if d > 1.0:
                continue
            edge = d > 0.55
            if outline and d > 0.78:
                px[y * w + x] = OUTLINE
            elif edge:
                px[y * w + x] = (*dark, 255)
            elif abs(x - cx) < 0.8:
                px[y * w + x] = WHITE
            else:
                px[y * w + x] = (*light, 255)
    return px


def ring(size: int, thickness: float, color: tuple) -> list:
    px = canvas(size, size)
    c = (size - 1) / 2.0
    r = size / 2.0 - 0.5
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c, y - c)
            if r - thickness <= d <= r:
                px[y * size + x] = color
    return px


def glow(size: int) -> list:
    px = canvas(size, size)
    c = (size - 1) / 2.0
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c, y - c) / (size / 2.0)
            if d < 1.0:
                a = int(255 * (1.0 - d) ** 2)
                px[y * size + x] = (255, 255, 255, a)
    return px


def flare(size: int) -> list:
    """Clarão aditivo: núcleo branco quente e halo largo (explosões, boca do canhão, impactos).
    Desenhado com filtro linear, escalado à vontade; branco para ser tingido."""
    px = canvas(size, size)
    c = (size - 1) / 2.0
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c, y - c) / (size / 2.0)
            if d < 1.0:
                a = 0.55 * (1.0 - d) ** 3 + 0.45 * max(0.0, 1.0 - d * 3.2) ** 2
                px[y * size + x] = (255, 255, 255, int(255 * min(1.0, a * 1.6)))
    return px


def streak(w: int, h: int) -> list:
    """Faísca alongada (alinhada à velocidade): ponta clara, cauda que some."""
    px = canvas(w, h)
    cx = (w - 1) / 2.0
    for y in range(h):
        v = y / (h - 1)
        for x in range(w):
            t = abs(x - cx) / (w / 2.0)
            a = max(0.0, 1.0 - t * t) * (1.0 - v) ** 1.4
            if a > 0.02:
                px[y * w + x] = (255, 255, 255, int(255 * a))
    return px


def smoke(size: int) -> list:
    """Fumaça em pixel art: três bolhas sobrepostas, sombreadas de cima para baixo (tingida em cena)."""
    px = canvas(size, size)
    lobes = ((0.38, 0.55, 0.30), (0.62, 0.5, 0.28), (0.5, 0.36, 0.3))
    for y in range(size):
        for x in range(size):
            u, v = (x + 0.5) / size, (y + 0.5) / size
            inside = max(1.0 - math.hypot(u - lx, v - ly) / r for lx, ly, r in lobes)
            if inside <= 0.0:
                continue
            shade = 0.55 + 0.45 * (1.0 - v)
            a = min(1.0, inside * 3.0)
            g = int(255 * shade)
            px[y * size + x] = (g, g, g, int(255 * a))
    return px


def debris(size: int) -> list:
    """Estilhaço irregular com contorno escuro (cai girando para o chão)."""
    px = canvas(size, size)
    pts = ((1, 0), (size - 1, 1), (size - 2, size - 2), (2, size - 1), (0, 3))
    for y in range(size):
        for x in range(size):
            inside = True
            for i, (ax, ay) in enumerate(pts):
                bx, by = pts[(i + 1) % len(pts)]
                if (bx - ax) * (y - ay) - (by - ay) * (x - ax) < -0.5:
                    inside = False
                    break
            if inside:
                edge = x == 0 or y == 0 or x == size - 1 or y == size - 1
                px[y * size + x] = (90, 96, 110, 255) if edge else (200, 208, 220, 255)
    return px


def sparkle(size: int) -> list:
    """Brilho de quatro pontas (coletáveis): cruz fina com centro claro."""
    px = canvas(size, size)
    c = size // 2
    for i in range(size):
        a = int(255 * (1.0 - abs(i - c) / (c + 1)) ** 1.5)
        px[c * size + i] = (255, 255, 255, a)
        px[i * size + c] = (255, 255, 255, a)
    px[c * size + c] = WHITE
    return px


def shock(size: int) -> list:
    """Onda de choque: anel de borda macia (aditivo, linear), mais claro por dentro."""
    px = canvas(size, size)
    c = (size - 1) / 2.0
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c, y - c) / (size / 2.0)
            band = max(0.0, 1.0 - abs(d - 0.86) / 0.14)
            inner = 0.18 * max(0.0, 1.0 - abs(d - 0.7) / 0.3)
            a = min(1.0, band ** 1.5 + inner)
            if a > 0.01 and d < 1.0:
                px[y * size + x] = (255, 255, 255, int(255 * a))
    return px


def medal(size: int) -> list:
    light, dark = PALETTE["gold"]
    px = orb(size, "gold")
    c = (size - 1) / 2.0
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c, y - c)
            if size / 2.0 - 3.6 < d < size / 2.0 - 2.6:
                px[y * size + x] = (*dark, 255)
    return px


def pearl(size: int) -> list:
    px = canvas(size, size)
    c = (size - 1) / 2.0
    r = size / 2.0
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c, y - c)
            if d > r - 0.2:
                continue
            if d > r - 1.2:
                px[y * size + x] = (120, 220, 235, 255)
            elif math.hypot(x - c + 1.2, y - c + 1.2) < r * 0.35:
                px[y * size + x] = WHITE
            else:
                px[y * size + x] = (210, 248, 255, 230)
    return px


def weapon_orb(size: int, color: str, mark: str) -> list:
    """Orbe de arma: anel branco por fora (nunca parece bala) e marca da arma no corpo
    (leque = três pontas para cima, feixe = barra vertical)."""
    light, dark = PALETTE[color]
    px = ring(size, 1.0, WHITE)
    c = (size - 1) / 2.0
    body = size / 2.0 - 3.0
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c, y - c)
            if d <= body:
                px[y * size + x] = OUTLINE if d > body - 1.0 else (*light, 255)
    m = size // 2
    if mark == "laser":
        for y in range(m - 4, m + 4):
            px[y * size + m] = WHITE
            px[y * size + m - 1] = WHITE
    else:
        for dx, dy in ((-3, -1), (-3, 0), (0, -3), (0, -2), (0, -1), (0, 0), (3, -1), (3, 0),
                       (-2, 1), (-1, 2), (0, 2), (1, 2), (2, 1)):
            px[(m + dy) * size + m + dx] = (*dark, 255) if dy > 0 else WHITE
    return px


def beam(w: int, h: int) -> list:
    """Faixa horizontal com núcleo branco e bordas transparentes (esticada no comprimento do feixe)."""
    px = canvas(w, h)
    for x in range(w):
        t = abs(x - (w - 1) / 2.0) / (w / 2.0)
        a = int(255 * max(0.0, 1.0 - t * t))
        col = WHITE if t < 0.35 else (90, 240, 255)
        for y in range(h):
            px[y * w + x] = (*col[:3], a)
    return px


def glyph(size: int) -> list:
    """Pedra atlante com runa dourada: alvo do segredo de rota (nunca parece bala: quadrado)."""
    px = canvas(size, size)
    gold = (232, 184, 74, 255)
    for y in range(size):
        for x in range(size):
            edge = x in (0, size - 1) or y in (0, size - 1)
            px[y * size + x] = OUTLINE if edge else ((70, 92, 98, 255) if (x + y) % 7 else (58, 78, 84, 255))
    c = size // 2
    for d in range(-5, 6):
        px[(c + d) * size + c] = gold
    for d in range(-3, 4):
        px[(c - 3) * size + c + d] = gold
        px[(c + 3) * size + c + d] = gold
    return px


def golden_fish(size: int) -> list:
    """Peixe-luz da Corrente Dourada (1.44), de cima, cabeça para CIMA (convenção das naves): corpo em gota dourado
    com núcleo claro, nadadeiras peitorais e cauda em leque bifurcada, translúcidas. Sem contorno escuro: é luz;
    comprido e curvo, nunca parece bala (redonda) nem nave (casco reto). Perfil feito para 16 px (escala junto)."""
    light, dark = PALETTE["gold"]
    px = canvas(size, size)
    k = size / 16.0
    c = (size - 1) / 2.0
    # Meia largura do corpo por linha (da cabeça ao pedúnculo da cauda).
    body = [0.0, 1.2, 2.2, 3.0, 3.4, 3.5, 3.4, 3.1, 2.6, 2.0, 1.4, 1.0]
    for y in range(size):
        row = y / k
        for x in range(size):
            dx = abs(x - c) / k
            i = int(row)
            if i < len(body) and body[i] > 0 and dx <= body[i]:
                edge = dx / body[i]
                core = edge < 0.5 and 2 <= i <= 8
                px[y * size + x] = (255, 246, 206, 255) if core else ((*light, 255) if edge < 0.85 else (*dark, 230))
            elif 5 <= row < 8 and body[min(i, 11)] < dx <= body[min(i, 11)] + 2.2 - (row - 5) * 0.6:
                px[y * size + x] = (*light, 140)
            elif row >= 11.5:
                spread = 1.4 + (row - 11.0) * 0.85
                if dx <= 1.0 and row < 13.0:
                    px[y * size + x] = (*light, 220)
                elif spread - 1.5 <= dx <= spread:
                    px[y * size + x] = (*light, max(110, 230 - int((row - 11.0) * 30)))
    # Olhos: dois pontos escuros perto da cabeça (o peixe "olha" para onde nada).
    for ex in (c - 1.5 * k, c + 1.5 * k):
        px[round(3 * k) * size + round(ex)] = (120, 70, 10, 255)
    return px


def golden_medal(size: int) -> list:
    """Medalha grande da CORRENTE PERFEITA: medalha dourada com raios de sol, maior que a comum (12 px)."""
    light, dark = PALETTE["gold"]
    px = canvas(size, size)
    c = (size - 1) / 2.0
    core = size * 0.34
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c, y - c)
            a = math.atan2(y - c, x - c)
            ray = 0.5 + 0.5 * math.cos(a * 8.0)
            if d <= core:
                if d > core - 1.0:
                    px[y * size + x] = OUTLINE
                elif d > core - 2.0:
                    px[y * size + x] = (*dark, 255)
                elif abs(d - core * 0.62) < 0.55:
                    px[y * size + x] = (*dark, 255)
                elif math.hypot(x - c + 1.5, y - c + 1.5) < core * 0.35:
                    px[y * size + x] = WHITE
                else:
                    px[y * size + x] = (*light, 255)
            elif d <= size / 2.0 - 0.5 and ray > 0.72:
                fade = 1.0 - (d - core) / (size / 2.0 - core)
                px[y * size + x] = (255, 236, 160, int(255 * fade * (ray - 0.72) / 0.28))
    return px


def capsule_log(size: int) -> list:
    """Cápsula de registro: cristal de dados ciano dentro de moldura dourada."""
    px = canvas(size, size)
    c = (size - 1) / 2.0
    for y in range(size):
        for x in range(size):
            d = abs(x - c) + abs(y - c)
            if d <= c:
                px[y * size + x] = OUTLINE if d > c - 1.2 else ((232, 184, 74, 255) if d > c - 2.6 else (120, 245, 255, 255))
    return px


def tentacle(size: int, tip: bool) -> list:
    """Segmento de tentáculo em metal escuro, sem núcleo claro: nunca se parece com bala."""
    px = canvas(size, size)
    c = (size - 1) / 2.0
    r = size / 2.0
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c, y - c)
            if d > r - 0.2:
                continue
            if d > r - 1.2:
                px[y * size + x] = OUTLINE
            elif y < c - r * 0.35 and d < r - 2.0:
                px[y * size + x] = (78, 96, 112, 255)
            else:
                px[y * size + x] = (44, 56, 70, 255)
    if tip:
        c = (size - 1) / 2.0
        for y in range(size):
            for x in range(size):
                if math.hypot(x - c, y - c + size * 0.12) < size * 0.16:
                    px[y * size + x] = (*PALETTE["coral"][1], 255)
    return px


def beam_drone(size: int) -> list:
    """Drone emissor dos feixes dos chefes, visto de cima com a lente para baixo (+y, para o jogador): casco redondo de
    aço com aro coral do Protocolo, duas aletas laterais, antena atrás e a lente magenta (cor do feixe,
    HostileBeams.BODY) num soquete escuro. Desenhado em 2 texels por unidade, como a arte HD (o jogo o mostra na
    metade), com 4x4 amostras por texel para a borda sair suave. O jogo acende a lente durante o aviso."""
    u = size / 24.0  # texels por unidade de desenho (24 unidades de lado)
    glass = (255, 51, 107)

    def shade(x: float, y: float) -> tuple:
        dx, dy = x / u - 12.0, y / u - 12.0
        d = math.hypot(dx, dy)
        ld = math.hypot(dx, dy - 2.6)
        if ld < 4.4:
            if ld > 3.5:
                return OUTLINE
            if math.hypot(dx + 1.2, dy - 1.4) < 1.0:
                return WHITE
            k = ld / 3.5
            return (int(glass[0] * (1 - 0.4 * k)), int(glass[1] * (1 - 0.7 * k)), int(glass[2] * (1 - 0.45 * k)), 255)
        if d <= 8.6:
            if d > 7.8:
                return OUTLINE
            if d > 6.6:
                return (*PALETTE["coral"][1], 255) if dy > -5.0 else (*PALETTE["coral"][0], 255)
            if abs(dx) < 0.5 and dy < -1.5:
                return OUTLINE  # junta das duas placas do casco
            light = 0.5 - 0.5 * (dx + dy) / 9.0
            return tuple(int(lo + (hi - lo) * light) for lo, hi in zip(STEEL[:3], STEEL_LIGHT[:3])) + (255,)
        fy = abs(dy + 0.8)
        if fy < 2.6 and 7.0 < abs(dx) < 11.6:
            return OUTLINE if fy > 1.7 or abs(dx) > 10.8 else STEEL_LIGHT
        if abs(dx) < 0.9 and -11.6 < dy < -7.4:
            return (*PALETTE["coral"][0], 255) if dy < -10.4 else STEEL_LIGHT
        return (0, 0, 0, 0)

    px = canvas(size, size)
    n = 4
    for y in range(size):
        for x in range(size):
            acc = [0.0, 0.0, 0.0, 0.0]
            for sy in range(n):
                for sx in range(n):
                    c = shade(x + (sx + 0.5) / n, y + (sy + 0.5) / n)
                    acc[0] += c[0] * c[3]
                    acc[1] += c[1] * c[3]
                    acc[2] += c[2] * c[3]
                    acc[3] += c[3]
            if acc[3] > 0:
                px[y * size + x] = (int(acc[0] / acc[3]), int(acc[1] / acc[3]), int(acc[2] / acc[3]),
                                    int(acc[3] / (n * n)))
    return px


# --- Secundária na fase (revisão 10 da Sim, SecondaryFire) --------------------------------------------------------
# O míssil comum (níveis 1 a 3) é o foguete da série Void, 5x15. As ogivas dos níveis 4 e 5 são maiores e de outra cor
# para o nível se ler à primeira vista: Ogiva I em aço com ponta e faixa ciano e aletas largas; Ogiva II dourada, mais
# larga ainda, com ponta branca-quente e duas faixas. Desenhadas à mão em grade (pixel art, escala inteira), com o bico
# para cima (o WorldView gira na direção do voo); a chama é o rastro aditivo do jogo.
WARHEAD_HEAVY = [
    "...o...",
    "..oTo..",
    "..oTo..",
    ".oTTto.",
    ".oBBbo.",
    ".oBBbo.",
    ".oSSso.",
    ".oBBbo.",
    ".oBBbo.",
    ".oBBbo.",
    ".oBBbo.",
    "ooBBboo",
    "oFBBbFo",
    "oFBBbFo",
    "ooNNNoo",
    ".oNNNo.",
    "..ooo..",
]
WARHEAD_GOLD = [
    "....o....",
    "...oWo...",
    "...oWo...",
    "..oWTto..",
    "..oTTto..",
    ".oBBBBbo.",
    ".oBBBBbo.",
    ".oSSSSso.",
    ".oBBBBbo.",
    ".oBBBBbo.",
    ".oBBBBbo.",
    ".oSSSSso.",
    ".oBBBBbo.",
    "ooBBBBboo",
    "oFBBBBbFo",
    "oFBBBBbFo",
    "oooNNNooo",
    "..oNNNo..",
    "...ooo...",
]
WARHEAD_COLORS = {
    "heavy": {"o": OUTLINE, "T": (*PALETTE["cyan"][0], 255), "t": (*PALETTE["cyan"][1], 255),
              "B": (168, 186, 214, 255), "b": (92, 106, 134, 255), "S": (*PALETTE["cyan"][0], 255),
              "s": (*PALETTE["cyan"][1], 255), "F": (*PALETTE["cyan"][1], 255), "N": (44, 48, 60, 255)},
    "gold": {"o": OUTLINE, "W": WHITE, "T": (255, 240, 184, 255), "t": (232, 172, 64, 255),
             "B": (*PALETTE["gold"][0], 255), "b": (*PALETTE["gold"][1], 255), "S": (255, 248, 222, 255),
             "s": (232, 172, 64, 255), "F": (*PALETTE["coral"][0], 255), "N": (70, 44, 22, 255)},
}


def grid(rows: list, colors: dict) -> list:
    """Pixel art desenhada em texto: cada letra é uma cor de `colors`, "." é transparente."""
    return [colors.get(ch, (0, 0, 0, 0)) for row in rows for ch in row]


def capsule_px(w: int, h: int, color: str) -> list:
    """Tiro grosso dos drones nos níveis 4 e 5, sem contorno escuro (as balas inimigas têm): violeta do Plasma no 4 e
    champanhe no 5, bem mais claro que o ouro das balas inimigas, para não confundir."""
    if color == "champagne":
        return capsule(w, h, (255, 246, 214), (236, 200, 110), False)
    return capsule(w, h, PALETTE[color][0], PALETTE[color][1], False)


# --- Objetivos de fase (plano mestre 5.6) -------------------------------------------------------------
# Leitura: o atlante salvo é uma bolha OCA (anel claro, miolo quase transparente) com a silhueta dourada dentro, maior
# e mais lenta que qualquer bala (as balas são cheias, com contorno escuro e núcleo branco). Os alvos são metal
# escuro com faixa coral do Protocolo, vistos de cima e simétricos (o jogo desenha inimigo girado 180°).
STEEL = (58, 66, 82, 255)
STEEL_LIGHT = (96, 108, 128, 255)
CAPTIVE = (120, 245, 255, 255)


def survivor(size: int) -> list:
    """Atlante numa bolha de ar: anel ciano claro, brilho no alto à esquerda e a silhueta dourada (cabeça e corpo)."""
    px = canvas(size, size)
    c = (size - 1) / 2.0
    r = size / 2.0 - 0.5
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c, y - c)
            if r - 1.3 <= d <= r:
                px[y * size + x] = (170, 246, 255, 235)
            elif d < r - 1.3:
                px[y * size + x] = (120, 230, 255, 46)
    for x, y in ((4, 4), (5, 3), (4, 5)):
        px[y * size + x] = WHITE
    m = size // 2
    gold = (255, 214, 92, 255)
    for dx, dy in ((0, -4), (-1, -4), (0, -3), (-1, -3)):
        px[(m + dy) * size + m + dx] = gold
    for dy in range(-2, 3):
        for dx in (-2, -1, 0, 1):
            if dy >= 1 and dx in (-2, 1):
                continue
            px[(m + dy) * size + m + dx] = gold
    for dx, dy in ((-3, -1), (2, -1), (-2, 3), (1, 3)):
        px[(m + dy) * size + m + dx] = gold
    return px


def relic(size: int) -> list:
    """Relíquia atlante roubada: tridente de oricalco (haste e três pontas) com contorno escuro e joia ciano."""
    px = canvas(size, size)
    m = size // 2
    gold = (255, 214, 92, 255)
    cells = [(m, y) for y in range(3, size - 1)] + [(m - 1, y) for y in range(3, size - 1)]
    cells += [(x, 4) for x in range(m - 4, m + 4)] + [(m - 4, y) for y in range(1, 4)] + [(m + 3, y) for y in range(1, 4)]
    cells += [(m, 1), (m - 1, 1), (m, 2), (m - 1, 2)]
    for x, y in cells:
        for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            if 0 <= x + ox < size and 0 <= y + oy < size and px[(y + oy) * size + x + ox][3] == 0:
                px[(y + oy) * size + x + ox] = OUTLINE
    for x, y in cells:
        px[y * size + x] = gold
    px[6 * size + m] = CAPTIVE
    px[6 * size + m - 1] = CAPTIVE
    return px


def prison_barge(size: int) -> list:
    """Jaula do Protocolo vista de cima: casco blindado comprido, faixas coral nas pontas e três celas com atlantes."""
    px = canvas(size, size)
    x0, x1, y0, y1 = 7, size - 8, 2, size - 3
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            cut = min(y - y0, y1 - y) < 2 and x in (x0, x1)
            if cut:
                continue
            edge = x in (x0, x1) or y in (y0, y1)
            px[y * size + x] = OUTLINE if edge else (STEEL_LIGHT if x in (x0 + 1, x0 + 2) else STEEL)
    for y in (y0 + 2, y0 + 3, y1 - 3, y1 - 2):
        for x in range(x0 + 2, x1 - 1):
            px[y * size + x] = (*PALETTE["coral"][1], 255)
    for k in range(3):
        cy = y0 + 7 + k * 7
        for y in range(cy, cy + 4):
            for x in range(x0 + 4, x1 - 3):
                bar = (x - x0) % 3 == 0
                px[y * size + x] = OUTLINE if bar else CAPTIVE
    return px


def prison_pod(size: int) -> list:
    """Cápsula-prisão à deriva (céu e espaço): disco blindado, anel coral e a cela com grades no meio."""
    px = canvas(size, size)
    c = (size - 1) / 2.0
    r = size / 2.0 - 0.5
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c, y - c)
            if d > r:
                continue
            if d > r - 1.2:
                px[y * size + x] = OUTLINE
            elif d > r - 3.2:
                px[y * size + x] = (*PALETTE["coral"][1], 255)
            elif d > r * 0.5:
                px[y * size + x] = STEEL_LIGHT if y < c else STEEL
            else:
                px[y * size + x] = OUTLINE if int(x - c + 10) % 3 == 0 else CAPTIVE
    return px


def beacon(size: int) -> list:
    """Farol do Protocolo visto de cima: base quadrada de aço com quatro aletas e a lâmpada coral acesa no centro."""
    px = canvas(size, size)
    c = (size - 1) / 2.0
    for y in range(size):
        for x in range(size):
            dx, dy = abs(x - c), abs(y - c)
            fin = (dx < 1.6 and dy < c + 0.5) or (dy < 1.6 and dx < c + 0.5)
            body = max(dx, dy) < c - 3.0
            if body:
                px[y * size + x] = OUTLINE if max(dx, dy) > c - 4.2 else STEEL
            elif fin:
                px[y * size + x] = STEEL_LIGHT
    light, dark = PALETTE["coral"]
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c, y - c)
            if d < 3.4:
                px[y * size + x] = WHITE if d < 1.4 else ((*light, 255) if d < 2.4 else (*dark, 255))
    return px


def target_marker(size: int) -> list:
    """Mira dos alvos de objetivo: quatro cantos em L, brancos (tingidos na hora), 2 px de grossura."""
    px = canvas(size, size)
    arm = size // 4
    for k in range(arm):
        for t in (0, 1):
            for x, y in ((k, t), (t, k), (size - 1 - k, t), (size - 1 - t, k), (k, size - 1 - t), (t, size - 1 - k),
                         (size - 1 - k, size - 1 - t), (size - 1 - t, size - 1 - k)):
                px[y * size + x] = WHITE
    return px


# --- Ícone do jogo (plano mestre 11): pixel art em grade de 64, ampliada sem filtro -----------------
# A nave sobe pelo anel dourado do portal atlante, acima das ondas: a "Ascensão" num relance. Fundo em
# faixas do céu claro (alto) ao abismo (baixo). O ícone adaptativo do Android usa o mesmo desenho sem
# fundo, centralizado numa grade de 108 (a zona segura do Android é o círculo central de 66/108).

ICON_GRID = 64
GOLD = (232, 184, 74, 255)
GOLD_DARK = (150, 104, 36, 255)
CYAN = (63, 243, 255, 255)
CORAL = (255, 90, 95, 255)
HULL = (214, 230, 240, 255)
HULL_DARK = (120, 150, 176, 255)


def _blank(n: int) -> list:
    return [(0, 0, 0, 0)] * (n * n)


def icon_background(n: int, rounded: bool) -> list:
    """Faixas do céu ao abismo; cantos arredondados no ícone comum (o adaptativo é recortado pelo sistema)."""
    top, mid, bottom = (34, 98, 150), (11, 42, 77), (4, 11, 26)
    px = _blank(n)
    radius = n * 0.17
    for y in range(n):
        u = y / (n - 1)
        band = round(u * 9) / 9.0
        if band < 0.45:
            k = band / 0.45
            c = tuple(round(top[i] + (mid[i] - top[i]) * k) for i in range(3))
        else:
            k = (band - 0.45) / 0.55
            c = tuple(round(mid[i] + (bottom[i] - mid[i]) * k) for i in range(3))
        for x in range(n):
            if rounded:
                dx = max(radius - x, x - (n - 1 - radius), 0)
                dy = max(radius - y, y - (n - 1 - radius), 0)
                if dx * dx + dy * dy > radius * radius:
                    continue
            px[y * n + x] = (*c, 255)
    return px


def icon_emblem() -> list:
    """Anel do portal, nave subindo, rastro do motor e ondas, em grade de 64 com fundo transparente."""
    n = ICON_GRID
    px = _blank(n)

    def put(x, y, c):
        if 0 <= x < n and 0 <= y < n:
            px[y * n + x] = c

    cx, cy = 31.5, 29.5
    # Anel dourado com sombra interna e 8 marcas de glifo.
    for y in range(n):
        for x in range(n):
            d = math.hypot(x - cx, y - cy)
            if 18.2 <= d < 20.6:
                put(x, y, GOLD)
            elif 17.0 <= d < 18.2:
                put(x, y, GOLD_DARK)
            elif d < 17.0:
                put(x, y, (24, 74, 112, 255) if d < 12.5 else (17, 58, 94, 255))
    for k in range(8):
        a = k * math.pi / 4
        for r in (21.0, 22.0):
            put(round(cx + math.cos(a) * r), round(cy + math.sin(a) * r), GOLD)
    # Ondas na base: duas linhas de espuma em zigue-zague.
    for x in range(6, 58):
        y1 = 50 + (1 if (x // 3) % 2 else 0)
        put(x, y1, CYAN)
        if x % 2 == 0:
            put(x, y1 + 4 - (1 if (x // 4) % 2 else 0), (120, 200, 230, 255))
    # Rastro do motor (coral para dourado) atravessando o anel até as ondas.
    for y in range(41, 50):
        w = 2 if y < 45 else 1
        col = CORAL if y < 44 else (GOLD if y < 47 else (255, 236, 180, 255))
        for x in range(32 - w, 32 + w):
            put(x, y, col)
    # Nave em seta, apontando para cima, com contorno escuro.
    shape = {}
    for y in range(13, 41):
        if y < 22:
            half = (y - 13) // 3 + 1
        elif y < 33:
            half = 4 + (y - 22) // 2 + (2 if y >= 29 else 0)
        else:
            half = 4
        for x in range(32 - half, 32 + half):
            shape[(x, y)] = HULL if x < 32 else HULL_DARK
    for (x, y) in list(shape):
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            if (x + dx, y + dy) not in shape:
                put(x + dx, y + dy, OUTLINE)
    for (x, y), c in shape.items():
        put(x, y, c)
    for y in range(20, 26):
        put(31, y, CYAN)
        put(32, y, CYAN)
    for y in (37, 38, 39):
        put(29, y, CORAL)
        put(34, y, CORAL)
    # Brilhos.
    for x, y in ((12, 10), (52, 14), (9, 34), (55, 40), (46, 6)):
        put(x, y, WHITE)
    return px


def compose(base: list, top: list, n_base: int, n_top: int, ox: int, oy: int) -> list:
    out = list(base)
    for y in range(n_top):
        for x in range(n_top):
            c = top[y * n_top + x]
            if c[3] > 0:
                out[(y + oy) * n_base + x + ox] = c
    return out


def scale(px: list, n: int, k: int) -> list:
    out = []
    for y in range(n * k):
        row = px[(y // k) * n:(y // k) * n + n]
        for c in row:
            out.extend([c] * k)
    return out


def icon_full(size: int) -> list:
    n = ICON_GRID
    return scale(compose(icon_background(n, True), icon_emblem(), n, n, 0, 0), n, size // n)


def icon_adaptive(layer: str) -> list:
    n = 108
    if layer == "background":
        return scale(icon_background(n, False), n, 4)
    return scale(compose(_blank(n), icon_emblem(), n, ICON_GRID, 22, 22), n, 4)


SPRITES = {
    "bullets/orb_cyan_8.png": (8, 8, lambda: orb(8, "cyan")),
    "bullets/orb_cyan_12.png": (12, 12, lambda: orb(12, "cyan")),
    "bullets/orb_gold_12.png": (12, 12, lambda: orb(12, "gold")),
    "bullets/orb_violet_12.png": (12, 12, lambda: orb(12, "violet")),
    "bullets/orb_coral_16.png": (16, 16, lambda: orb(16, "coral")),
    "bullets/needle_gold.png": (5, 14, lambda: capsule(5, 14, PALETTE["gold"][0], PALETTE["gold"][1], True)),
    "bullets/shot_pulsar.png": (4, 12, lambda: capsule(4, 12, (226, 236, 255), (150, 170, 220), False)),
    "bullets/plasma_10.png": (10, 10, lambda: orb(10, "violet")),
    "bullets/plasma_18.png": (18, 18, lambda: orb(18, "violet")),
    "bullets/rail.png": (3, 16, lambda: capsule(3, 16, (255, 236, 220), (255, 140, 110), False)),
    "pickups/orb_plasma.png": (18, 18, lambda: weapon_orb(18, "violet", "pulsar")),
    "pickups/orb_railgun.png": (18, 18, lambda: weapon_orb(18, "coral", "laser")),
    "pickups/log.png": (14, 14, lambda: capsule_log(14)),
    "fx/drone.png": (10, 10, lambda: orb(10, "cyan")),
    "fx/drone_heavy.png": (12, 12, lambda: orb(12, "violet")),
    "fx/drone_gold.png": (12, 12, lambda: orb(12, "gold")),
    "fx/warhead_heavy.png": (7, 17, lambda: grid(WARHEAD_HEAVY, WARHEAD_COLORS["heavy"])),
    "fx/warhead_gold.png": (9, 19, lambda: grid(WARHEAD_GOLD, WARHEAD_COLORS["gold"])),
    "bullets/shot_drone_heavy.png": (6, 14, lambda: capsule_px(6, 14, "violet")),
    "bullets/shot_drone_gold.png": (6, 14, lambda: capsule_px(6, 14, "champagne")),
    "enemies/glyph.png": (20, 20, lambda: glyph(20)),
    "enemies/prison_barge.png": (32, 32, lambda: prison_barge(32)),
    "enemies/prison_pod.png": (26, 26, lambda: prison_pod(26)),
    "enemies/protocol_beacon.png": (22, 22, lambda: beacon(22)),
    "enemies/golden_fish.png": (16, 16, lambda: golden_fish(16)),
    "pickups/golden_medal.png": (22, 22, lambda: golden_medal(22)),
    "pickups/survivor.png": (16, 16, lambda: survivor(16)),
    "pickups/relic.png": (12, 12, lambda: relic(12)),
    "fx/target_marker.png": (24, 24, lambda: target_marker(24)),
    "pickups/orb_pulsar.png": (18, 18, lambda: weapon_orb(18, "blue", "pulsar")),
    "pickups/orb_laser.png": (18, 18, lambda: weapon_orb(18, "gold", "laser")),
    "pickups/medal.png": (12, 12, lambda: medal(12)),
    "pickups/pearl.png": (7, 7, lambda: pearl(7)),
    "fx/spark.png": (3, 3, lambda: [WHITE] * 9),
    "fx/ring_32.png": (32, 32, lambda: ring(32, 2.0, WHITE)),
    "fx/ring_128.png": (128, 128, lambda: ring(128, 3.0, WHITE)),
    "fx/glow_32.png": (32, 32, lambda: glow(32)),
    "fx/beam.png": (16, 4, lambda: beam(16, 4)),
    "fx/flare_64.png": (64, 64, lambda: flare(64)),
    "fx/streak.png": (4, 16, lambda: streak(4, 16)),
    "fx/smoke_16.png": (16, 16, lambda: smoke(16)),
    "fx/debris_6.png": (6, 6, lambda: debris(6)),
    "fx/sparkle_9.png": (9, 9, lambda: sparkle(9)),
    "fx/shock_64.png": (64, 64, lambda: shock(64)),
    "boss/tentacle_segment.png": (14, 14, lambda: tentacle(14, False)),
    "boss/tentacle_tip.png": (18, 18, lambda: tentacle(18, True)),
    "boss/beam_drone.png": (48, 48, lambda: beam_drone(48)),
    "icon/icon_512.png": (512, 512, lambda: icon_full(512)),
    "icon/icon_192.png": (192, 192, lambda: icon_full(192)),
    "icon/adaptive_foreground_432.png": (432, 432, lambda: icon_adaptive("foreground")),
    "icon/adaptive_background_432.png": (432, 432, lambda: icon_adaptive("background")),
}


def main() -> int:
    rows = []
    for rel, (w, h, make) in SPRITES.items():
        target = OUT / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        pixels = make()
        assert len(pixels) == w * h, rel
        target.write_bytes(png(w, h, pixels))
        rows.append({"file": target.relative_to(ROOT).as_posix(), "source": SOURCE, "license_id": LICENSE_ID,
                     "sha256": hashlib.sha256(target.read_bytes()).hexdigest()})
    index_path = ROOT / "assets" / "asset_index.json"
    index = json.loads(index_path.read_text(encoding="utf-8")) if index_path.exists() else []
    index = [r for r in index if r.get("source") != SOURCE] + rows
    index.sort(key=lambda item: item["file"])
    index_path.write_text(json.dumps(index, indent=1, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")
    print(f"{len(rows)} sprites gerados em {OUT.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
