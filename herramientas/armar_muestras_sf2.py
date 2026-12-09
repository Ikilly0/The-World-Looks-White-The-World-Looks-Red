"""Prepara muestras para un instrumento de la app a partir de un preset de un SoundFont (.sf2) de dominio público.

Hecho para la caja musical de White: DSoundFont V4 (licencia CC0 / Public Domain, según el propio .sf2),
preset "Music Box" (banco 0, programa 10). Escribe CARPETA/indice.txt en el formato de lib/muestreador.ck:
    nota_centro  nota_desde  nota_hasta  afinacion_cents  archivo

Por cada rango de teclas: junta las muestras L/R (pan -500/+500) en un WAV estéreo, suma las capas que
comparten rango, corrige la afinación de cada muestra (pitchCorrection), repite el loop hasta DURACION
y aplica la caída de volumen del instrumento (envolvente "decay" del .sf2, lineal en dB).

Uso: python armar_muestras_sf2.py ARCHIVO.sf2 CARPETA [--banco 0] [--programa 10] [--duracion 6]
Ejemplo: python armar_muestras_sf2.py "C:/Users/IKILL/Downloads/DSoundFontV4.sf2" ../muestras/musicbox --programa 10
"""
import argparse, wave, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).parent))
from sf2 import SF2

SR = 44100
FINAL = 0.6
ap = argparse.ArgumentParser()
ap.add_argument("sf2"); ap.add_argument("salida")
ap.add_argument("--banco", type=int, default=0); ap.add_argument("--programa", type=int, default=10)
ap.add_argument("--duracion", type=float, default=6.0)
ap.add_argument("--vel", type=int, default=-1, help="solo la capa de esta velocity (si el preset trae varias)")
a = ap.parse_args()

s = SF2(a.sf2)
nombre, zonasP = s.preset(a.banco, a.programa)
print("preset:", nombre)
capas = {}   # (lo, hi) -> lista de (raiz, canal, señal)
info = {}
for zp in zonasP:
    if "instrumento" not in zp:
        continue
    nomI, zonasI = s.instrumento(zp["instrumento"])
    glob = {} if "muestra" in zonasI[0] else zonasI[0]
    for zi in zonasI:
        if "muestra" not in zi:
            continue
        z = {**glob, **zi}
        if a.vel >= 0 and "rangoVel" in z and not (z["rangoVel"][0] <= a.vel <= z["rangoVel"][1]):
            continue
        m = s.muestra(z["muestra"])
        raiz = z.get("raiz", -1)
        if raiz < 0: raiz = m["raiz"]
        cents = m["corr"] + 100 * z.get("tonoGrueso", 0) + z.get("tonoFino", 0)
        x = m["datos"]
        # loop continuo (modo 1 o 3): repetir el tramo del loop hasta la duración pedida
        largo = int(a.duracion * m["sr"] * 2 ** (cents / 1200)) + 10
        if z.get("modoMuestra", 0) in (1, 3) and len(x) < largo:
            li, lf = m["loop"]
            vuelta = x[li:lf]
            reps = int(np.ceil((largo - len(x)) / max(1, len(vuelta)))) + 1
            x = np.concatenate([x[:lf]] + [vuelta] * reps)
        # afinación horneada + remuestreo a 44,1 kHz
        paso = m["sr"] / SR * 2 ** (cents / 1200)
        n = int(min(len(x) / paso, a.duracion * SR))
        y = np.interp(np.arange(n) * paso, np.arange(len(x)), x).astype(np.float32)
        # caída del volumen (decay hasta sustain), lineal en dB: 96 dB en el tiempo de decay
        t = np.arange(n) / SR
        caida = 2 ** (z.get("envCaida", -12000) / 1200)
        sost_db = min(96.0, z.get("envSostenido", 0) / 10)
        db = np.minimum(sost_db, 96.0 * t / caida)
        y *= 10 ** (-(db + z.get("atenuacion", 0) / 10) / 20)
        canal = 0 if z.get("pan", 0) < 0 else 1 if z.get("pan", 0) > 0 else 2
        rango = z.get("rangoTeclas", (0, 127))
        capas.setdefault(rango, []).append((raiz, canal, y))
        info[rango] = dict(caida=caida, soltar=2 ** (z.get("envSoltar", -12000) / 1200))

salida = Path(a.salida); salida.mkdir(parents=True, exist_ok=True)
for viejo in salida.glob("*.wav"):
    viejo.unlink()
datos = []
for rango in sorted(capas):
    lista = capas[rango]
    raiz = lista[0][0]
    n = max(len(y) for _, _, y in lista)
    est = np.zeros((n, 2), np.float32)
    for r, canal, y in lista:
        if r != raiz:   # otra raíz en el mismo rango: llevarla a la raíz común
            paso = 2 ** ((raiz - r) / 12)
            y = np.interp(np.arange(int(len(y) / paso)) * paso, np.arange(len(y)), y)
        y = y[:n]       # al reafinar puede quedar más larga que la capa base
        if canal == 2: est[:len(y)] += y[:, None]
        else: est[:len(y), canal] += y
    # muestra con pan a un lado y sin su pareja: que suene en los dos canales
    picoL, picoR = np.abs(est[:, 0]).max(), np.abs(est[:, 1]).max()
    if picoR < 1e-6 < picoL: est[:, 1] = est[:, 0]
    elif picoL < 1e-6 < picoR: est[:, 0] = est[:, 1]
    k = min(int(FINAL * SR), n)
    est[-k:] *= (np.linspace(1, 0, k) ** 2)[:, None]
    datos.append((rango, raiz, est))
pico = max(np.abs(e).max() for _, _, e in datos)
lineas = []
for (lo, hi), raiz, est in datos:
    nombreArch = f"m_{raiz}.wav"
    yq = np.clip(est / pico * 0.9, -1, 1)
    with wave.open(str(salida / nombreArch), "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((yq * 32767).astype(np.int16).tobytes())
    lineas.append(f"{raiz} {lo} {hi} 0 {nombreArch}")
r0 = next(iter(info.values()))
(salida / "indice.txt").write_text(
    f"# {Path(a.sf2).name} preset '{nombre}' (banco {a.banco}, programa {a.programa}), licencia CC0 / Public Domain"
    f" | caída {r0['caida']:.1f} s, soltar {r0['soltar']:.1f} s | nota_centro desde hasta afinacion_cents archivo\n"
    + "\n".join(lineas) + "\n", encoding="utf-8", newline="\n")
total = sum(p.stat().st_size for p in salida.glob("*.wav"))
print(f"{len(lineas)} muestras, {total / 1e6:.1f} MB en {salida}")
print((salida / "indice.txt").read_text(encoding="utf-8"))
