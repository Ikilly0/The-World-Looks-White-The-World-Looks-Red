"""Recortes guiados por MIDI.

1. Lee las notas de cada pista del MIDI (con los cambios de tempo).
2. Alinea el MIDI con la grabación comparando la batería del MIDI con la pista de batería separada.
3. Busca los momentos donde un instrumento (violín, órgano...) suena solo o casi solo según el MIDI.
4. Recorta esos momentos de la pista separada indicada (y de la mezcla) a WAV.

Uso:
  python recortes_midi.py MIDI MEZCLA.wav CARPETA_STEMS CARPETA_SALIDA
"""
import os, subprocess, sys, json
import numpy as np
import mido

FF = r"G:\RipXdaw\ffmpeg.exe"
SR = 22050
HOP = 512

# instrumento -> (nombre de la pista en el MIDI, stem de RipX donde suele quedar)
OBJETIVOS = {
    "violin": ("Violin", "other"),
    "organo": ("Church Organ (Classic)", "other"),
    "cuerdas": ("Strings", "other"),
    "cello": ("Cello", "other"),
    "piano": ("Grand Piano", "piano"),
    "sine8bit": ("8-Bit Sine", "other"),
}
BATERIA = "Electric Drum Kit"
# cuánto "ensucia" cada pista al recorte (0 = nada: tiene su propio stem limpio)
PESO_COMPETENCIA = {"Electric Drum Kit": 0.0, "Bass Guitar (Classic)": 0.3,
                    "Distortion Guitar": 0.5, "Dist. Guitar (Classic)": 0.5, "Electric Guitar": 0.5}
VENTANA = 3.0      # segundos de cada recorte


def notas_midi(path, con_fuerza=False):
    """Notas por pista: (inicio, fin, nota) o, con con_fuerza, (inicio, fin, nota, velocity)."""
    m = mido.MidiFile(path, clip=True)
    tempos = []  # (tick, tempo)
    for t in m.tracks:
        tick = 0
        for msg in t:
            tick += msg.time
            if msg.type == "set_tempo":
                tempos.append((tick, msg.tempo))
    tempos.sort()
    if not tempos or tempos[0][0] != 0:
        tempos.insert(0, (0, 500000))
    # tabla tick -> segundo
    tk = np.array([x[0] for x in tempos], dtype=np.int64)
    sec = [0.0]
    for i in range(1, len(tempos)):
        sec.append(sec[-1] + (tempos[i][0] - tempos[i - 1][0]) * tempos[i - 1][1] / 1e6 / m.ticks_per_beat)
    sec = np.array(sec)
    tp = np.array([x[1] for x in tempos])

    def a_seg(tick):
        i = np.searchsorted(tk, tick, side="right") - 1
        return sec[i] + (tick - tk[i]) * tp[i] / 1e6 / m.ticks_per_beat

    pistas = {}
    for t in m.tracks:
        tick, abiertas, notas = 0, {}, []
        for msg in t:
            tick += msg.time
            if msg.type == "note_on" and msg.velocity > 0:
                abiertas.setdefault((msg.channel, msg.note), []).append((tick, msg.velocity))
            elif msg.type in ("note_off", "note_on"):
                lst = abiertas.get((msg.channel, msg.note))
                if lst:
                    ini, vel = lst.pop(0)
                    notas.append((a_seg(ini), a_seg(tick), msg.note, vel) if con_fuerza else (a_seg(ini), a_seg(tick), msg.note))
        if notas:
            pistas[t.name] = sorted(notas)
    return pistas


