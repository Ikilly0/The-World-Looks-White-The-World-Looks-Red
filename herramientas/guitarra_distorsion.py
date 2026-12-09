"""Guitarra de Red "más distorsionada" (pedido de Álvaro, 2026-12-08): las tomas de guitarra pasan por un
amplificador de metal simulado (como una cadena de guitarra real):
  pedal (corta graves, realza 800 Hz) -> 2 etapas de saturación (asimétrica, como un tubo) ->
  EQ de amplificador (graves gordos, medios recogidos en 500 Hz, presencia en 2 kHz) -> parlante (sin agudos sobre ~5,5 kHz)
D1-D3: Bread Bread (ya distorsionada) con cuerpo (octava grave) y cada vez más ganancia.
D4-D5: guitarras limpias (DSoundFont Clean a la izquierda, Chorus a la derecha) por el mismo amplificador, como
se graba una guitarra de metal (señal limpia -> amplificador).
Cada versión va sola y "en la canción" (stems de RipX sin la guitarra).
Uso: python herramientas/guitarra_distorsion.py
"""
from pathlib import Path
import numpy as np, soundfile as sf
from scipy.signal import lfilter, butter, sosfilt

RAIZ = Path(__file__).resolve().parent.parent
T = RAIZ / "referencia" / "guitarras" / "tomas_principal"
SAL = RAIZ / "referencia" / "escuchar" / "guitarras_distorsion"
SAL.mkdir(parents=True, exist_ok=True)
STEMS = Path("C:/Users/IKILL/Documents/RipX/Stems/The World Looks Red/The World Looks Red")
SR = 48000; LARGO = 40.0

def leer(n):
    x, sr = sf.read(T / f"{n}.wav"); x = x.mean(1) if x.ndim > 1 else x
    if sr != SR:
        import librosa; x = librosa.resample(x, orig_sr=sr, target_sr=SR)
    return np.pad(x, (0, max(0, int(LARGO * SR) - len(x))))[:int(LARGO * SR)]

def retrasar(x, ms):
    n = int(ms / 1000 * SR); return np.concatenate([np.zeros(n), x])[:len(x)]

def biquad(x, tipo, f0, db=0.0, q=0.707):
    A = 10 ** (db / 40); w = 2 * np.pi * f0 / SR; c, s = np.cos(w), np.sin(w); al = s / (2 * q)
    if tipo == "pico":
        b = [1 + al * A, -2 * c, 1 - al * A]; a = [1 + al / A, -2 * c, 1 - al / A]
    elif tipo == "bajo":
        sq = 2 * np.sqrt(A) * al
        b = [A*((A+1)-(A-1)*c+sq), 2*A*((A-1)-(A+1)*c), A*((A+1)-(A-1)*c-sq)]
        a = [(A+1)+(A-1)*c+sq, -2*((A-1)+(A+1)*c), (A+1)+(A-1)*c-sq]
    b = np.array(b) / a[0]; a = np.array(a) / a[0]
    return lfilter(b, a, x, axis=0)

def amplificador(x, ganancia):
    x = x / (np.abs(x).max() + 1e-9)
    x = sosfilt(butter(2, 110, "hp", fs=SR, output="sos"), x, axis=0)        # pedal: sin barro grave antes de saturar
    x = biquad(x, "pico", 800, 6, 0.8)
    x = np.tanh(ganancia * x + 0.15) - np.tanh(0.15)                         # etapa 1 (asimétrica)
    x = sosfilt(butter(1, 7000, "lp", fs=SR, output="sos"), x, axis=0)
    x = np.tanh(4.0 * x)                                                      # etapa 2
    x = biquad(x, "bajo", 120, 7)                                             # graves gordos
    x = biquad(x, "pico", 500, -5, 0.9)                                       # medios recogidos (metal)
    x = biquad(x, "pico", 2000, 3, 1.0)                                       # presencia
    x = sosfilt(butter(4, 5500, "lp", fs=SR, output="sos"), x, axis=0)       # parlante 4x12
    x = sosfilt(butter(2, 60, "hp", fs=SR, output="sos"), x, axis=0)
    return x / np.abs(x).max() * 0.9

L1, R1, L2, R2 = leer("BB_Sus1_L"), leer("BB_Sus1_R"), leer("BB_Sus2_L"), leer("BB_Sus2_R")
gL, gR = leer("grave_L"), leer("grave_R")
bb = np.stack([L1 + 0.8 * retrasar(L2, 9) + 1.2 * gL, retrasar(R2, 12) + 0.8 * retrasar(R1, 21) + 1.2 * retrasar(gR, 12)], 1)
cL, cR = leer("DSF_clean"), leer("DSF_chorus")
limpia = np.stack([cL, retrasar(cR, 14)], 1)

VERS = [("D1 Bread Bread + amplificador (ganancia media)", amplificador(bb, 4)),
        ("D2 Bread Bread + amplificador (ganancia alta)", amplificador(bb, 12)),
        ("D3 Bread Bread + amplificador (ganancia extrema)", amplificador(bb, 35)),
        ("D4 guitarra limpia + amplificador de metal", amplificador(limpia, 25)),
        ("D5 guitarra limpia + amplificador de metal (extremo)", amplificador(limpia, 80))]
resto = None
for st in ("bass", "drums", "other", "piano", "vocals"):
    y, _ = sf.read(f"{STEMS}_{st}.wav", stop=int(LARGO * 48000)); resto = y if resto is None else resto + y
gtr, _ = sf.read(f"{STEMS}_guitar.wav", stop=int(LARGO * 48000))
rms = lambda z: np.sqrt((z ** 2).mean())
d = int(0.058 * SR)                                                          # partitura -> canción
for nombre, x in VERS:
    sf.write(SAL / f"{nombre}.wav", x, SR, subtype="PCM_16")
    x2 = np.concatenate([np.zeros((d, 2)), x])[:len(resto)]
    m = resto + x2 * rms(gtr) / rms(x2); sf.write(SAL / f"en la cancion - {nombre}.wav", m / np.abs(m).max() * 0.9, SR, subtype="PCM_16")
o = resto + gtr; sf.write(SAL / "en la cancion - 00 ORIGINAL.wav", o / np.abs(o).max() * 0.9, SR, subtype="PCM_16")
print("listo")
