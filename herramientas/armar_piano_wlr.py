"""Partitura del piano de Red (partituras/red_piano.txt) desde "THE WORLD LOOKS RED.mid", pista "Grand Piano"
(el piano que eligió Álvaro de oído el 2026-12-09). Tiempo de la partitura = ese MIDI - 0,5 s. Fuerza 100 (pareja).

Sin el ARPEGIO RÁPIDO de 0:20,8-0:42,2 y 3:11,5-3:32,8 (192 notas cada uno, de 0,11 s): Álvaro dijo el 2026-12-09
que ese arpegio lo hace el órgano, no el piano. Medido en los stems de RipX: en ese tramo el stem de piano está casi
mudo (-58 dB) y las notas del arpegio atacan en "other" y "guitar". El órgano las toma de aquí (armar_organo.py
importa notas_arpegio_rapido()).
Uso (python de herramientas-audio/.venv-separar): python herramientas/armar_piano_wlr.py
"""
from pathlib import Path
from recortes_midi import notas_midi

MIDI = r"C:/Users/IKILL/Downloads/THE WORLD LOOKS RED.mid"
DESFASE = 0.5
FUERZA = 100
TRAMOS_ARPEGIO_RAPIDO = [(20.8, 42.2), (191.4, 212.9)]   # tiempo de partitura
SALIDA = Path(__file__).resolve().parent.parent / "partituras" / "red_piano.txt"


def notas_piano():
    vistas, out = set(), []
    for a, b, n, v in notas_midi(MIDI, con_fuerza=True)["Grand Piano"]:
        t = round(a - DESFASE, 3)
        if t < -0.01 or (t, n) in vistas: continue
        vistas.add((t, n)); out.append((max(0.0, t), round(b - a, 3), n, FUERZA))
    return sorted(out)


def es_arpegio(t, d):
    return d <= 0.15 and any(x0 <= t < x1 for x0, x1 in TRAMOS_ARPEGIO_RAPIDO)


def notas_arpegio_rapido():
    return [x for x in notas_piano() if es_arpegio(x[0], x[1])]


if __name__ == "__main__":
    todas = notas_piano()
    notas = [x for x in todas if not es_arpegio(x[0], x[1])]
    with open(SALIDA, "w", encoding="utf-8", newline="\n") as f:
        f.write(f'# Piano de Red | "THE WORLD LOOKS RED.mid", pista "Grand Piano" (elegido por Álvaro de oído, 2026-12-09) | '
                f"tiempo = ese MIDI - 0,5 s | sin el arpegio rápido de 0:20-0:42 y 3:11-3:33 (lo toca el órgano) | "
                f"armar_piano_wlr.py | el piano anterior (MIDI principal + arpa) quedó en red_piano_principal_anterior.txt\n")
        for a, d, n, v in notas:
            f.write(f"{a:.3f} {d:.3f} {n} {v}\n")
    print(f"{len(notas)} notas de piano ({len(todas) - len(notas)} del arpegio rápido pasan al órgano)")
