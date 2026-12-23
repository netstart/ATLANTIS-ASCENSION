"""Máscara circular na folha de explosão de 192 px do ansimuz (CC0): o clarão dos quadros 14 a 18 enche o
quadrado inteiro e aparecia na tela como um retângulo. Além do corte redondo, o laranja do clarão fica
translúcido nesses quadros para o cenário aparecer. Grava o derivado em assets/ e o registra no asset_index.

Fonte: tools/art_src/ansimuz_explosion_192.png (explosion-5.png do pacote, sem alterações; fora do jogo).
Uso:  python tools/mask_explosions.py   (precisa de numpy e Pillow)
"""
import hashlib
import json
import pathlib

import numpy as np
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / "tools" / "art_src" / "ansimuz_explosion_192.png"
OUT = ROOT / "assets" / "art" / "generated" / "explosions" / "ansimuz_explosion_192.png"
SIZE = 192
RADIUS = 95.0  # alfa zero daqui para fora, dentro do quadro (raio inscrito: 96)
SOFT = 2.0  # largura da borda suavizada, em px
FLASH = (255, 166, 25)  # laranja chapado do clarão; o núcleo escuro e os anéis têm outras cores e ficam opacos
# quadros 12 e 13 (discos pequenos e chapados): (alfa, largura da queda até a borda do próprio disco)
DISCS = {12: (0.85, 16.0), 13: (0.75, 24.0)}
# demais quadros: (alfa do laranja, largura da queda radial até RADIUS)
FADE = {14: (0.7, 40.0), 15: (0.5, 40.0), 16: (0.35, 40.0), 17: (0.6, SOFT), 18: (0.6, SOFT)}


def main() -> None:
    sheet = np.array(Image.open(SRC).convert("RGBA"))
    axis = np.arange(SIZE) + 0.5 - SIZE / 2
    dist = np.hypot(*np.meshgrid(axis, axis))
    mask = np.clip((RADIUS - dist) / SOFT, 0.0, 1.0)
    for f in range(sheet.shape[1] // SIZE):
        frame = sheet[:, f * SIZE:(f + 1) * SIZE]
        alpha = frame[..., 3] * mask
        flash = np.all(frame[..., :3] == FLASH, axis=-1) & (frame[..., 3] > 0)
        if f in FADE:
            strength, width = FADE[f]
            alpha[flash] = frame[..., 3][flash] * strength * np.clip((RADIUS - dist[flash]) / width, 0.0, 1.0)
        elif f in DISCS:
            strength, width = DISCS[f]
            y, x = np.nonzero(flash)
            edge = np.sqrt(len(x) / np.pi) - np.hypot(x - x.mean(), y - y.mean())
            alpha[flash] = frame[..., 3][flash] * strength * np.clip(edge / width, 0.0, 1.0)
        frame[..., 3] = np.round(alpha).astype(np.uint8)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(sheet).save(OUT, optimize=True)
    index_path = ROOT / "assets" / "asset_index.json"
    name = OUT.relative_to(ROOT).as_posix()
    index = [r for r in json.loads(index_path.read_text(encoding="utf-8")) if r["file"] != name]
    index.append({"file": name, "source": "tools/mask_explosions.py", "license_id": "ansimuz_animated_explosions",
                  "sha256": hashlib.sha256(OUT.read_bytes()).hexdigest()})
    index.sort(key=lambda item: item["file"])
    index_path.write_text(json.dumps(index, indent=1, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
