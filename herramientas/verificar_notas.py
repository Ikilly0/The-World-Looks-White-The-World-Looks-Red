"""¿Están de verdad las notas del MIDI en el audio? Compara la energía en los armónicos de las notas del
instrumento con la energía en los mismos armónicos corridos medio tono arriba/abajo, en cada stem.
>1 = las notas están ahí; ~1 = no se distinguen."""
import os, sys, json
import numpy as np
from recortes_midi import notas_midi, OBJETIVOS
from limpiar_midi import cargar_estereo, stft, peine, N, HOP, SR

midi, stems_dir, base, carpeta = sys.argv[1:5]
claves = sys.argv[5:]
pistas = notas_midi(midi)
rec = json.load(open(os.path.join(carpeta, "recortes.json"), encoding="utf-8"))["recortes"]
al = json.load(open(os.path.join(carpeta, "alineacion.json"), encoding="utf-8"))
freqs = np.fft.rfftfreq(N, 1 / SR)
stems = ["other", "piano", "guitar", "vocals", "bass"]
for clave in claves:
    pista = OBJETIVOS[clave][0]
    for k, r in enumerate(rec[clave], 1):
        fila = []
        for st in stems:
            x = cargar_estereo(os.path.join(stems_dir, f"{base}_{st}.wav"), r["desde"], r["hasta"]).mean(axis=0)
            P = np.abs(stft(x)) ** 2
            tg = r["desde"] + (np.arange(P.shape[0]) * HOP - N / 2) / SR
            e = {0: 0.0, 1: 0.0, -1: 0.0}
            for i, t in enumerate(tg):
                tm = t + float(np.interp(t, al["centros"], al["desfases"]))
                act = [n for (a, b, n) in pistas[pista] if a <= tm < b]
                for d in e:
                    if act:
                        e[d] += (P[i] * peine([n + d for n in act], freqs, pista)).sum()
            ev = e[0] / max((e[1] + e[-1]) / 2, 1e-12)
            fila.append(f"{st} {ev:4.2f}")
        print(f"{clave} #{k} {r['desde']:6.1f}s: " + " | ".join(fila))
