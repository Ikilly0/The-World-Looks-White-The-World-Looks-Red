"""Kit de batería sacado de la batería ORIGINAL de Red (stem de RipX), pedido de Álvaro (2026-12-09: "saca la batería
completa, sepárala y encuéntrame sonidos idénticos").
Para cada sonido del MIDI (bombo, caja, hi-hats, toms, platillos...) busca en la canción los golpes donde ese sonido suena
solo (sin otro golpe cerca), y de esos elige uno de fuerza típica (la mediana): ese recorte es su muestra.
Los platillos casi nunca suenan solos: se aceptan con el bombo debajo y se les quitan los graves (pasa-altos).
Salida: muestras/bateria_original/<nota>.wav + indice.txt ("nota archivo") -> trozos de la grabación: NO se suben (.gitignore).
Además graba referencia/escuchar/bateria/ con la batería original (stem) y el MIDI tocado con este kit, 0:00-1:00.
Uso: python herramientas/armar_bateria_original.py
"""
from pathlib import Path
import numpy as np, soundfile as sf
from scipy.signal import butter, sosfiltfilt

RAIZ = Path(__file__).resolve().parent.parent
STEM = "C:/Users/IKILL/Documents/RipX/Stems/The World Looks Red/The World Looks Red_drums.wav"
MUE = RAIZ / "referencia" / "bateria_kit_recortes"; MUE.mkdir(parents=True, exist_ok=True)   # kit de golpes (ya no se usa en la app)
ESC = RAIZ / "referencia" / "escuchar" / "bateria"; ESC.mkdir(parents=True, exist_ok=True)
DESFASE = 0.058; SR = 48000
PLATILLOS = {46, 49, 51, 52, 55, 57, 81}
LARGO = {n: (2.5 if n in PLATILLOS else 0.8) for n in range(128)}
LARGO[46] = 1.0; LARGO[44] = 0.3; LARGO[42] = 0.3
NOMBRE = {35: "bombo 2", 36: "bombo", 38: "caja", 40: "caja 2", 41: "tom piso grave", 42: "hi-hat cerrado", 43: "tom piso",
          44: "hi-hat pedal", 45: "tom grave", 46: "hi-hat abierto", 47: "tom medio", 48: "tom alto-medio", 49: "crash",
          51: "ride", 52: "china", 55: "splash", 57: "crash 2", 81: "triangulo"}

x, sr = sf.read(STEM, dtype="float32"); assert sr == SR
ns = [l.split() for l in open(RAIZ / "partituras" / "red_bateria.txt", encoding="utf-8") if l.strip() and not l.startswith("#")]
golpes = sorted((float(a), int(n), int(v)) for a, d, n, v, *r in ns)
tiempos = np.array([g[0] for g in golpes])

def recorte(t, largo):
    a = int((t + DESFASE - 0.004) * SR); b = a + int(largo * SR)
    return x[a:b].copy() if b <= len(x) else None

import librosa
def limpio(r, nota):
    """Largo sin otros golpes adentro: hasta el primer ataque extra (después de 40 ms)."""
    y = r.mean(1)
    if nota in PLATILLOS: y = sosfiltfilt(butter(4, 350, "hp", fs=SR, output="sos"), y)
    o = librosa.onset.onset_strength(y=y, sr=SR, hop_length=240)
    pk = librosa.util.peak_pick(o, pre_max=5, post_max=5, pre_avg=10, post_avg=5, delta=o.max() * 0.25, wait=8)
    extra = [p * 240 / SR for p in pk if p * 240 / SR > 0.04]
    return (extra[0] - 0.012) if extra else len(y) / SR

