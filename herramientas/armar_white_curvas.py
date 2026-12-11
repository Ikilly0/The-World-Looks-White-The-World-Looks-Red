"""Arma partituras/white_curvas.txt: cómo entran y salen el zumbido y el Sol agudo en White
(para "Escuchar ejemplo"). Al tocar en vivo los dos son libres.

Tiempos en segundos de la app (tiempo 0 = segundo 0,847 de referencia/white/White grabacion.wav).

- Sol agudo: los tiempos que dictó Álvaro escuchando la canción (2026-12-08). Hasta 1:10 lo dibujé
  a mano siguiendo sus palabras; de 1:12 a 1:37 crece junto al zumbido con la forma medida en la
  grabación (+11 dB). 1 = su nivel medio medido en 1:16-1:36.
- Zumbido: la forma medida en la grabación (banda 25-90 Hz), que calza con lo que dictó:
  1:12 nace y crece hasta cortarse de golpe en 1:37,7; 2:05,8 entra en "ondas" (una cada 2 tiempos,
  como un radar) que desde ~2:26 se vuelven constantes y suben hasta el corte de 2:34 (fin de White).
  La intensidad se calcula para que, con el zumbido de la app (entrada.wav + bucle.wav,
  volumen = intensidad²), suene con esa forma.

Uso: python herramientas/armar_white_curvas.py  (necesita numpy, scipy y soundfile)
"""
import os
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfiltfilt

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GRABACION = os.path.join(RAIZ, "referencia", "white", "White grabacion.wav")
ZUMBIDO = os.path.join(RAIZ, "muestras", "zumbido")
SALIDA = os.path.join(RAIZ, "partituras", "white_curvas.txt")
DESFASE = 0.847          # segundo de la grabación que es el tiempo 0 de la app

# Sol agudo (tiempo de la app, volumen). Lo que dijo Álvaro:
SOL = [
    (11.0, 0.0), (13.0, 0.6),                     # 0:11 entra, muy bajito
    (24.5, 0.6), (25.5, 0.05),                    # 0:25 se silencia
    (27.0, 0.05), (29.0, 0.6),                    # 0:27 empieza de nuevo, suave
    (32.5, 0.6), (33.2, 0.15), (34.5, 0.6),       # 0:33 cae la nota: baja un poco y vuelve
    (38.5, 0.6), (39.3, 0.05), (40.0, 0.05), (42.0, 0.6),   # 0:39 se silencia, 0:40 vuelve (con el violín)
    # 2026-12-10, Álvaro escuchando White completo: "0:50 a 1:00 mucho más bajito" -> 0,15 desde 0:51 hasta el final
    (50.0, 0.6), (51.0, 0.15), (60.0, 0.15), (68.0, 0.15), (70.0, 0.0),   # 1:10 nada
]
# 1:12-1:37: crece con el zumbido. Antes seguía el nivel medido en la grabación (saltaba a 0,6 en 3 s y llegaba a 2,1);
# 2026-12-10, Álvaro: "1:16 parte muy abrupto, tiene que subir más gradualmente y no llegar a un volumen tan alto"
# -> sube como x² (lento al principio) hasta 1,0 justo antes del corte (aprobado de oído en "White completo v2").
SOL_CRECE = [(72.2, None)] + [(round(72.2 + k, 2), 20 * np.log10(max(1e-6, (k / 25.4) ** 2))) for k in range(1, 26)]
CORTE_1 = 97.70          # el zumbido (y el Sol) se cortan de golpe
INICIO_1 = 71.9
INICIO_2 = 125.80        # entran las ondas (de golpe)
CONSTANTE_2 = 145.5      # desde aquí la forma se suaviza (ya no hay ondas)
CORTE_2 = 154.0          # fin de White


def banda_grave(x, sr):
    return sosfiltfilt(butter(4, [25, 90], "bandpass", fs=sr, output="sos"), x)


def nivel_db(x, sr, centros, ventana):
    out = []
    for c in centros:
        s = x[max(0, int((c - ventana / 2) * sr)):int((c + ventana / 2) * sr)]
        out.append(20 * np.log10(np.sqrt(np.mean(s ** 2)) + 1e-12))
    return np.array(out)


