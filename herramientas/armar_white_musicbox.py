"""Arma partituras/white_musicbox.txt (caja musical de The World Looks White) y referencia/fondo_white.wav.

Las notas son las que escribió Álvaro en FL Studio (piano roll, 66 BPM, 32 negras desde el compás 2),
leídas del piano roll porque la versión de prueba de FL no exporta MIDI. La frase suena 2 veces seguidas
y después viene una pausa (por ahora no hay más notas).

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

# una negra por tiempo (nombres de FL); "G5+G4" = dos notas juntas
FRASE = ("D#5 C5 G5 G#5 G5 C5 G5 G#5 D5 B4 G5 G#5 D5 B4 G5 G#5 "
         "F5 D5 G#5 A#5 G#5 D5 G#5 A#5 G5+G4 C5 A#5 C6 A#5 C5 A#5 C6").split()
assert len(FRASE) == 32
negra = 60 / BPM
t0 = PRIMERA - ORIGEN
lineas = []
for v in range(VECES):
    for k, tiempo in enumerate(FRASE):
        t = t0 + (v * len(FRASE) + k) * negra
        dur = negra * (1.4 if k == 0 else 1.0)
        for n in tiempo.split("+"):
            lineas.append(f"{t:.3f} {dur:.3f} {midi(n)} {VELOCITY}")
cab = (f"# Caja musical de White (Álvaro, FL piano roll) | {len(lineas)} notas | {BPM} BPM | frase de 32 negras x{VECES}"
       f" | tiempo 0 = segundo {ORIGEN} de la grabación; primera nota en {t0:.3f} s\n")
(RAIZ / "partituras" / "white_musicbox.txt").write_text(cab + "\n".join(lineas) + "\n", encoding="utf-8", newline="\n")
print(cab.strip())

fondo = RAIZ / "referencia" / "fondo_white.wav"
subprocess.run([FF, "-v", "error", "-y", "-ss", str(ORIGEN), "-i", str(GRABACION), "-ar", "44100", "-c:a", "pcm_s16le", str(fondo)], check=True)
print("fondo:", fondo)
