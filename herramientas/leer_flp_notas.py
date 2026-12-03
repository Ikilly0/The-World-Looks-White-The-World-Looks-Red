"""Lee las notas de los patterns de un proyecto de FL Studio (.flp), para cuando la versión de prueba
no deja exportar MIDI. Imprime: pattern canal posicion_pulsos largo_pulsos nota velocity, y el PPQ.
Uso: python leer_flp_notas.py PROYECTO.flp [--midi SALIDA.mid]  (el .mid necesita bpm: --bpm 66)
"""
import struct, sys, argparse
ap = argparse.ArgumentParser(); ap.add_argument("flp"); ap.add_argument("--midi"); ap.add_argument("--bpm", type=float, default=120)
a = ap.parse_args()
d = open(a.flp, "rb").read()
assert d[:4] == b"FLhd"
fmt, nch, ppq = struct.unpack("<hHH", d[8:14])
assert d[14:18] == b"FLdt"
p = 22; end = len(d); pat = 0; notas = []
while p < end:
    ev = d[p]; p += 1
    if ev < 64: val = d[p]; p += 1
    elif ev < 128: val = struct.unpack("<H", d[p:p+2])[0]; p += 2
    elif ev < 192: val = struct.unpack("<I", d[p:p+4])[0]; p += 4
    else:
        n = 0; s = 0
        while True:
            b = d[p]; p += 1; n |= (b & 0x7F) << s; s += 7
            if not b & 0x80: break
        val = d[p:p+n]; p += n
    if ev == 65: pat = val
    elif ev == 224:
        for i in range(0, len(val) - 23, 24):
            pos, flags, canal, largo, nota = struct.unpack("<IHHIH", val[i:i+14])
            vel = val[i+19]
            notas.append((pat, canal, pos, largo, nota & 0xFF, vel))
print(f"# ppq {ppq} | {len(notas)} notas")
for n in notas: print(*n)
if a.midi:
    import mido
