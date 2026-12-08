"""Cápsula de resgate atlante (coletável "capsule"), em arte HD própria: um sobrevivente acenando numa cápsula de fuga.

Leitura à primeira vista, no tamanho do celular: "tem gente aí dentro, vá buscar". Casco de metal em gota vertical,
cúpula de vidro ciano grande com brilho, a silhueta escura de uma pessoa (cabeça, ombros e um braço erguido
acenando), aro dourado atlante em volta da cúpula, faixa dourada com luzes ciano, aletas e bocal embaixo e a lâmpada
do farol de socorro em cima (apagada na textura; a vista a acende piscando).

Mesmo acabamento das naves HD (tools/gen_hd_ships.py, tools/gen_sea_ships.py): 2 texels por unidade lógica, campos
de distância em numpy superamostrados SS vezes e reduzidos, relevo com luz e brilho de metal, contorno escuro fino.
Aqui a textura não gira no jogo, então a luz vem de cima à esquerda na própria textura. Sem arte de terceiros:
licença do projeto ("atlantis_generated", MIT).

  hd/pickups/rescue_pod.png  tira de FRAMES quadros (W x H unidades cada) com o braço em ângulos do aceno; a vista
                             (scripts/view/rescue_pod_art.gd) troca os quadros, balança a cápsula, pisca o farol e
                             desenha o halo de "me pegue".

Registra o arquivo em assets/asset_index.json (origem tools/gen_rescue_pod.py) e liga mipmaps no .import (na primeira
vez rode o Godot com --import e este gerador de novo).

Uso: python tools/gen_rescue_pod.py [--preview DIR]   (numpy e Pillow; determinístico: mesmos bytes a cada rodada)
"""
from __future__ import annotations

import hashlib
import json
import math
import pathlib
import sys

import numpy as np
from PIL import Image, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parent.parent
TARGET = ROOT / "assets" / "art" / "hd" / "pickups" / "rescue_pod.png"
INDEX = ROOT / "assets" / "asset_index.json"
LICENSE_ID = "atlantis_generated"
SOURCE = "tools/gen_rescue_pod.py"
TPU = 2  # texels por unidade lógica (igual a gen_hd_ships.TEXELS_PER_UNIT)
SS = 4
PPU = TPU * SS
## Quadro em unidades lógicas (o centro do quadro é o centro da cápsula) e inclinação do antebraço no aceno (graus
## da vertical, positivo para fora).
W, H = 24, 34
ARM_DEG = (-18.0, 0.0, 18.0, 0.0)
## Cúpula: centro e raio interno do vidro; o aro dourado vai de GLASS_R a RING_R.
DOME = (0.0, -4.0)
GLASS_R = 6.6
RING_R = 8.1
## Lâmpada do farol (a vista acende aqui: RescuePodArt.BEACON).
BEACON = (0.0, -14.0)

LIGHT = np.array([-0.45, -0.55, 0.7], np.float32)
LIGHT /= np.linalg.norm(LIGHT)
HALF = LIGHT + np.array([0, 0, 1], np.float32)
HALF /= np.linalg.norm(HALF)

STEEL = (0.74, 0.80, 0.87)
STEEL_DARK = (0.30, 0.36, 0.44)
GOLD = (0.95, 0.72, 0.26)
TEAL = (0.16, 0.42, 0.50)
CYAN_LIGHT = (0.45, 1.0, 1.0)


class Grid:
    def __init__(self):
        nx, ny = W * PPU, H * PPU
        xs = (np.arange(nx, dtype=np.float32) + 0.5) / PPU - W / 2
        ys = (np.arange(ny, dtype=np.float32) + 0.5) / PPU - H / 2
        self.y, self.x = np.meshgrid(ys, xs, indexing="ij")


def circle(g: Grid, cx, cy, r) -> np.ndarray:
    return np.hypot(g.x - cx, g.y - cy) - r


def box(g: Grid, cx, cy, hw, hh, r=0.0) -> np.ndarray:
    qx = np.abs(g.x - cx) - (hw - r)
    qy = np.abs(g.y - cy) - (hh - r)
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r


def segment(g: Grid, ax, ay, bx, by, r) -> np.ndarray:
    px, py = g.x - ax, g.y - ay
    dx, dy = bx - ax, by - ay
    t = np.clip((px * dx + py * dy) / (dx * dx + dy * dy), 0, 1)
    return np.hypot(px - dx * t, py - dy * t) - r


def egg(g: Grid, top_y, r1, bottom_y, r2) -> np.ndarray:
    """Cápsula de raios desiguais (gota): círculo r1 em top_y, r2 em bottom_y, lados tangentes."""
    h = bottom_y - top_y
    px, py = np.abs(g.x), g.y - top_y
    b = (r1 - r2) / h
    a = math.sqrt(1 - b * b)
    k = -b * px + a * py
    return np.where(k < 0, np.hypot(px, py) - r1,
                    np.where(k > a * h, np.hypot(px, py - h) - r2, a * px + b * py - r1))


