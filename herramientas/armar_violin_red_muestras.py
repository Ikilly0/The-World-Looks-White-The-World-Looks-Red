"""Muestras del violín de Red (2026-12-09). Medido contra la línea en octavas del stem "other" (0:42-1:24):
- el violín SOLISTA con vibrato de VSCO (SViolinVib, CC0) es el que se sostiene como el original, pero su registro
  agudo suena más bajo que el grave (en las octavas, la nota de arriba quedaba ~7 dB bajo): aquí se sube +7 dB
  desde la nota 74 (en rampa de 69 a 74);
- el SPICCATO de sección (ViolinEnsSpic, CC0) da el ataque de cada nota (va mezclado más bajo, ver lib/violin_red.ck).
Toma referencia/violin_muestras/{violin_solista,violin_seccion_spic} (armar_muestras.py --fuerza 90 --desde 55
--hasta 96 --duracion 5) y escribe muestras/violin_red_solista y muestras/violin_red_spic.
"""
from pathlib import Path
import shutil, numpy as np, soundfile as sf
R = Path(__file__).resolve().parent.parent
def subir(n):  # dB según la nota central de la muestra
    return 0.0 if n <= 69 else (7.0 if n >= 74 else 7.0 * (n - 69) / 5)
for origen, destino, tilt in [("violin_solista", "violin_red_solista", True), ("violin_seccion_spic", "violin_red_spic", False)]:
    o = R / "referencia" / "violin_muestras" / origen; d = R / "muestras" / destino; d.mkdir(parents=True, exist_ok=True)
    datos = []
    for l in open(o / "indice.txt", encoding="utf-8"):
        if l.startswith("#") or not l.strip(): continue
        c, a, b, cents, f = l.split()
        x, sr = sf.read(o / f, dtype="float64")
        if tilt: x = x * 10 ** (subir(int(c)) / 20)
        datos.append((f, x, sr))
    g = min(1.0, 0.99 / max(np.abs(x).max() for f, x, sr in datos))   # una sola ganancia para todas: se conserva la inclinación
    for f, x, sr in datos: sf.write(d / f, x * g, sr, subtype="PCM_16")
    shutil.copy(o / "indice.txt", d / "indice.txt")
    print(destino, len(datos), "muestras, ganancia general", round(20 * np.log10(g), 1), "dB")