lineas = []
for nota in sorted({g[1] for g in golpes}):
    veces = [t for t, n, v in golpes if n == nota]
    paso = max(1, len(veces) // 80)                               # hasta ~80 candidatos por sonido
    cand = []
    for t in veces[::paso]:
        r = recorte(t, LARGO[nota])
        if r is None: continue
        cand.append((min(limpio(r, nota), LARGO[nota]), float(np.abs(r[: int(0.05 * SR)]).max()), t))
    # los más limpios (largo sin golpes extra), y entre ellos uno de fuerza típica
    cand.sort(key=lambda c: -c[0]); mejores = cand[: max(3, len(cand) // 5)]
    mejores.sort(key=lambda c: c[1]); largo, _, t = mejores[len(mejores) // 2]
    largo = max(largo, 0.06)
    r = recorte(t, largo)
    if nota in PLATILLOS: r = sosfiltfilt(butter(4, 350, "hp", fs=SR, output="sos"), r, axis=0).astype(np.float32)
    for _ in range(3):                                            # si todavía se oye otro golpe adentro, cortar antes
        y = r.mean(1); o = librosa.onset.onset_strength(y=y, sr=SR, hop_length=240)
        pk = librosa.util.peak_pick(o, pre_max=5, post_max=5, pre_avg=10, post_avg=5, delta=o.max() * 0.25, wait=8)
        extra = [p * 240 / SR for p in pk if p * 240 / SR > 0.04]
        if not extra: break
        largo = max(0.06, extra[0] - 0.012); r = r[: int(largo * SR)]
    n = int(0.002 * SR); r[:n] *= np.linspace(0, 1, n)[:, None]
    m = int(min(0.12 if largo < LARGO[nota] else 0.3, largo / 3) * SR); r[-m:] *= np.linspace(1, 0, m)[:, None] ** 2
    if nota in PLATILLOS and largo < 1.2:
        # platillo cortado por otro golpe: se le alarga la cola con ruido del mismo color que sus últimos 40 ms,
        # apagándose exponencialmente (un platillo real suena ~1-2 s)
        cola_s = {49: 1.6, 57: 1.6, 52: 1.2, 55: 0.9, 51: 1.2}.get(nota, 1.0)
        ult = r[-(m + int(0.04 * SR)): -m] if m > 0 else r[-int(0.04 * SR):]   # antes del fundido final
        rng = np.random.default_rng(nota); N = int(cola_s * SR)
        cola = np.zeros((N, 2), np.float32)
        for c in range(2):
            espectro = np.abs(np.fft.rfft(ult[:, c], 2048))
            ruido = np.fft.irfft(np.fft.rfft(rng.standard_normal(N + 2048)) * np.interp(np.linspace(0, 1, (N + 2048) // 2 + 1), np.linspace(0, 1, len(espectro)), espectro))[:N]
            ruido *= np.sqrt((ult[:, c] ** 2).mean()) / (np.sqrt((ruido[:2048] ** 2).mean()) + 1e-12)
            cola[:, c] = ruido * np.exp(-6.9 * np.arange(N) / N)   # -60 dB al final
        x_ = max(m, int(0.03 * SR)); w = np.linspace(0, 1, x_)[:, None]   # la cola entra donde empezaba el fundido
        r = np.concatenate([r[:-x_], r[-x_:] * (1 - w) + cola[:x_] * w, cola[x_:]]).astype(np.float32)
        largo = len(r) / SR
    sf.write(MUE / f"{nota}.wav", r, SR, subtype="PCM_16")
    lineas.append(f"{nota} {nota}.wav")
    print(f"{nota:3d} {NOMBRE.get(nota, '?'):16s} de {t:6.2f} s, limpio {largo:.2f} s (de {LARGO[nota]:.1f})")
(MUE / "indice.txt").write_text("# Batería de Red sacada de la grabación original (stem de RipX) | nota archivo\n" + "\n".join(lineas) + "\n", encoding="utf-8")

# el MIDI tocado con este kit (0:00-1:00), para comparar con la batería original
kit = {int(l.split()[0]): sf.read(MUE / l.split()[1], dtype="float32")[0] for l in lineas}
out = np.zeros((int(62 * SR), 2), np.float32)
for t, n, v in golpes:
    if t >= 60: break
    s = kit[n] * (0.35 + 0.65 * v / 127); a = int((t + DESFASE) * SR)
    out[a:a + len(s)] += s[: len(out) - a]
orig = x[: len(out)]
rms = lambda z: float(np.sqrt((z ** 2).mean())); out *= rms(orig) / rms(out)
f = lambda z: z / max(1.0, np.abs(z).max() / 0.95)
sf.write(ESC / "1 bateria original (stem RipX) 0m00-1m00.wav", f(orig), SR, subtype="PCM_16")
sf.write(ESC / "2 MIDI tocado con los golpes de la bateria original 0m00-1m00.wav", f(out), SR, subtype="PCM_16")
print("listo")
