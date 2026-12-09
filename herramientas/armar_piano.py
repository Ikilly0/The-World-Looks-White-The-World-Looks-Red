"""Prepara las muestras del piano de la app (muestras/piano/) desde el Steinway B de VCSL (micrófono cercano) (licencia CC0).

Toma una sola capa de fuerza (la que cubre velocity 80), las notas entre La1 y Mib7, recorta
cada muestra a DURACION segundos con un final suave, la deja en estéreo 44,1 kHz / 16 bit y aplica
el volumen que indica el .sfz (después todo se normaliza junto, así las notas quedan parejas).
Escribe muestras/piano/indice.txt:  nota_centro  nota_desde  nota_hasta  afinacion_cents  archivo

Uso: python armar_piano.py
"""
import re, subprocess, wave
from pathlib import Path
import numpy as np

SFZ = Path(r"C:/Users/IKILL/Downloads/Samples/VCSL-1.2.2-RC/Chordophones/Zithers/Grand Piano, Steinway B.sfz")
SALIDA = Path(__file__).resolve().parent.parent / "muestras" / "piano"
FF = r"G:\RipXdaw\ffmpeg.exe"
FUERZA = 80              # capa elegida: fuerza media (cálida, como el KEY Grand Piano de referencia)
DESDE, HASTA = 33, 99    # notas centrales que se guardan
DURACION = 4.0           # segundos por muestra
FINAL = 0.8              # segundos de desvanecido al final
SR = 44100

texto = SFZ.read_text(encoding="utf-8", errors="ignore")
grupo = texto.split("<group>")[1]                       # el primer grupo: sonidos sostenidos (ataque)
regiones = []
for r in grupo.split("<region>")[1:]:
    d = dict(re.findall(r"(\w+)=([^\n]+)", r))
    if int(d["lovel"]) <= FUERZA <= int(d["hivel"]):
        regiones.append(d)
regiones = [d for d in regiones if DESDE <= int(d["pitch_keycenter"]) <= HASTA]
regiones.sort(key=lambda d: int(d["pitch_keycenter"]))

SALIDA.mkdir(parents=True, exist_ok=True)
for viejo in SALIDA.glob("*.wav"):
    viejo.unlink()

datos = []
for d in regiones:
    ruta = SFZ.parent / d["sample"].strip()
    raw = subprocess.run([FF, "-v", "error", "-i", str(ruta), "-ac", "2", "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    x = np.frombuffer(raw, dtype=np.float32).reshape(-1, 2).copy()
    x = x[int(d.get("offset", 0)):]                       # el .sfz salta el comienzo de algunas muestras
    x = x[:int(DURACION * SR)]
    n = int(FINAL * SR)
    x[-n:] *= (np.linspace(1, 0, n) ** 2)[:, None]
    x *= 10 ** (float(d.get("volume", 0)) / 20)
    datos.append((d, x))

pico = max(np.abs(x).max() for _, x in datos)
# Afinación medida en cada muestra (2026-12-08, Álvaro notó notas desafinadas): de C4 hacia arriba, el promedio de los
# centroides de los armónicos 1 y 2 (cada nota son 3 cuerdas apenas desafinadas: el pico más alto engaña); en los graves, los armónicos 2 y 3 (la fundamental del piano grave casi no se oye). Se corrigen
# las que se desvían 3 cents o más; sobre C7 no se toca (el estirado de los agudos es normal en un piano).
AFINACION = {}   # 2026-12-09: Álvaro sintió el arpegio peor con la afinación nota por nota ({34: 11, 36: 3, 38: 5, 40: 5, 46: 4, 52: 4, 54: 4, 56: 4, 58: 5, 62: 3}); se volvió a 0
lineas = []
for d, x in datos:
    kc = int(d["pitch_keycenter"])
    nombre = f"piano_{kc}.wav"
    y = np.clip(x / pico * 0.9, -1, 1)
    with wave.open(str(SALIDA / nombre), "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((y * 32767).astype(np.int16).tobytes())
    lineas.append(f"{kc} {d['lokey']} {d['hikey']} {float(d.get('tune', 0)) + AFINACION.get(kc, 0):g} {nombre}")

(SALIDA / "indice.txt").write_text(
    "# Piano Steinway B (VCSL, licencia CC0) | nota_centro desde hasta afinacion_cents archivo\n" + "\n".join(lineas) + "\n",
    encoding="utf-8", newline="\n")
total = sum(p.stat().st_size for p in SALIDA.glob("*.wav"))
print(f"{len(lineas)} muestras, {total / 1e6:.1f} MB en {SALIDA}")
