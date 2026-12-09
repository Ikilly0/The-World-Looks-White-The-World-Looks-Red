"""Guitarra de Red: guitarra eléctrica REAL grabada limpia (DI) -> amplificador REAL capturado (Neural Amp Modeler)
-> parlante (color medido en la guitarra original) -> doble toma L/R. Pedido de Álvaro (2026-12-09):
"pon una guitarra por un amplificador real y mételo en ChucK".
DI: FreePats "FSBS Electric Guitar Direct" (Fender, CC0), muestras en referencia/guitarras_muestras/DI_fsbs (capa vel 110).
Amplis: capturas NAM en Desktop/UC/Orquestra de laptops/herramientas-audio/nam/modelos/NAM_models-main.
Uso (con el python de herramientas-audio/.venv-separar, que trae nam y torch):
  python herramientas/guitarra_nam_di.py DESDE HASTA "modelo1.nam" ["modelo2.nam" ...]
Escribe referencia/escuchar/guitarra_nam_di/<modelo>.wav y "... - en la cancion.wav".
"""
import json, sys
from pathlib import Path
import numpy as np, soundfile as sf, librosa, torch
from scipy.signal import fftconvolve, firwin2
from nam.models import init_from_nam

RAIZ = Path(__file__).resolve().parent.parent
DI = RAIZ / "referencia" / "guitarras_muestras" / "DI_fsbs"
MOD = Path("C:/Users/IKILL/Desktop/UC/Orquestra de laptops/herramientas-audio/nam/modelos/NAM_models-main")
ST = "C:/Users/IKILL/Documents/RipX/Stems/The World Looks Red/The World Looks Red_"
SAL = RAIZ / "referencia" / "escuchar" / "guitarra_nam_di"; SAL.mkdir(parents=True, exist_ok=True)
SR = 48000; DESFASE = 0.058; SOLTAR = 0.08

desde, hasta = float(sys.argv[1]), float(sys.argv[2]); modelos = sys.argv[3:]
# --- muestras DI
idx = []
for l in (DI / "indice.txt").read_text(encoding="utf-8").splitlines():
    if l.startswith("#") or not l.strip(): continue
    c, d, h, af, ar = l.split()
    x, sr = sf.read(DI / ar, dtype="float32"); x = x.mean(1) if x.ndim > 1 else x
    idx.append((int(c), int(d), int(h), librosa.resample(x, orig_sr=sr, target_sr=SR) if sr != SR else x))
def muestra(n, cents=0.0):
    c, d, h, x = next((z for z in idx if z[1] <= n <= z[2]), min(idx, key=lambda z: abs(z[0] - n)))
    paso = 2 ** ((n - c + cents / 100) / 12)
    return np.interp(np.arange(0, len(x) - 1, paso), np.arange(len(x)), x).astype(np.float32)

# --- notas (MIDI principal) agrupadas en golpes; cada golpe rasgueado de grave a agudo
ns = sorted((float(a), float(b), int(c)) for a, b, c, *r in (l.split() for l in open(RAIZ / "partituras" / "red_guitarra.txt", encoding="utf-8") if l.strip() and not l.startswith("#")))
ns = [n for n in ns if desde <= n[0] < hasta]
def toma(semilla):
    rng = np.random.default_rng(semilla); out = np.zeros(int((hasta - desde + 2) * SR), np.float32)
    golpes = {}
    for a, d, n in ns: golpes.setdefault(round(a, 3), []).append((d, n))
    for a, notas in golpes.items():
        jit = rng.normal(0, 0.006)
        for k, (d, n) in enumerate(sorted(notas, key=lambda z: z[1])):
            x = muestra(n, rng.normal(0, 4)) * rng.uniform(0.85, 1.0)
            largo = int((d + SOLTAR) * SR); x = x[:largo].copy()
            m = min(len(x), int(SOLTAR * SR)); x[-m:] *= np.linspace(1, 0, m) ** 2
            i = int((a - desde + jit + k * 0.004) * SR)
            if i < 0: continue
            out[i:i + len(x)] += x[: len(out) - i]
    return out / (np.abs(out).max() + 1e-9) * 0.5          # DI cerca de -6 dBFS
tomas_di = [toma(1), toma(2)]

def correr_nam(path, x):
    m = init_from_nam(json.load(open(path, encoding="utf-8"))); m.eval()
    with torch.no_grad():
        return m(torch.tensor(x)).numpy().astype(np.float32)

# --- parlante: color de la guitarra original (parte armónica del stem, mismo tramo)
stem, _ = librosa.load(f"{ST}guitar.wav", sr=SR, mono=True, offset=desde + DESFASE, duration=hasta - desde)
def ltas(y):
    S = np.abs(librosa.stft(y, n_fft=4096, hop_length=1024)) ** 2
    return np.sqrt(S.mean(1)), librosa.fft_frequencies(sr=SR, n_fft=4096)
tgt, fr = ltas(librosa.effects.hpss(stem)[0])
def suavizar(v, oct=1/3):
    return np.array([v[(fr >= f * 2 ** (-oct / 2)) & (fr <= f * 2 ** (oct / 2))].mean() for f in fr])
tgt_s = suavizar(tgt)
resto = None
for s in ("bass", "drums", "other", "piano", "vocals"):
    y, _ = librosa.load(f"{ST}{s}.wav", sr=SR, mono=False, offset=desde + DESFASE, duration=hasta - desde); resto = y if resto is None else resto + y
rms_stem = np.sqrt(np.mean(stem ** 2))

for mf in modelos:
    nombre = Path(mf).stem
    t = [correr_nam(MOD / mf, x) for x in tomas_di]
    cur, _ = ltas(librosa.effects.hpss(t[0][: len(stem)])[0])
    g = tgt_s / (suavizar(cur) + 1e-12); g /= np.median(g[(fr > 300) & (fr < 3000)])
    g = np.clip(g, 10 ** (-30 / 20), 10 ** (15 / 20)); g[fr < 60] = 0; g[fr > 12000] = 0
    fir = firwin2(4097, fr / (SR / 2), g)
    t = [fftconvolve(z, fir)[2048:2048 + len(z)] for z in t]
    est = np.stack([t[0] * 0.9 + t[1] * 0.2, t[1] * 0.9 + t[0] * 0.2])[:, : len(stem)]
    est *= rms_stem / np.sqrt(np.mean(est ** 2))
    sf.write(SAL / f"{nombre}.wav", (est / np.abs(est).max() * 0.9).T, SR, subtype="PCM_16")
    k = min(est.shape[1], resto.shape[1]); m = resto[:, :k] + est[:, :k]
    sf.write(SAL / f"{nombre} - en la cancion.wav", (m / max(1.0, np.abs(m).max() / 0.95)).T, SR, subtype="PCM_16")
    print("ok", nombre, flush=True)
o = resto + librosa.load(f"{ST}guitar.wav", sr=SR, mono=False, offset=desde + DESFASE, duration=hasta - desde)[0][:, : resto.shape[1]]
sf.write(SAL / "00 ORIGINAL - en la cancion.wav", (o / np.abs(o).max() * 0.9).T, SR, subtype="PCM_16")
sf.write(SAL / "00 ORIGINAL - guitarra sola (RipX).wav", (stem / np.abs(stem).max() * 0.9), SR, subtype="PCM_16")
