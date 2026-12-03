"""Limpia recortes con las notas del MIDI ("separación guiada por partitura").

Para cada recorte de recortes.json: calcula el espectro del stem, arma un "peine" con los armónicos de las
notas que el instrumento toca en ese momento y otro con las notas de los demás instrumentos, y deja pasar
cada frecuencia según qué parte le corresponde al instrumento (máscara tipo Wiener).

Uso:
  python limpiar_midi.py MIDI STEM.wav CARPETA_RECORTES instrumento [instrumento...]
  (necesita recortes.json y alineacion.json que escribe recortes_midi.py)
"""
import os, sys, json, subprocess
import numpy as np
from recortes_midi import notas_midi, OBJETIVOS, FF

SR = 48000
N, HOP = 4096, 1024
FMAX = 12000
# ancho de cada armónico (fracción de su frecuencia) y caída de los armónicos (1/k^caida)
PERFIL = {
    "Violin": (0.035, 0.6),                    # vibrato: banda más ancha
    "Church Organ (Classic)": (0.015, 0.3),    # afinación fija, muchos armónicos
    "default": (0.02, 1.0),
}
IGNORAR = {"Electric Drum Kit"}                # la batería está en su propio stem
PISO = 0.03                                    # lo que se deja pasar de lo que no es del instrumento


def cargar_estereo(path, a, b):
    raw = subprocess.run([FF, "-v", "error", "-ss", f"{a:.3f}", "-to", f"{b:.3f}", "-i", path,
                          "-ac", "2", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).reshape(-1, 2).T.copy()


def stft(x):
    pad = np.pad(x, (N, N))
    fr = np.lib.stride_tricks.sliding_window_view(pad, N)[::HOP]
    return np.fft.rfft(fr * np.hanning(N), axis=1)


def istft(S, largo):
    w = np.hanning(N)
    fr = np.fft.irfft(S, n=N, axis=1) * w
    out = np.zeros(len(fr) * HOP + N)
    norm = np.zeros_like(out)
    for i, f in enumerate(fr):
        out[i * HOP:i * HOP + N] += f
        norm[i * HOP:i * HOP + N] += w ** 2
    out /= np.maximum(norm, 1e-6)
    return out[N:N + largo]


def peine(notas_activas, freqs, pista):
    ancho, caida = PERFIL.get(pista, PERFIL["default"])
    m = np.zeros_like(freqs)
    for nota in notas_activas:
        f0 = 440 * 2 ** ((nota - 69) / 12)
        k = 1
        while k * f0 < FMAX:
            fk = k * f0
            bw = max(fk * ancho, 12.0)
            m += np.exp(-0.5 * ((freqs - fk) / bw) ** 2) / k ** caida
            k += 1
    return m


def main(midi, stem, carpeta, instrumentos):
    pistas = notas_midi(midi)
    with open(os.path.join(carpeta, "recortes.json"), encoding="utf-8") as f:
        recortes = json.load(f)["recortes"]
    with open(os.path.join(carpeta, "alineacion.json"), encoding="utf-8") as f:
        al = json.load(f)

    def a_midi(tg):
        return tg + float(np.interp(tg, al["centros"], al["desfases"]))

    salida = os.path.join(carpeta, "limpios")
    os.makedirs(salida, exist_ok=True)
    freqs = np.fft.rfftfreq(N, 1 / SR)
    for clave in instrumentos:
        pista = OBJETIVOS[clave][0]
        for k, r in enumerate(recortes.get(clave, []), 1):
            a, b = r["desde"], r["hasta"]
            x = cargar_estereo(stem, a, b)
            S = [stft(c) for c in x]
            nfr = S[0].shape[0]
            tg = a + (np.arange(nfr) * HOP - N + N / 2) / SR   # centro de cada cuadro, en la grabación
            M = np.zeros((nfr, len(freqs)), dtype=np.float32)
            energia_antes = sum(np.abs(s) ** 2 for s in S).sum()
            for i, t in enumerate(tg):
                tm = a_midi(t)
                propias = [n for (ini, fin, n) in pistas[pista] if ini - 0.06 <= tm < fin + 0.06]
                if not propias:
                    M[i] = PISO
                    continue
                T = peine(propias, freqs, pista)
                C = np.zeros_like(freqs)
                for otra, notas in pistas.items():
                    if otra == pista or otra in IGNORAR:
                        continue
                    act = [n for (ini, fin, n) in notas if ini - 0.06 <= tm < fin + 0.06]
                    if act:
                        C += peine(act, freqs, otra)
                M[i] = np.maximum((T ** 2) / (T ** 2 + C ** 2 + 0.02), PISO)
            # suavizar la máscara en el tiempo (evita "burbujeo")
            Ms = M.copy()
            Ms[1:-1] = (M[:-2] + 2 * M[1:-1] + M[2:]) / 4
            y = np.stack([istft(s * Ms, x.shape[1]) for s in S])
            energia_despues = sum(np.abs(s * Ms) ** 2 for s in S).sum()
            y = y / max(np.abs(y).max(), 1e-9) * 0.9                # normalizar a -1 dB
            mm = f"{int(a // 60)}m{a % 60:04.1f}s"
            out = os.path.join(salida, f"{clave}_{k:02d}_{mm}_limpio.wav")
            subprocess.run([FF, "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-",
                            "-af", "afade=t=in:d=0.05,areverse,afade=t=in:d=0.05,areverse",
                            "-c:a", "pcm_s24le", out], input=y.T.astype(np.float32).tobytes(), check=True)
            quedo = 100 * energia_despues / energia_antes
            print(f"{clave} #{k} {mm}: se conserva {quedo:.0f}% de la energia del stem -> {os.path.basename(out)}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:])
