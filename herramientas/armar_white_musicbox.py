"""Arma partituras/white_musicbox.txt (caja musical de The World Looks White) y referencia/fondo_white.wav.

Las notas son las que escribió Álvaro en FL Studio (piano roll, 66 BPM, 32 negras desde el compás 2),
leídas del piano roll porque la versión de prueba de FL no exporta MIDI. La frase suena 2 veces seguidas
(compases 1-16) y después hay una pausa de 8 compases.

Compases 25-32 (pedido de Álvaro, 2026-12-03): la misma frase una octava más arriba y en corcheas, 2 veces,
copiada de Downloads/The World Looks White.mid (ahí la nota 13 es Sol). En la grabación empieza justo 96 negras
después de la primera nota. Se toca de a 4 notas por tecla: la 5.ª columna de la partitura es el grupo.

Tiempo 0 = cuando empieza a sonar la grabación de Álvaro (Videos/2026-11-26 17-23-54.mkv, segundo 0,847).
En la grabación la primera nota (Re#5 en nombres de FL = MIDI 63) cae en el segundo 11,115: así la alineó
Álvaro en FL (clip de la grabación desde su segundo 3,10 puesto en el compás 1; en el render de FL de la caja
sola, referencia/white/musicbox_FL_render.wav, la primera nota suena en el segundo 8,060; y la correlación de
ataques entre ese render y la grabación da 0,045 s de diferencia -> 3,10 + 8,060 - 0,045).
Uso: python armar_white_musicbox.py
"""
import subprocess
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
FF = r"G:\RipXdaw\ffmpeg.exe"
GRABACION = RAIZ / "referencia" / "white" / "White grabacion.wav"
ORIGEN = 0.847                    # s de la grabación donde empieza a sonar
PRIMERA = 3.10 + 8.060 - 0.045   # s de la grabación donde cae el primer Re#5
BPM = 66
VECES = 2
VELOCITY = 100

NOMBRES = "C C# D D# E F F# G G# A A# B".split()
def midi(n):
    # nombres como los muestra FL Studio: allí el Do central (MIDI 60) se llama C5
    return NOMBRES.index(n[:-1]) + 12 * int(n[-1])

# una negra por tiempo (nombres de FL); "G5+G4" = dos notas juntas.
# El "piecito" (la misma nota una octava abajo) va en la 1.ª nota de cada bloque de 2 compases: la 25 (G5+G4)
# ya lo traía; Álvaro pidió el mismo en la 1, la 9 y la 17 (2026-12-08). La nota 13 sigue en D5, sin piecito.
FRASE = ("D#5+D#4 C5 G5 G#5 G5 C5 G5 G#5 D5+D4 B4 G5 G#5 D5 B4 G5 G#5 "
         "F5+F4 D5 G#5 A#5 G#5 D5 G#5 A#5 G5+G4 C5 A#5 C6 A#5 C5 A#5 C6").split()
assert len(FRASE) == 32
# compases 25-32: la frase una octava arriba, en corcheas (copiada del MIDI de White)
RAPIDA = ("D#6 C6 G6 G#6 G6 C6 G6 G#6 D6 B5 G6 G#6 G6 B5 G6 G#6 "
          "F6 D6 G#6 A#6 G#6 D6 G#6 A#6 G6 C6 A#6 C7 A#6 C6 A#6 C7").split()
assert len(RAPIDA) == 32
RAPIDA_DESDE = 96          # negras desde la primera nota (= compás 25)
RAPIDA_POR_TECLA = 4       # notas por tecla en el modo juego

