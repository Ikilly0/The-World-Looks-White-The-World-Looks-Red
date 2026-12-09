"""Arma la partitura completa del órgano de The World Looks Red (partituras/red_organo.txt).

El MIDI no trae todo el órgano en su pista "Church Organ (Classic)". Comparando con la
grabación (y con lo que escuchó Álvaro) se corrige así:
  1. Pista del órgano del MIDI, tal cual.
  2. En 0:42-1:24 y 3:33-4:15 el órgano toca el ARPEGIO de la pista "Grand Piano" del MIDI
     principal (en la grabación se oye ahí, no en el piano). Lo eligió Álvaro el 2026-12-09
     escuchando `referencia/escuchar/red_3m33/`. El "jueguito" en octavas que estaba antes en
     esos tramos es el VIOLÍN (no el órgano): se quitó de aquí (COMPASES_JUEGUITO vacío).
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
COMPASES_JUEGUITO = []                     # antes [(17, 33), (81, 97)]: era el violín (Álvaro, 2026-12-09)
TRAMOS_ARPEGIO = [(42.0, 85.0), (212.7, 255.6)]   # tiempo de partitura: arpegio del "Grand Piano" principal
FUERZA_ARPEGIO_RAPIDO = 100   # notas más agudas (Do4-Do6): no las tapa el bajo
FUERZA_ARPEGIO = 127   # con 58 quedaba 22 dB bajo la mezcla y no se oía (Álvaro, 2026-12-09); 127 = +10 dB, como la prueba 5 que eligió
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

# Arpegio (2026-12-09): las notas de la pista "Grand Piano" del MIDI principal en esos tramos, a la fuerza del órgano.
cambios["arpegio"] = 0
for a, d, n, v in de_la_cancion("Grand Piano"):
    if not any(x0 <= a < x1 for x0, x1 in TRAMOS_ARPEGIO):
        continue
    clave = ("arpegio", round(a, 3), n)
    if clave in vistas:            # el MIDI repite notas (p. ej. 44,16/55 dos veces)
        continue
    vistas.add(clave)
    notas.append((a, d, n, FUERZA_ARPEGIO))
    cambios["arpegio"] += 1

# Arpegio rápido de 0:20,8-0:42,2 y 3:11,5-3:32,8 (2026-12-09, Álvaro: "el arpegio lo hacía el órgano"): son las notas
# de 0,11 s del piano de "THE WORLD LOOKS RED.mid"; armar_piano_wlr.py las saca del piano y aquí las toca el órgano.
from armar_piano_wlr import notas_arpegio_rapido
cambios["arpegio_rapido"] = 0
for a, d, n, v in notas_arpegio_rapido():
    notas.append((a, d, n, FUERZA_ARPEGIO_RAPIDO)); cambios["arpegio_rapido"] += 1

notas.sort()
# Al final de una bajada, la nota donde "aterriza" a veces viene cortita (0,22 s) y se vuelve a tocar al tiro, más
# larga: suena como un tropiezo (lo notó Álvaro, 2026-12-09: el Fa de 1:11,3 y su repetición en 4:01,9). Se unen
# en una sola nota larga: misma altura, la primera de 0,25 s o menos, la segunda pegada y de 0,5 s o más.
unidas = 0
for i in range(len(notas)):
    if notas[i] is None: continue
    a, d, n, v = notas[i]
    # en el jueguito agudo (0:42-1:26 y 3:33-4:16) también las de hasta 0,7 s: el Fa de 0:49,5 se volvía a tocar en
    # 0:50,17 y Álvaro la oía cortada (2026-12-09); lo mismo en 3:40
    jueguito = (42.0 <= a < 86.0 or 212.0 <= a < 256.5) and n >= 60
    if d > (0.7 if jueguito else 0.25): continue
    for j in range(len(notas)):
        if j == i or notas[j] is None: continue
        a2, d2, n2, v2 = notas[j]
        if n2 == n and abs(a2 - (a + d)) < 0.02 and d2 >= 0.5:
            notas[i] = (a, round(a2 + d2 - a, 3), n, v); notas[j] = None; unidas += 1; break
notas = [x for x in notas if x is not None]
notas.sort()
print("notas unidas al final de una bajada:", unidas)
with open(SALIDA, "w", encoding="utf-8", newline="\n") as f:
    f.write(f"# Órgano completo (herramientas/armar_organo.py) | {len(notas)} notas | tiempos desde el segundo {DESDE} del MIDI\n")
    for a, d, n, v in notas:
        f.write(f"{a:.3f} {d:.3f} {n} {v}\n")
print(f"{len(notas)} notas: {cambios['organo']} de la pista del órgano, {cambios['violin']} pasadas desde el violín, "
      f"{cambios['acordes']} notas largas convertidas en acordes, {cambios['jueguito']} del jueguito agudo, {cambios['arpegio']} del arpegio, {cambios['arpegio_rapido']} del arpegio rápido")
