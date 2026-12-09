"""Partitura de la batería de Red "tal cual" (pedido de Álvaro, 2026-12-09: el MIDI de batería está malo; que se toquen
las secciones de la batería original en combos).
Una "nota" por compás (2,667 s) donde la batería original suena (stem de RipX); de a 2 compases por tecla (grupo):
en el modo juego cada bloque dura 2 compases y se toca con 2 teclas (combo). La altura de cada nota solo sirve para
repartir los bloques en carriles: sale de cuánto suena la batería en ese compás (más golpes -> carril más a la derecha).
La toca lib/bateria_original.ck (cada nota abre el trozo de la grabación de ese compás).
Uso: python herramientas/armar_bateria_tramos.py
"""
from pathlib import Path
import numpy as np, soundfile as sf, librosa

RAIZ = Path(__file__).resolve().parent.parent
STEM = RAIZ / "muestras" / "bateria_original" / "bateria_red.wav"   # mono 32 kHz
COMPAS = 60 / 90 * 4; DESFASE = 0.058; SR = 48000; POR_TECLA = 2

x, sr = sf.read(STEM, dtype="float32"); x = x.mean(1)
y = librosa.resample(x, orig_sr=sr, target_sr=11025)
ataques = librosa.onset.onset_detect(y=y, sr=11025, units="time", hop_length=256)
n_comp = int((len(x) / sr - DESFASE) / COMPAS)
compases = []
for k in range(n_comp):
    a = k * COMPAS + DESFASE; b = a + COMPAS
    seg = x[int(a * sr):int(b * sr)]
    db = 20 * np.log10(np.sqrt((seg ** 2).mean()) + 1e-9)
    golpes = int(np.sum((ataques >= a) & (ataques < b)))
    compases.append((k, db, golpes))
umbral = max(d for _, d, _ in compases) - 30
activos = [(k, g) for k, d, g in compases if d > umbral and g > 0]
gs = sorted(g for _, g in activos); cortes = np.percentile(gs, [20, 40, 60, 80])
lineas = []; grupo = 0; anterior = None; en_grupo = 0
for k, g in activos:
    if anterior is None or k != anterior + 1 or en_grupo >= POR_TECLA:
        grupo += 1; en_grupo = 0
    nota = 48 + 2 * int(np.searchsorted(cortes, g))               # 48, 50, 52, 54, 56 según cuántos golpes
    lineas.append(f"{k * COMPAS:.3f} {COMPAS:.3f} {nota} 100 {grupo}")
    anterior = k; en_grupo += 1
cab = (f"# Batería de Red tal cual (la grabación original, stem de RipX) | {len(lineas)} compases con batería de {n_comp} | "
       f"de a {POR_TECLA} compases por tecla | la altura solo reparte los carriles | columnas: inicio duración nota velocity grupo\n")
(RAIZ / "partituras" / "red_bateria_tramos.txt").write_text(cab + "\n".join(lineas) + "\n", encoding="utf-8", newline="\n")
print(cab.strip(), "|", grupo, "presiones")