# Rachas de golpecitos de 1:08-1:35 (pedido de Álvaro, 2026-12-08: "como alguien que toca con una varita,
# golpecitos suaves, después más fuertes y después suaves otra vez"). Sacadas de la grabación, no del MIDI:
# 4 rachas de 10 golpes en la misma nota (Re#6, Re6, Fa6, Re#6 en nombres de FL; el MIDI de White trae las
# mismas notas en los compases 17-24, pero de a 6 y cuadradas). Para cada golpe: el pico de energía en la banda
# de la nota (fundamental, +-70 cents) en "White completa (tiempo de la app).wav", y su nivel en dB.
# Golpes marcados con * quedan tapados por el fondo: tiempo por la rejilla de sus vecinos (0,455 s) y nivel
# copiado de la 1.ª racha (la 4.ª es igual a la 1.ª donde se alcanza a medir).
# Calibración (render de ChucK con todo en velocity 100, pruebas/prueba_caja_rachas.ck): el pico cae 0,032 s
# después del inicio de la nota, y una nota de velocity 100 mide en la grabación ~34,5 dB (Re#6, Re6) / 37 dB (Fa6).
RACHAS = [
    ("D#6", [(68.479, 10.3), (68.935, 11.8), (69.387, 23.0), (69.846, 23.9), (70.296, 30.4),
             (70.754, 31.4), (71.213, 26.5), (71.660, 24.6), (72.130, 16.2), (72.571, 12.0)]),
    ("D6",  [(75.760, 9.5), (76.215, 12.7), (76.668, 22.1), (77.121, 23.4), (77.571, 29.4),
             (78.027, 30.3), (78.500, 23.5), (78.932, 21.7), (79.380, 17.0), (79.826, 12.2)]),   # 9.º: *
    ("F6",  [(83.117, 16.3), (83.557, 17.6), (84.000, 27.2), (84.406, 29.3), (84.862, 34.3),
             (85.309, 35.8), (85.753, 30.9), (86.223, 29.6), (86.670, 25.0), (87.117, 21.7)]),   # 9.º: *
    ("D#6", [(90.297, 10.3), (90.752, 11.8), (91.207, 23.5), (91.665, 26.3), (92.115, 30.2),
             (92.574, 32.2), (93.018, 27.1), (93.479, 25.0), (93.934, 16.2), (94.389, 12.0)]),   # 1.º, 2.º, 9.º, 10.º: *
]
RACHA_PICO = 0.032                                   # s entre el inicio de la nota y su pico medido
RACHA_REF_DB = {"D#6": 34.5, "D6": 34.5, "F6": 37.0}  # nivel en la grabación de una nota de velocity 100
RACHA_DUR = 0.40                                     # algo menos que una corchea (0,455 s): si el golpe anterior de la misma nota se suelta
                                                     # en el mismo instante en que entra el siguiente, a veces lo apagaba
RACHA_POR_TECLA = 2                                  # golpes por tecla en el modo juego (5 por racha)
negra = 60 / BPM
t0 = PRIMERA - ORIGEN
lineas = []
for v in range(VECES):
    for k, tiempo in enumerate(FRASE):
        t = t0 + (v * len(FRASE) + k) * negra
        dur = negra * (1.4 if k == 0 else 1.0)
        for n in tiempo.split("+"):
            lineas.append(f"{t:.3f} {dur:.3f} {midi(n)} {VELOCITY} 0")
grupo_racha = 101                                     # números de grupo distintos de los de la caja rápida
for nombre, golpes in RACHAS:
    for k, (pico, nivel) in enumerate(golpes):
        vel = max(1, round(100 * 10 ** ((nivel - RACHA_REF_DB[nombre]) / 20)))
        lineas.append(f"{pico - RACHA_PICO:.3f} {RACHA_DUR:.3f} {midi(nombre)} {vel} {grupo_racha + k // RACHA_POR_TECLA}")
    grupo_racha += (len(golpes) + RACHA_POR_TECLA - 1) // RACHA_POR_TECLA
for v in range(VECES):
    for k, n in enumerate(RAPIDA):
        j = v * len(RAPIDA) + k
        t = t0 + (RAPIDA_DESDE + j / 2) * negra
        lineas.append(f"{t:.3f} {negra / 2:.3f} {midi(n)} {VELOCITY} {j // RAPIDA_POR_TECLA + 1}")
lineas.sort(key=lambda l: float(l.split()[0]))
cab = (f"# Caja musical de White | {len(lineas)} notas | {BPM} BPM | frase de 32 negras x{VECES} (Álvaro, FL)"
       f" + rachas de golpecitos 1:08-1:35 (grabación, de a {RACHA_POR_TECLA} por tecla)"
       f" + compases 25-32 en corcheas x{VECES} (MIDI de White, de a {RAPIDA_POR_TECLA} por tecla)"
       f" | tiempo 0 = segundo {ORIGEN} de la grabación; primera nota en {t0:.3f} s"
       f" | columnas: inicio duración nota velocity grupo\n")
# Desde 2026-12-08 la caja se escribe en el editor de notas (editor/datos/caja.json -> herramientas/editor_a_partitura.py).
# Este script ya no pisa la partitura (perdería lo que Álvaro escribió ahí: p. ej. las terceras de las notas 1, 9 y 17)
# salvo con --forzar.
import sys
if "--forzar" in sys.argv:
    (RAIZ / "partituras" / "white_musicbox.txt").write_text(cab + "\n".join(lineas) + "\n", encoding="utf-8", newline="\n")
    print(cab.strip())
else:
    print("No se escribió partituras/white_musicbox.txt: la caja ahora sale del editor (editor_a_partitura.py). Usa --forzar para rehacerla desde aquí.")

fondo = RAIZ / "referencia" / "fondo_white.wav"
if not fondo.exists():
    subprocess.run([FF, "-v", "error", "-y", "-ss", str(ORIGEN), "-i", str(GRABACION), "-ar", "44100", "-c:a", "pcm_s16le", str(fondo)], check=True)
    print("fondo:", fondo)
