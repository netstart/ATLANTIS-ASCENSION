"""Sintetiza as camadas da música que sobe junto (1.42.0, plano .ai/09, Pilar E e item N).

  - layer_perc_<trilha>  percussão em laço da Escalada (trecho II em diante): dois compassos de 4/4 no BPM exato da
                         trilha (data/music.json, tools/measure_music.py), com o laço fechado na amostra (a cauda
                         volta para o começo). Tambores graves afinados na tônica e na quinta da tonalidade da
                         trilha, um tom de madeira abafado e um chocalho escuro (faixa de 1,2 a 3,2 kHz, nada de
                         chimbal brilhante). O laço começa no primeiro tempo forte: o jogo o toca na fase da faixa;
  - fx_stinger_major,
    fx_stinger_minor     trecho vencido: três sinos subindo tônica, terça e quinta (Ré5, Fá#5 ou Fá5, Lá5) sobre o
                         Ré4 com a quinta. O jogo afina para a tônica da trilha (no máximo 6 semitons para cada
                         lado) e escolhe o modo dela: o ouvido aprende "subi mais um degrau" na própria música;
  - fx_note_kill_low,
    fx_note_kill_high    nota do abate: macete curto e macio (fundamental, a quarta parcial fraca e um estalo de
                         ataque), em Mi4 e Mi5; o jogo escolhe a mais perto da nota pedida e afina na escala.

Tudo é síntese do projeto (MIT, a mesma entrada atlantis_power_sfx do registro de licenças), com os osciladores e
filtros de tools/mix_power_audio.py e sementes fixas: rodar de novo gera o mesmo som.

Volume: os stingers e as notas com pico em -1 dBFS (padrão dos efeitos; o jogo os toca mais baixo); a percussão em
LOOP_LUFS integrado (ITU-R BS.1770 pelo ebur128 do ffmpeg) e pico real até -1 dBTP, para ficar uns 6 LU abaixo das
trilhas (-14 LUFS, tools/prepare_battle_music.py) antes do volume do jogo. Nada passa de 5% de energia acima de
4 kHz (o dono cortou os agudos de todos os efeitos).

Saída: D:\\src\\assets-downloaded\\atlantis-mix\\music_layers\\*.ogg, que tools/music_layer_assets.json copia para
assets/audio/sfx/. Requer numpy e o ffmpeg ($FFMPEG, D:\\.ai\\tools\\ffmpeg\\bin ou o PATH):
  python tools/mix_music_layers.py [--src DIR] [--only perc,stinger,note]
Rode depois de tools/measure_music.py (lê o BPM, a fase e o tom) e rode o measure_music de novo depois (ele mede a
nota de base das amostras afinadas).
"""
import argparse
import json
import pathlib
import re
import subprocess
import sys
import tempfile
import wave

import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from mix_power_audio import SR, PEAK_DB, bell, bus, env, fft_filter, mix, n_of, noise, osc, reverb, svf, times, \
    limit  # noqa: E402
from mix_alert_audio import decode, ffmpeg, measure, tone, write  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parent.parent
MUSIC = ROOT / "data" / "music.json"
LOOP_LUFS = -20.0
LOOP_TP = -1.0
BARS = 2
NAMES = ("C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B")
## Notas de base (MIDI) das amostras afinadas: o jogo lê as medidas em data/music.json ("samples").
STINGER_ROOT = 74  # Ré5
NOTE_LOW = 64  # Mi4
NOTE_HIGH = 76  # Mi5
## Desenho da percussão em colcheias (16 por laço de 2 compassos): L tambor grave (tônica), H tambor da quinta,
## W madeira abafada. O chocalho toca toda colcheia, com acento no contratempo.
PATTERN = {
    "L": (0, 6, 8, 13),
    "H": (3, 11, 14, 15),
    "W": (4, 12),
}


def midi_hz(m: float) -> float:
    return 440.0 * 2.0 ** ((m - 69.0) / 12.0)


