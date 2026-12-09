"""Pasa el Menacing Hum que eligió Álvaro (app Python Keyboard Instruments) a muestras para lib/zumbido.ck.

Fuente: keyboard-instruments/samples/menacing_hum/parametros.npz ("full"), hecho por
herramientas-audio/menacing_hum/zumbido_archivo.py a partir del archivo que él eligió el 2026-11-20:
"Separado - ZUMBIDO GRAVE solo (de la cancion)" (el zumbido grave de The World Looks White, sin el metalófono).
Es un trozo de la grabación original: NO subirlo a GitHub sin que Álvaro lo decida (está en .gitignore).

La app Python lo toca así: desde el silencio parte en el segundo 9 (start_from), sube como en la canción y, al
llegar al final de su parte más fuerte, repite ese último tramo (loop_from .. fin), que ya viene unido con un
fundido de 1 s. Aquí se guarda en dos archivos para que ChucK lo encadene sin cortes:
    muestras/zumbido/entrada.wav  = full[start_from : loop_from]
    muestras/zumbido/bucle.wav    = full[loop_from : fin-1]     (se repite)
    muestras/zumbido/info.txt     = nota MIDI original (C1 = 24) y nivel
Uso: python armar_zumbido.py
"""
import wave
from pathlib import Path
import numpy as np

RAIZ = Path(__file__).resolve().parent.parent
NPZ = Path(r"C:\Users\IKILL\Desktop\UC\Orquestra de laptops\keyboard-instruments\samples\menacing_hum\parametros.npz")
SR = 48000
d = np.load(NPZ)
full = d["full"].astype(np.float32)
a, s = int(d["loop_from"]), int(d["start_from"])
f0 = float(d["loop_f0"])
nivel = float(d["level_loop"]) if "level_loop" in d else 1.0
midi = int(round(12 + 12 * np.log2(f0 / 16.3516)))
sal = RAIZ / "muestras" / "zumbido"; sal.mkdir(parents=True, exist_ok=True)

def escribir(nombre, x):
    q = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with wave.open(str(sal / nombre), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(q.tobytes())

escribir("entrada.wav", full[s:a])
escribir("bucle.wav", full[a:len(full) - 1])
(sal / "info.txt").write_text(f"{midi} {nivel:.4f}\n# nota_midi_original nivel | entrada {s/SR:.2f}-{a/SR:.2f} s, bucle {a/SR:.2f}-{(len(full)-1)/SR:.2f} s del archivo elegido\n", encoding="utf-8")
print(f"entrada {(a-s)/SR:.2f} s, bucle {(len(full)-1-a)/SR:.2f} s, nota {midi}, nivel {nivel:.3f}")
