"""Sintetiza os sons de emoção dos menus: comprar, melhorar, escolher e desbloquear nave (1.46).

Os menus eram "chapados": comprar, melhorar e desbloquear tocavam só o clique genérico. Estes sons dão o peso de
cada ato (ids que as telas tocam com AudioManager.play_ui / play):
  - ui_buy        compra comum: o clique mecânico da caixa, moedas caindo e o sino brilhante (Mi6 e Si5); 0,9 s;
  - ui_buy_big    compra premium: subida de ruído e de tom, chuva de moedas, o arpejo Sol-Si-Ré-Sol dos sinos com um
                  baque grave e brilho por cima; 1,6 s;
  - ui_upgrade    melhora de nível: carga que sobe, o "clamp" metálico (baque e sino inarmônico) e o brilho de Ré6; 1,2 s;
  - ui_upgrade_max nível máximo: fanfarra curta de metais em Dó (Sol-Dó-Mi e o acorde aberto), sinos e brilho; 1,8 s;
  - ui_select_ship ignição do motor (baque, turbina que sobe e o zumbido que firma) e a trava holográfica (dois
                  pings e um traço); 0,8 s;
  - ui_unlock     nave nova: impacto grave com sub-boom, a revelação (vento que abre) e um coral que sobe por
                  Ré-Lá-Ré-Fá#-Lá com sinos no topo; 2,2 s;
  - ui_deny       recusa: duas notas suaves que descem (Sol4 a Ré#4), sem aresta; 0,28 s; pico em -6 dBFS;
  - ui_hover      tique de 40 ms (seno de 1,8 kHz com ataque de 3 ms), pico em -14 dBFS;
  - ui_coin_fly_1..3  tilintar curto de uma moeda voando, em três alturas (Dó7, Ré7, Mi7 de sino de metal); 0,2 s;
  - ui_reveal     varredura de revelação: ar que abre de 250 Hz a 4 kHz, tom que sobe uma quinta e um sino no fim; 0,7 s.

Tudo é síntese do projeto (MIT, a mesma entrada atlantis_power_sfx do registro de licenças): usa os osciladores,
filtros, reverberação e limitador de tools/mix_power_audio.py e os sinos de tools/mix_alert_audio.py, com sementes
fixas (rodar de novo gera o mesmo som). Mono, 44,1 kHz, sem silêncio no começo, Ogg Vorbis q5 pelo ffmpeg. Pico em
-1 dBFS (a menos dos dois sons suaves acima), nível ativo (RMS) na faixa dos demais fx (-14 a -18 dBFS).

Saída: D:\\src\\assets-downloaded\\atlantis-mix\\ui\\ui_*.ogg, que tools/ui_audio_assets.json copia para
assets/audio/sfx/ (python -I tools/sync_assets.py). Requer numpy e o ffmpeg ($FFMPEG, D:\\.ai\\tools\\ffmpeg\\bin ou
o PATH):
  python tools/mix_ui_audio.py [--src DIR] [--only buy,unlock] [--measure ARQUIVO_OU_PASTA ...]
"""
import argparse
import pathlib
import sys

import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from mix_alert_audio import decode, encode, measure, soft_bell, tone  # noqa: E402
from mix_power_audio import (  # noqa: E402
    SR, boom, bell, brass, bus, db, env, fft_filter, glide, mix, n_of, noise, osc, reverb, shimmer, svf, times,
    whoosh,
)

## Parciais de metal (moeda e chapa): inarmônicas, o que dá o "tchin" em vez do sino musical.
COIN = (1.0, 2.76, 5.4)
CLAMP = (1.0, 2.32, 3.87, 5.1)
SOUNDS: dict = {}


def coin_clink(f: float, seconds: float = 0.25, tau: float = 0.08) -> np.ndarray:
    """Uma moeda batendo: parciais de metal que caem rápido e um estalo de ruído no ataque."""
    click = fft_filter(noise(0.006, int(f)), lo=2500.0, hi=7000.0) * np.linspace(1.0, 0.0, n_of(0.006))
    y = bell(f, seconds, COIN, tau, 0.001)
    y[:len(click)] += 0.4 * click * np.abs(y).max()
    return y


def coins(count: int, span: float, seed: int, f_lo: float = 1500.0, f_hi: float = 3300.0) -> np.ndarray:
    """Moedas caindo: `count` tinidos em tempos e alturas sorteados, mais densos no começo e cada vez mais fracos."""
    rng = np.random.default_rng(seed)
    y = np.zeros(n_of(span) + n_of(0.3))
    for k in range(count):
        c = coin_clink(rng.uniform(f_lo, f_hi), 0.22, rng.uniform(0.04, 0.09))
        i = n_of(span * (k / count) ** 1.3 + rng.uniform(0.0, 0.02))
        y[i:i + len(c)] += c[:len(y) - i] * (1.0 - 0.6 * k / count) * rng.uniform(0.5, 1.0)
    return y