def loudness(x: np.ndarray) -> tuple[float, float]:
    """(LUFS integrado, pico real em dBTP) pelo ebur128 do ffmpeg, num WAV mono temporário."""
    pcm = (np.clip(x, -1.0, 1.0) * 32767.0).round().astype("<i2")
    with tempfile.TemporaryDirectory() as tmp:
        src = pathlib.Path(tmp) / "in.wav"
        with wave.open(str(src), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        err = subprocess.run([ffmpeg(), "-hide_banner", "-nostats", "-i", str(src), "-filter_complex",
                              "ebur128=peak=true:framelog=quiet", "-f", "null", "-"],
                             capture_output=True, text=True).stderr
    summary = err[err.rfind("Summary:"):]
    lufs = float(re.search(r"I:\s+(-?[\d.]+|-inf) LUFS", summary).group(1))
    peak = float(re.search(r"Peak:\s+(-?[\d.]+|-inf) dBFS", summary).group(1))
    return lufs, peak


# ---------------------------------------------------------------- percussão

def drum(f: float, seconds: float, seed: int) -> np.ndarray:
    """Tambor grave afinado (taiko pequeno): o tom cai de 2x a 1x em ~25 ms e o corpo morre em ~70 ms, com a pele
    (ruído passa-faixa) por cima; curto para soar como tambor, não como marimba."""
    t = times(seconds)
    pitch = f * (1.0 + 1.0 * np.exp(-t / 0.008))
    body = osc(pitch, seconds) * env(seconds, 0.001, 0.07)
    skin = svf(noise(seconds, seed), 450.0 + 900.0 * np.exp(-t / 0.02), 0.9, "band") * np.exp(-t / 0.035)
    return body + 0.9 * skin


def wood(seconds: float, seed: int) -> np.ndarray:
    """Madeira abafada: estalo de ruído em 1,5 kHz com uma ressonância bem curta em 700 Hz e 1,1 kHz."""
    t = times(seconds)
    y = osc(700.0, seconds) + 0.5 * osc(1100.0, seconds, phase=0.3)
    click = svf(noise(seconds, seed), 1500.0, 1.5, "band") * np.exp(-t / 0.004)
    return y * np.exp(-t / 0.012) * 0.4 + click


def shaker(seconds: float, seed: int) -> np.ndarray:
    t = times(seconds)
    y = svf(noise(seconds, seed), 2200.0, 0.9, "band")
    return y * np.minimum(t / 0.006, 1.0) * np.exp(-np.maximum(0.0, t - 0.006) / 0.025)


def perc_loop(bpm: float, key: str) -> np.ndarray:
    eighth = 60.0 / bpm / 2.0
    slots = 8 * BARS
    total = slots * eighth
    n = int(round(total * SR))
    root = NAMES.index(key)
    low = midi_hz(36 + root)  # tônica na oitava 2 (65 a 123 Hz)
    high = midi_hz(36 + root + 7)
    y = np.zeros(n + n_of(0.6))
    rng = np.random.default_rng(1420)

    def place(sound: np.ndarray, slot: int, gain_db: float) -> None:
        i = int(round(slot * eighth * SR))
        y[i:i + len(sound)] += sound * 10 ** (gain_db / 20.0)

    for k, slot in enumerate(PATTERN["L"]):
        place(drum(low, 0.5, 1500 + k), slot, 0.0 if slot % 8 == 0 else -2.5)
    for k, slot in enumerate(PATTERN["H"]):
        place(drum(high, 0.4, 1600 + k), slot, -4.0 if slot < 14 else -6.0 + 1.5 * (slot - 14))
    for k, slot in enumerate(PATTERN["W"]):
        place(wood(0.12, 1700 + k), slot, -9.0)
    for slot in range(slots):
        accent = -11.0 if slot % 2 else -16.0
        place(shaker(0.08, 1800 + slot), slot, accent + float(rng.uniform(-1.0, 1.0)))
    y = fft_filter(y, lo=40.0, hi=3500.0)
    y = reverb(y, 0.5, 0.08, 1901, 2500.0)
    # Laço sem emenda: a cauda depois do fim do segundo compasso volta para o começo.
    loop = y[:n].copy()
    tail = y[n:]
    loop[:min(len(tail), n)] += tail[:n]
    return loop


def normalize_loop(x: np.ndarray) -> np.ndarray:
    for _ in range(6):
        lufs, tp = loudness(x)
        gain = LOOP_LUFS - lufs
        if tp + gain > LOOP_TP:
            x = limit(x * 10 ** (gain / 20.0), 10 ** ((LOOP_TP - 0.5) / 20.0))
        else:
            x = x * 10 ** (gain / 20.0)
        lufs, tp = loudness(x)
        if abs(lufs - LOOP_LUFS) < 0.3 and tp <= LOOP_TP:
            break
    return x


def write_loop(path: pathlib.Path, x: np.ndarray, samples: int) -> dict:
    from mix_alert_audio import encode
    encode(path, x)
    back = decode(path)
    lufs, tp = loudness(back)
    m = measure(back)
    print(f"{path.name}: {len(back)} amostras (pedidas {samples}), {lufs:.1f} LUFS, {tp:.1f} dBTP, "
          f"centro {m['cent']:.0f} Hz, acima de 4 kHz {m['hi4']:.1f}%")
    return {"lufs": lufs, "tp": tp, "hi4": m["hi4"], "samples": len(back)}


# ---------------------------------------------------------------- stingers e notas

def soft_bell(f: float, seconds: float, tau: float) -> np.ndarray:
    return bell(f, seconds, (1.0, 2.0, 3.0), tau, attack=0.004)


def stinger(minor: bool) -> np.ndarray:
    third = 3 if minor else 4
    notes = [midi_hz(STINGER_ROOT + s) for s in (0, third, 7)]
    layers = [(soft_bell(f, 0.7 if k == 2 else 0.35, 0.3 if k == 2 else 0.14), -2.0 if k == 2 else -4.0, 0.09 * k)
              for k, f in enumerate(notes)]
    pad = (tone(midi_hz(STINGER_ROOT - 12), 0.8, (1.0, 0.3, 0.1))
           + 0.5 * tone(midi_hz(STINGER_ROOT - 5), 0.8, (1.0, 0.2))) * env(0.8, 0.03, 0.3)
    layers.append((pad, -10.0, 0.18))
    y = fft_filter(bus(layers), hi=3000.0)
    return mix([(reverb(y, 0.6, 0.15, 1951 + third, 2500.0), 0.0)], 950.0, 180.0, 1.0)


def kill_note(midi: int) -> np.ndarray:
    """Macete de madeira macio: fundamental com corpo (ataque de 4 ms), a oitava fraca que morre rápido, a quarta
    parcial (a "madeira" da marimba) bem baixa e um toque abafado de baqueta; nada de onda pura de 8 bits."""
    d = 0.34
    f = midi_hz(midi)
    t = times(d)
    body = osc(f, d) * env(d, 0.004, 0.13)
    octave = 0.3 * osc(f * 2.0, d, phase=0.2) * np.exp(-t / 0.05)
    wood = 0.08 * osc(f * 3.93, d, phase=0.4) * np.exp(-t / 0.012)
    knock = svf(noise(d, 1960 + midi), f * 1.5, 0.8, "band") * np.exp(-t / 0.008)
    y = bus([(body + octave + wood, 0.0), (knock, -10.0)])
    y = fft_filter(svf(y, 2400.0, 0.6), hi=3000.0)
    return mix([(reverb(y, 0.35, 0.1, 1961 + midi, 2000.0), 0.0)], 320.0, 80.0, 1.0)


# ---------------------------------------------------------------- tudo

def stage_tracks() -> set:
    """Trilhas tocadas como música de fase (roteiros e modos); os temas de chefe não ganham percussão."""
    out = set()
    for path in (ROOT / "data" / "stages").glob("*.json"):
        out.add(json.loads(path.read_text(encoding="utf-8")).get("music", ""))
    modes = (ROOT / "scripts" / "core" / "modes.gd").read_text(encoding="utf-8")
    out.update(re.findall(r'"music": "([a-z0-9_]+)"', modes))
    out.discard("")
    return out


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--src", default=r"D:\src\assets-downloaded")
    parser.add_argument("--only", default="", help="perc,stinger,note")
    args = parser.parse_args()
    parts = [w for w in args.only.split(",") if w] or ["perc", "stinger", "note"]
    out = pathlib.Path(args.src) / "atlantis-mix" / "music_layers"
    out.mkdir(parents=True, exist_ok=True)
    failed = 0
    if "perc" in parts:
        tracks = json.loads(MUSIC.read_text(encoding="utf-8"))["tracks"]
        for name in sorted(stage_tracks()):
            info = tracks.get(name)
            if info is None or not info.get("grid", False):
                print(f"{name}: sem grade estável, sem percussão")
                continue
            samples = int(round(8 * BARS * 60.0 / float(info["bpm"]) / 2.0 * SR))
            x = normalize_loop(perc_loop(float(info["bpm"]), str(info["key"])))
            m = write_loop(out / f"layer_perc_{name}.ogg", x, samples)
            if m["tp"] > LOOP_TP + 0.2 or m["hi4"] > 5.0 or abs(m["lufs"] - LOOP_LUFS) > 1.0 \
                    or abs(m["samples"] - samples) > 2:
                print(f"  ERRO: layer_perc_{name}.ogg fora do padrão")
                failed += 1
    sounds = {}
    if "stinger" in parts:
        sounds["fx_stinger_major"] = stinger(False)
        sounds["fx_stinger_minor"] = stinger(True)
    if "note" in parts:
        sounds["fx_note_kill_low"] = kill_note(NOTE_LOW)
        sounds["fx_note_kill_high"] = kill_note(NOTE_HIGH)
    for name, x in sounds.items():
        m = write(out / f"{name}.ogg", x)
        if m["peak"] > -0.9 or m["hi4"] > 5.0:
            print(f"  ERRO: {name}.ogg fora do padrão")
            failed += 1
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