def polygon(pts) -> np.ndarray:
    img = Image.new("L", (W * PPU, H * PPU), 0)
    from PIL import ImageDraw
    ImageDraw.Draw(img).polygon([((x + W / 2) * PPU, (y + H / 2) * PPU) for x, y in pts], fill=255)
    return np.asarray(img, np.float32) / 255


def solid(d: np.ndarray) -> np.ndarray:
    return np.clip(0.5 - d * PPU, 0, 1)


def dome_height(d: np.ndarray, w: float) -> np.ndarray:
    """Perfil arredondado: 0 na borda, w a w unidades para dentro."""
    t = np.clip(-d / w, 0, 1)
    return w * np.sqrt(1 - (1 - t) ** 2)


def gauss(a: np.ndarray, sigma_units: float) -> np.ndarray:
    s = sigma_units * PPU
    r = int(math.ceil(s * 3))
    k = np.exp(-0.5 * (np.arange(-r, r + 1, dtype=np.float32) / s) ** 2)
    k /= k.sum()
    out = np.pad(a.astype(np.float32), r, mode="edge")
    out = sum(k[i] * out[:, i:i + a.shape[1]] for i in range(2 * r + 1))
    out = sum(k[i] * out[i:i + a.shape[0], :] for i in range(2 * r + 1))
    return out.astype(np.float32)


