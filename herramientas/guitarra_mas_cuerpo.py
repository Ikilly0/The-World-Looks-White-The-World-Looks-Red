"""Guitarra de Red con "mucho más cuerpo" (pedido de Álvaro, 2026-12-08): parte de las tomas Sus L/R de Bread Bread
con las notas del MIDI principal (referencia/guitarras/tomas_principal/) y suma cuerpo por pasos:
capa una octava abajo, realce de graves (estante bajo 250 Hz), menos agudos (estante alto 3 kHz) y compresión
(sostiene la nota: suena "más gorda"). Además cada versión va mezclada con el resto de la canción
(stems de RipX sin la guitarra) para compararla en contexto con el original.
Uso: python herramientas/guitarra_mas_cuerpo.py
"""
from pathlib import Path
import numpy as np, soundfile as sf
from scipy.signal import lfilter

RAIZ = Path(__file__).resolve().parent.parent
T = RAIZ / "referencia" / "guitarras" / "tomas_principal"
SAL = RAIZ / "referencia" / "escuchar" / "guitarras_cuerpo"
SAL.mkdir(parents=True, exist_ok=True)
STEMS = Path("C:/Users/IKILL/Documents/RipX/Stems/The World Looks Red/The World Looks Red")
SR = 48000
LARGO = 40.0

def leer(n):
    x, sr = sf.read(T / f"{n}.wav"); x = x.mean(1) if x.ndim > 1 else x
    if sr != SR:
        import librosa; x = librosa.resample(x, orig_sr=sr, target_sr=SR)
    return np.pad(x, (0, max(0, int(LARGO * SR) - len(x))))[:int(LARGO * SR)]

def retrasar(x, ms):
    n = int(ms / 1000 * SR); return np.concatenate([np.zeros(n), x])[:len(x)]

def estante(x, f0, db, alto=False):
    # estante RBJ (pendiente 1)
    A = 10 ** (db / 40); w = 2 * np.pi * f0 / SR; c, s = np.cos(w), np.sin(w); al = s / 2 * np.sqrt(2)
    if not alto:
        b = [A*((A+1)-(A-1)*c+2*np.sqrt(A)*al), 2*A*((A-1)-(A+1)*c), A*((A+1)-(A-1)*c-2*np.sqrt(A)*al)]
        a = [(A+1)+(A-1)*c+2*np.sqrt(A)*al, -2*((A-1)+(A+1)*c), (A+1)+(A-1)*c-2*np.sqrt(A)*al]
    else:
        b = [A*((A+1)+(A-1)*c+2*np.sqrt(A)*al), -2*A*((A-1)+(A+1)*c), A*((A+1)+(A-1)*c-2*np.sqrt(A)*al)]
        a = [(A+1)-(A-1)*c+2*np.sqrt(A)*al, 2*((A-1)-(A+1)*c), (A+1)-(A-1)*c-2*np.sqrt(A)*al]
    return lfilter(np.array(b) / a[0], np.array(a) / a[0], x, axis=0)

def comprimir(x, umbral_db=-24, razon=4.0, ms=60):
    env = np.abs(x).max(1) if x.ndim > 1 else np.abs(x)
    k = int(ms / 1000 * SR); env = np.sqrt(np.convolve(env ** 2, np.ones(k) / k, mode="same")) + 1e-9
    db = 20 * np.log10(env / env.max()); g = np.where(db > umbral_db, (umbral_db - db) * (1 - 1 / razon), 0)
    return x * (10 ** (g / 20))[:, None]

L1, R1, L2, R2 = leer("BB_Sus1_L"), leer("BB_Sus1_R"), leer("BB_Sus2_L"), leer("BB_Sus2_R")
gL, gR = leer("grave_L"), leer("grave_R")
cuad = np.stack([L1 + 0.8 * retrasar(L2, 9), retrasar(R2, 12) + 0.8 * retrasar(R1, 21)], 1)
grave = np.stack([gL, retrasar(gR, 12)], 1)

def version(capa, bajos, agudos, comp):
    x = cuad + capa * grave
    x = estante(x, 250, bajos); x = estante(x, 3000, -agudos, alto=True)
    if comp: x = comprimir(x)
    return x / np.abs(x).max() * 0.9

VERS = [
    ("C1 octava grave + graves +6 dB", version(1.0, 6, 3, False)),
    ("C2 octava grave fuerte + graves +9 dB + comprimida", version(1.4, 9, 5, True)),
    ("C3 muy gruesa - graves +12 dB, menos agudos, comprimida", version(1.8, 12, 8, True)),
    ("C4 gruesa sin octava grave - graves +10 dB, comprimida", version(0.0, 10, 6, True)),
]
# el resto de la canción (todo menos la guitarra) para escuchar en contexto
resto = None
for st in ("bass", "drums", "other", "piano", "vocals"):
    y, sr = sf.read(f"{STEMS}_{st}.wav", stop=int(LARGO * 48000)); resto = y if resto is None else resto + y
gtr, _ = sf.read(f"{STEMS}_guitar.wav", stop=int(LARGO * 48000))
rms = lambda z: np.sqrt((z ** 2).mean())
for nombre, x in VERS:
    sf.write(SAL / f"{nombre}.wav", x, SR, subtype="PCM_16")
    mezcla = resto + x[:len(resto)] * rms(gtr) / rms(x[:len(resto)])     # la guitarra al mismo nivel que la original
    mezcla = mezcla / np.abs(mezcla).max() * 0.9
    sf.write(SAL / f"en la cancion - {nombre}.wav", mezcla, SR, subtype="PCM_16")
orig = resto + gtr; sf.write(SAL / "en la cancion - 00 ORIGINAL.wav", orig / np.abs(orig).max() * 0.9, SR, subtype="PCM_16")
print("listo:", SAL)
