"""Mede andamento (BPM), fase da batida, tonalidade e modo de cada trilha do jogo e grava data/music.json (1.42.0).

O áudio da partida lê esses dados (scripts/core/music_theory.gd e scripts/game/music_director.gd) para tocar a
camada de percussão no tempo da faixa, quantizar os abates e as pérolas na próxima colcheia e afinar as notas e os
stingers de trecho vencido na escala dela (plano .ai/09, Pilar E e item N).

Mede os OGG **que vão no jogo** (assets/audio/music), não os originais: o tools/prepare_battle_music.py recorta e
fecha o laço, e a fase da batida é contada a partir do começo do arquivo tocado.

Como mede (só numpy e o ffmpeg; nada de biblioteca de MIR):
  1. Envelope de ataques: fluxo espectral (STFT de 2048 em 22,05 kHz, passo de 256 = 11,6 ms) só do que sobe,
     em escala log, menos a média móvel.
  2. Andamento: autocorrelação do envelope entre 80 e 180 BPM, somando a do dobro do período (o pulso e o compasso
     reforçam o andamento certo e pegam o erro de metade/dobro). Depois um pente fino: para cada BPM a 0,005 de
     passo em volta do candidato, a melhor fase e a soma do envelope nas batidas; ganha o maior. Se o meio inteiro
     mais perto (x,0 ou x,5) dá ao menos 99% do pico, fica ele (as faixas eletrônicas são marcadas assim).
  3. Fase: o primeiro tempo forte (offset, em segundos, de 0 até um compasso de 4 tempos): entre as 4 fases do
     compasso ganha a de mais energia grave (bumbo) no ataque.
  4. Estabilidade da grade: a faixa em trechos de 20 s; em cada um, a melhor fase da grade de colcheias. A parte
     dos trechos cuja fase cai a até 30 ms da fase global é a estabilidade (1 = a grade vale na faixa inteira). Com
     menos de GRID_MIN, ou com o pulso sem contraste (a melhor fase da grade de tempos sobre a média de todas as
     fases abaixo de CONTRAST_MIN: a faixa não marca esse andamento), `grid` fica falso e o jogo não quantiza nem toca a percussão nessa faixa (só afina).
  5. Tonalidade: croma (STFT de 8192, de 55 Hz a 2 kHz, peso pela magnitude) somado na faixa inteira e
     correlacionado com os perfis de Krumhansl-Kessler maior e menor nos 12 tons; ganha a maior correlação.
Também mede a nota de base (MIDI, com fração) das amostras tonais tocadas afinadas (pérolas, nota do abate,
stingers), pelo pico do espectro.

Uso: python tools/measure_music.py [--check]   (--check: só confere se data/music.json está em dia, sem gravar)
"""
import argparse
import json
import pathlib
import shutil
import subprocess
import os
import sys

import numpy as np

ROOT = pathlib.Path(__file__).resolve().parent.parent
MUSIC = ROOT / "assets" / "audio" / "music"
SFX = ROOT / "assets" / "audio" / "sfx"
OUT = ROOT / "data" / "music.json"
FFMPEG_DEFAULT = r"D:\.ai\tools\ffmpeg\bin\ffmpeg.exe"
SR = 22050
HOP = 256
NFFT = 2048
BPM_MIN = 80.0
BPM_MAX = 180.0
GRID_MIN = 0.65
CONTRAST_MIN = 3.0
GRID_TOLERANCE = 0.03
NAMES = ("C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B")
## Krumhansl-Kessler (1982): peso de cada grau cromático a partir da tônica.
MAJOR = np.array([6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88])
MINOR = np.array([6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17])
## Amostras tocadas afinadas: a nota de base de cada uma (as pérolas são variantes de tom diferente).
TUNED_SAMPLES = ("coin_pearl_1", "coin_pearl_2", "coin_pearl_3", "fx_note_kill_low", "fx_note_kill_high")
## Arpejos (o pico do espectro é a nota mais forte, não a tônica): a tônica vem da síntese
## (tools/mix_music_layers.py, STINGER_ROOT = Ré5).
FIXED_ROOTS = {"fx_stinger_major": 74.0, "fx_stinger_minor": 74.0}


