"""Limpia la guitarra de Red separada (lo que se cuela de otros instrumentos) - pedido de Álvaro, 2026-12-09.
B: máscara de Wiener con los stems de RipX: en cada frecuencia e instante queda la parte que RipX reparte a la guitarra
   frente a lo demás (bajo, batería, synth, piano, "other"), más fuerte que su propio stem (exponente 2).
C: además solo lo que también Demucs (6 pistas) llama guitarra: mínimo de las dos máscaras.
Uso: python herramientas/limpiar_guitarra.py desde hasta [--todo]
  --todo: escribe la versión elegida (C) completa en muestras/guitarra_original/guitarra_red_limpia.wav
"""
import sys
from pathlib import Path
import numpy as np, soundfile as sf, librosa

RAIZ = Path(__file__).resolve().parent.parent
R = "C:/Users/IKILL/Documents/RipX/Stems/The World Looks Red/The World Looks Red_"
H = "C:/Users/IKILL/Desktop/UC/Orquestra de laptops/herramientas-audio/separado6/htdemucs_6s/The World Looks Red/"
DES_H = 0.49                      # Demucs va 0,49 s detrás de la canción
SAL = RAIZ / "referencia" / "escuchar" / "guitarra_limpia"; SAL.mkdir(parents=True, exist_ok=True)
SR = 48000; N = 4096; HOP = 1024

def leer_r(st, a, b):
    x, _ = sf.read(f"{R}{st}.wav", start=int(a * SR), stop=int(b * SR), dtype="float32"); return x.T
def leer_h(st, a, b):
    x, sr = sf.read(f"{H}{st}.wav", start=int((a + DES_H) * 44100), stop=int((b + DES_H) * 44100), dtype="float32")
    return librosa.resample(x.T, orig_sr=sr, target_sr=SR)
stft = lambda x: librosa.stft(x, n_fft=N, hop_length=HOP)

def limpiar(a, b):
    g = leer_r("guitar", a, b); G = stft(g)
    otros = sum(np.abs(stft(leer_r(s, a, b))) ** 2 for s in ("bass", "drums", "other", "piano", "vocals"))
    mR = np.abs(G) ** 2 / (np.abs(G) ** 2 + otros + 1e-10)
    gh = leer_h("guitar", a, b); oh = sum(np.abs(stft(leer_h(s, a, b))) ** 2 for s in ("bass", "drums", "other", "piano", "vocals"))
    Gh = stft(gh); n = min(G.shape[-1], Gh.shape[-1])
    mH = np.abs(Gh[..., :n]) ** 2 / (np.abs(Gh[..., :n]) ** 2 + oh[..., :n] + 1e-10)
    B = librosa.istft(G * mR, hop_length=HOP, length=g.shape[-1])
    Cm = np.minimum(mR[..., :n], mH); C = librosa.istft(G[..., :n] * Cm, hop_length=HOP, length=g.shape[-1])
    return g, B, C

if "--todo" in sys.argv:
    info = sf.info(f"{R}guitar.wav"); paso = 30.0; partes = []
    t = 0.0
    while t < info.duration:
        b = min(info.duration, t + paso); _, _, C = limpiar(t, b); partes.append(C.T); t = b
    y = np.concatenate(partes); sf.write(RAIZ / "muestras" / "guitarra_original" / "guitarra_red_limpia.wav", y, SR, subtype="PCM_16")
    print("guitarra_red_limpia.wav", len(y) / SR, "s")
else:
    a, b = float(sys.argv[1]), float(sys.argv[2])
    g, B, C = limpiar(a, b)
    etq = f"{int(a // 60)}m{int(a % 60):02d}-{int(b // 60)}m{int(b % 60):02d}"
    f = lambda z: (z / (np.abs(z).max() + 1e-9) * 0.9).T
    sf.write(SAL / f"A como esta ahora (RipX) {etq}.wav", f(g), SR, subtype="PCM_16")
    sf.write(SAL / f"B limpia (mascara RipX) {etq}.wav", f(B), SR, subtype="PCM_16")
    sf.write(SAL / f"C mas limpia (RipX y Demucs) {etq}.wav", f(C), SR, subtype="PCM_16")
    print("ok", etq)
