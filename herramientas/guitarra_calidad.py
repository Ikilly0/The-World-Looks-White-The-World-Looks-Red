"""Guitarra de Red con distorsión "de calidad" (Álvaro, 2026-12-09: "la distorsión que le aplicas suena barata;
la de la canción suena de más calidad, más gruesa").
Lo que hace sonar barata una distorsión digital: el aliasing (la saturación crea armónicos sobre la mitad de la
frecuencia de muestreo, que vuelven como chirrido) y un "parlante" que es solo un filtro.
Aquí: saturación con sobremuestreo x8 (sin aliasing), curva de tubo suave y asimétrica en 3 etapas con filtros
entre ellas (como un amplificador de alta ganancia), y el color del parlante sacado de la guitarra original:
un EQ fino (1/6 de octava, fase mínima) que iguala el espectro medio del resultado al del stem de guitarra.
Q1-Q3: Bread Bread (tomas sueltas L/R + octava grave), ganancia creciente. Q4: guitarra limpia por el mismo ampli.
Uso: python herramientas/guitarra_calidad.py
"""
from pathlib import Path
import numpy as np, soundfile as sf
from scipy.signal import resample_poly, butter, sosfilt, welch, firwin2, minimum_phase, fftconvolve, lfilter

RAIZ = Path(__file__).resolve().parent.parent
T = RAIZ / "referencia" / "guitarras" / "tomas_principal"
SAL = RAIZ / "referencia" / "escuchar" / "guitarras_calidad"
SAL.mkdir(parents=True, exist_ok=True)
STEMS = Path("C:/Users/IKILL/Documents/RipX/Stems/The World Looks Red/The World Looks Red")
SR = 48000; LARGO = 40.0; OS = 8

def leer(n):
    x, sr = sf.read(T / f"{n}.wav"); x = x.mean(1) if x.ndim > 1 else x
    if sr != SR:
        import librosa; x = librosa.resample(x, orig_sr=sr, target_sr=SR)
    return np.pad(x, (0, max(0, int(LARGO * SR) - len(x))))[:int(LARGO * SR)]

def retrasar(x, ms):
    n = int(ms / 1000 * SR); return np.concatenate([np.zeros(n), x])[:len(x)]

def pico(x, sr, f0, db, q):
    A = 10 ** (db / 40); w = 2 * np.pi * f0 / sr; c, s = np.cos(w), np.sin(w); al = s / (2 * q)
    b = np.array([1 + al * A, -2 * c, 1 - al * A]); a = np.array([1 + al / A, -2 * c, 1 - al / A])
    return lfilter(b / a[0], a / a[0], x)

def tubo(x, g, sesgo):
    # curva de tubo: suave, asimétrica (más armónicos pares = más "gordo"), normalizada
    y = np.tanh(g * x + sesgo) - np.tanh(sesgo)
    return y / (1 - np.tanh(sesgo) ** 2 + 1e-9) / g

def amplificador(x, ganancia):
    x = x / (np.abs(x).max() + 1e-9)
    hi = resample_poly(x, OS, 1); sr = SR * OS
    hi = sosfilt(butter(1, 90, "hp", fs=sr, output="sos"), hi)               # pedal: aprieta los graves
    hi = pico(hi, sr, 750, 5, 0.7)
    hi = tubo(hi, ganancia, 0.2)                                             # etapa 1
    hi = sosfilt(butter(1, 6500, "lp", fs=sr, output="sos"), hi)
    hi = tubo(hi * 3, 3.0, 0.1)                                              # etapa 2
    hi = sosfilt(butter(1, 40, "hp", fs=sr, output="sos"), hi)
    hi = tubo(hi * 1.5, 1.5, 0.05)                                           # etapa de potencia (suave)
    hi = sosfilt(butter(4, 9000, "lp", fs=sr, output="sos"), hi)             # antes de volver a 48 kHz
    return resample_poly(hi, 1, OS)

# espectro de la guitarra original (0:02-0:20) para el "parlante"
st, _ = sf.read(f"{STEMS}_guitar.wav", start=2 * 48000, stop=20 * 48000)
fS, PS = welch(st.mean(1), fs=SR, nperseg=16384)

def parlante(est):
    f, P = welch(est[:int(20 * SR)].mean(1), fs=SR, nperseg=16384)
    c = 30 * 2 ** (np.arange(0, 60) / 6); c = c[c < 16000]
    def banda(F, PP, fc):
        m = (F >= fc / 2 ** (1/12)) & (F < fc * 2 ** (1/12)); return PP[m].mean()
    g = np.array([10 * np.log10(banda(fS, PS, fc) / banda(f, P, fc)) for fc in c])
    g -= np.median(g[(c > 300) & (c < 3000)]); g = np.clip(g, -18, 12)
    frec = np.concatenate([[0], c, [SR / 2]]) / (SR / 2)
    gan = 10 ** (np.concatenate([[g[0] - 12], g, [g[-1] - 12]]) / 20)
    h = minimum_phase(firwin2(8191, frec, gan ** 2), method="homomorphic")   # fase mínima: suena como un parlante
    y = np.stack([fftconvolve(est[:, k], h)[:len(est)] for k in range(2)], 1)
    return y / np.abs(y).max() * 0.9

L1, R1, L2, R2 = leer("BB_Sus1_L"), leer("BB_Sus1_R"), leer("BB_Sus2_L"), leer("BB_Sus2_R")
gL, gR = leer("grave_L"), leer("grave_R")
izq = L1 + 0.8 * retrasar(L2, 9) + 1.0 * gL
der = retrasar(R2, 12) + 0.8 * retrasar(R1, 21) + 1.0 * retrasar(gR, 12)
cL, cR = leer("DSF_clean"), leer("DSF_chorus")

def version(a, b, g):
    return parlante(np.stack([amplificador(a, g), amplificador(b, g)], 1))     # cada lado su ampli (dos tomas reales)

VERS = [("Q1 Bread Bread - ampli de calidad (ganancia media)", version(izq, der, 3)),
        ("Q2 Bread Bread - ampli de calidad (ganancia alta)", version(izq, der, 8)),
        ("Q3 Bread Bread - ampli de calidad (ganancia muy alta)", version(izq, der, 20)),
        ("Q4 guitarra limpia - ampli de calidad (ganancia alta)", version(cL, retrasar(cR, 14), 30))]
resto = None
for s in ("bass", "drums", "other", "piano", "vocals"):
    y, _ = sf.read(f"{STEMS}_{s}.wav", stop=int(LARGO * 48000)); resto = y if resto is None else resto + y
gtr, _ = sf.read(f"{STEMS}_guitar.wav", stop=int(LARGO * 48000))
rms = lambda z: np.sqrt((z ** 2).mean()); d = int(0.058 * SR)
for nombre, x in VERS:
    sf.write(SAL / f"{nombre}.wav", x, SR, subtype="PCM_16")
    x2 = np.concatenate([np.zeros((d, 2)), x])[:len(resto)]
    m = resto + x2 * rms(gtr) / rms(x2); sf.write(SAL / f"en la cancion - {nombre}.wav", m / np.abs(m).max() * 0.9, SR, subtype="PCM_16")
o = resto + gtr; sf.write(SAL / "en la cancion - 00 ORIGINAL.wav", o / np.abs(o).max() * 0.9, SR, subtype="PCM_16")
print("listo")
