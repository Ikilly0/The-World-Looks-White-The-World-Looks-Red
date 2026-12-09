"""Muestras del bajo "Finger suave + sub" que no decae (pedido de Álvaro, 2026-12-09: "que sea constante, no que
empiece y decaiga, más sintético, bien grueso").

Toma las muestras Finger Bass de DSoundFont V4 (CC0, referencia/bajos_muestras/finger) y a cada una:
  1. le quita la caída: desde 0,12 s divide por su envolvente suavizada (queda al nivel de los primeros 0,12 s);
  2. la alarga a DURACION s repitiendo el tramo estable 0,6-2,6 s con fundidos cruzados (sin clics).
Escribe muestras/bajo_finger/ (indice.txt + WAV) para lib/bajo.ck.
Uso (python de herramientas-audio/.venv-separar): python herramientas/armar_bajo_sostenido.py
"""
from pathlib import Path
import numpy as np, soundfile as sf
from scipy.ndimage import uniform_filter1d

RAIZ = Path(__file__).resolve().parent.parent
ORIGEN = RAIZ / "referencia" / "bajos_muestras" / "finger"
SALIDA = RAIZ / "muestras" / "bajo_finger"
DURACION = 6.0           # s (las notas del bajo de la partitura duran hasta 2,7 s)
DESDE_PLANO = 0.12       # s: desde aquí el volumen queda fijo
LAZO = (0.6, 2.6)        # s: tramo que se repite
CRUCE = 0.5              # s de fundido cruzado entre repeticiones

SALIDA.mkdir(parents=True, exist_ok=True)
lineas = []
for l in open(ORIGEN / "indice.txt", encoding="utf-8"):
    if l.startswith("#") or not l.strip():
        continue
    centro, desde, hasta, cents, archivo = l.split()
    x, sr = sf.read(ORIGEN / archivo, dtype="float64")
    x = x if x.ndim > 1 else np.stack([x, x], 1)
    # 1) quitar la caída (envolvente RMS en ventanas de 60 ms)
    env = np.sqrt(uniform_filter1d((x ** 2).mean(1), int(0.06 * sr)) + 1e-12)
    k0 = int(DESDE_PLANO * sr); ref = env[k0]
    g = np.ones(len(x)); g[k0:] = ref / np.maximum(env[k0:], ref * 0.05)
    g = uniform_filter1d(g, int(0.02 * sr))
    y = x * g[:, None]
    # 2) alargar repitiendo el tramo estable con fundidos cruzados de igual potencia
    a, b = int(LAZO[0] * sr), int(LAZO[1] * sr); c = int(CRUCE * sr)
    seg = y[a:b]; out = y[:b].copy()
    t = np.linspace(0, np.pi / 2, c)[:, None]
    while len(out) < DURACION * sr:
        cola = out[-c:] * np.cos(t) + seg[:c] * np.sin(t)
        out = np.concatenate([out[:-c], cola, seg[c:]])
    out = out[: int(DURACION * sr)]
    f = int(0.05 * sr); out[-f:] *= np.linspace(1, 0, f)[:, None]
    sf.write(SALIDA / archivo, (out / max(1.0, np.abs(out).max() / 0.95)).astype(np.float32), sr, subtype="PCM_16")
    lineas.append(f"{centro} {desde} {hasta} {cents} {archivo}")
with open(SALIDA / "indice.txt", "w", encoding="utf-8", newline="\n") as f:
    f.write("# DSoundFontV4 'Finger Bass' (CC0) sin caída y alargado (armar_bajo_sostenido.py) | nota_centro desde hasta afinacion_cents archivo\n")
    f.write("\n".join(lineas) + "\n")
print(len(lineas), "muestras en", SALIDA)
