"""Prepara muestras (licencia CC0) para un instrumento de la app a partir de un .sfz.

Toma la capa de fuerza que cubre FUERZA, las notas centrales entre DESDE y HASTA, recorta cada
muestra a DURACION segundos con un final suave, estéreo 44,1 kHz / 16 bit, aplica el volumen del
.sfz y normaliza todo junto. Escribe CARPETA/indice.txt:
    nota_centro  nota_desde  nota_hasta  afinacion_cents  archivo

Uso: python armar_muestras.py ARCHIVO.sfz CARPETA_SALIDA [--fuerza 80] [--desde 24] [--hasta 100] [--duracion 5]
Ejemplo (cello): python armar_muestras.py "C:/Users/IKILL/Downloads/Samples/VSCO-2-CE-1.1.0/CelloEnsSusVib.sfz" ../muestras/cello --fuerza 90 --duracion 5
"""
import argparse, re, subprocess, wave
from pathlib import Path
import numpy as np

FF = r"G:\RipXdaw\ffmpeg.exe"
SR = 44100
FINAL = 0.8

ap = argparse.ArgumentParser()
ap.add_argument("sfz"); ap.add_argument("salida")
ap.add_argument("--fuerza", type=int, default=80)
ap.add_argument("--desde", type=int, default=24); ap.add_argument("--hasta", type=int, default=100)
ap.add_argument("--duracion", type=float, default=5.0)
a = ap.parse_args()

sfz = Path(a.sfz)
texto = sfz.read_text(encoding="utf-8", errors="ignore")
m = re.search(r"default_path=([^\r\n]+)", texto)
base = sfz.parent / (m.group(1).strip().replace("\\", "/") if m else "")
regiones = []
for r in texto.split("<region>")[1:]:
    d = dict(re.findall(r"(\w+)=([^\r\n<]+)", r.split("<group>")[0]))
    d = {k: v.strip() for k, v in d.items()}
    if "sample" not in d or "pitch_keycenter" not in d:
        continue
    if not int(d.get("lovel", 0)) <= a.fuerza <= int(d.get("hivel", 127)):
        continue
    if a.desde <= int(d["pitch_keycenter"]) <= a.hasta:
        regiones.append(d)
# una región por nota central (si hay varias "round robin", la primera)
unicas = {}
for d in regiones:
    unicas.setdefault(int(d["pitch_keycenter"]), d)
regiones = [unicas[k] for k in sorted(unicas)]

salida = Path(a.salida); salida.mkdir(parents=True, exist_ok=True)
for viejo in salida.glob("*.wav"):
    viejo.unlink()
datos = []
for d in regiones:
    ruta = base / d["sample"].replace("\\", "/")
    raw = subprocess.run([FF, "-v", "error", "-i", str(ruta), "-ac", "2", "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    x = np.frombuffer(raw, dtype=np.float32).reshape(-1, 2).copy()
    x = x[int(d.get("offset", 0)):][:int(a.duracion * SR)]
    n = min(int(FINAL * SR), len(x))
    x[-n:] *= (np.linspace(1, 0, n) ** 2)[:, None]
    x *= 10 ** (float(d.get("volume", 0)) / 20)
    datos.append((d, x))
pico = max(np.abs(x).max() for _, x in datos)
lineas = []
for d, x in datos:
    kc = int(d["pitch_keycenter"])
    nombre = f"m_{kc}.wav"
    y = np.clip(x / pico * 0.9, -1, 1)
    with wave.open(str(salida / nombre), "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((y * 32767).astype(np.int16).tobytes())
    lineas.append(f"{kc} {d.get('lokey', kc)} {d.get('hikey', kc)} {d.get('tune', '0')} {nombre}")
(salida / "indice.txt").write_text(f"# {sfz.name} (licencia CC0) | nota_centro desde hasta afinacion_cents archivo\n"
                                   + "\n".join(lineas) + "\n", encoding="utf-8", newline="\n")
total = sum(p.stat().st_size for p in salida.glob("*.wav"))
print(f"{len(lineas)} muestras, {total / 1e6:.1f} MB en {salida}")
