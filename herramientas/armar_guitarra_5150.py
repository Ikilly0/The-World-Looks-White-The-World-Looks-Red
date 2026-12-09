"""Banco de muestras de la guitarra de Red elegida por Álvaro (2026-12-09: "me convence la Helga B 5150"):
guitarra real grabada limpia (FreePats FSBS Direct, CC0) -> Neural Amp Modeler "Helga B 5150 BlockLetter - Boosted"
-> parlante (EQ igualado a la parte armónica de la guitarra original, 0:00-0:24) -> doble toma L/R.
Graba UN acorde por cada forma de acorde que usa la partitura (nota grave + intervalos) y notas sueltas para tocar
libre. Lo toca lib/guitarra_5150.ck.
Salida: muestras/guitarra_5150/*.wav + indice.txt ("base intervalos archivo"; intervalos "0-7-12"; notas sueltas "0").
Uso (python de herramientas-audio/.venv-separar): python herramientas/armar_guitarra_5150.py
"""
import json
from pathlib import Path
import numpy as np, soundfile as sf, librosa, torch
from scipy.signal import fftconvolve, firwin2
from nam.models import init_from_nam

RAIZ = Path(__file__).resolve().parent.parent
DI = RAIZ / "referencia" / "guitarras_muestras" / "DI_fsbs"
MODELO = Path("C:/Users/IKILL/Desktop/UC/Orquestra de laptops/herramientas-audio/nam/modelos/NAM_models-main/Helga B 5150 BlockLetter - Boosted.nam")
ST = "C:/Users/IKILL/Documents/RipX/Stems/The World Looks Red/The World Looks Red_"
SAL = RAIZ / "muestras" / "guitarra_5150"; SAL.mkdir(parents=True, exist_ok=True)
SR = 48000; SR_OUT = 44100; LARGO = 3.2; HUECO = 0.6; FINAL = 0.4

idx = []
for l in (DI / "indice.txt").read_text(encoding="utf-8").splitlines():
    if l.startswith("#") or not l.strip(): continue
    c, d, h, af, ar = l.split()
    x, sr = sf.read(DI / ar, dtype="float32"); x = x.mean(1) if x.ndim > 1 else x
    idx.append((int(c), int(d), int(h), librosa.resample(x, orig_sr=sr, target_sr=SR) if sr != SR else x))
def muestra(n, cents=0.0):
    c, d, h, x = next((z for z in idx if z[1] <= n <= z[2]), min(idx, key=lambda z: abs(z[0] - n)))
    return np.interp(np.arange(0, len(x) - 1, 2 ** ((n - c + cents / 100) / 12)), np.arange(len(x)), x).astype(np.float32)

# formas de acorde de la partitura
ns = [l.split() for l in open(RAIZ / "partituras" / "red_guitarra.txt", encoding="utf-8") if l.strip() and not l.startswith("#")]
golpes = {}
for a, d, n, *r in ns: golpes.setdefault(round(float(a), 3), set()).add(int(n))
formas = sorted({(min(g), tuple(sorted(n - min(g) for n in g))) for g in golpes.values()})
sueltas = [(n, (0,)) for n in range(28, 80, 2)]                 # para tocar libre / acordes que no estén
todas = formas + [s for s in sueltas if s not in formas]
print(len(formas), "formas de acorde +", len(todas) - len(formas), "notas sueltas")

def di_acorde(base, ints, semilla):
    rng = np.random.default_rng(semilla); out = np.zeros(int(LARGO * SR), np.float32)
    for k, i in enumerate(ints):
        x = muestra(base + i, rng.normal(0, 4)) * rng.uniform(0.85, 1.0)
        a = int((0.002 + k * 0.004 + abs(rng.normal(0, 0.002))) * SR); x = x[: len(out) - a]
        out[a:a + len(x)] += x
    m = int(FINAL * SR); out[-m:] *= np.linspace(1, 0, m) ** 2
    return out

def tira(semilla):
    # todas las formas seguidas, con silencio entre medio: una sola pasada por el amplificador
    partes = [np.concatenate([di_acorde(b, i, semilla * 1000 + k), np.zeros(int(HUECO * SR), np.float32)]) for k, (b, i) in enumerate(todas)]
    x = np.concatenate(partes); return x / np.abs(x).max() * 0.5
m = init_from_nam(json.load(open(MODELO, encoding="utf-8"))); m.eval()
def amp(x):
    with torch.no_grad(): return m(torch.tensor(x)).numpy().astype(np.float32)
t1, t2 = amp(tira(1)), amp(tira(2))

# parlante: EQ que lleva el promedio de las muestras al color de la guitarra original (parte armónica)
def ltas(y):
    S = np.abs(librosa.stft(y, n_fft=4096, hop_length=1024)) ** 2
    return np.sqrt(S.mean(1)), librosa.fft_frequencies(sr=SR, n_fft=4096)
stem, _ = librosa.load(f"{ST}guitar.wav", sr=SR, mono=True, offset=0.058, duration=40)
tgt, fr = ltas(librosa.effects.hpss(stem)[0])
cur, _ = ltas(librosa.effects.hpss(t1)[0])
suav = lambda v: np.array([v[(fr >= f * 2 ** (-1/6)) & (fr <= f * 2 ** (1/6))].mean() for f in fr])
g = suav(tgt) / (suav(cur) + 1e-12); g /= np.median(g[(fr > 300) & (fr < 3000)])
g = np.clip(g, 10 ** (-30 / 20), 10 ** (15 / 20)); g[fr < 60] = 0; g[fr > 12000] = 0
fir = firwin2(4097, fr / (SR / 2), g)
t1 = fftconvolve(t1, fir)[2048:2048 + len(t1)]; t2 = fftconvolve(t2, fir)[2048:2048 + len(t2)]
izq, der = t1 * 0.9 + t2 * 0.2, t2 * 0.9 + t1 * 0.2
pico = max(np.abs(izq).max(), np.abs(der).max())

for v in SAL.glob("*.wav"): v.unlink()
lineas = []; paso = int((LARGO + HUECO) * SR)
for k, (b, ints) in enumerate(todas):
    a = k * paso; seg = np.stack([izq[a:a + int(LARGO * SR)], der[a:a + int(LARGO * SR)]], 1) / pico * 0.9
    seg = librosa.resample(seg.T, orig_sr=SR, target_sr=SR_OUT).T
    n = int(0.002 * SR_OUT); seg[:n] *= np.linspace(0, 1, n)[:, None]
    nombre = f"g_{b}_{'-'.join(map(str, ints))}.wav"
    sf.write(SAL / nombre, seg, SR_OUT, subtype="PCM_16")
    lineas.append(f"{b} {'-'.join(map(str, ints))} {nombre}")
(SAL / "indice.txt").write_text("# Guitarra de Red: FreePats FSBS Direct (CC0) -> NAM Helga B 5150 BlockLetter Boosted -> parlante (EQ de la guitarra original) | base intervalos archivo\n"
                                + "\n".join(lineas) + "\n", encoding="utf-8", newline="\n")
print(len(lineas), "muestras en", SAL, round(sum(f.stat().st_size for f in SAL.glob('*.wav')) / 1e6, 1), "MB")
