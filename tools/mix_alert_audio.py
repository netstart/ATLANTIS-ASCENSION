"""Sintetiza os sons de alerta e de coleta que substituem os Kenney agudos, zumbidos ou de 8 bits (1.25.1).

O dono achou o aviso do feixe vermelho do chefe "terrivelmente irritante": era o computerNoise_000 do Kenney, um
zumbido tonal de 5 s em ~1 kHz (crista de 6,7 dB, quase sem dinâmica) que tocava inteiro a cada feixe; com 8,5
feixes por minuto ele soava em ~70% do tempo das lutas, vários por cima uns dos outros. Os outros trocados aqui
são os mais agudos ou "8 bits" que tocam na partida (medidas em tools/mix_alert_audio.py --measure):
  - fx_beam_warn  aviso do feixe: zumbido grave quente que sobe uma quinta (Sol2 a Ré3, com a oitava de baixo),
                  pulso suave no ritmo do pisca da faixa de aviso (7,5 Hz) e ruído abafado crescendo; 1,0 s, nada
                  acima de 2,5 kHz;
  - fx_beam_fire  o feixe acende (antes mudo): baque sub de 95 a 42 Hz, rugido de ruído que fecha de 1,8 kHz a
                  400 Hz e o Ré3 do fim do aviso, com a quinta, morrendo por baixo; 0,9 s;
  - fx_duel       início do duelo (era o laserLarge_000, zap retrô): sucção grave subindo e um baque com acorde
                  de Lá grave (Lá2, Mi3, Lá3) e cauda de sala; 1,4 s;
  - fx_sonar      aviso de objetivo (era o mesmo zumbido do feixe): ping de sonar em Ré5 com dois ecos abafados;
  - fx_horn       reforços inimigos (era o mesmo zumbido, mais grave): trompa grave Ré3 subindo a Fá3,
                  com a oitava de baixo, só harmônicos baixos (sem serra);
  - fx_alarm      chefe de meio de fase (era o rubberduck_alarm, 98% da energia acima de 4 kHz): sirene de dois
                  tons Mi4/Si3 em quatro pulsos, harmônicos até 2 kHz;
  - fx_orb        esfera, glifo e progresso de objetivo (era o powerUp1 do Kenney Digital Audio, 8 bits, 39% acima
                  de 4 kHz): bolha subindo uma oitava e um sino macio;
  - fx_power_up   melhora de arma, captura, clima dominado e as telas (era o powerUp10, 8 bits, centro em 3,6 kHz):
                  arpejo de sinos macios Sol-Si-Ré (o acorde do medidor) com um Sol grave por baixo;
  - fx_graze      raspão (era o highUp, quadrada 8 bits subindo): sopro de ar curto caindo de 1,6 kHz a 700 Hz;
  - fx_section    trecho vencido e Muralha rompida (1.40, plano .ai/09 Pilar C): três sinos subindo Ré5-Fá#5-Lá5 em
                  ~90 ms (outra tríade e mais alta que a melhora, Sol-Si-Ré, para não confundir) sobre o Ré4 com a
                  quinta, a "trompa" da Muralha resolvida em maior;
  - fx_breach_surface  rompimento da superfície na vitória da última missão do capítulo (1.40, Pilar B3): baque
                  sub de 70 a 32 Hz, o "splash" de ruído que abre de 300 Hz a 2,2 kHz e fecha, e bolhas graves
                  subindo na cauda de sala; 1,4 s;
  - fx_sea_rise   o Mar sobe um degrau (1.42, plano .ai/09 item L; HudSea): vaga macia de ruído que abre de 200 Hz
                  a 1,1 kHz e volta, com Lá3 e Mi4 de sino macio no meio; 0,8 s; o jogo sobe o tom a cada degrau;
  - fx_breach_cloud    rompimento da nuvem (céu, espaço, circuito): rajada de vento que abre de 250 Hz a 1,8 kHz e
                  volta, com um Ré2 que sobe uma quinta por baixo (o "chegamos"); 1,4 s.
  - fx_glass_crack, fx_drop_fragment, fx_drop_core, fx_drop_page, fx_tray_tick  o ganho ao vivo (1.42, plano .ai/09
                  Pilar F e item Q): a estrela "sem dano" trincando (estalos secos e lascas abafadas, até 3,6 kHz), o
                  cristal de fragmento (arpejo Lá-Dó#-Mi-Lá), o núcleo de oricalco (pulso que sobe uma oitava), a
                  página e o glifo (folha e terça menor Mi-Sol) e o tique da bandeja.
  - fx_map_flight, fx_map_light  a Carta anda (1.43, plano .ai/09 Pilar G2; MapScreen): o sopro do voo da nave do nó
                  vencido ao novo (banda de ruído que abre de 220 Hz a 1,3 kHz e fecha, Lá2 subindo uma quinta; 1,1 s)
                  e o nó novo acendendo (baque de Dó2, Dó4 e Sol4 crescendo e o Mi5 no topo: a tríade de Dó; 1,2 s).
  - fx_golden_start, fx_golden_hit, fx_golden_perfect, fx_golden_end, fx_golden_shimmer  a Corrente Dourada (1.44,
                  plano .ai/09 item P; GoldenCurrentFx): o glissando de harpa que a abre, o sino de cada peixe-luz
                  acertado (o jogo sobe um grau por peixe), o arpejo da CORRENTE PERFEITA, os dois sinos do fim parcial
                  e o brilho de cada compasso da variação clara da trilha. Em Ré, afinados no jogo para o tom da trilha.
  - fx_fork_calm, fx_fork_deep  a Bifurcação (1.45, plano .ai/09 item S; ForkFx): a linha dos portões passa e o
                  ramo está escolhido. Calma: a água que abre para cima (ruído de 300 Hz a 1,2 kHz) com Mi5 e Lá5 de
                  sino macio (quarta, leve); 0,9 s. Funda: o mergulho (baque de Ré2 descendo uma quarta, ronco grave
                  que fecha) com Ré4 e Lá3 de sino escuro por cima; 1,2 s. Os dois sem nada acima de 3 kHz.
  - fx_tally_tick, fx_tally_tone  a chegada com contagem (1.43, plano .ai/09 item R; ArrivalTally): o tique dos
                  pontos somando (clique de madeira e Dó6 curto) e o tom que fecha cada linha (Sol4 que sobe um
                  semitom; o jogo sobe um grau da escala maior por linha e toca o placar final na oitava).

Tudo é síntese do projeto (MIT, a mesma entrada atlantis_power_sfx do registro de licenças): usa os osciladores,
filtros, reverberação e limitador de tools/mix_power_audio.py, com sementes fixas (rodar de novo gera o mesmo som).
Mono, 44,1 kHz, sem silêncio no começo, pico em -1 dBFS, Ogg Vorbis q5 pelo ffmpeg (não precisa do soundfile).

Saída: D:\\src\\assets-downloaded\\atlantis-mix\\alerts\\fx_*.ogg, que tools/alert_audio_assets.json copia para
assets/audio/sfx/ (python -I tools/sync_assets.py). Requer numpy e o ffmpeg ($FFMPEG, D:\\.ai\\tools\\ffmpeg\\bin ou
o PATH):
  python tools/mix_alert_audio.py [--src DIR] [--only beam_warn,orb] [--measure ARQUIVO_OU_PASTA ...]

--measure imprime, para cada .ogg/.wav, duração, pico, RMS ativo, crista, centro espectral, energia acima de 4 kHz e
na faixa de 2 a 5 kHz (a mais incômoda ao ouvido), abaixo de 300 Hz, planura espectral de 1,5 a 8 kHz (perto de 0 é
tonal: zumbido ou quadrada) e um nível ponderado A aproximado.

Resultado (duração, pico, RMS ativo, centro espectral, acima de 4 kHz, nível ponderado A aproximado):
  fx_beam_warn    997 ms  -1.2  -11.6   176 Hz  0.0%  -24.7   (o antigo: 5000 ms, centro 1032 Hz, A -9.9)
  fx_beam_fire    896 ms  -1.0  -12.5    94 Hz  0.0%  -28.4
  fx_duel        1320 ms  -1.0  -11.3   114 Hz  0.0%  -25.8   (laserLarge_000: 14% acima de 4 kHz)
  fx_sonar        965 ms  -1.0  -16.2   860 Hz  0.0%  -19.1
  fx_horn        1145 ms  -1.1   -8.9   190 Hz  0.0%  -21.4
  fx_alarm       1144 ms  -1.0   -6.6   340 Hz  0.0%  -14.8   (alarm_02: centro 5337 Hz, 98% acima de 4 kHz)
  fx_orb          447 ms  -1.0  -14.0  1040 Hz  0.0%  -16.1   (powerUp1: centro 2518 Hz, 39% acima de 4 kHz)
  fx_power_up     823 ms  -1.1  -14.5   661 Hz  0.0%  -18.6   (powerUp10: centro 3564 Hz, 23% acima de 4 kHz)
  fx_graze        197 ms  -1.2  -16.7  1399 Hz  0.3%  -18.6   (highUp: quadrada, A -12.4)
  fx_section      947 ms  -1.0  -15.6   930 Hz  0.0%  -18.4
  fx_breach_surface 1400 ms  -1.1  -14.5   190 Hz  0.0%  -25.1
  fx_breach_cloud   1396 ms  -1.2  -13.1   390 Hz  0.0%  -20.3
"""
import argparse
import os
import pathlib
import shutil
import subprocess
import sys
import tempfile
import wave

