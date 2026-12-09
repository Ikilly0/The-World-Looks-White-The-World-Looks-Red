"""Pasa las notas del editor web (editor/datos/<pista>.json) a la partitura que usa la app.
Desde 2026-12-08 la caja musical de White se escribe en el editor: este archivo es la fuente
(armar_white_musicbox.py ya no la sobrescribe salvo con --forzar).
Uso: python herramientas/editor_a_partitura.py [pista]      (por defecto: caja -> partituras/white_musicbox.txt)
"""
import json, sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
DESTINO = {"caja": "white_musicbox.txt"}
pista = sys.argv[1] if len(sys.argv) > 1 else "caja"
d = json.loads((RAIZ / "editor" / "datos" / f"{pista}.json").read_text(encoding="utf-8"))
notas = sorted(d["notas"], key=lambda n: (n["t"], -n["n"]))
cab = (f"# {d.get('nombre', pista)} | {len(notas)} notas | escrita en el editor de notas (editor/datos/{pista}.json)"
       f" | tiempo 0 = segundo 0.847 de la grabación | columnas: inicio duración nota velocity grupo\n")
lineas = [f"{n['t']:.3f} {n['d']:.3f} {n['n']} {n['v']} {n.get('g', 0)}" for n in notas]
salida = RAIZ / "partituras" / DESTINO.get(pista, f"{pista}.txt")
salida.write_text(cab + "\n".join(lineas) + "\n", encoding="utf-8", newline="\n")
print(salida.name, len(notas), "notas")
