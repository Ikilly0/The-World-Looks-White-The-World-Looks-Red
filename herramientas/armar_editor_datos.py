"""Prepara los datos del editor de notas (editor/):
- editor/datos/caja.json: las notas de la caja musical de White (como el MIDI que se armó para FL:
  el "piecito" solo en la nota 25, sin los de las notas 1, 9 y 17). Solo se crea si no existe,
  para no pisar lo que Álvaro ya editó (usar --forzar para rehacerlo).
- editor/datos/espectro.png + espectro.json: espectrograma (CQT, 3 bandas por semitono) de la grabación de
  White en tiempo de la app, para ver las notas de la grabación detrás del piano roll.
Uso: python herramientas/armar_editor_datos.py [--forzar]
"""
import json, sys
from pathlib import Path
import numpy as np

RAIZ = Path(__file__).resolve().parent.parent
DATOS = RAIZ / "editor" / "datos"
DATOS.mkdir(parents=True, exist_ok=True)
GRABACION = RAIZ / "referencia" / "fl_white_sol" / "White completa (tiempo de la app).wav"

# --- notas de la caja -------------------------------------------------------
PIECITOS_NUEVOS = {(10.268, 51), (39.359, 51), (17.541, 50), (46.632, 50), (24.813, 53), (53.904, 53)}
caja = DATOS / "caja.json"
if not caja.exists() or "--forzar" in sys.argv:
    notas = []
    for l in (RAIZ / "partituras" / "white_musicbox.txt").read_text(encoding="utf-8").splitlines():
        if l.startswith("#") or not l.strip():
            continue
        t, d, n, v, g = l.split()
        if (round(float(t), 3), int(n)) in PIECITOS_NUEVOS:
            continue
        notas.append({"t": float(t), "d": float(d), "n": int(n), "v": int(v), "g": int(g)})
    caja.write_text(json.dumps({"pista": "caja", "nombre": "Caja musical (White)", "notas": notas,
                                "mensaje": ""}, ensure_ascii=False, indent=1), encoding="utf-8")
    print("caja.json:", len(notas), "notas")
else:
    print("caja.json ya existe (no se toca)")

# --- espectrograma ------------------------------------------------------------
png = DATOS / "espectro.png"
if not png.exists() or "--forzar" in sys.argv:
    import soundfile as sf, librosa
    from PIL import Image
    x, sr = sf.read(GRABACION)
    x = x.mean(1).astype(np.float32)
    SR = 22050
    x = librosa.resample(x, orig_sr=sr, target_sr=SR)
    MIDI_MIN, MIDI_MAX, BPS = 36, 96, 3          # C3..C8 en nombres de FL
    HOP = 256                                    # ~11,6 ms
    n_bins = (MIDI_MAX - MIDI_MIN + 1) * BPS
    fmin = librosa.midi_to_hz(MIDI_MIN) * 2 ** (-1 / (12 * BPS))   # centra cada semitono en su banda del medio
    C = np.abs(librosa.cqt(x, sr=SR, hop_length=HOP, fmin=fmin, n_bins=n_bins, bins_per_octave=12 * BPS))
    db = librosa.amplitude_to_db(C, ref=np.max)
    img = np.clip((db + 70) / 70, 0, 1) ** 1.6   # -70 dB..0 dB
    img = (img[::-1] * 255).astype(np.uint8)     # agudos arriba
    Image.fromarray(img).save(png, optimize=True)
    meta = {"midi_min": MIDI_MIN, "midi_max": MIDI_MAX, "bandas_por_semitono": BPS,
            "segundos_por_columna": HOP / SR, "columnas": int(img.shape[1]), "filas": int(img.shape[0]),
            "duracion": len(x) / SR}
    (DATOS / "espectro.json").write_text(json.dumps(meta), encoding="utf-8")
    print("espectro:", img.shape, meta["duracion"], "s")