import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from mix_power_audio import (  # noqa: E402  (síntese compartilhada com os sons dos poderes)
    SR, PEAK_DB, bell, boom, bus, db, echo, env, fft_filter, glide, mix, n_of, noise, osc, reverb, shimmer, svf, times,
)

FFMPEG_DEFAULT = r"D:\.ai\tools\ffmpeg\bin\ffmpeg.exe"
## Harmônicos macios (1/n^1,5): timbre de trompa ou órgão, sem o zumbido da serra e da quadrada.
SOFT = (1.0, 0.35, 0.19, 0.125, 0.09, 0.068)


def ffmpeg() -> str:
    for cand in (os.environ.get("FFMPEG", ""), FFMPEG_DEFAULT, shutil.which("ffmpeg") or ""):
        if cand and pathlib.Path(cand).is_file():
            return cand
    raise SystemExit("ffmpeg não encontrado: defina $FFMPEG")


def decode(path: pathlib.Path) -> np.ndarray:
    raw = subprocess.run([ffmpeg(), "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).astype(float)


def encode(path: pathlib.Path, x: np.ndarray) -> None:
    pcm = (np.clip(x, -1.0, 1.0) * 32767.0).round().astype("<i2")
    with tempfile.TemporaryDirectory() as tmp:
        src = pathlib.Path(tmp) / "in.wav"
        with wave.open(str(src), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        subprocess.run([ffmpeg(), "-v", "error", "-y", "-i", str(src), "-c:a", "libvorbis", "-q:a", "5",
                        "-map_metadata", "-1", "-fflags", "+bitexact", str(path)], check=True)


def write(path: pathlib.Path, x: np.ndarray) -> dict:
    """Grava e confere o decodificado: o Vorbis mexe no pico, então regrava até ficar entre -1,25 e -1 dBFS."""
    target = 10 ** (PEAK_DB / 20.0)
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


def measure(x: np.ndarray) -> dict:
    n = len(x)
    peak = float(np.abs(x).max())
    frame = 1024
    rms = np.array([np.sqrt((x[i:i + frame] ** 2).mean()) for i in range(0, max(1, n - frame), frame // 2)]) \
        if n > frame else np.array([np.sqrt((x ** 2).mean())])
    active = rms[rms > rms.max() * 10 ** (-30 / 20)]
    arms = float(np.sqrt((active ** 2).mean()))
    size = 1 << int(np.ceil(np.log2(n)))
    power = np.abs(np.fft.rfft(x * np.hanning(n), size)) ** 2
    f = np.fft.rfftfreq(size, 1.0 / SR)
    total = power.sum() + 1e-20
    band = power[(f > 1500) & (f < 8000)] + 1e-20
    f2 = f ** 2
    a_w = (12194 ** 2 * f2 ** 2) / ((f2 + 20.6 ** 2) * np.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2))
                                    * (f2 + 12194 ** 2))  # curva de ponderação A (IEC 61672)
    return {
        "ms": n * 1000.0 / SR, "peak": db(peak), "arms": db(arms), "crest": db(peak) - db(arms),
        "cent": float((power * f).sum() / total),
        "hi4": 100.0 * float(power[f > 4000].sum() / total),
        "pres": 100.0 * float(power[(f > 2000) & (f < 5000)].sum() / total),
        "low": 100.0 * float(power[f < 300].sum() / total),
        "flat": float(np.exp(np.log(band).mean()) / band.mean()),
        "a": db(float(np.sqrt((power * a_w ** 2).sum() / total)) * arms),
    }


# ---------------------------------------------------------------- camadas

def tone(freq, seconds: float, partials=SOFT) -> np.ndarray:
    """Soma de harmônicos macios sobre uma frequência (fixa ou variável)."""
    f = np.resize(np.asarray(freq, dtype=float), n_of(seconds))
    y = np.zeros(n_of(seconds))
    for k, a in enumerate(partials, start=1):
        y += a * osc(f * k, seconds, phase=0.13 * k) * (f * k < SR * 0.45)
    return y


def soft_bell(f: float, seconds: float, tau: float) -> np.ndarray:
    """Sino macio: fundamental forte e só parciais 2 e 3 fracas (sem as parciais de cristal que furam)."""
    return bell(f, seconds, (1.0, 2.0, 3.0), tau, attack=0.004)


# ---------------------------------------------------------------- sons

def beam_warn() -> np.ndarray:
    total = 1.0
    t = times(total)
    rise = glide(98.0, 146.8, total, 0.8)  # Sol2 a Ré3: a quinta sobe enquanto o feixe carrega
    hum = tone(rise, total) + 0.55 * tone(rise * 0.5, total)  # e a oitava de baixo, que pesa nos fones
    # Pulso suave no ritmo do pisca da faixa (4 quadros aceso, 4 apagado = 7,5 Hz), sem degrau: cosseno elevado.
    pulse = 0.65 + 0.35 * np.cos(2.0 * np.pi * 7.5 * t)
    charge = tone(rise * 2.0, total, (1.0, 0.25, 0.08)) * pulse
    air = svf(noise(total, 811), glide(300.0, 1800.0, total, 1.6), 0.9)
    grow = 0.25 + 0.75 * np.minimum(t / 0.85, 1.0) ** 1.6
    shape = np.minimum(t / 0.06, 1.0) * np.where(t < 0.85, 1.0, np.exp(-(t - 0.85) / 0.05)) * grow
    y = bus([(hum * shape, 0.0), (charge * shape, -5.0), (air * shape * grow, -8.0)])
    return mix([(fft_filter(y, hi=2500.0), 0.0)], total * 1000.0, 40.0, 2.0)


def beam_fire() -> np.ndarray:
    total = 0.9
    t = times(total)
    roar = svf(noise(total, 821), glide(1800.0, 400.0, total, 0.7), 0.8) * env(total, 0.012, 0.32)
    # O Ré3 em que o aviso parou, com a quinta, morrendo: o feixe "é" a carga que acabou de subir.
    hum = (tone(146.8, total) + 0.5 * tone(220.0, total)) * env(total, 0.02, 0.4)
    y = bus([(boom(total, 95.0, 42.0, 0.3, 822), -3.0), (roar, 0.0), (hum, -3.0)])
    y = fft_filter(y * (1.0 - (t / total) ** 4), hi=3000.0)
    return mix([(reverb(y, 0.5, 0.12, 823, 2500.0), 0.0)], total * 1000.0, 120.0, 3.0)


def duel() -> np.ndarray:
    pre = 0.5
    suck = svf(noise(pre, 831), glide(300.0, 2200.0, pre, 2.0), 1.2) * (times(pre) / pre) ** 2.5
    chord = sum(tone(f, 1.0) for f in (110.0, 164.8, 220.0)) * env(1.0, 0.006, 0.35)
    hit = bus([(boom(1.0, 85.0, 35.0, 0.35, 832), -3.0), (chord, -1.0)])
    y = bus([(suck, -4.0), (hit, 0.0, pre)])
    y = fft_filter(y, hi=2500.0)
    return mix([(reverb(y, 0.9, 0.2, 833, 2000.0), 0.0)], 1400.0, 250.0, 3.0)


def sonar() -> np.ndarray:
    ping = soft_bell(587.3, 0.35, 0.22) + 0.3 * osc(293.7, 0.35) * env(0.35, 0.01, 0.2)
    y = echo(ping, 0.2, 0.42, 2, lowpass=1800.0)
    return mix([(reverb(fft_filter(y, hi=2500.0), 0.6, 0.15, 841, 2000.0), 0.0)], 1000.0, 200.0, 1.0)


def horn() -> np.ndarray:
    def note(f: float, seconds: float, bend: float) -> np.ndarray:
        t = times(seconds)
        pitch = f * (1.0 + bend * np.minimum(t / 0.2, 1.0))
        e = np.minimum(t / 0.18, 1.0) ** 1.5 * np.exp(-np.maximum(0.0, t - seconds * 0.6) / 0.12)
        return (tone(pitch * 2.0, seconds) + 0.5 * tone(pitch, seconds)) * e

    y = bus([(note(73.4, 0.6, 0.015), 0.0), (note(87.3, 0.7, 0.01), 0.0, 0.45)])
    y = fft_filter(y, hi=1500.0)
    return mix([(reverb(y, 0.7, 0.15, 851, 1500.0), 0.0)], 1150.0, 150.0, 2.0)


def alarm() -> np.ndarray:
    def pulse(f: float) -> np.ndarray:
        d = 0.2
        t = times(d)
        return tone(f, d) * np.minimum(t / 0.015, 1.0) * np.exp(-np.maximum(0.0, t - 0.12) / 0.04)

    layers = [(pulse(329.6 if k % 2 == 0 else 246.9), 0.0, 0.2 * k) for k in range(4)]
    y = fft_filter(bus(layers), hi=2000.0)
    return mix([(reverb(y, 0.5, 0.15, 861, 2000.0), 0.0)], 1250.0, 200.0, 2.0)


def orb() -> np.ndarray:
    d = 0.09
    bubble = osc(glide(440.0, 880.0, d, 0.7), d) * env(d, 0.002, 0.05)
    y = bus([(bubble, -2.0), (soft_bell(880.0, 0.4, 0.15), -4.0, 0.05)])
    return mix([(fft_filter(y, hi=3000.0), 0.0)], 450.0, 100.0, 1.0)


def power_up() -> np.ndarray:
    notes = (392.0, 493.9, 587.3)
    layers = [(soft_bell(f, 0.6 if k == 2 else 0.3, 0.25 if k == 2 else 0.12), -3.0 if k else 0.0, 0.07 * k)
              for k, f in enumerate(notes)]
    layers.append((osc(196.0, 0.5) * env(0.5, 0.02, 0.2), -9.0))
    y = fft_filter(bus(layers), hi=3500.0)
    return mix([(reverb(y, 0.5, 0.15, 871, 3000.0), 0.0)], 800.0, 150.0, 1.0)


def section() -> np.ndarray:
    notes = (587.3, 740.0, 880.0)
    layers = [(soft_bell(f, 0.7 if k == 2 else 0.35, 0.3 if k == 2 else 0.14), -2.0 if k == 2 else -4.0, 0.09 * k)
              for k, f in enumerate(notes)]
    pad = (tone(293.7, 0.8, (1.0, 0.3, 0.1)) + 0.5 * tone(440.0, 0.8, (1.0, 0.2))) * env(0.8, 0.03, 0.3)
    layers.append((pad, -10.0, 0.18))
    y = fft_filter(bus(layers), hi=3000.0)
    return mix([(reverb(y, 0.6, 0.15, 891, 2500.0), 0.0)], 950.0, 180.0, 1.0)


def graze() -> np.ndarray:
    total = 0.2
    t = times(total)
    air = svf(noise(total, 881), glide(1600.0, 700.0, total), 1.2, "band")
    shape = np.minimum(t / 0.015, 1.0) * np.exp(-np.maximum(0.0, t - 0.015) / 0.05)
    y = bus([(air * shape, 0.0), (osc(glide(660.0, 520.0, total), total) * shape, -14.0)])
    return mix([(fft_filter(y, hi=4000.0), 0.0)], total * 1000.0, 40.0, 1.0)


def breach_surface() -> np.ndarray:
    total = 1.4
    t = times(total)
    # O splash: duas camadas de ruído largo (q baixo), a água que se abre (corte sobe em 80 ms) e a que cai de
    # volta (chiado grave que fecha devagar), mais um borbulhar denso de bolhas graves na cauda.
    cut = np.where(t < 0.08, 400.0 * (2400.0 / 400.0) ** (t / 0.08), 2400.0 * np.exp(-(t - 0.08) / 0.45) + 300.0)
    burst = svf(noise(total, 911), cut, 0.5) * env(total, 0.004, 0.22)
    wash = svf(noise(total, 915), cut * 0.7, 0.5) * env(total, 0.06, 0.5, 0.1)
    pops = np.zeros(n_of(total))
    rng = np.random.default_rng(912)
    for k in range(26):
        d = 0.04
        start = 0.08 + rng.uniform(0.0, 1.0) ** 1.5 * 1.0
        f = rng.uniform(180.0, 420.0)
        pop = osc(glide(f, f * 1.8, d, 0.6), d) * env(d, 0.002, 0.012) * rng.uniform(0.3, 1.0)
        i = n_of(start)
        end = min(len(pops), i + len(pop))
        pops[i:end] += pop[:end - i]
    pops = svf(pops, 900.0, 0.7)
    y = bus([(boom(total, 60.0, 30.0, 0.35, 913), -7.0), (burst, 0.0), (wash, -3.0), (pops, -12.0)])
    y = fft_filter(y, hi=3200.0)
    return mix([(reverb(y, 0.9, 0.2, 914, 2200.0), 0.0)], total * 1000.0, 220.0, 3.0)


def breach_cloud() -> np.ndarray:
    total = 1.4
    t = times(total)
    # Rajada de vento: ruído largo que abre e fecha (sem tom), um sopro grave por baixo e o Ré2 bem baixo, só de
    # cor, subindo uma quinta.
    swell = np.sin(np.pi * np.minimum(t / total, 1.0)) ** 1.2
    cut = 300.0 + 1500.0 * np.sin(np.pi * np.minimum(t / 1.1, 1.0)) ** 2
    gust = svf(noise(total, 921), cut, 0.6) * swell * (0.8 + 0.2 * np.sin(2.0 * np.pi * 3.0 * t))
    body = svf(noise(total, 924), 220.0, 0.6) * swell
    low = osc(glide(73.4, 110.0, total, 0.8), total) * env(total, 0.3, 0.5, 0.3)
    y = bus([(gust, 0.0), (body, -4.0), (low, -14.0)])
    y = fft_filter(y, hi=2500.0)
    return mix([(reverb(y, 1.0, 0.2, 923, 2000.0), 0.0)], total * 1000.0, 220.0, 3.0)


def sea_rise() -> np.ndarray:
    total = 0.8
    t = times(total)
    # O mar sobe um degrau (1.42, item L): uma vaga macia de ruído que abre de 200 Hz a 1,1 kHz e volta (a onda
    # passando), com um Lá3 de sino macio e a quinta por cima no meio da vaga. Sem ataque seco: toca na partida
    # inteira, a cada degrau, e o jogo sobe o tom (terça, quinta, oitava) até a Fúria.
    swell = np.sin(np.pi * np.minimum(t / total, 1.0)) ** 1.5
    cut = 200.0 + 900.0 * np.sin(np.pi * np.minimum(t / 0.7, 1.0)) ** 2
    wash = svf(noise(total, 931), cut, 0.6) * swell
    bell_a = soft_bell(220.0, 0.6, 0.22)
    bell_e = soft_bell(329.6, 0.5, 0.18)
    y = bus([(wash, 0.0), (bell_a, -8.0, 0.22), (bell_e, -12.0, 0.3)])
    y = fft_filter(y, hi=2500.0)
    return mix([(reverb(y, 0.7, 0.15, 932, 2200.0), 0.0)], total * 1000.0, 180.0, 2.0)


# ---------------------------------------------------------------- 1.42: o ganho cai na tela (plano .ai/09, F e Q)

def glass_crack() -> np.ndarray:
    """Estrela "sem dano" trincando no primeiro dano: estalo seco de vidro (ruído em banda de 1,4 a 3,2 kHz, 6 ms),
    quatro lascas que tinem em parciais inarmônicas abafadas (1,2 a 2,9 kHz, cada uma um pouco depois) e um baque
    grave curto por baixo; nada acima de 3,6 kHz (o dono não quer agudo)."""
    total = 0.5
    t = times(total)
    snap = svf(noise(total, 1421), 2200.0, 1.4, "band") * np.exp(-t / 0.006)
    # A trinca corre: estalos secos menores em 70 ms, cada um mais fraco (o vidro rachando, não um sino).
    rng = np.random.default_rng(1420)
    for k in range(7):
        at = 0.008 + 0.009 * k + rng.uniform(0.0, 0.004)
        burst = svf(noise(total, 1430 + k), rng.uniform(1500.0, 3000.0), 1.2, "band") \
            * np.exp(-np.maximum(0.0, t - at) / 0.003) * (t >= at) * (0.85 - 0.09 * k)
        snap = snap + burst
    shards = np.zeros(n_of(total))
    for k, (f, at, tau) in enumerate(((1187.0, 0.0, 0.11), (1733.0, 0.018, 0.08), (2391.0, 0.035, 0.06),
                                     (2861.0, 0.05, 0.045))):
        ping = bell(f, total - at, (1.0, 1.51, 2.03), tau * 0.6, attack=0.001)
        i = n_of(at)
        shards[i:i + len(ping)] += ping[:len(shards) - i] * (0.9 - 0.15 * k)
    thunk = osc(glide(240.0, 150.0, 0.08), total) * env(total, 0.001, 0.025)
    y = bus([(snap, 0.0), (shards, -8.0), (thunk, -10.0)])
    y = fft_filter(y, lo=120.0, hi=3600.0)
    return mix([(reverb(y, 0.35, 0.12, 1422, 2800.0), 0.0)], total * 1000.0, 120.0, 2.0)


def drop_fragment() -> np.ndarray:
    """Cristal de fragmento de aeronave caindo do chefe (feixe dourado): arpejo de sinos Lá-Dó#-Mi-Lá subindo (outra
    tríade e mais brilhante que a melhora e o trecho vencido) com um brilho de cristais espalhado e o Lá grave por
    baixo; 1,1 s."""
    notes = (440.0, 554.4, 659.3, 880.0)
    layers = [(soft_bell(f, 0.8 if k == 3 else 0.4, 0.35 if k == 3 else 0.16), -2.0 if k == 3 else -4.0, 0.07 * k)
              for k, f in enumerate(notes)]
    glint = shimmer(1.0, 9, 1423, 1500.0, 3200.0)
    layers.append((glint, -16.0, 0.2))
    layers.append(((tone(110.0, 1.0, (1.0, 0.3, 0.1)) * env(1.0, 0.02, 0.35)), -9.0))
    y = fft_filter(bus(layers), hi=3400.0)
    return mix([(reverb(y, 0.8, 0.2, 1424, 2600.0), 0.0)], 1100.0, 200.0, 1.0)


def drop_core() -> np.ndarray:
    """Núcleo de oricalco do chefe intermediário (feixe ciano): pulso de energia que sobe uma oitava (Mi3 a Mi4) com
    a bolha grave, um baque curto e um sino Si4 no topo; 0,7 s."""
    d = 0.18
    rise = tone(glide(164.8, 329.6, d, 0.7), d, (1.0, 0.4, 0.15)) * env(d, 0.01, 0.12)
    y = bus([(boom(0.3, 90.0, 55.0, 0.08, 1425), -8.0), (rise, -2.0), (soft_bell(493.9, 0.55, 0.22), -4.0, 0.12),
             (soft_bell(987.8, 0.4, 0.12), -14.0, 0.14)])
    y = fft_filter(y, hi=3000.0)
    return mix([(reverb(y, 0.5, 0.15, 1426, 2400.0), 0.0)], 700.0, 150.0, 1.0)


def drop_page() -> np.ndarray:
    """Página do diário e glifo (feixe violeta): folha que vira (ruído em banda de 1,1 kHz com tremor de 22 Hz,
    curto) e dois sinos em terça menor Mi5-Sol5 com cauda de sala, mistério e não fanfarra; 0,9 s."""
    total = 0.9
    t = times(total)
    flutter = svf(noise(total, 1427), glide(900.0, 1500.0, 0.2), 0.9, "band") \
        * (0.6 + 0.4 * np.sin(2.0 * np.pi * 22.0 * t)) * env(total, 0.01, 0.06)
    y = bus([(flutter, -6.0), (soft_bell(659.3, 0.6, 0.25), -3.0, 0.06), (soft_bell(784.0, 0.7, 0.3), -2.0, 0.16),
             (tone(196.0, 0.8, (1.0, 0.25)) * env(0.8, 0.05, 0.3), -12.0, 0.06)])
    y = fft_filter(y, hi=3200.0)
    return mix([(reverb(y, 0.9, 0.25, 1428, 2400.0), 0.0)], total * 1000.0, 200.0, 1.0)


def tray_tick() -> np.ndarray:
    """Tique da bandeja do saque (item que chega, 10 pérolas que viram 1 da carteira): toque de madeira e vidro
    pequeno, um Sol5 macio com a quinta e um clique grave; 0,16 s."""
    total = 0.16
    t = times(total)
    click = svf(noise(total, 1429), 900.0, 1.0, "band") * np.exp(-t / 0.004)
    y = bus([(soft_bell(784.0, total, 0.04), 0.0), (soft_bell(1174.7, total, 0.025), -8.0), (click, -9.0)])
    return mix([(fft_filter(y, hi=3200.0), 0.0)], total * 1000.0, 40.0, 1.0)


SOUNDS = {
    "beam_warn": beam_warn, "beam_fire": beam_fire, "duel": duel, "sonar": sonar, "horn": horn, "alarm": alarm,
    "orb": orb, "power_up": power_up, "graze": graze, "section": section,
    "breach_surface": breach_surface, "breach_cloud": breach_cloud, "sea_rise": sea_rise,
}
# 1.42: estrela trincando, itens que caem na tela e o tique da bandeja do saque (HudGain e HudDrops).
SOUNDS.update({"glass_crack": glass_crack, "drop_fragment": drop_fragment, "drop_core": drop_core,
               "drop_page": drop_page, "tray_tick": tray_tick})



# ---------------------------------------------------------------- 1.43: o mapa anda (plano .ai/09, Pilar G2)

def map_flight() -> np.ndarray:
    """A nave voa do nó vencido ao nó novo na Carta (MapScreen): sopro de ar que abre de 220 Hz a 1,3 kHz e fecha (o
    voo dura 1,2 s; o som acompanha a subida e some antes do pouso), com um Lá2 macio subindo uma quinta por baixo e o
    passa-baixa em 2,4 kHz para não chiar; 1,1 s."""
    total = 1.1
    t = times(total)
    sweep = glide(220.0, 1300.0, total * 0.55, 1.4)
    cutoff = np.concatenate([sweep, glide(1300.0, 380.0, total - total * 0.55, 0.8)])[:len(t)]
    air = svf(noise(total, 1431), cutoff, 1.1, "band") * np.sin(np.pi * np.minimum(t / total, 1.0)) ** 1.5
    lift = tone(glide(110.0, 164.8, total * 0.8, 0.9), total, (1.0, 0.35, 0.12)) \
        * np.sin(np.pi * np.minimum(t / (total * 0.9), 1.0)) ** 2
    y = bus([(air, 0.0), (lift, -10.0)])
    y = fft_filter(y, lo=60.0, hi=2400.0)
    return mix([(reverb(y, 0.6, 0.15, 1432, 2000.0), 0.0)], total * 1000.0, 180.0, 2.0)


def map_light() -> np.ndarray:
    """O nó novo acende na Carta (o farol liga): baque macio de Dó2, brilho que cresce (Dó4 e Sol4 em sinos macios com
    entrada suave) e o Mi5 no topo, a tríade de Dó, outra que a do trecho (Ré), a da melhora (Sol) e a do cristal
    (Lá); cauda de sala; 1,2 s."""
    total = 1.2
    t = times(total)
    swell = (tone(261.6, total, (1.0, 0.3, 0.1)) + 0.7 * tone(392.0, total, (1.0, 0.25))) \
        * np.minimum(t / 0.12, 1.0) ** 2 * np.exp(-np.maximum(0.0, t - 0.15) / 0.35)
    y = bus([(boom(0.5, 75.0, 60.0, 0.12, 1433), -9.0), (swell, -3.0), (soft_bell(523.3, 0.8, 0.3), -4.0, 0.08),
             (soft_bell(659.3, 0.9, 0.35), -3.0, 0.16), (shimmer(0.8, 6, 1434, 1400.0, 2800.0), -18.0, 0.18)])
    y = fft_filter(y, hi=3000.0)
    return mix([(reverb(y, 0.9, 0.22, 1435, 2400.0), 0.0)], total * 1000.0, 220.0, 1.0)


# 1.43: a Carta anda (MapScreen: o voo da nave e o nó novo acendendo).
SOUNDS.update({"map_flight": map_flight, "map_light": map_light})


# ---------------------------------------------------------------- 1.43: a chegada com contagem (plano .ai/09, item R)

def tally_tick() -> np.ndarray:
    """Tique da contagem da chegada (ArrivalTally: os pontos de uma linha somando no placar): clique de madeira seco
    em 1,1 kHz e um Dó6 de sino bem curto por cima, mais seco e mais claro que o da bandeja; o jogo sobe o tom ao longo
    da linha; 0,16 s."""
    total = 0.16
    t = times(total)
    click = svf(noise(total, 1441), 1100.0, 1.2, "band") * np.exp(-t / 0.003)
    y = bus([(soft_bell(1046.5, total, 0.018), -2.0), (soft_bell(523.3, total, 0.03), -10.0), (click, -6.0)])
    return mix([(fft_filter(y, hi=3200.0), 0.0)], total * 1000.0, 40.0, 1.0)


def tally_tone() -> np.ndarray:
    """Tom do fim de cada linha da contagem: Sol4 de sino macio que entra um semitom abaixo e sobe (a linha "fecha"
    para cima), com a quinta (Ré5) e um Sol3 de órgão por baixo; o jogo toca cada linha um grau acima na escala maior
    e o placar final na oitava; cauda curta de sala; 0,5 s."""
    total = 0.5
    t = times(total)
    bend = np.concatenate([glide(370.0, 392.0, 0.06, 0.7), np.full(n_of(total) - n_of(0.06), 392.0)])
    rise = tone(bend, total, (1.0, 0.3, 0.1)) * env(total, 0.004, 0.16)
    y = bus([(rise, -3.0), (soft_bell(392.0, total, 0.22), -2.0), (soft_bell(587.3, total, 0.16), -9.0, 0.02),
             (tone(196.0, total, (1.0, 0.25)) * env(total, 0.02, 0.2), -14.0)])
    y = fft_filter(y, hi=3000.0)
    return mix([(reverb(y, 0.6, 0.18, 1442, 2400.0), 0.0)], total * 1000.0, 120.0, 1.0)


SOUNDS.update({"tally_tick": tally_tick, "tally_tone": tally_tone})


# ---------------------------------------------------------------- 1.44: a Corrente Dourada (plano .ai/09, item P)
# Tudo em Ré maior (a tônica de referência do stinger, MusicDirector.STINGER_ROOT): o jogo afina para o tom da trilha.
D_MAJOR = (293.7, 329.6, 370.0, 440.0, 493.9)  # Ré4 Mi4 Fá#4 Lá4 Si4 (pentatônica)


def golden_start() -> np.ndarray:
    """A Corrente Dourada abre: glissando de harpa pela pentatônica de Ré subindo duas oitavas em 0,6 s, sobre um
    acorde de Ré grave que cresce, com brilho de sinos (até 3,5 kHz) na cauda; 1,4 s."""
    total = 1.4
    notes = [f * (2 ** octave) for octave in (0, 1) for f in D_MAJOR] + [587.3 * 2]
    layers = [(soft_bell(f, 0.5, 0.18), -6.0 + 3.0 * k / len(notes), 0.05 * k) for k, f in enumerate(notes)]
    pad = (tone(146.8, total, (1.0, 0.3, 0.1)) + 0.6 * tone(220.0, total, (1.0, 0.2))) * env(total, 0.5, 0.35, 0.2)
    layers.append((pad, -12.0))
    layers.append((shimmer(0.7, 10, 1444, 1500.0, 3500.0, 0.8), -14.0, 0.45))
    y = fft_filter(bus(layers), hi=3500.0)
    return mix([(reverb(y, 0.9, 0.22, 1443, 3000.0), 0.0)], total * 1000.0, 200.0, 1.0)


def golden_hit() -> np.ndarray:
    """Peixe-luz acertado: sino claro Lá5 com a oitava de baixo e um brilho fraco da quinta; o jogo sobe um grau da
    escala maior a cada peixe (a corrente "canta" o cardume); 0,35 s."""
    total = 0.35
    y = bus([(soft_bell(880.0, total, 0.09), -2.0), (soft_bell(440.0, total, 0.12), -8.0),
             (soft_bell(1318.5, total, 0.04), -14.0, 0.005)])
    y = fft_filter(y, hi=3600.0)
    return mix([(reverb(y, 0.4, 0.12, 1445, 3000.0), 0.0)], total * 1000.0, 60.0, 1.0)


def golden_perfect() -> np.ndarray:
    """CORRENTE PERFEITA: arpejo de sinos Ré5-Fá#5-Lá5-Ré6 em 0,3 s que fica soando em acorde, um Ré3 de órgão
    crescendo por baixo e uma chuva de brilho (até 3,6 kHz); 1,5 s."""
    total = 1.5
    notes = (587.3, 740.0, 880.0, 1174.7)
    layers = [(soft_bell(f, 1.1, 0.45 if k == 3 else 0.3), -3.0 if k == 3 else -5.0, 0.1 * k)
              for k, f in enumerate(notes)]
    organ = tone(146.8, total, (1.0, 0.35, 0.15, 0.08)) * env(total, 0.25, 0.45, 0.3)
    layers.append((organ, -11.0, 0.08))
    layers.append((shimmer(1.0, 16, 1446, 1600.0, 3600.0, 1.2), -13.0, 0.3))
    y = fft_filter(bus(layers), hi=3600.0)
    return mix([(reverb(y, 1.0, 0.24, 1447, 3000.0), 0.0)], total * 1000.0, 250.0, 1.0)


def golden_end() -> np.ndarray:
    """Fim da corrente sem pegar todos: dois sinos macios Lá4 e Ré5 (resolve, sem festa); 0,8 s."""
    total = 0.8
    y = bus([(soft_bell(440.0, 0.5, 0.16), -4.0), (soft_bell(587.3, 0.7, 0.25), -2.0, 0.12),
             (tone(146.8, total, (1.0, 0.25)) * env(total, 0.03, 0.25), -14.0)])
    y = fft_filter(y, hi=3000.0)
    return mix([(reverb(y, 0.6, 0.16, 1448, 2500.0), 0.0)], total * 1000.0, 150.0, 1.0)


def golden_shimmer() -> np.ndarray:
    """Brilho da variação clara da trilha durante a corrente (MusicDirector, um por compasso no tempo forte): Ré6
    de sino bem macio com faíscas de 1,2 a 3,2 kHz em volta; baixo na mistura; 0,9 s."""
    total = 0.9
    y = bus([(soft_bell(1174.7, total, 0.2), -4.0), (soft_bell(587.3, total, 0.3), -10.0),
             (shimmer(0.6, 8, 1449, 1200.0, 3200.0, 0.7), -9.0, 0.03)])
    y = fft_filter(y, hi=3400.0)
    return mix([(reverb(y, 0.8, 0.25, 1450, 3000.0), 0.0)], total * 1000.0, 200.0, 1.0)


SOUNDS.update({"golden_start": golden_start, "golden_hit": golden_hit, "golden_perfect": golden_perfect,
               "golden_end": golden_end, "golden_shimmer": golden_shimmer})

# ---------------------------------------------------------------- 1.45: a Bifurcação (plano .ai/09, item S)

def fork_calm() -> np.ndarray:
    """Corrente Calma escolhida: uma vaga de ar que abre de 300 Hz a 1,2 kHz e assenta (a água abrindo caminho para
    cima) e dois sinos macios, Mi5 e Lá5 (uma quarta: leve, sem tensão); 0,9 s."""
    total = 0.9
    t = times(total)
    swell = np.sin(np.pi * np.minimum(t / total, 1.0)) ** 1.6
    cut = 300.0 + 900.0 * np.sin(np.pi * np.minimum(t / 0.75, 1.0)) ** 2
    air = svf(noise(total, 1451), cut, 0.8, "band") * swell
    y = bus([(air, -4.0), (soft_bell(659.3, 0.6, 0.2), -3.0, 0.04), (soft_bell(880.0, 0.7, 0.26), -4.0, 0.14),
             (tone(220.0, total, (1.0, 0.25)) * env(total, 0.1, 0.35, 0.2), -14.0)])
    y = fft_filter(y, hi=3000.0)
    return mix([(reverb(y, 0.7, 0.16, 1452, 2400.0), 0.0)], total * 1000.0, 180.0, 1.0)


def fork_deep() -> np.ndarray:
    """Corrente Funda escolhida: o mergulho, um baque de Ré2 que desce uma quarta, ronco grave de ruído que fecha, e
    Ré4 e Lá3 de sino escuro por cima (a quinta de baixo: profundo, com um fio de ameaça); 1,2 s."""
    total = 1.2
    t = times(total)
    dive = osc(glide(73.4, 55.0, total, 0.7), total) * env(total, 0.01, 0.55, 0.2)
    cut = 900.0 * np.exp(-t / 0.35) + 160.0
    rumble = svf(noise(total, 1453), cut, 0.6) * env(total, 0.02, 0.5, 0.15)
    y = bus([(boom(0.6, 70.0, 40.0, 0.2, 1454), -6.0), (dive, -6.0), (rumble, -6.0),
             (soft_bell(293.7, 0.9, 0.32), -4.0, 0.05), (soft_bell(220.0, 1.0, 0.4), -6.0, 0.16)])
    y = fft_filter(y, hi=3000.0)
    return mix([(reverb(y, 1.0, 0.2, 1455, 2000.0), 0.0)], total * 1000.0, 220.0, 2.0)


SOUNDS.update({"fork_calm": fork_calm, "fork_deep": fork_deep})


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--src", default=r"D:\src\assets-downloaded")
    parser.add_argument("--only", default="", help="lista separada por vírgula, ex.: beam_warn,orb")
    parser.add_argument("--measure", nargs="*", default=None, help="só mede os arquivos ou pastas dados")
    args = parser.parse_args()
    if args.measure is not None:
        for item in args.measure:
            p = pathlib.Path(item)
            for f in sorted(p.glob("*")) if p.is_dir() else [p]:
                if f.suffix in (".ogg", ".wav"):
                    m = measure(decode(f))
                    print(f"{f.stem:26s} {m['ms']:6.0f} ms  pico {m['peak']:5.1f}  RMS {m['arms']:5.1f}  "
                          f"crista {m['crest']:4.1f}  centro {m['cent']:5.0f} Hz  >4k {m['hi4']:4.1f}%  "
                          f"2-5k {m['pres']:4.1f}%  <300 {m['low']:4.1f}%  planura {m['flat']:.3f}  A {m['a']:5.1f}")
        return 0
    out = pathlib.Path(args.src) / "atlantis-mix" / "alerts"
    out.mkdir(parents=True, exist_ok=True)
    failed = 0
    for name in [w for w in args.only.split(",") if w] or list(SOUNDS):
        m = write(out / f"fx_{name}.ogg", SOUNDS[name]())
        if m["peak"] > -0.9 or m["hi4"] > 5.0 or not 150.0 <= m["ms"] <= 1500.0:
            print(f"  ERRO: fx_{name}.ogg fora do padrão")
            failed += 1
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
