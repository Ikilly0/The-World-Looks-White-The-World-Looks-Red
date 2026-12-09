"""Exporta las notas de una pista del MIDI a un .txt simple que la app de ChucK lee para las notas que caen.

Formato del .txt (una nota por línea):  inicio_seg  duracion_seg  nota_midi  velocity(1-127)
Los tiempos quedan relativos a `--desde` (segundo del MIDI donde empieza el tema).

Uso: python exportar_partitura.py MIDI "Nombre pista" SALIDA.txt [--desde 160.5]
"""
import sys
from recortes_midi import notas_midi

args = sys.argv[1:]
desde = 0.0
if "--desde" in args:
    i = args.index("--desde")
    desde = float(args[i + 1])
    del args[i:i + 2]
midi, pista, salida = args
# las notas que empiezan antes de --desde pero siguen sonando en ese segundo también van, desde 0
# (2026-12-08: el primer acorde de la guitarra de Red empieza 0,5 s antes y se perdía)
notas = [(max(0.0, a - desde), b - max(a, desde), n, v) for (a, b, n, v) in notas_midi(midi, con_fuerza=True)[pista]
         if a >= desde - 0.01 or b > desde + 0.05]
# el MIDI a veces repite la misma nota dos veces en el mismo instante: se deja una
vistas, unicas = set(), []
for nota in notas:
    clave = (round(nota[0], 3), nota[2])
    if clave not in vistas:
        vistas.add(clave)
        unicas.append(nota)
notas = unicas
with open(salida, "w", encoding="utf-8") as f:
    f.write(f"# {pista} | {len(notas)} notas | tiempos desde el segundo {desde} del MIDI\n")
    for a, d, n, v in notas:
        f.write(f"{a:.3f} {d:.3f} {n} {v}\n")
distintas = sorted({n for _, _, n, _ in notas})
print(f"{len(notas)} notas, {len(distintas)} alturas distintas: {distintas}")