def cargar(path):
    raw = subprocess.run([FF, "-v", "error", "-i", path, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32)


def envolvente_ataques(x):
    n = 2048
    fr = np.lib.stride_tricks.sliding_window_view(x, n)[::HOP]
    spec = np.log1p(np.abs(np.fft.rfft(fr * np.hanning(n).astype(np.float32), axis=1)))
    flux = np.maximum(np.diff(spec, axis=0), 0).sum(axis=1)
    flux = np.concatenate([[0], flux])
    flux -= np.convolve(flux, np.ones(43) / 43, mode="same")  # quitar tendencia (~1 s)
    return np.maximum(flux, 0)


def mejor_desfase(env, golpes, rango):
    """offset tal que t_grabacion = t_midi - offset."""
    fps = SR / HOP
    n = len(env)
    mejor = (-1, None)
    for off in np.arange(rango[0], rango[1], 1 / fps):
        idx = np.round((golpes - off) * fps).astype(int)
        idx = idx[(idx >= 0) & (idx < n)]
        if len(idx) < 50:
            continue
        s = env[idx].mean()
        if s > mejor[0]:
            mejor = (s, off)
    return mejor[1], mejor[0]


def actividad(notas, t, margen=0.0):
    a = np.zeros(len(t))
    for ini, fin, _ in notas:
        a[(t >= ini - margen) & (t < fin + margen)] += 1
    return a


def main(midi, mezcla, stems, salida):
    os.makedirs(salida, exist_ok=True)
    pistas = notas_midi(midi)
    print("Pistas:", {k: len(v) for k, v in pistas.items()})

    # --- alineación con la batería ---
    drums = cargar(os.path.join(stems, os.path.basename(mezcla)[:-4] + "_drums.wav"))
    env = envolvente_ataques(drums)
    env /= env.std() + 1e-9
    golpes = np.array(sorted(set(round(n[0], 3) for n in pistas[BATERIA])))
    dur = len(drums) / SR
    fin_midi = max(n[1] for v in pistas.values() for n in v)
    off, score = mejor_desfase(env, golpes, (0, fin_midi - dur + 30))
    print(f"Desfase: la grabacion empieza en el segundo {off:.2f} del MIDI (puntaje {score:.2f})")
    # desfase local cada 20 s (la grabación y el MIDI no van exactamente al mismo tempo)
    centros, offs = [], []
    for c in np.arange(15, dur - 15, 20):
        g = golpes[(golpes - off >= c - 15) & (golpes - off < c + 15)]
        if len(g) < 60:
            continue
        o2, s2 = mejor_desfase(env, g, (off - 2.5, off + 2.5))
        if s2 > 1.0:
            centros.append(c); offs.append(o2)
    centros, offs = np.array(centros), np.array(offs)
    if len(offs) >= 3:   # suavizar saltos sueltos
        offs = np.array([np.median(offs[max(0, i - 1):i + 2]) for i in range(len(offs))])
    print("Desfase local (s de grabacion -> s del MIDI):",
          ", ".join(f"{int(c)}s:{o:.2f}" for c, o in zip(centros, offs)))
    with open(os.path.join(salida, "alineacion.json"), "w", encoding="utf-8") as f:
        json.dump(dict(centros=centros.tolist(), desfases=offs.tolist(), global_=off), f)

    def desfase_en(tg):
        return float(np.interp(tg, centros, offs)) if len(offs) else off

    # --- buscar momentos solos ---
    tg = np.arange(0, dur, 0.1)                         # tiempos de la grabación
    t = tg + np.array([desfase_en(x) for x in tg])      # tiempos del MIDI equivalentes
    act = {k: actividad(v, t) for k, v in pistas.items()}
    resumen = {}
    w = int(VENTANA / 0.1)
    for clave, (pista, stem) in OBJETIVOS.items():
        if pista not in act:
            continue
        objetivo = act[pista] > 0
        otros = sum((act[k] > 0) * PESO_COMPETENCIA.get(k, 1.0) for k in act if k != pista)
        candidatos = []
        for i in range(0, len(t) - w, 5):
            if objetivo[i:i + w].mean() >= 0.8:
                candidatos.append((otros[i:i + w].mean(), i))
        candidatos.sort()
        elegidos = []
        for comp, i in candidatos:
            if all(abs(i - e) >= w for _, e in elegidos):
                elegidos.append((comp, i))
            if len(elegidos) == 5:
                break
        resumen[clave] = []
        for k, (comp, i) in enumerate(elegidos, 1):
            j = i + w
            a, b = tg[i], min(tg[j - 1] + 0.1, dur)
            mm = f"{int(a // 60)}m{a % 60:04.1f}s"
            quien = sorted({kk for kk in act if kk != pista and PESO_COMPETENCIA.get(kk, 1.0) > 0
                            and act[kk][i:j].mean() > 0.2})
            notas = sorted({n for (ini, fin, n) in pistas[pista] if ini < t[j - 1] and fin > t[i]})
            base = os.path.join(salida, f"{clave}_{k:02d}_{mm}")
            for src, suf in ((os.path.join(stems, os.path.basename(mezcla)[:-4] + f"_{stem}.wav"), f"_{stem}"),
                             (mezcla, "_mezcla")):
                subprocess.run([FF, "-v", "error", "-y", "-ss", f"{a:.2f}", "-to", f"{b:.2f}", "-i", src,
                                "-af", "afade=t=in:d=0.05,areverse,afade=t=in:d=0.05,areverse",
                                "-c:a", "pcm_s24le", base + suf + ".wav"], check=True)
            info = dict(desde=round(a, 2), hasta=round(b, 2), compite_con=quien,
                        notas=[mido_nombre(n) for n in notas])
            resumen[clave].append(info)
            print(f"{clave} #{k}: {mm} competencia {comp:.1f} | notas {info['notas']} | tambien suena: {quien or 'nada'}")
        if not elegidos:
            print(f"{clave}: no suena en la parte Red")
    with open(os.path.join(salida, "recortes.json"), "w", encoding="utf-8") as f:
        json.dump(dict(desfase_midi=round(off, 2), recortes=resumen), f, ensure_ascii=False, indent=1)


def mido_nombre(n):
    return ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"][n % 12] + str(n // 12 - 1)


if __name__ == "__main__":
    main(*sys.argv[1:5])
