"""Guitarra de Red hecha con la guitarra ORIGINAL (stem de RipX), elegida por Álvaro (2026-12-09: "sería la 3,
guitarras separadas RipX").
1) Junta las notas de la guitarra del MIDI principal (partituras/red_guitarra.txt) en golpes (acordes).
2) Para cada tipo de golpe (nota más grave + intervalos, largo o corto) busca en la canción la vez que suena más
   limpio en el stem de guitarra (más guitarra y menos de lo demás) y lo recorta: ese es su "muestra".
3) Toca la partitura con esas muestras (si un golpe no tiene muestra propia, usa la más parecida y la transporta).
Salidas: muestras/guitarra_original/ (trozos de la grabación: NO se suben, ver .gitignore) e indice.json;
         referencia/escuchar/guitarra_desde_stem/ (comparación con el stem).
Uso: python herramientas/guitarra_desde_stem.py [desde hasta]
"""
import json, sys
from pathlib import Path
from itertools import groupby
import numpy as np, soundfile as sf

RAIZ = Path(__file__).resolve().parent.parent
ST = Path("C:/Users/IKILL/Documents/RipX/Stems/The World Looks Red/The World Looks Red_")
MUE = RAIZ / "muestras" / "guitarra_original"; MUE.mkdir(parents=True, exist_ok=True)
SAL = RAIZ / "referencia" / "escuchar" / "guitarra_desde_stem"; SAL.mkdir(parents=True, exist_ok=True)
DESFASE = 0.058                     # canción = partitura + 0,058 s
SR = 48000
CORTO = 0.3                         # golpes más cortos que esto son "apagados" (otra muestra)
COLA = 0.12                         # s extra al final de cada recorte

gtr, _ = sf.read(f"{ST}guitar.wav", dtype="float32")
resto = None
for s in ("vocals", "other", "piano"):
    y, _ = sf.read(f"{ST}{s}.wav", dtype="float32"); resto = y if resto is None else resto + y

# 1) golpes
ns = [l.split() for l in open(RAIZ / "partituras" / "red_guitarra.txt", encoding="utf-8") if l.strip() and not l.startswith("#")]
ns = sorted((float(a), float(b), int(c), int(d)) for a, b, c, d, *r in ns)
golpes = []
for _, g in groupby(ns, key=lambda n: round(n[0] * 50)):          # mismo inicio (±10 ms)
    g = list(g); base = min(n[2] for n in g)
    golpes.append({"t": g[0][0], "d": max(n[1] for n in g), "base": base,
                   "int": tuple(sorted(set(n[2] - base for n in g))), "v": max(n[3] for n in g)})
for k, gp in enumerate(golpes):
    gp["corto"] = gp["d"] < CORTO
    gp["clave"] = f"{gp['base']}_{'-'.join(map(str, gp['int']))}_{'c' if gp['corto'] else 'l'}"

# 2) la mejor vez de cada clave
def limpieza(a, b):
    e1 = (gtr[a:b] ** 2).mean() + 1e-12; e2 = (resto[a:b] ** 2).mean() + 1e-12
    return 10 * np.log10(e1 / e2) + 3 * np.log10(e1)               # más guitarra y no muy bajito
mejor = {}
for gp in golpes:
    a = int((gp["t"] + DESFASE) * SR); b = int((gp["t"] + DESFASE + min(gp["d"], 3.0)) * SR)
    if b - a < int(0.03 * SR) or b > len(gtr): continue
    q = limpieza(a, b)
    if gp["clave"] not in mejor or q > mejor[gp["clave"]][0]: mejor[gp["clave"]] = (q, gp)
indice = {}
for clave, (q, gp) in mejor.items():
    a = int((gp["t"] + DESFASE - 0.005) * SR); b = int((gp["t"] + DESFASE + min(gp["d"], 3.0) + COLA) * SR)
    x = gtr[a:b].copy(); n = int(0.003 * SR); x[:n] *= np.linspace(0, 1, n)[:, None]
    m = int(COLA * SR); x[-m:] *= np.linspace(1, 0, m)[:, None] ** 2
    sf.write(MUE / f"{clave}.wav", x, SR, subtype="PCM_16")
    indice[clave] = {"archivo": f"{clave}.wav", "base": gp["base"], "int": gp["int"], "corto": gp["corto"],
                     "largo": len(x) / SR, "de": round(gp["t"], 3), "limpieza": round(float(q), 1)}
(MUE / "indice.json").write_text(json.dumps(indice, indent=1), encoding="utf-8")
print(len(golpes), "golpes ->", len(indice), "muestras")

# 3) tocar la partitura con las muestras
def elegir(gp):
    if gp["clave"] in indice: return indice[gp["clave"]], 0
    cand = [v for v in indice.values() if v["corto"] == gp["corto"] and tuple(v["int"]) == gp["int"]] or \
           [v for v in indice.values() if tuple(v["int"]) == gp["int"]] or list(indice.values())
    v = min(cand, key=lambda v: abs(v["base"] - gp["base"])); return v, gp["base"] - v["base"]
cache = {}
def muestra(v, st):
    k = (v["archivo"], st)
    if k not in cache:
        x, _ = sf.read(MUE / v["archivo"], dtype="float32")
        if st:
            import librosa; x = np.stack([librosa.effects.pitch_shift(x[:, c], sr=SR, n_steps=st) for c in range(2)], 1)
        cache[k] = x
    return cache[k]
desde = float(sys.argv[1]) if len(sys.argv) > 2 else 0.0
hasta = float(sys.argv[2]) if len(sys.argv) > 2 else 60.0
out = np.zeros((int((hasta - desde + 4) * SR), 2), dtype="float32"); prestadas = 0
for gp in golpes:
    if not (desde <= gp["t"] < hasta): continue
    v, st = elegir(gp); prestadas += st != 0 or v["archivo"] != f"{gp['clave']}.wav"
    x = muestra(v, st)[: int((gp["d"] + COLA) * SR)].copy()
    m = min(len(x), int(COLA * SR)); x[-m:] *= np.linspace(1, 0, m)[:, None] ** 2
    a = int((gp["t"] + DESFASE - desde) * SR); out[a:a + len(x)] += x[: len(out) - a]
out = out[: int((hasta - desde) * SR)]
orig = gtr[int(desde * SR): int(hasta * SR)]
f = lambda z: z / (np.abs(z).max() + 1e-9) * 0.9
etq = f"{int(desde // 60)}m{int(desde % 60):02d}-{int(hasta // 60)}m{int(hasta % 60):02d}"
sf.write(SAL / f"1 guitarra original (stem RipX) {etq}.wav", f(orig), SR, subtype="PCM_16")
sf.write(SAL / f"2 guitarra de la app (recortes del stem + MIDI) {etq}.wav", f(out), SR, subtype="PCM_16")
print(f"tramo {etq}: {sum(desde <= g['t'] < hasta for g in golpes)} golpes, {prestadas} con muestra prestada/transportada")
