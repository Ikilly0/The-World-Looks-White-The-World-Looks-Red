"""Arma la partitura del piano de la app (partituras/red_piano.txt).

1. Pista "Grand Piano" del MIDI principal (es la que calza con la grabación: el piano
   suena en los compases 1-8, 17-32, 81-96 ... y calla en 9-16 y 73-80).
2. Más el arpa ("Concert Harp") del MIDI "THE WORLD LOOKS RED.mid" en los compases 1-16:
   es la "campana" del tiempo 3 que Álvaro escuchó junto al piano (trae el Mib del acorde).
   La toca el mismo piano. Ese MIDI va a 90 BPM y su tiempo = canción + 0,5 s.

Uso: python armar_piano_partitura.py
"""
from pathlib import Path
from recortes_midi import notas_midi

MIDI = r"C:/Users/IKILL/Desktop/UC/Orquestra de laptops/keyboard-instruments/songs/The World Looks White - The World Looks Red.mid"
DESDE = 160.5
MIDI_ARPA = r"C:/Users/IKILL/Downloads/THE WORLD LOOKS RED.mid"
DESFASE_ARPA = 0.5
COMPASES_ARPA = (1, 17)          # [desde, hasta)
FUERZA_ARPA = 48                 # como el piano del MIDI principal (velocity ~44)
import sys
# 2026-12-09: Álvaro eligió el piano de "THE WORLD LOOKS RED.mid" (red_piano.txt ya no sale de aquí).
# Este script arma el piano anterior (MIDI principal + arpa) en red_piano_principal_anterior.txt; con --forzar pisa red_piano.txt.
SALIDA = Path(__file__).resolve().parent.parent / "partituras" / ("red_piano.txt" if "--forzar" in sys.argv else "red_piano_principal_anterior.txt")

notas, vistas = [], set()
for a, b, n, v in notas_midi(MIDI, con_fuerza=True)["Grand Piano"]:
    if a < DESDE - 0.01:
        continue
    clave = (round(a - DESDE, 3), n)
    if clave in vistas:
        continue
    vistas.add(clave)
    notas.append((a - DESDE, b - a, n, v))
n_piano = len(notas)

segundo_compas = lambda c: (c - 1) * 4 * 60 / 90
for a, b, n, v in notas_midi(MIDI_ARPA, con_fuerza=True)["Concert Harp"]:
    if not segundo_compas(COMPASES_ARPA[0]) - 0.01 <= a < segundo_compas(COMPASES_ARPA[1]) - 0.01:
        continue
    t = a - DESFASE_ARPA
    clave = (round(t, 3), n)
    if clave in vistas:
        continue
    vistas.add(clave)
    notas.append((t, b - a, n, FUERZA_ARPA))

notas.sort()
with open(SALIDA, "w", encoding="utf-8", newline="\n") as f:
    f.write(f"# Piano (herramientas/armar_piano_partitura.py) | {len(notas)} notas | tiempos desde el segundo {DESDE} del MIDI\n")
    for a, d, n, v in notas:
        f.write(f"{a:.3f} {d:.3f} {n} {v}\n")
print(f"{len(notas)} notas: {n_piano} del Grand Piano + {len(notas) - n_piano} del arpa (compases 1-16)")
