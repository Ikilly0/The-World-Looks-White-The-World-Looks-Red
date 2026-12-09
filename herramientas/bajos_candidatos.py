"""Bajos candidatos para Red (pedido de Álvaro, 2026-12-09: "ayúdame a encontrar un bajo").
Toma los renders de referencia/escuchar/bajos_red/tmp/*.wav (DSoundFont, CC0, tocando partituras/red_bajo.txt 0:00-0:40)
y agrega dos "de metal": bajo con púa por un amplificador real (NAM 5150 sin boost / 6505+ verde), mezclado con la
señal limpia (como se graba un bajo de metal). Escribe cada uno solo y "en la canción" (stems de RipX sin el bajo),
al mismo volumen que el bajo original.
Uso (python de herramientas-audio/.venv-separar): python herramientas/bajos_candidatos.py
"""
import json
from pathlib import Path
import numpy as np, soundfile as sf, librosa, torch
from nam.models import init_from_nam

RAIZ = Path(__file__).resolve().parent.parent
O = RAIZ / "referencia" / "escuchar" / "bajos_red"
MOD = Path("C:/Users/IKILL/Desktop/UC/Orquestra de laptops/herramientas-audio/nam/modelos/NAM_models-main")
ST = "C:/Users/IKILL/Documents/RipX/Stems/The World Looks Red/The World Looks Red_"
SR = 48000; LARGO = 40.0; D = int(0.058 * SR)

def leer(f):
    x, sr = sf.read(f, dtype="float32"); x = x.T if x.ndim > 1 else np.stack([x, x])
    x = librosa.resample(x, orig_sr=sr, target_sr=SR) if sr != SR else x
    x = np.concatenate([np.zeros((2, D), np.float32), x], 1)                  # partitura -> canción
    return np.pad(x, ((0, 0), (0, max(0, int(LARGO * SR) - x.shape[1]))))[:, : int(LARGO * SR)]
def nam(nombre, x):
    m = init_from_nam(json.load(open(MOD / nombre, encoding="utf-8"))); m.eval()
    with torch.no_grad(): return m(torch.tensor((x / np.abs(x).max() * 0.5).astype(np.float32))).numpy()

NOMBRES = {"finger": "01 Finger Bass (con dedos)", "picked": "02 Picked Bass (con pua)", "fretless": "03 Fretless Bass",
           "slap": "04 Slap Bass", "acustico": "05 Bajo acustico", "synth1": "06 Synth Bass 1", "synth2": "07 Synth Bass 2",
           "synth3": "08 Synth Bass 3", "rubber": "09 Rubber Bass (synth)"}
cands = {NOMBRES[k]: leer(O / "tmp" / f"{k}.wav") for k in NOMBRES}
pk = cands["02 Picked Bass (con pua)"].mean(0)
for etq, mod in [("10 Bajo con pua + ampli 5150 (metal)", "Helga B 5150 BlockLetter - NoBoost.nam"),
                 ("11 Bajo con pua + ampli 6505+ (metal)", "Helga B 6505+ Green ch - NoBoost.nam")]:
    sucio = nam(mod, pk); sucio /= np.abs(sucio).max(); limpio = pk / np.abs(pk).max()
    lp = librosa.effects.preemphasis(limpio, coef=-0.9)                     # el limpio aporta los graves
    m = 0.6 * lp / np.abs(lp).max() + 0.5 * sucio
    cands[etq] = np.stack([m, m])

resto = sum(sf.read(f"{ST}{s}.wav", stop=int(LARGO * SR), dtype="float32")[0].T for s in ("guitar", "drums", "other", "piano", "vocals"))
bajo, _ = sf.read(f"{ST}bass.wav", stop=int(LARGO * SR), dtype="float32"); bajo = bajo.T
rms = lambda z: float(np.sqrt((z ** 2).mean()))
f = lambda z: (z / (np.abs(z).max() + 1e-9) * 0.9).T
sf.write(O / "00 ORIGINAL - bajo solo (RipX).wav", f(bajo), SR, subtype="PCM_16")
sf.write(O / "00 ORIGINAL - en la cancion.wav", f(resto + bajo), SR, subtype="PCM_16")
for etq, x in cands.items():
    x = x * rms(bajo) / (rms(x) + 1e-12)
    sf.write(O / f"{etq}.wav", f(x), SR, subtype="PCM_16")
    sf.write(O / f"{etq} - en la cancion.wav", f(resto + x), SR, subtype="PCM_16")
print("ok", len(cands))