def register_click(seconds: float = 0.06) -> np.ndarray:
    """Clique mecânico da caixa: dois estalos secos de madeira e mola, abafados."""
    y = svf(noise(seconds, 11), 1800.0, 1.4, "band") * env(seconds, 0.001, 0.008)
    y += 0.6 * svf(noise(seconds, 12), 700.0, 1.2, "band") * env(seconds, 0.001, 0.02)
    return y


# ---------------------------------------------------------------- compra

def ui_buy() -> np.ndarray:
    total = 0.9
    y = bus([(register_click(), -4.0), (coins(7, 0.3, 21), -3.0, 0.05),
             (soft_bell(1318.5, 0.7, 0.28), -3.0, 0.13), (soft_bell(987.8, 0.5, 0.2), -7.0, 0.12),
             (shimmer(0.4, 5, 22, 2200.0, 4800.0, 1.0), -14.0, 0.15)])
    y = fft_filter(y, lo=120.0, hi=6500.0)
    return mix([(reverb(y, 0.6, 0.14, 23, 4500.0), 0.0)], total * 1000.0, 200.0, 2.5)


def ui_buy_big() -> np.ndarray:
    total = 1.6
    rise_len = 0.4
    rise = svf(noise(rise_len, 31), glide(300.0, 3500.0, rise_len, 1.8), 1.0, "band") * (times(rise_len) / rise_len) ** 2
    rise_tone = osc(glide(262.0, 784.0, rise_len, 1.5), rise_len) * (times(rise_len) / rise_len) ** 2
    arp = [(soft_bell(f, 1.0 if k == 3 else 0.5, 0.45 if k == 3 else 0.2), -4.0 if k == 3 else -6.0, 0.4 + 0.09 * k)
           for k, f in enumerate((784.0, 987.8, 1174.7, 1568.0))]
    y = bus([(register_click(), -8.0), (rise, -10.0), (rise_tone, -12.0),
             (coins(14, 0.7, 32), -5.0, 0.4), (boom(0.8, 90.0, 45.0, 0.3, 33), -3.0, 0.4),
             (tone(196.0, 1.0, (1.0, 0.35, 0.15)) * env(1.0, 0.04, 0.4), -12.0, 0.4)] + arp
            + [(shimmer(0.9, 14, 34, 2200.0, 5200.0, 1.0), -14.0, 0.55)])
    y = fft_filter(y, lo=50.0, hi=6500.0)
    return mix([(reverb(y, 1.0, 0.2, 35, 4000.0), 0.0)], total * 1000.0, 300.0, 2.5)


# ---------------------------------------------------------------- melhora

def _clamp(seed: int) -> np.ndarray:
    """O encaixe de metal: baque seco, estalo de ruído e sino inarmônico de chapa."""
    thud = boom(0.25, 140.0, 60.0, 0.07, seed)
    snap = svf(noise(0.08, seed + 1), 1500.0, 1.0, "band") * env(0.08, 0.001, 0.015)
    return bus([(thud, 0.0), (snap, -3.0), (bell(520.0, 0.4, CLAMP, 0.1, 0.001), -6.0)])


def ui_upgrade() -> np.ndarray:
    total = 1.2
    cl = 0.5
    charge = osc(glide(180.0, 720.0, cl, 1.4), cl, "saw") * (times(cl) / cl) ** 1.4
    charge = svf(charge, glide(300.0, 2400.0, cl, 1.4), 0.9)
    y = bus([(charge, -5.0), (_clamp(41), -2.0, cl), (soft_bell(1174.7, 0.8, 0.3), -6.0, cl + 0.03),
             (soft_bell(1760.0, 0.6, 0.22), -9.0, cl + 0.1), (shimmer(0.5, 8, 42, 2400.0, 5000.0, 1.0), -14.0, cl + 0.05)])
    y = fft_filter(y, lo=60.0, hi=6500.0)
    return mix([(reverb(y, 0.6, 0.12, 43, 4500.0), 0.0)], total * 1000.0, 220.0, 2.5)