def frame(arm_deg: float) -> Image.Image:
    g = Grid()
    alpha = np.zeros(g.x.shape, np.float32)
    albedo = np.zeros(g.x.shape + (3,), np.float32)
    height = np.zeros(g.x.shape, np.float32)
    metal = np.zeros(g.x.shape, np.float32)
    glow = np.zeros(g.x.shape + (3,), np.float32)

    def paint(m, color, h=None, met=0.0):
        nonlocal alpha, albedo, height, metal
        m = np.clip(m, 0, 1)
        albedo = albedo * (1 - m[..., None]) + np.asarray(color, np.float32) * m[..., None]
        if h is not None:
            height = height * (1 - m) + h * m
        metal = metal * (1 - m) + met * m
        alpha = np.maximum(alpha, m)

    # Aletas e bocal (atrás do casco).
    for s in (-1, 1):
        fin = polygon([(s * 3.6, 4.0), (s * 9.4, 11.6), (s * 9.0, 14.6), (s * 3.2, 11.6)])
        paint(fin, TEAL, gauss(fin, 0.5) * 1.4, 0.6)
        edge = polygon([(s * 8.2, 10.4), (s * 9.4, 11.6), (s * 9.0, 14.6), (s * 7.8, 13.6)])
        paint(edge, GOLD, gauss(fin, 0.5) * 1.4 + 0.2, 0.9)
    nozzle = box(g, 0, 14.4, 2.7, 1.6, 0.6)
    paint(solid(nozzle), STEEL_DARK, dome_height(nozzle, 1.2) + 0.5, 0.8)
    # Casco em gota, com brilho de cilindro.
    hull = egg(g, DOME[1], 9.0, 9.4, 4.6)
    paint(solid(hull), STEEL, dome_height(hull, 6.0), 0.85)
    # Faixa dourada com luzes ciano e a costura do casco.
    band = solid(box(g, 0, 6.4, 12, 0.9)) * solid(hull + 0.2)
    paint(band, GOLD, height + 0.35 * band, 1.0)
    seam = solid(box(g, 0, 9.6, 12, 0.22)) * solid(hull + 0.6)
    albedo = albedo * (1 - 0.5 * seam[..., None])
    for x in (-3.4, 0.0, 3.4):
        dot = solid(circle(g, x, 6.4, 0.55))
        paint(dot, CYAN_LIGHT, height, 0.0)
        glow = np.maximum(glow, np.asarray(CYAN_LIGHT, np.float32) * (dot * 0.8 + gauss(dot, 0.5) * 0.6)[..., None])
    # Farol: base escura e lâmpada vermelha apagada.
    housing = box(g, BEACON[0], BEACON[1] + 1.2, 2.0, 1.1, 0.6)
    paint(solid(housing), STEEL_DARK, dome_height(housing, 1.0) + 5.2, 0.8)
    lamp = circle(g, *BEACON, 1.35)
    paint(solid(lamp), (0.62, 0.12, 0.10), dome_height(lamp, 1.35) + 5.6, 0.3)
    # Aro dourado atlante (toro) e cúpula.
    rd = np.hypot(g.x - DOME[0], g.y - DOME[1])
    mid, half_w = (GLASS_R + RING_R) / 2, (RING_R - GLASS_R) / 2
    ring_d = np.abs(rd - mid) - half_w
    paint(solid(ring_d), GOLD, dome_height(ring_d, half_w) + 5.0, 1.0)
    rivets = sum(solid(circle(g, DOME[0] + mid * math.cos(a), DOME[1] + mid * math.sin(a), 0.32))
                 for a in np.linspace(0, 2 * math.pi, 12, endpoint=False))
    albedo = albedo * (1 - 0.45 * np.clip(rivets, 0, 1)[..., None])

    # Luz: difusa, especular e oclusão pelo relevo.
    h = gauss(height, 0.15)
    gy, gx = np.gradient(h, 1.0 / PPU)
    n = np.dstack([-gx, -gy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    diff = np.clip(n @ LIGHT, 0, 1)
    spec = np.clip(n @ HALF, 0, 1) ** 30
    sheen = np.clip(n @ HALF, 0, 1) ** 5
    ao = np.clip(1 - np.clip(gauss(height, 1.2) - height, 0, None) * 0.5, 0.5, 1)
    m = metal[..., None]
    rgb = albedo * (0.30 + 0.85 * diff[..., None]) * ao[..., None]
    rgb = rgb + (spec[..., None] * (0.3 + 0.7 * m) * 0.9 + sheen[..., None] * m * 0.10) * np.array(
        [1.0, 0.98, 0.92], np.float32)

    # Vidro: degradê ciano, sombra junto ao aro, a pessoa acenando e o reflexo por cima.
    glass = solid(rd - GLASS_R)
    t = (g.y - (DOME[1] - GLASS_R)) / (2 * GLASS_R)
    gcol = np.dstack([0.40 - 0.30 * t, 0.92 - 0.38 * t, 1.0 - 0.22 * t])
    gcol = gcol * (1 - 0.45 * np.clip(rd / GLASS_R, 0, 1)[..., None] ** 4)
    cx, cy = DOME
    a = math.radians(arm_deg)
    # Acena com o braço do lado direito da tela, longe do reflexo do vidro (que fica em cima à esquerda).
    sx, sy = cx + 1.6, cy + 2.4
    ex, ey = cx + 3.7, cy + 0.8
    hx, hy = ex + 2.9 * math.sin(a), ey - 2.9 * math.cos(a)
    person_d = np.minimum.reduce([
        circle(g, cx - 1.0, cy - 1.7, 1.95),  # cabeça
        box(g, cx - 1.0, cy + 4.9, 3.5, 3.6, 2.2),  # ombros e peito
        segment(g, sx, sy, ex, ey, 0.95),  # braço
        segment(g, ex, ey, hx, hy, 0.75),  # antebraço
        circle(g, hx, hy, 1.2),  # mão
    ])
    person = solid(person_d) * glass
    pcol = np.dstack([0.05 + 0.05 * (1 - t), 0.10 + 0.06 * (1 - t), 0.19 + 0.07 * (1 - t)])
    rim = np.clip(person - gauss(person, 0.35), 0, 1) * solid(circle(g, cx - 2.0, cy - 3.5, 6.5))
    pcol = pcol + rim[..., None] * np.array([0.9, 1.2, 1.3], np.float32)
    gcol = gcol * (1 - person[..., None]) + pcol * person[..., None]
    shine = solid(circle(g, cx, cy, GLASS_R - 0.9)) * (1 - solid(circle(g, cx + 1.1, cy + 1.0, GLASS_R - 0.9)))
    shine = gauss(shine, 0.25) * np.clip((-(g.x - cx) - (g.y - cy)) / GLASS_R + 0.2, 0, 1)
    spot = gauss(solid(circle(g, cx - 2.6, cy - 4.2, 0.8)), 0.3)
    gcol = gcol + (shine * 0.75 + spot * 0.9)[..., None]
    rgb = rgb * (1 - glass[..., None]) + gcol * glass[..., None]
    alpha = np.maximum(alpha, glass)
    rgb = np.clip(rgb + glow, 0, 1)

    # Reduz SS vezes e põe o contorno escuro fino.
    pre = np.dstack([rgb * alpha[..., None], alpha])
    size = (W * TPU, H * TPU)
    chans = [np.asarray(Image.fromarray(pre[..., k].astype(np.float32), "F").resize(size, Image.Resampling.BOX),
                        np.float32) for k in range(4)]
    a = chans[3]
    rgb = np.dstack(chans[:3]) / np.maximum(a, 1e-4)[..., None]
    grown = np.asarray(Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3)), np.float32) / 255
    ring = np.clip(grown - a, 0, 1) * 0.85
    dark = np.array([0.02, 0.035, 0.06], np.float32)
    out_a = a + ring * (1 - a)
    col = (rgb * a[..., None] + dark * (ring * (1 - a))[..., None]) / np.maximum(out_a, 1e-4)[..., None]
    return Image.fromarray((np.clip(np.dstack([col, out_a]), 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")


def build() -> Image.Image:
    frames = [frame(deg) for deg in ARM_DEG]
    fw, fh = frames[0].size
    strip = Image.new("RGBA", (fw * len(frames), fh), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        strip.paste(f, (i * fw, 0))
    return strip


def preview(strip: Image.Image, folder: pathlib.Path) -> None:
    """Folha sobre o mar escuro: os quadros a 1x (tamanho lógico) e 3x, e a cápsula com halo e farol no campo."""
    folder.mkdir(parents=True, exist_ok=True)
    sea = (10, 34, 52, 255)
    fw, fh = strip.width // len(ARM_DEG), strip.height
    frames = [strip.crop((i * fw, 0, (i + 1) * fw, fh)) for i in range(len(ARM_DEG))]
    one = [f.resize((W, H), Image.Resampling.LANCZOS) for f in frames]
    three = [f.resize((W * 3, H * 3), Image.Resampling.LANCZOS) for f in frames]
    sheet = Image.new("RGBA", (len(frames) * (W * 3 + 12) + 12, H * 3 + H + 36), sea)
    for i, (o, t) in enumerate(zip(one, three)):
        sheet.alpha_composite(o, (12 + i * (W * 3 + 12), 8))
        sheet.alpha_composite(t, (12 + i * (W * 3 + 12), H + 20))
    sheet.save(folder / "rescue_pod_frames.png")
    # Contexto: campo de 270 x 180 unidades a 4 px por unidade (celular), com halo, farol aceso e a cápsula antiga.
    k = 4
    field = Image.new("RGBA", (270 * k, 180 * k), sea)
    yy, xx = np.mgrid[0:field.height, 0:field.width].astype(np.float32)
    for i, (px, beacon_on) in enumerate(((70, True), (150, False))):
        cx, cy = px * k, 90 * k
        r = np.hypot(xx - cx, yy - cy) / k
        halo = np.clip(1 - np.abs(r - 15.0) / 1.2, 0, 1) * 0.5 + np.clip(1 - r / 16.0, 0, 1) ** 2 * 0.25
        layer = np.zeros((field.height, field.width, 4), np.float32)
        layer[..., :3] = (0.45, 1.0, 0.95)
        layer[..., 3] = halo
        if beacon_on:
            br = np.hypot(xx - cx - BEACON[0] * k, yy - cy - BEACON[1] * k) / k
            b = np.clip(1 - br / 5.0, 0, 1) ** 2
            layer[..., :3] = layer[..., :3] * (1 - b[..., None]) + np.array([1.0, 0.3, 0.15]) * b[..., None]
            layer[..., 3] = np.maximum(layer[..., 3], b)
        field.alpha_composite(Image.fromarray((layer * 255).astype(np.uint8), "RGBA"))
        pod = frames[i * 2].resize((W * k, H * k), Image.Resampling.LANCZOS)
        field.alpha_composite(pod, (cx - W * k // 2, cy - H * k // 2))
    old = ROOT / "assets" / "art" / "generated" / "pickups" / "capsule.png"
    if old.exists():
        o = Image.open(old).convert("RGBA")
        field.alpha_composite(o.resize((o.width * k, o.height * k), Image.Resampling.NEAREST),
                              (225 * k - o.width * k // 2, 90 * k - o.height * k // 2))
    field.save(folder / "rescue_pod_context.png")


def mipmaps_on(path: pathlib.Path) -> None:
    imp = path.with_name(path.name + ".import")
    if imp.exists():
        text = imp.read_text(encoding="utf-8")
        if "mipmaps/generate=false" in text:
            imp.write_text(text.replace("mipmaps/generate=false", "mipmaps/generate=true"), encoding="utf-8",
                           newline="\n")


def main() -> int:
    strip = build()
    TARGET.parent.mkdir(parents=True, exist_ok=True)
    strip.save(TARGET, optimize=True)
    mipmaps_on(TARGET)
    index = json.loads(INDEX.read_text(encoding="utf-8")) if INDEX.exists() else []
    index = [r for r in index if r.get("source") != SOURCE]
    index.append({"file": TARGET.relative_to(ROOT).as_posix(), "source": SOURCE, "license_id": LICENSE_ID,
                  "sha256": hashlib.sha256(TARGET.read_bytes()).hexdigest()})
    index.sort(key=lambda item: item["file"])
    INDEX.write_text(json.dumps(index, indent=1, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")
    print(f"rescue_pod {strip.width}x{strip.height}px ({len(ARM_DEG)} quadros)")
    if "--preview" in sys.argv:
        preview(strip, pathlib.Path(sys.argv[sys.argv.index("--preview") + 1]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