def main():
    y, sr = sf.read(GRABACION)
    y = banda_grave(y.mean(axis=1), sr)

    # forma del zumbido en la app con intensidad 1: entrada.wav (8 s que crecen) y después bucle.wav
    e, sre = sf.read(os.path.join(ZUMBIDO, "entrada.wav"))
    b, srb = sf.read(os.path.join(ZUMBIDO, "bucle.wav"))
    ref_bucle = 20 * np.log10(np.sqrt(np.mean(banda_grave(b, srb) ** 2)))
    pe = np.arange(0.25, len(e) / sre, 0.25)
    de = nivel_db(banda_grave(e, sre), sre, pe, 1.0) - ref_bucle
    largo_entrada = len(e) / sre

    def forma_app(seg_desde_inicio, inicio):
        if inicio >= INICIO_2 or seg_desde_inicio >= largo_entrada:   # las ondas parten directo en el bucle
            return 1.0
        return 10 ** (np.interp(seg_desde_inicio, pe, de) / 20)

    pasos = []
    for a, b2, ventana in [(INICIO_1, CORTE_1, 2.0), (INICIO_2, CONSTANTE_2, 0.4), (CONSTANTE_2, CORTE_2, 1.5)]:
        t = np.arange(a, b2, 0.1 if ventana < 1 else 0.25)
        pasos.append((t, nivel_db(y, sr, t + DESFASE, ventana)))
    tiempos = np.concatenate([p[0] for p in pasos])
    db = np.concatenate([p[1] for p in pasos])
    maximo = db[tiempos >= INICIO_2].max()        # el punto más fuerte de White = intensidad 1

    lineas = ["# Curvas de White para el ejemplo (herramientas/armar_white_curvas.py). tiempo de la app (s), valor",
              "# zumbido: intensidad 0..1 | sol: volumen del Sol agudo (1 = nivel medido en 1:16-1:36) | 2026-12-10 (Álvaro): desde 2:06 el zumbido sube parejo hasta el corte de 2:34 (sin las ondas)",
              f"zumbido_bucle_desde {INICIO_2 - 1.0:.2f}"]
    for (t0, inicio, fin) in [(None, INICIO_1, CORTE_1), (None, INICIO_2, CORTE_2)]:
        m = (tiempos >= inicio) & (tiempos < fin)
        lineas.append(f"zumbido {inicio - 0.05:.2f} 0")
        # las ondas: 0,2 s antes, porque el zumbido de la app se suaviza 50 ms y la medición usa ventanas
        # (medido: así los picos calzan con la grabación)
        adelanto = 0.2 if inicio >= INICIO_2 else 0.0
        for t, d in zip(tiempos[m] - adelanto, db[m]):
            a = 10 ** ((d - maximo) / 20)
            inten = min(1.0, np.sqrt(a / forma_app(t + adelanto - inicio, inicio)))
            lineas.append(f"zumbido {t:.2f} {max(inten, 0.02):.3f}")
        lineas.append(f"zumbido {fin:.2f} 0")

    for t, v in SOL:
        lineas.append(f"sol {t:.2f} {v:.3f}")
    for t, d in SOL_CRECE:
        lineas.append(f"sol {t:.2f} {0.0 if d is None else 10 ** (d / 20):.3f}")
    lineas.append(f"sol {CORTE_1:.2f} 0")

    # 2026-12-10 (Álvaro, escuchando White): "en vez de hacer pulsos, que el hum suba lentamente hasta el final".
    # Las ondas medidas (2:05,8-2:34) se cambian por una subida pareja: 15 % en 2:06 -> 95 % en 2:33,9, corte en 2:34.
    lineas = [l for l in lineas if not (l.startswith("zumbido ") and 125.0 <= float(l.split()[1]) <= CORTE_2 + 0.01)]
    sube = ["zumbido 125.95 0"] + [f"zumbido {t:.2f} {0.15 + 0.80 * (t - 126.0) / (153.9 - 126.0):.3f}"
                                   for t in np.arange(126.0, 153.9, 0.5)] + ["zumbido 153.90 0.950", f"zumbido {CORTE_2:.2f} 0"]
    i = max(k for k, l in enumerate(lineas) if l.startswith("zumbido ")) + 1
    lineas = lineas[:i] + sube + lineas[i:]
    with open(SALIDA, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lineas) + "\n")
    print("listo:", SALIDA, len(lineas), "líneas; máximo del zumbido", round(maximo, 1), "dB")


if __name__ == "__main__":
    main()