def ui_upgrade_max() -> np.ndarray:
    total = 1.8
    heads = [(brass([f], 0.3, 0.02, 3000.0, 0.15, 51 + k), -4.0, 0.14 * k) for k, f in enumerate((196.0, 261.6, 329.6))]
    chord = brass([261.6, 329.6, 392.0, 523.3], 1.2, 0.03, 3500.0, 0.7, 55)
    bells = [(soft_bell(f, 0.9, 0.35), -8.0, 0.55 + 0.07 * k) for k, f in enumerate((1046.5, 1318.5, 1568.0, 2093.0))]
    y = bus([(_clamp(52), -4.0)] + heads + [(chord, -2.0, 0.45), (boom(0.9, 98.0, 49.0, 0.3, 56), -5.0, 0.45)] + bells
            + [(shimmer(1.0, 18, 57, 2400.0, 5400.0, 1.0), -14.0, 0.55)])
    y = fft_filter(y, lo=60.0, hi=6000.0)
    return mix([(reverb(y, 1.0, 0.18, 58, 4000.0), 0.0)], total * 1000.0, 350.0, 2.5)


# ---------------------------------------------------------------- nave

def ui_select_ship() -> np.ndarray:
    total = 0.8
    turb = svf(noise(0.5, 61), glide(250.0, 2000.0, 0.5, 1.2), 1.6, "band") * (0.15 + 0.85 * np.minimum(times(0.5) / 0.35, 1.0) ** 2) \
        * np.exp(-np.maximum(0.0, times(0.5) - 0.35) / 0.06)
    hum = tone(glide(55.0, 110.0, 0.6, 0.6), 0.6, (1.0, 0.5, 0.25, 0.12)) * env(0.6, 0.02, 0.3, 0.1)
    lock = [(soft_bell(2093.0, 0.3, 0.1), -5.0, 0.42), (soft_bell(3136.0, 0.3, 0.1), -7.0, 0.5)]
    trace = svf(noise(0.12, 62), glide(1200.0, 4200.0, 0.12), 2.0, "band") * env(0.12, 0.01, 0.04)
    y = bus([(boom(0.35, 80.0, 45.0, 0.12, 63), -3.0), (turb, -5.0), (hum, -6.0), (trace, -10.0, 0.38)] + lock)
    y = fft_filter(y, lo=40.0, hi=6000.0)
    return mix([(reverb(y, 0.4, 0.1, 64, 4000.0), 0.0)], total * 1000.0, 180.0, 2.5)


def ui_unlock() -> np.ndarray:
    total = 2.2
    t = times(1.6)
    open_air = svf(noise(1.6, 71), 200.0 + 2200.0 * np.sin(np.pi * np.minimum(t / 1.6, 1.0)) ** 2, 0.7) \
        * np.sin(np.pi * np.minimum(t / 1.6, 1.0)) ** 1.5
    notes = (146.8, 220.0, 293.7, 370.0, 440.0)
    choir = [(tone(f, 1.6 - 0.15 * k, (1.0, 0.4, 0.2, 0.1)) * env(1.6 - 0.15 * k, 0.25, 0.9, 0.2), -7.0 - k * 0.5, 0.15 + 0.2 * k)
             for k, f in enumerate(notes)]
    bells = [(soft_bell(f, 1.0, 0.5), -9.0, 0.9 + 0.12 * k) for k, f in enumerate((880.0, 1108.7, 1318.5, 1760.0))]
    y = bus([(boom(1.2, 62.0, 30.0, 0.55, 72), 0.0), (open_air, -8.0), (whoosh(0.3, 400.0, 3000.0, 1.0, 0.05, 73), -9.0)]
            + choir + bells + [(shimmer(1.2, 20, 74, 2200.0, 5600.0, 1.2), -15.0, 0.9)])
    y = fft_filter(y, lo=30.0, hi=6000.0)
    return mix([(reverb(y, 1.6, 0.26, 75, 3500.0), 0.0)], total * 1000.0, 450.0, 2.5)


# ---------------------------------------------------------------- recusa e detalhes

def ui_deny() -> np.ndarray:
    def note(f: float, d: float) -> np.ndarray:
        return tone(f, d, (1.0, 0.25)) * env(d, 0.006, 0.07)

    y = bus([(note(392.0, 0.14), 0.0), (note(311.1, 0.2), -1.0, 0.09)])
    y = fft_filter(y, lo=100.0, hi=1600.0)
    return mix([(y, 0.0)], 280.0, 90.0, 0.0)


def ui_hover() -> np.ndarray:
    return mix([(osc(1800.0, 0.04) * env(0.04, 0.003, 0.009), 0.0)], 40.0, 12.0, 0.0)


