"""Mide el timbre de un instrumento usando el MIDI: cuánto pesa cada armónico respecto de la fundamental.

Recorre toda la canción; en cada cuadro donde el instrumento toca, mide la energía en sus armónicos
(incluido el medio armónico 0.5, que delata un registro de 16'), pero solo en los armónicos que no comparte
con notas de otros instrumentos. Devuelve la mediana de todas esas mediciones.

Uso: python perfil_armonicos.py MIDI STEM.wav CARPETA_RECORTES "Nombre pista MIDI"
"""
import os, sys, json, subprocess
import numpy as np
from recortes_midi import notas_midi, FF

SR, N, HOP = 48000, 8192, 2048
ARM = [0.5, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 16]
IGNORAR = {"Electric Drum Kit"}


def main(midi, stem, carpeta, pista):
    pistas = notas_midi(midi)
    al = json.load(open(os.path.join(carpeta, "alineacion.json"), encoding="utf-8"))
    raw = subprocess.run([FF, "-v", "error", "-i", stem, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    x = np.frombuffer(raw, dtype=np.float32)
    freqs = np.fft.rfftfreq(N, 1 / SR)
    win = np.hanning(N).astype(np.float32)
    med = {h: [] for h in ARM}
    ataque = []
    for i in range(0, len(x) - N, HOP):
        tg = (i + N / 2) / SR
        tm = tg + float(np.interp(tg, al["centros"], al["desfases"]))
        mias = [n for (a, b, n) in pistas[pista] if a + 0.1 <= tm < b - 0.1]   # parte estable de la nota
        if len(mias) != 1:            # una nota a la vez: medición limpia
            continue
        nota = mias[0]
        f0 = 440 * 2 ** ((nota - 69) / 12)
        ajenas = []
        for otra, ns in pistas.items():
            if otra in (pista,) or otra in IGNORAR:
                continue
            ajenas += [440 * 2 ** ((n - 69) / 12) for (a, b, n) in ns if a <= tm < b]
        ajenas_arm = np.array([g * k for g in ajenas for k in range(1, 20)]) if ajenas else np.array([1e9])
        spec = np.abs(np.fft.rfft(x[i:i + N] * win))
        def amp(f):
            m = (freqs > f * 0.985) & (freqs < f * 1.015)
            return spec[m].max() if m.any() else 0.0
        fund = amp(f0)
        if fund <= 0:
            continue
        for h in ARM:
            fh = f0 * h
            if fh > 12000 or np.min(np.abs(ajenas_arm - fh) / fh) < 0.03:
                continue
            med[h].append(amp(fh) / fund)
    print(f"Perfil de armonicos de '{pista}' (relativo a la fundamental, mediana):")
    perfil = {}
    for h in ARM:
        if len(med[h]) >= 20:
            v = float(np.median(med[h]))
            perfil[h] = v
            print(f"  armonico {h:>4}: {v:5.2f}  ({20*np.log10(max(v,1e-6)):6.1f} dB)  n={len(med[h])}")
        else:
            print(f"  armonico {h:>4}: sin datos suficientes (n={len(med[h])})")
    with open(os.path.join(carpeta, f"perfil_{pista.split()[0].lower()}.json"), "w") as f:
        json.dump(perfil, f, indent=1)


if __name__ == "__main__":
    main(*sys.argv[1:5])
