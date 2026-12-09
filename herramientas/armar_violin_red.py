"""Arma la partitura del violín de The World Looks Red (partituras/red_violin.txt).

  1. Pista "Violin" del MIDI principal, tal cual (desde el segundo 160,5).
  2. En 0:42-1:24 y 3:33-4:15 (compases 17-32 y 81-96) se cambia por el "jueguito" en octavas
     de la pista "Violin" del MIDI de Heaven Pierce Her: es la versión que Álvaro eligió en FL
     (2026-11-26) y que hasta el 2026-12-09 tocaba el órgano. Ese día, escuchando 3:33, dijo que
     esa línea es el VIOLÍN y que el órgano hace el arpegio (ver armar_organo.py).
     Se unen las notas cortas re-atacadas al tiro con la misma nota larga (el "tropiezo" del Fa
     de 0:49,5 / 1:11,3 y sus repeticiones), igual que se hacía en el órgano.

Uso: python armar_violin_red.py   (necesita mido: python de herramientas-audio/.venv-separar)
"""
from pathlib import Path
from recortes_midi import notas_midi

MIDI = r"C:/Users/IKILL/Desktop/UC/Orquestra de laptops/keyboard-instruments/songs/The World Looks White - The World Looks Red.mid"
DESDE = 160.5
OTRO_MIDI = r"C:/Users/IKILL/Downloads/Heaven Pierce Her - The World Looks Red.mid"
DESFASE_OTRO = 0.5                      # ese MIDI va 0,5 s adelantado a la canción
COMPASES_JUEGUITO = [(17, 33), (81, 97)]
FUERZA_JUEGUITO = 58
SALIDA = Path(__file__).resolve().parent.parent / "partituras" / "red_violin.txt"

segundo_compas = lambda c: (c - 1) * 4 * 60 / 90
tramos = [(segundo_compas(c0) - DESFASE_OTRO - 0.5, segundo_compas(c1) - DESFASE_OTRO - 0.3) for c0, c1 in COMPASES_JUEGUITO]

notas = []
vistas = set()
for a, b, n, v in notas_midi(MIDI, con_fuerza=True)["Violin"]:
    if a < DESDE - 0.01: continue
    t = a - DESDE
    if any(x0 <= t < x1 for x0, x1 in tramos): continue
    if (round(t, 3), n) in vistas: continue
    vistas.add((round(t, 3), n)); notas.append((t, b - a, n, v))
base = len(notas)

for a, b, n, v in notas_midi(OTRO_MIDI, con_fuerza=True)["Violin"]:
    if not any(segundo_compas(c0) - 0.01 <= a < segundo_compas(c1) - 0.01 for c0, c1 in COMPASES_JUEGUITO): continue
    t = a - DESFASE_OTRO
    if ("j", round(t, 3), n) in vistas: continue
    vistas.add(("j", round(t, 3), n)); notas.append((t, b - a, n, FUERZA_JUEGUITO))
notas.sort()

unidas = 0
for i in range(len(notas)):
    if notas[i] is None: continue
    a, d, n, v = notas[i]
    if d > (0.7 if any(x0 <= a < x1 for x0, x1 in tramos) else 0.25): continue
    for j in range(len(notas)):
        if j == i or notas[j] is None: continue
        a2, d2, n2, v2 = notas[j]
        if n2 == n and abs(a2 - (a + d)) < 0.02 and d2 >= 0.5:
            notas[i] = (a, round(a2 + d2 - a, 3), n, v); notas[j] = None; unidas += 1; break
notas = sorted(x for x in notas if x is not None)

with open(SALIDA, "w", encoding="utf-8", newline="\n") as f:
    f.write(f"# Violin | {len(notas)} notas | tiempos desde el segundo {DESDE} del MIDI (armar_violin_red.py: con el jueguito de HPH)\n")
    for a, d, n, v in notas:
        f.write(f"{a:.3f} {d:.3f} {n} {v}\n")
print(f"{len(notas)} notas: {base} del violín principal fuera de los tramos, {len(notas) - base + unidas} del jueguito, {unidas} unidas")