def ffmpeg() -> str:
    for cand in (os.environ.get("FFMPEG", ""), FFMPEG_DEFAULT, shutil.which("ffmpeg") or ""):
        if cand and pathlib.Path(cand).is_file():
            return cand
    raise SystemExit("ffmpeg não encontrado: defina $FFMPEG")


def decode(path: pathlib.Path, sr: int = SR) -> np.ndarray:
    raw = subprocess.run([ffmpeg(), "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(sr), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).astype(float)


def stft_mag(x: np.ndarray, n: int, hop: int) -> np.ndarray:
    frames = 1 + max(0, (len(x) - n) // hop)
    idx = np.arange(n)[None, :] + hop * np.arange(frames)[:, None]
    return np.abs(np.fft.rfft(x[idx] * np.hanning(n)[None, :], axis=1))


def onset_envelope(x: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """(envelope de ataques geral, envelope só do grave até 150 Hz), um valor a cada HOP amostras."""
    mag = np.log1p(100.0 * stft_mag(x, NFFT, HOP))
    flux = np.maximum(0.0, np.diff(mag, axis=0))
    freqs = np.fft.rfftfreq(NFFT, 1.0 / SR)
    full = flux.sum(axis=1)
    low = flux[:, freqs < 150.0].sum(axis=1)
    out = []
    for env in (full, low):
        k = int(round(1.0 / (HOP / SR)))  # média móvel de 1 s
        trend = np.convolve(env, np.ones(k) / k, mode="same")
        env = np.maximum(0.0, env - trend)
        out.append(np.concatenate([[0.0], env / (env.max() + 1e-12)]))
    return out[0], out[1]


def comb(env: np.ndarray, bpm: float, contrast: bool = False):
    """(melhor média do envelope numa grade de tempos desse BPM, fase da melhor grade em segundos); com `contrast`,
    também a melhor média sobre a média de todas as fases (1 = nenhuma fase se destaca: sem pulso)."""
    rate = SR / HOP
    period = 60.0 / bpm * rate
    beats = np.arange(0.0, len(env) - 1, period)
    best, best_phase, total, count = -1.0, 0.0, 0.0, 0
    for phase in np.linspace(0.0, period, max(64, int(period * 4)), endpoint=False):
        pos = beats + phase
        pos = pos[pos < len(env) - 1]
        i = pos.astype(int)
        frac = pos - i
        score = float(((1.0 - frac) * env[i] + frac * env[i + 1]).mean())
        total += score
        count += 1
        if score > best:
            best, best_phase = score, phase / rate
    if contrast:
        return best, best_phase, best / max(total / max(count, 1), 1e-12)
    return best, best_phase


def tempo(env: np.ndarray) -> tuple[float, float]:
    rate = SR / HOP
    ac = np.correlate(env, env, mode="full")[len(env) - 1:]
    ac /= ac[0] + 1e-12
    best_bpm, best_score = 120.0, -1.0
    for bpm in np.arange(BPM_MIN, BPM_MAX, 0.25):
        lag = 60.0 / bpm * rate
        score = 0.0
        for mult, w in ((1, 1.0), (2, 0.5), (4, 0.25), (0.5, 0.25)):
            p = lag * mult
            i = int(p)
            if i + 1 < len(ac):
                score += w * ((1.0 - (p - i)) * ac[i] + (p - i) * ac[i + 1])
        if score > best_score:
            best_bpm, best_score = bpm, score
    # Pente fino em volta do candidato da autocorrelação.
    fine = np.arange(best_bpm - 0.6, best_bpm + 0.6, 0.005)
    scores = [comb(env, b)[0] for b in fine]
    k = int(np.argmax(scores))
    bpm = float(fine[k])
    rounded = round(bpm * 2.0) / 2.0
    if abs(rounded - bpm) < 0.3 and comb(env, rounded)[0] >= 0.99 * scores[k]:
        bpm = rounded
    return bpm, scores[k]


def downbeat(env: np.ndarray, low: np.ndarray, bpm: float) -> tuple[float, float, float]:
    """(offset do primeiro tempo forte em segundos, estabilidade da grade de 0 a 1, contraste do pulso)."""
    rate = SR / HOP
    _, phase, contrast = comb(env, bpm, True)
    beat = 60.0 / bpm
    scores = []
    for k in range(4):
        start = phase + k * beat
        pos = np.arange(start * rate, len(low) - 1, 4 * beat * rate)
        scores.append(float(low[pos.astype(int)].mean()) if len(pos) else 0.0)
    offset = phase + int(np.argmax(scores)) * beat
    eighth = beat * 0.5
    seg = int(20.0 * rate)
    hits = []
    for start in range(0, max(1, len(env) - seg + 1), seg):
        sub = np.zeros_like(env)
        sub[start:start + seg] = env[start:start + seg]
        _, p = comb(sub, bpm)
        d = abs((p - phase) % eighth)
        hits.append(min(d, eighth - d) <= GRID_TOLERANCE)
    return offset % (4 * beat), float(np.mean(hits)) if hits else 0.0, contrast


def key_of(x: np.ndarray) -> tuple[str, str, float]:
    n = 8192
    mag = stft_mag(x, n, n // 2).sum(axis=0)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    keep = (freqs >= 55.0) & (freqs <= 2000.0)
    pcs = np.round(12.0 * np.log2(freqs[keep] / 440.0) + 69.0).astype(int) % 12
    chroma = np.bincount(pcs, weights=mag[keep], minlength=12)
    best = ("C", "major", -2.0)
    for root in range(12):
        rolled = np.roll(chroma, -root)
        for mode, profile in (("major", MAJOR), ("minor", MINOR)):
            r = float(np.corrcoef(rolled, profile)[0, 1])
            if r > best[2]:
                best = (NAMES[root], mode, r)
    return best


def sample_root(path: pathlib.Path) -> float:
    x = decode(path, 44100)
    size = 1 << 18
    spec = np.abs(np.fft.rfft(x * np.hanning(len(x)), size))
    f = np.fft.rfftfreq(size, 1.0 / 44100)
    m = (f > 60.0) & (f < 5000.0)
    peak = float(f[m][int(np.argmax(spec[m]))])
    return round(69.0 + 12.0 * np.log2(peak / 440.0), 2)


def measure_all() -> dict:
    tracks = {}
    for path in sorted(MUSIC.glob("*.ogg")):
        if path.stem.startswith("kenney_jingle"):
            continue
        x = decode(path)
        env, low = onset_envelope(x)
        bpm, _ = tempo(env)
        offset, confidence, contrast = downbeat(env, low, bpm)
        key, mode, score = key_of(x)
        tracks[path.stem] = {"bpm": bpm, "offset": round(offset, 4), "key": key, "mode": mode,
                             "grid": confidence >= GRID_MIN and contrast >= CONTRAST_MIN,
                             "grid_stability": round(confidence, 2), "pulse_contrast": round(contrast, 2),
                             "key_score": round(score, 3),
                             "length": round(len(x) / SR, 3)}
        print(f"{path.stem:34s} {bpm:7.3f} BPM  tempo forte {offset:6.3f} s  {key:2s} {mode:5s}  "
              f"grade {confidence:4.2f}  pulso {contrast:4.2f}  tom {score:5.3f}")
    samples = {}
    for name in TUNED_SAMPLES:
        path = SFX / f"{name}.ogg"
        if path.is_file():
            samples[name] = sample_root(path)
            print(f"{name:34s} nota de base MIDI {samples[name]:.2f}")
    samples.update(FIXED_ROOTS)
    return {"_doc": "Gerado por tools/measure_music.py (não editar à mão): BPM, primeiro tempo forte (s), tonalidade "
                    "e modo de cada trilha; nota de base MIDI das amostras tocadas afinadas.",
            "tracks": tracks, "samples": samples}


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    data = measure_all()
    text = json.dumps(data, ensure_ascii=False, indent="\t") + "\n"
    if args.check:
        same = OUT.is_file() and OUT.read_text(encoding="utf-8") == text
        print("data/music.json em dia" if same else "data/music.json desatualizado: rode tools/measure_music.py")
        return 0 if same else 1
    OUT.write_text(text, encoding="utf-8")
    print(f"gravado {OUT.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