def _coin_fly(f: float, seed: int) -> np.ndarray:
    y = bus([(coin_clink(f, 0.2, 0.05), 0.0), (coin_clink(f * 1.5, 0.16, 0.035), -6.0, 0.045)])
    y = fft_filter(y, lo=800.0, hi=8000.0)
    return mix([(y, 0.0)], 200.0, 70.0, 1.5)


def ui_reveal() -> np.ndarray:
    total = 0.7
    t = times(0.55)
    sweep = svf(noise(0.55, 81), glide(250.0, 4000.0, 0.55, 1.1), 0.9, "band") * np.sin(np.pi * np.minimum(t / 0.55, 1.0)) ** 1.4
    rise = tone(glide(220.0, 330.0, 0.5, 1.0), 0.5, (1.0, 0.3)) * env(0.5, 0.12, 0.25)
    y = bus([(sweep, 0.0), (rise, -9.0), (soft_bell(1318.5, 0.35, 0.16), -9.0, 0.42)])
    y = fft_filter(y, lo=100.0, hi=6000.0)
    return mix([(reverb(y, 0.5, 0.12, 82, 4000.0), 0.0)], total * 1000.0, 180.0, 2.5)


SOUNDS.update({"buy": ui_buy, "buy_big": ui_buy_big, "upgrade": ui_upgrade, "upgrade_max": ui_upgrade_max,
               "select_ship": ui_select_ship, "unlock": ui_unlock, "deny": ui_deny, "hover": ui_hover,
               "coin_fly_1": lambda: _coin_fly(2093.0, 91), "coin_fly_2": lambda: _coin_fly(2349.3, 92),
               "coin_fly_3": lambda: _coin_fly(2637.0, 93), "reveal": ui_reveal})
## Pico alvo por som (dBFS): os demais ficam em -1; recusa e tique entram baixos de propósito.
PEAKS = {"deny": -6.0, "hover": -14.0}
## Duração esperada (ms): mínimo e máximo.
LIMITS = {"buy": (600, 1100), "buy_big": (1200, 1900), "upgrade": (900, 1450), "upgrade_max": (1400, 2100),
          "select_ship": (550, 1000), "unlock": (1700, 2500), "deny": (120, 350), "hover": (25, 60),
          "coin_fly_1": (80, 260), "coin_fly_2": (80, 260), "coin_fly_3": (80, 260), "reveal": (450, 900)}


def write(path: pathlib.Path, x: np.ndarray, peak_db: float) -> dict:
    """Grava e confere o decodificado: o Vorbis mexe no pico, então regrava até ficar a até 0,25 dB do alvo."""
    target = 10 ** (peak_db / 20.0)
    x = x * (target / max(np.abs(x).max(), 1e-12))
    for _ in range(8):
        encode(path, x)
        back = decode(path)
        peak = float(np.abs(back).max())
        if target * 0.97 <= peak <= target * 1.001:
            break
        x = x * (target / peak) * 0.996
    m = measure(back)
    print(f"{path.name}: {m['ms']:.0f} ms, pico {m['peak']:.1f} dBFS, RMS ativo {m['arms']:.1f} dBFS, "
          f"centro {m['cent']:.0f} Hz, acima de 4 kHz {m['hi4']:.1f}%")
    return m


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--src", default=r"D:\src\assets-downloaded")
    parser.add_argument("--only", default="", help="lista separada por vírgula, ex.: buy,unlock")
    parser.add_argument("--measure", nargs="*", default=None, help="só mede os arquivos ou pastas dados")
    args = parser.parse_args()
    if args.measure is not None:
        for item in args.measure:
            p = pathlib.Path(item)
            for f in sorted(p.glob("*")) if p.is_dir() else [p]:
                if f.suffix in (".ogg", ".wav"):
                    m = measure(decode(f))
                    print(f"{f.stem:20s} {m['ms']:6.0f} ms  pico {m['peak']:5.1f}  RMS {m['arms']:5.1f}  "
                          f"crista {m['crest']:4.1f}  centro {m['cent']:5.0f} Hz  >4k {m['hi4']:4.1f}%  A {m['a']:5.1f}")
        return 0
    out = pathlib.Path(args.src) / "atlantis-mix" / "ui"
    out.mkdir(parents=True, exist_ok=True)
    failed = 0
    for name in [w for w in args.only.split(",") if w] or list(SOUNDS):
        peak_db = PEAKS.get(name, -1.0)
        m = write(out / f"ui_{name}.ogg", SOUNDS[name](), peak_db)
        lo, hi = LIMITS[name]
        if abs(m["peak"] - peak_db) > 0.35 or not lo <= m["ms"] <= hi:
            print(f"  ERRO: ui_{name}.ogg fora do padrão")
            failed += 1
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
