"""Versiones "más metal" de la guitarra Bread Bread (power chords grabados) para el comienzo de Red.
Toma los renders mono de cada toma (pruebas/probar_guitarras.ck -> referencia/guitarras/tomas/) y arma:
doble toma abierta L/R (como la grabación: correlación L/R ~0), cuádruple, capa grave, más ganancia,
y un EQ igualado a la guitarra original (espectro medio del stem de guitarra de RipX, 0:02-0:20, suavizado
en tercios de octava, limitado a ±12 dB).
Uso: python herramientas/mezclar_guitarra_metal.py
"""
from pathlib import Path
import numpy as np, soundfile as sf
from scipy.signal import welch, firwin2, fftconvolve

RAIZ = Path(__file__).resolve().parent.parent
import sys
# "principal" (2026-12-08): notas del MIDI principal (más graves, cambian medio compás antes; lo que de verdad toca
# la guitarra de la grabación), tomas de notas sueltas (Sus) de Bread Bread. Sin argumento: la primera tanda (v6).
PRINCIPAL = len(sys.argv) > 1 and sys.argv[1] == "principal"
T = RAIZ / "referencia" / "guitarras" / ("tomas_principal" if PRINCIPAL else "tomas")
SAL = RAIZ / "referencia" / "escuchar" / ("guitarras_metal_grave" if PRINCIPAL else "guitarras_metal")
SAL.mkdir(parents=True, exist_ok=True)
STEM = Path("C:/Users/IKILL/Documents/RipX/Stems/The World Looks Red/The World Looks Red_guitar.wav")
SR = 48000

def leer(nombre):
    x, sr = sf.read(T / f"{nombre}.wav")
    x = x.mean(1) if x.ndim > 1 else x
    if sr != SR:
        import librosa; x = librosa.resample(x, orig_sr=sr, target_sr=SR)
    return x

def retrasar(x, ms):
    n = int(ms / 1000 * SR); return np.concatenate([np.zeros(n), x])[:len(x)]

def estereo(izq, der):
    n = max(len(izq), len(der)); a = np.zeros((n, 2)); a[:len(izq), 0] = izq; a[:len(der), 1] = der; return a

def espectro(x):
    f, P = welch(x if x.ndim == 1 else x.mean(1), fs=SR, nperseg=8192); return f, P

def tercios(f, P):
    c = 25 * 2 ** (np.arange(0, 30) / 3); out = []
    for fc in c:
        m = (f >= fc / 2 ** (1/6)) & (f < fc * 2 ** (1/6))
        out.append(P[m].mean() if m.any() else np.nan)
    return c, np.array(out)

xs, srs = sf.read(STEM, start=2 * 48000, stop=20 * 48000); xs = xs.mean(1)
fS, PS = espectro(xs); cS, BS = tercios(fS, PS)

def igualar(est):
    f, P = espectro(est[:int(20 * SR)]); c, B = tercios(f, P)
    g = 10 * np.log10(BS / BS[(c > 200) & (c < 3000)].mean()) - 10 * np.log10(B / B[(c > 200) & (c < 3000)].mean())
    g = np.clip(np.nan_to_num(g), -12, 12)
    g[c < 40] = np.minimum(g[c < 40], 0)
    frec = np.concatenate([[0], c[c < SR / 2], [SR / 2]]) / (SR / 2)
    gan = 10 ** (np.concatenate([[g[0]], g[c < SR / 2], [g[-1]]]) / 20)
    h = firwin2(4097, frec, gan)
    return np.stack([fftconvolve(est[:, k], h, mode="same") for k in range(2)], 1)

def saturar(est, drive):
    y = np.tanh(drive * est / np.abs(est).max()); return y / np.abs(y).max()

def guardar(nombre, est):
    est = est / (np.abs(est).max() + 1e-9) * 0.9
    sf.write(SAL / f"sin_normalizar_{nombre}.wav", est[:int(42.7 * SR)], SR, subtype="PCM_16")

if PRINCIPAL:
    L1, R1, L2, R2 = leer("BB_Sus1_L"), leer("BB_Sus1_R"), leer("BB_Sus2_L"), leer("BB_Sus2_R")
else:
    L1, R1, L2, R2 = leer("BB_5th1_L"), leer("BB_5th1_R"), leer("BB_5th2_L"), leer("BB_5th2_R")
gL, gR = leer("grave_L"), leer("grave_R")
doble = estereo(L1, retrasar(R2, 12))                                # 2 tomas distintas, una a cada lado
cuad = estereo(L1 + 0.8 * retrasar(L2, 9), retrasar(R2, 12) + 0.8 * retrasar(R1, 21))
capa = 0.7 * estereo(gL, retrasar(gR, 12))
if PRINCIPAL:
    guardar("N1 doble toma L-R", doble)
    guardar("N2 doble toma + EQ del original", igualar(doble))
    guardar("N3 cuadruple toma + EQ del original", igualar(cuad))
    guardar("N4 cuadruple + octava grave + EQ", igualar(cuad + capa))
    guardar("N5 cuadruple + mas ganancia + EQ", igualar(saturar(cuad, 3.0)))
    guardar("N6 cuadruple + octava grave + mas ganancia + EQ", igualar(saturar(cuad + capa, 3.0)))
else:
    guardar("M1 doble toma L-R", doble)
    guardar("M2 doble toma L-R + EQ del original", igualar(doble))
    guardar("M3 cuadruple toma + EQ del original", igualar(cuad))
    guardar("M4 doble toma + octava grave + EQ del original", igualar(doble + capa))
    guardar("M5 doble toma + mas ganancia + EQ del original", igualar(saturar(doble, 3.0)))
    guardar("M6 cuadruple + octava grave + mas ganancia + EQ", igualar(saturar(cuad + capa, 3.0)))
for f in sorted(SAL.glob("sin_normalizar_*.wav")):  # noqa
    x, _ = sf.read(f); print(f.name, "L/R", round(float(np.corrcoef(x[:, 0], x[:, 1])[0, 1]), 2))
