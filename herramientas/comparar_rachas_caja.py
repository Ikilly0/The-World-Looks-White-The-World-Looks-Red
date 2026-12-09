"""Compara golpe a golpe las rachas de la caja (1:08-1:35) entre la grabación y el render de ChucK.
Antes: chuck --silent pruebas/prueba_caja_rachas.ck:0:98.5
Uso:   python herramientas/comparar_rachas_caja.py
Muestra, para cada golpe, el nivel en la banda de su nota (dB) en la grabación y en ChucK, y la diferencia
de tiempo del pico. Los niveles de ChucK van corridos por la diferencia media de los golpes fuertes
(el render no tiene el resto de la mezcla), así que importa la forma: suave -> fuerte -> suave."""
from pathlib import Path
import numpy as np, soundfile as sf, librosa

RAIZ = Path(__file__).resolve().parent.parent
src = (RAIZ / "herramientas" / "armar_white_musicbox.py").read_text(encoding="utf-8")
ns = {"__file__": str(RAIZ / "herramientas" / "armar_white_musicbox.py")}
exec(src.split("negra = 60")[0], ns)                 # solo las tablas, sin escribir nada
RACHAS, midi, PICO = ns["RACHAS"], ns["midi"], ns["RACHA_PICO"]

def cargar(p):
    x, sr = sf.read(p); return x.mean(1), sr
GRAB = cargar(RAIZ / "referencia" / "fl_white_sol" / "White completa (tiempo de la app).wav")
CK = cargar(RAIZ / "pruebas" / "prueba_caja_rachas.wav")
N, H = 8192, 128

def envolvente(audio, nota, t0, t1):
    x, sr = audio
    S = np.abs(librosa.stft(x[int(t0*sr):int(t1*sr)], n_fft=N, hop_length=H)) ** 2
    fr = librosa.fft_frequencies(sr=sr, n_fft=N)
    f0 = 440 * 2 ** ((nota - 69) / 12)
    m = (fr > f0 * 2 ** (-90/1200)) & (fr < f0 * 2 ** (40/1200))
    return 10 * np.log10(S[m].sum(0) + 1e-12), sr / H

filas = []
for nombre, golpes in RACHAS:
    n = midi(nombre); t0 = golpes[0][0] - 0.6; t1 = golpes[-1][0] + 0.6
    eg, fps = envolvente(GRAB, n, t0, t1); ec, _ = envolvente(CK, n, t0, t1)
    for t, _ in golpes:
        i = int((t - t0) * fps); w = int(0.07 * fps)
        g = eg[i-w:i+w]; c = ec[i-w:i+w]
        filas.append((nombre, t, g.max(), c.max(), (c.argmax() - g.argmax()) / fps))
fuertes = [f for f in filas if f[2] > 28]
corr = np.mean([f[3] - f[2] for f in fuertes])
print(f"ChucK corrido {corr:+.1f} dB (media de los golpes fuertes)")
nombre_ant = None
for nombre, t, g, c, dt in filas:
    if nombre != nombre_ant: print(f"--- {nombre}"); nombre_ant = nombre
    print(f"  {t:7.3f}  grabación {g:5.1f}  ChucK {c - corr:5.1f}  dif {c - corr - g:+5.1f} dB   pico {dt*1000:+4.0f} ms")
difs = np.array([f[3] - corr - f[2] for f in filas])
print(f"diferencia: media {difs.mean():+.1f} dB, desviación {difs.std():.1f} dB")
