"""Partitura de la guitarra de Red (partituras/red_guitarra.txt), pista "Distortion Guitar" del MIDI principal.

Igual que exportar_partitura.py --desde 160.5 (incluye el primer acorde, que empieza 0,5 s antes), más:
  * TRÉMOLOS -> NOTA CONSTANTE (2026-12-09, Álvaro: "en 1:26 la guitarra tirita... esas notas que hace como un millón
    de veces, que simplemente sea una nota constante, y que la batería tome protagonismo"). Cada racha de la misma
    nota/acorde repetida (golpes cortos, <= 0,3 s, cada <= 0,2 s, 4 o más) pasa a ser una sola nota que dura toda la
    racha. Están en 1:25-1:46, 2:29-2:50, 4:15-4:37 y 6:02-6:23 (52 rachas; cada una dura a lo más 2,6 s, menos que
    las muestras de 3,2 s de la guitarra 5150).
Uso (python de herramientas-audio/.venv-separar): python herramientas/armar_guitarra_red.py
"""
from itertools import groupby
from pathlib import Path
from recortes_midi import notas_midi

MIDI = r"C:/Users/IKILL/Desktop/UC/Orquestra de laptops/keyboard-instruments/songs/The World Looks White - The World Looks Red.mid"
PISTA = "Distortion Guitar"
DESDE = 160.5
SALIDA = Path(__file__).resolve().parent.parent / "partituras" / "red_guitarra.txt"
GOLPE_MAX = 0.3      # s: golpe corto
SEPARACION_MAX = 0.2 # s entre golpes
MIN_GOLPES = 4
# Notas corregidas (tiempo de partitura desde, hasta, nota del MIDI, nota correcta):
#  1:41 y 4:31 (2026-12-09, Álvaro: "en 1:41 hay una nota mal puesta"): sobre el acorde Fa+La#+Re el MIDI repite un Sol
#  (MIDI 43); en el stem de guitarra suena Fa una octava arriba del bajo (MIDI 53, el más fuerte: Sol queda 10-12 dB
#  abajo), igual que en los otros compases (la nota repetida = el bajo + 12).
CORRECCIONES = [(100.8, 103.45, 43, 53), (271.45, 274.1, 43, 53)]   # todo el compás del trémolo

notas = [(max(0.0, a - DESDE), b - max(a, DESDE), n, v) for (a, b, n, v) in notas_midi(MIDI, con_fuerza=True)[PISTA]
         if a >= DESDE - 0.01 or b > DESDE + 0.05]
# el MIDI a veces repite la misma nota dos veces en el mismo instante: se deja la primera (como exportar_partitura.py)
vistas, unicas = set(), []
for x in notas:
    if (round(x[0], 3), x[2]) not in vistas: vistas.add((round(x[0], 3), x[2])); unicas.append(x)
notas = sorted(unicas)
notas = [(t, d, next((m for x0, x1, n0, m in CORRECCIONES if x0 <= t < x1 and n == n0), n), v) for t, d, n, v in notas]
# golpes = notas que empiezan juntas
golpes = []
for t, g in groupby(notas, key=lambda z: round(z[0], 3)):
    g = list(g)
    golpes.append({"t": g[0][0], "d": max(x[1] for x in g), "alturas": tuple(sorted(x[2] for x in g)), "notas": g})

salida = []; rachas = 0; i = 0
while i < len(golpes):
    j = i
    while (j + 1 < len(golpes) and golpes[j + 1]["alturas"] == golpes[i]["alturas"] and golpes[j]["d"] <= GOLPE_MAX
           and golpes[j + 1]["d"] <= GOLPE_MAX and golpes[j + 1]["t"] - golpes[j]["t"] <= SEPARACION_MAX):
        j += 1
    if j - i + 1 >= MIN_GOLPES:
        t0 = golpes[i]["t"]; fin = golpes[j]["t"] + golpes[j]["d"]
        for (_, _, n, v) in golpes[i]["notas"]:
            salida.append((t0, fin - t0, n, max(x[3] for x in golpes[i]["notas"])))
        rachas += 1
    else:
        for k in range(i, j + 1): salida.extend(golpes[k]["notas"])
    i = j + 1

salida.sort()
with open(SALIDA, "w", encoding="utf-8", newline="\n") as f:
    f.write(f"# {PISTA} | {len(salida)} notas | tiempos desde el segundo {DESDE} del MIDI | armar_guitarra_red.py: "
            f"{rachas} trémolos cambiados por una nota constante\n")
    for a, d, n, v in salida:
        f.write(f"{a:.3f} {d:.3f} {n} {v}\n")
print(f"{len(notas)} notas del MIDI -> {len(salida)} ({rachas} trémolos cambiados por una nota constante)")
