"""Arma la partitura completa del órgano de The World Looks Red (partituras/red_organo.txt).

El MIDI no trae todo el órgano en su pista "Church Organ (Classic)". Comparando con la
grabación (y con lo que escuchó Álvaro) se corrige así:
  1. Pista del órgano del MIDI, tal cual.
  2. El órgano agudo de 0:42-1:24 y 3:33-4:15 (el "jueguito" en octavas): se saca de la
     pista "Violin" de otro MIDI (Downloads/Heaven Pierce Her - The World Looks Red.mid),
     compases 17-32 y 81-96. Lo eligió Álvaro escuchándolo en FL.
  3. Las notas largas sueltas de 4:58-5:19 y 5:40-6:02 se cambian por el acorde grave que
     suena en la grabación (fundamental una octava más abajo), medido en el stem "piano".

Uso: python armar_organo.py
"""
from pathlib import Path
from recortes_midi import notas_midi

MIDI = r"C:/Users/IKILL/Desktop/UC/Orquestra de laptops/keyboard-instruments/songs/The World Looks White - The World Looks Red.mid"
DESDE = 160.5                      # segundo del MIDI donde empieza The World Looks Red
SALIDA = Path(__file__).resolve().parent.parent / "partituras" / "red_organo.txt"

# Álvaro pidió NO pasar notas del violín al órgano: él va a dictar esas partes.
PARTES_DEL_VIOLIN = []           # antes: [(42.0, 84.5), (212.7, 255.2)]
# Los acordes graves también los va a dictar Álvaro; por ahora quedan las notas del MIDI.
TRAMOS_ACORDES = []              # antes: [(298.0, 319.0), (340.0, 362.0)]
OTRO_MIDI = r"C:/Users/IKILL/Downloads/Heaven Pierce Her - The World Looks Red.mid"
COMPASES_JUEGUITO = [(17, 33), (81, 97)]   # [desde, hasta) en compases de ese MIDI
DESFASE_OTRO = 0.5                         # segundos que ese MIDI va adelantado a la canción
FUERZA_JUEGUITO = 58                       # la fuerza típica del órgano (el MIDI trae 50 parejo)
# nota larga del MIDI -> acorde que suena en la grabación
ACORDES = {
    60: [48, 55, 60, 63, 67, 68],   # Do: Do3 Sol3 Do4 Mib4 Sol4 Lab4
    59: [47, 59, 63, 66, 68],       # Si: Si2 Si3 Re#4 Fa#4 Sol#4
    58: [46, 53, 58, 67],           # Sib: Sib2 Fa3 Sib3 Sol4
    57: [45, 52, 57, 61],           # La: La2 Mi3 La3 Do#4
    62: [50, 62, 65, 70],           # Re: Re3 Re4 Fa4 Sib4
    63: [51, 58, 63, 67],           # Mib: Mib3 Sib3 Mib4 Sol4
}

pistas = notas_midi(MIDI, con_fuerza=True)


def de_la_cancion(pista):
    return [(a - DESDE, b - a, n, v) for (a, b, n, v) in pistas[pista] if a >= DESDE - 0.01]


notas = []
cambios = {"organo": 0, "violin": 0, "acordes": 0}
for a, d, n, v in de_la_cancion("Church Organ (Classic)"):
    largo_en_tramo = d > 2 and any(x0 <= a < x1 for x0, x1 in TRAMOS_ACORDES)
    if largo_en_tramo and n in ACORDES:
        for m in ACORDES[n]:
            notas.append((a, d, m, v))
        cambios["acordes"] += 1
    else:
        notas.append((a, d, n, v))
        cambios["organo"] += 1

vistas = set()
for a, d, n, v in de_la_cancion("Violin"):
    if not any(x0 <= a < x1 for x0, x1 in PARTES_DEL_VIOLIN):
        continue
    clave = (round(a, 3), n)
    if clave in vistas:            # el MIDI repite la misma nota dos veces
        continue
    vistas.add(clave)
    notas.append((a, d, n, v))
    cambios["violin"] += 1

# Órgano agudo (el "jueguito" en octavas), elegido por Álvaro en FL el 2026-11-26: viene
# de la pista "Violin" del OTRO MIDI (igual a su pista "Strings"), solo en los compases
# 17-32 y 81-96. Ese MIDI va a 90 BPM y su tiempo = canción + 0,5 s.
cambios["jueguito"] = 0
segundo_compas = lambda c: (c - 1) * 4 * 60 / 90
for a, b, n, v in notas_midi(OTRO_MIDI, con_fuerza=True)["Violin"]:
    if not any(segundo_compas(c0) - 0.01 <= a < segundo_compas(c1) - 0.01 for c0, c1 in COMPASES_JUEGUITO):
        continue
    clave = ("jueguito", round(a, 3), n)
    if clave in vistas:            # el MIDI repite la misma nota dos veces
        continue
    vistas.add(clave)
    notas.append((a - DESFASE_OTRO, b - a, n, FUERZA_JUEGUITO))
    cambios["jueguito"] += 1

notas.sort()
with open(SALIDA, "w", encoding="utf-8", newline="\n") as f:
    f.write(f"# Órgano completo (herramientas/armar_organo.py) | {len(notas)} notas | tiempos desde el segundo {DESDE} del MIDI\n")
    for a, d, n, v in notas:
        f.write(f"{a:.3f} {d:.3f} {n} {v}\n")
print(f"{len(notas)} notas: {cambios['organo']} de la pista del órgano, {cambios['violin']} pasadas desde el violín, "
      f"{cambios['acordes']} notas largas convertidas en acordes, {cambios['jueguito']} del jueguito agudo")
