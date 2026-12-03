"""Arma la partitura del violín de White (cuerdas en trémolo) a partir del pattern que Álvaro hace en FL.

Álvaro escribe una nota larga en FL y le dibuja encima el volumen ("Channel volume") y el pitch (para bajar
a la nota de abajo sin cortar la nota). FL trial no exporta MIDI, así que los datos se leen de su pantalla
y se escriben abajo, en tiempos del proyecto de FL.

Tiempos: en FL la grabación "White grabacion (desde la primera nota).wav" está en el compás 1 (= segundo 3,1 de
la grabación). La app cuenta desde el segundo 0,847 de la grabación (referencia/fondo_white.wav).
Por eso: tiempo de la app = segundo en FL + 2,253.

Escribe:
  partituras/white_violin.txt         inicio_seg duracion_seg nota_midi velocity
  partituras/white_violin_curvas.txt  vol tiempo valor   /   pitch tiempo semitonos
Uso: python armar_white_violin.py
"""
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
BPM_FL = 130                      # tempo del proyecto de FL de Álvaro (2026-12-01)
COMPAS = 4 * 60 / BPM_FL
DESFASE_APP = 3.1 - 0.847         # segundo de FL -> segundo de la app

NOMBRES = "C C# D D# E F F# G G# A A# B".split()
def midi(n):
    # nombres como los muestra FL Studio: allí el Do central (MIDI 60) se llama C5
    return NOMBRES.index(n[:-1]) + 12 * int(n[-1])

# Cada nota: inicio en FL (compás, puede tener decimales), largo (compases), nombre en FL,
# curva de volumen [(compases desde el inicio de la nota, valor 0-1)] y
# curva de pitch [(compases desde el inicio de la nota, semitonos)].
NOTAS = [
    {   # 1.ª nota, leída de la pantalla de FL (2026-12-01).
        # En el piano roll: empieza en 5 + 1,5 tiempos (5,375) y dura 9,875 compases (todo en 1/16 exactos).
        # En el Playlist la línea de la nota empieza en el compás ~20,6 (±0,15) = segundo ~36,2 de la grabación.
        # Coincide con el violín real medido (máximo 41,8-45,4 s, se apaga hacia 49-51 s).
        "inicio": 20.6,
        "largo": 9.875,
        "nota": "G#5",
        # "Channel volume" dibujado por Álvaro, normalizado a 1 en la meseta (la meseta está al ~55 % del carril)
        "vol": [(0.0, 0.0), (0.15, 0.0), (0.56, 0.11), (1.06, 0.44), (1.56, 0.71), (2.06, 0.88), (2.57, 0.97),
                (3.07, 1.0), (5.09, 1.0), (5.6, 0.85), (6.35, 0.5), (7.1, 0.17), (7.6, 0.0)],
        "pitch": [],              # el pitch lo toca Álvaro en vivo con el mouse/trackpad (2026-12-03)
        "rango": -1,              # cuánto puede bajar al arrastrar: G#5 -> G5
    },
    {   # 2.ª nota (dictada por Álvaro, 2026-12-03): La#5 que con el pitch baja a Sol5.
        # Dónde (lo dijo antes, en compases de 66 BPM con la grabación en el compás 1): vuelve suave del 16 al 17
        # y desde el 17 se desvanece hasta el 19. Empieza en el 15,75 (66 BPM) = segundo 53,64 = compás 30,05 a 130 BPM.
        # Volumen: el del violín real medido en la grabación (compases 16-18,5 a 66 BPM: -11, -4,6, -2,9, -10,7,
        # -12,8, -25 dB), llevado a 0-1 con el máximo en el compás 17.
        "inicio": 30.05,
        "largo": 6.40,
        "nota": "A#5",
        "vol": [(0.0, 0.0), (0.49, 0.35), (1.48, 0.8), (2.46, 1.0), (3.45, 0.45), (4.43, 0.33), (5.42, 0.1),
                (6.40, 0.0)],
        "pitch": [],
        "rango": -3,              # La#5 -> Sol5
    },
]

faltan = [i + 1 for i, n in enumerate(NOTAS) if n["inicio"] is None]
if faltan:
    raise SystemExit(f"Falta confirmar en qué compás empieza la nota {faltan} (ver NOTAS en este archivo).")

lineas, curvas = [], []
for n in NOTAS:
    t0 = (n["inicio"] - 1) * COMPAS + DESFASE_APP
    # la nota termina cuando su volumen llega a 0: el volumen es uno solo para todo el violín,
    # y si la nota siguiera sonando (en silencio) se oiría cuando sube la curva de la nota siguiente
    largo = min(n["largo"], n["vol"][-1][0]) if n["vol"] else n["largo"]
    lineas.append(f"{t0:.3f} {largo * COMPAS:.3f} {midi(n['nota'])} 100")
    for c, v in n["vol"]:
        curvas.append(("vol", t0 + c * COMPAS, v))
    for c, s in n["pitch"]:
        curvas.append(("pitch", t0 + c * COMPAS, s))
curvas.sort(key=lambda x: (x[0], x[1]))
# rango del pitch en vivo para cada nota: "rango nota_midi semitonos"
rangos = sorted({(midi(n["nota"]), n.get("rango", -1)) for n in NOTAS})
curvas += [("rango", float(m), r) for m, r in rangos]
cab = f"# Violín de White (cuerdas en trémolo), notas de Álvaro en FL ({BPM_FL} BPM) | tiempo = segundo de la app\n"
(RAIZ / "partituras" / "white_violin.txt").write_text(cab + "\n".join(lineas) + "\n", encoding="utf-8", newline="\n")
(RAIZ / "partituras" / "white_violin_curvas.txt").write_text(
    "# Curvas del violín de White: vol tiempo valor | pitch tiempo semitonos (tiempo = segundo de la app)\n"
    "# rango nota_midi semitonos = cuánto puede bajar esa nota al arrastrar el mouse/trackpad\n"
    + "\n".join(f"{k} {t:.0f} {v:.0f}" if k == "rango" else f"{k} {t:.3f} {v:.3f}" for k, t, v in curvas)
    + "\n", encoding="utf-8", newline="\n")
print(f"{len(lineas)} notas y {len(curvas)} puntos de curva -> partituras/white_violin.txt y white_violin_curvas.txt")
