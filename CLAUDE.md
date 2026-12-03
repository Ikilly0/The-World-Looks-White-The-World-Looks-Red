# Orquesta de Laptops: app en ChucK

## Contexto
- Proyecto de **Álvaro** para el ramo **Orquesta de Laptops** de la universidad.
- Presentación grupal: tocar en vivo *The World Looks Red* y *The World Looks White* (Heaven Pierce Her, soundtrack de ULTRAKILL).
- Cada integrante toca desde su laptop. **Álvaro no tiene teclado MIDI**: se toca con el teclado del computador (el MIDI queda como opción para quien tenga uno).
- "T1" es la **Tarea 1 (propuesta de obra)** del ramo, no un aparato.
- Álvaro ya tiene una app en Python, **Keyboard Instruments**: `C:\Users\IKILL\Desktop\UC\Orquestra de laptops\keyboard-instruments` (repo GitHub `Ikilly0/ORQUESTRA-DE-LAPTOS`). Toca temas desde MIDI con el teclado del computador, notas que caen, síntesis propia, red Wi-Fi, y ya incluye The World Looks White/Red y el Menacing Hum. Álvaro eligió seguir **también** con esta versión en ChucK; usar esa app como referencia de lo que ya existe.
- Sistema: Windows 10/11. Interfaz de audio Focusrite instalada (Focusrite Control).
- Pendiente de confirmar con Álvaro: cuántos integrantes son, quiénes tienen teclado MIDI y la fecha de la presentación.

## Sonidos que hay que lograr
- **Drone / zumbido**: nace del silencio, gana intensidad y luego desaparece. Debe poder controlarse en vivo con una perilla del T1 y/o con envolventes lentas.
- **Violín de notas cortas** (spiccato / staccato), rápido y responsivo.
- Además, a pedido de Álvaro: órganos, violines, cellos, cajas musicales, xilófono, vibráfono, pads, synths y coros.

## Forma de trabajar
- Álvaro escucha sonidos de referencia en **FL Studio** (versión oficial en modo trial, con FLEX) y pide que se recreen en ChucK.
- Los sonidos de FLEX/FL Studio son **solo de referencia**. No hay que extraer ni copiar samples ni motores de FL o FLEX dentro de la app (lo prohíbe la licencia de Image-Line).
- **Prioridad número uno: latencia baja y respuesta inmediata al tocar.** Por eso se descartó una app web y se eligió ChucK.
- Probar siempre corriendo `chuck` de verdad y revisar la salida antes de dar algo por terminado.

## App principal (desde 2026-11-26)
- `app.ck` + `lib/` con ChuGL (ventana, UI ImGui, notas que caen). Se abre con `tocar.bat`, que pasa la IP local como argumento.
- Requisitos de Álvaro: interfaz amigable; todos descargan desde GitHub; menú Tocar → elegir instrumento; cada instrumento con su forma de tocar (órgano: teclas que caen tipo Synthesia, teclado del PC o MIDI; zumbido: arrastrar mouse/trackpad para la intensidad, sin MIDI); salas por Wi-Fi (OSC, puertos 47900/47901).
- Instrumentos listos: Órgano (aditivo, `lib/organo.ck`, partitura `partituras/red_organo.txt`) y Zumbido.
  - Órgano aprobado por Álvaro (2026-11-26). Síntesis propia ajustada midiendo el preset de referencia Harmless "Church Organ NUC" (`referencia/fl_organo2.wav`). Para comparar: `chuck --silent pruebas/comparar_organo.ck` → `referencia/ck_organo.wav`.
  - Las voces se crean una vez y se reutilizan: en ChucK, los UGens creados por un shred se desconectan cuando ese shred termina, y eso sonaba como click.
  - Modo juego (`lib/juego.ck`, 2026-11-26): suena el MIDI completo, pero se toca una versión simplificada. Un acorde es 1 tecla; un pasaje rápido es 1 tecla por frase (máximo 2 compases); las frases de más de 1,5 s son combo de 2 teclas vecinas. Resultado: 626 notas → 89 presiones. Teclas: fila de números `` ` `` a `=`; con "2 filas" se suma Q…] en zigzag por posición física (` 1 Q 2 W …), nunca hay salto de P a 1. Prueba: `chuck --silent pruebas/prueba_juego.ck`.
  - La partitura ahora trae una 4.ª columna con la velocity (`herramientas/exportar_partitura.py`).
  - `partituras/red_organo.txt` se genera con `herramientas/armar_organo.py`. Trae la pista del órgano del MIDI (626 notas) más el órgano agudo ("jueguito" en octavas) de 0:42–1:24 y 3:33–4:15, sacado de la pista "Violin" del **otro** MIDI (`Downloads\Heaven Pierce Her - The World Looks Red.mid`, 90 BPM, tiempo = canción + 0,5 s), compases 17–32 y 81–96. Álvaro lo eligió escuchándolo en FL (2026-11-26). Total: 866 notas → 175 presiones. No agregar otras notas de pistas Violin sin que lo pida. Falta el órgano grave de 4:58–6:02 (lo va a dictar él). En FL, el preset Harmless "Church Organ NUC" trae un portamento escondido (perilla Pitch → time, -890 ms): con notas en octavas la aguda se desliza desde la grave. Se arregla con time = 0. Según él, en la obra hay 2 órganos (grave y agudo) y un piano.
  - Canción de fondo para practicar: `referencia/fondo_red.wav` (44,1 kHz, no se sube). Medido golpe a golpe con la batería (stem de RipX vs MIDI): va 0,058 s detrás del MIDI hasta ~5:29 y 0,098 s después (la grabación "pierde" 40 ms entre 5:25 y 5:40). La app lo corrige (`DESFASE_FONDO`, `SALTO_FONDO`). En FL: `Acompanamiento bateria bajo guitarra v2.wav` (stems batería+bajo+guitarra, 0,442 s de silencio al inicio y 40 ms cortados en 5:29) calza con el MIDI en FL (tiempo FL = canción + 0,5 s).
  - Álvaro pidió copiar el sonido de FL con un cambio mínimo; se rechazó (sigue siendo copia). La síntesis propia guiada por mediciones sí vale.
- Piano (rehecho 2026-11-27, falta que Álvaro lo pruebe): `lib/piano.ck`, partitura `partituras/red_piano.txt` (951 notas → 221 presiones), generada con `herramientas/armar_piano_partitura.py`: pista "Grand Piano" del MIDI principal + el arpa ("Concert Harp") de `Downloads\THE WORLD LOOKS RED.mid` en los compases 1-16 (la "campana" del tiempo 3, trae el Mib del acorde), tocada por el mismo piano.
  - El piano de ese MIDI nuevo está mal ubicado (toca en 9-16 y 73-80, donde en la grabación el piano calla, y nada en 17-32 / 81-96). Medido con el stem de piano. Por eso la base sigue siendo el MIDI principal.
  - Referencia de sonido elegida: FLEX "KEY Grand Piano" (Core Pianos), render en `referencia/escuchar/pianos/FLEX Grand Piano.wav`. Medido en compases 17-32: ChucK queda en estéreo 0,50 (ref 0,50) y bandas 0-250/250-500/500-1k/1-2k/2-4k ≈ 65/30/1,8/2,8/0,5 % (ref 68/26/3,6/1,7/0,5).
  - Muestras: Steinway B de VCSL (CC0), capa de fuerza media (velocity 80), estéreo, 4 s, en `muestras/piano/` (23 MB, sí van al repo: excepción en `.gitignore`). Se regeneran con `herramientas/armar_piano.py`. Cuerpo: LPF 400 Hz en paralelo (graves 0,5). Tiritón, chorus y brillo quedan en 0 por defecto (se suben en el panel).
  - Álvaro probó en FL los pianos CC0 (Kawai, Steinway, uprights) y FL Keys: le sonaban "mood". El original suena a vidrio/cerámica y "tiritón". Medido en el stem de RipX: muy abierto en estéreo y con armónicos que laten (dos pianos apenas desafinados + chorus) y más agudos que un piano suave.
  - Por eso cada nota suena 2 veces (± `tiritonCents`/2), con chorus estéreo y realce de agudos. Con brillo 0,5 el espectro calza con el original (bandas 0-500/500-1500/1500-3000 Hz ≈ 75/14/8,7 %). Panel: volumen, cents, 2.º piano, chorus, brillo, sala.
  - El MIDI trae el piano muy suave (velocity ~44): `FACTOR_FUERZA` 1,8.
  - ChucK no lee FLAC. SndBuf comparte en memoria un mismo archivo cargado varias veces, y `read` de un archivo ya cargado tarda ~0,02 ms.
  - Prueba: `chuck --silent pruebas/prueba_piano.ck` → `pruebas/prueba_piano.wav`.
  - 2026-11-27: Álvaro probó el piano de la app y no le convenció ("muy malo"). Pidió pianos profesionales de FL como referencia, para después construir hacia ellos en ChucK. El modo simplificado del piano ya existe (213 presiones).
  - En FLEX está instalado "Core Pianos" (los packs Austrian Grand / Essential Pianos no). Kontakt no tiene pianos. Se grabaron 9 presets tocando la pista Grand Piano (fuerza ~80), solo el piano y la canción completa, en `referencia/escuchar/pianos/`: Steinway D, Yamaha C7, Bosendorfer, Stage Grand, Grand Piano, Close Grand, Vibra Piano Mix, Westworld, Electric Piano Bright. Referencia: `referencia/escuchar/piano original (stem) 0m00-0m22.wav`.
  - Medidos contra el stem (0:01–0:20): todos son más oscuros que el original (1,5–6 kHz ≈ 1,5–3 % vs 11 %). El más cercano en conjunto es Stage Grand (estéreo 0,60 vs 0,65). Falta que Álvaro elija de oído.
  - FL trial no reabre proyectos: por eso las comparaciones quedan en WAV.
- Cello (pendiente de hacer en ChucK): referencia elegida por Álvaro (2026-11-27) = FLEX, biblioteca General MIDI, preset **"Cello"**, con sus ajustes: EQ Low/Mid/Hi 50 %, Chorus/Tremolo/Trem. Rate/Vibrato/Vib. Rate 0 %, Post filter Low pass 12 cutoff 77 % res 100 %, Delay (True stereo) time 0:1 mix 52 % feedback 16 % color 49 %, Reverb size 50 % mix 0 % color 10 % decay 34 %, Limiter pre 60 % mix 50 %, envolventes en ~0 %. (Valores leídos del hint de FL.)
- Nota larga del comienzo (C5 → B4 → D5 en nombres de FL, con "vibrato fantasioso"): en el MIDI `Downloads\The World Looks Red MIDI v6.mid` (versión corta, 170,7 s, mismo compás de 2,67 s) suena en el compás 1 como **Trem. Strings** (C5+G5), **Tubular Bells** repitiendo C6+G5 cada 0,08 s durante 0–21 s (un "trémolo" de campanas), **Church Bells** (C6, B5, D6, un golpe por compás), Violin y Overdrive Guitar (C5+G4) y **Square Wave** en C3. Ese MIDI v6 también trae Contrabass, Music Box (0–107 s), Church Organ L/R, Str. Ensemble y guitarras con trémolo. Falta que Álvaro elija de oído.
- App "The World Looks White / The World Looks Red" (2026-11-27): la pantalla de elegir tiene **Sección 1 (White)** y **Sección 2 (Red)**. Red tiene 6 instrumentos en modo juego: Órgano (175 presiones), Violín (255), Piano (221), Cello (126), Guitarra (201), Batería (158). Partituras `partituras/red_{cello,guitarra,bateria}.txt` exportadas del MIDI principal (pistas "Cello", "Distortion Guitar", "Electric Drum Kit", `--desde 160.5`). White: el MIDI principal NO trae notas de White (solo el Menacing Hum), así que la sección 1 por ahora es solo el Zumbido, con un botón "Pasar a la sección 2". Para White hay trabajo previo en `Desktop\UC\Orquestra de laptops\herramientas-audio` (grabaciones de Álvaro de White por partes y notas medidas de la melodía de golpes, 66 BPM). El mp3 `Downloads\Heaven_Pierce_Her_-_The_World_Looks_White_The_World_Looks_Red_(mp3.pm).mp3` dura 322 s y Red empieza ahí en 125,9 s (no calza con el MIDI, donde White dura 160,5 s).
  - White: Álvaro escribe él mismo el MIDI de la caja musical en FL (2026-11-27). Sonido elegido: `Downloads\DSoundFontV4.sf2` (580 MB, "DSoundFont V4.94"), preset **Music Box** (banco 0, programa 10, el único Music Box del SF2), en Fruity SoundFont Player, tempo 66 BPM.
  - **FL nombra las octavas una más arriba**: el "C5" de FL es el MIDI 60. Cuando Álvaro dice una nota (p. ej. "Re#5"), es en nombres de FL.
  - FL trial no exporta MIDI (piano roll → Export as MIDI en gris; File → Export → MIDI sale vacío) y el .flp guardado no trae las notas legibles. Las notas se leyeron del piano roll en pantalla.
  - DSoundFont V4 es **CC0 / Public Domain** (lo dice su campo de licencia), así que sus muestras sí van en la app: `muestras/musicbox/` (6,4 MB), hechas con `herramientas/armar_muestras_sf2.py` (+ `herramientas/sf2.py`, lector de .sf2).
  - Caja musical en la app (instrumento 6, Sección 1): `partituras/white_musicbox.txt` (frase de 32 negras ×2 = 66 notas, 64 presiones), generada por `herramientas/armar_white_musicbox.py`. Tiempo 0 = segundo 0,847 de la grabación de Álvaro (`Videos\2026-11-26 17-23-54.mkv`, audio en `referencia/white/`); la primera nota cae en 10,268 s (≈ 2 compases y ¾ de intro). Fondo: `referencia/fondo_white.wav` (sin desfase). Medido: ChucK calza con la grabación (0,00 s). Después de las 2 vueltas (~1:08) entra una nota continua (Re#6 en nombres de FL), todavía no está.
  - La obra se toca de corrido (pedido de Álvaro, 2026-11-27): la pantalla de elegir tiene dos columnas (instrumento de la sección 1 / de la sección 2) y un solo botón **Tocar**. Al llegar a `LARGO_WHITE` (155 s: en la grabación la música de White se corta ahí) la app pasa sola a Red (`pasarARed`), sin parar; en sala todos cambian en el mismo segundo. Zumbido en White también tiene Empezar y reloj. En modo solo: "Empezar directo en Red" y "Saltar a Red" para practicar.
  - Prueba: `chuck --silent pruebas/prueba_white.ck` → `pruebas/prueba_white.wav` (caja + grabación) y `prueba_white_sola.wav`.
  - Sección 1 ofrece (2026-11-27): Caja musical / **Violín (en preparación)** / Zumbido (`NOMBRE_SECCION1`, `instSeccion1` 0/1/2). Si se elige el violín, en vez de Tocar sale un aviso (salvo "Empezar directo en Red").
  - Quedó pendiente (2026-11-28, Álvaro sigue al día siguiente):
    - **Violín de White** (lo próximo): faltan sus notas y su sonido. Preguntarle la referencia (FL o la grabación) y las notas antes de sintetizar.
      - Álvaro lo describe como trémolo de arco: el arco va y viene muy rápido (muchos golpes por segundo) en cada nota.
      - 2026-11-28: en FL quedó un proyecto (sin guardar) a 66 BPM. Pista 1: `White grabacion (desde la primera nota).wav` en el compás 1. Pista 2: Pattern 1 con el mismo MIDI de ejemplo en 7 canales gratis de Image-Line o CC0. Solo suena Violin; los otros 6 están silenciados.
        - FLEX General MIDI: Violin, Fiddle, Tremolo Strings, Pizzcato Strings, Strings 1.
        - FL "Strings Solo" (DirectWave, son muestras "VRZ Full Strings").
        - DSoundFont V4 "Iowa Violin Lite" (programa 40, CC0: se podría usar en la app).
        - FLEX "Core Strings" es gratis pero no está descargado.
      - Dónde suena (lo dijo Álvaro, compases de FL con la grabación en el compás 1): entra en el 12, antes del 15 ya no suena, vuelve suave del 16 al 17 y se desvanece del 17 al 19.
        - Medido comparando con la 1.ª vuelta de la caja: son acordes que siguen la armonía: La♭ (12), Sol (13–14,5), Si♭ (16), Do con Re (17–18,5). Suenan unos 30 cents más alto que la caja.
        - Trémolo: unos 9,5 golpes/s (2026-12-01, medido en los parciales que solo tiene el violín: picos 8,8 / 9,8 / 9,5 Hz; la medida anterior de ~12 era menos confiable). En FL a 66 BPM eso es Chop en 1/32 (8,8 golpes/s) sobre un preset sostenido. Además hay un vaivén lento de 3–4 Hz.
        - A Álvaro, STR All Tremolo le suena muy rápido. Sus muestras vienen cifradas dentro del .flex2pack: no medirlas ni extraerlas.
      - La línea aguda de notas largas que se desliza (G#6 → G6 → A#6 … desde el compás 3) **no es el violín**: es otro sintetizador que también hay que hacer más adelante.
      - Álvaro escribe él mismo el MIDI del violín. Yo solo preparo el sonido.
        - Quiere una nota continua que ya traiga el vaivén, no notas repetidas.
        - No le gustó VSCO SViolinTrem. Quiere un violín de FL.
      - FLEX "Core Strings" descargado (2026-11-28). Su único trémolo es de sección:
        - "STR All Tremolo" y "STR All Tremolo Alt" (muestras StrEnsTrem, C3–G#7).
        - "STR X Fade Harm - Sus - Trem" pasa de armónicos a sostenido y a trémolo con la rueda de modulación.
        - El violín solo ("STR Solo Violin Sustain") no trae trémolo.
        - Son muestras de Image-Line: solo de referencia, no van en la app.
      - **En la app (2026-12-01)**: el sonido va en ChucK, no en FL. Álvaro escribe en FL dónde van las notas y cuáles son; yo las paso a la app.
        - Para cambiar de nota sin cortar, Álvaro hace una sola nota y le dibuja el pitch hacia la nota de abajo. También dibuja el volumen ("Channel volume").
        - El FL trial no exporta MIDI: hay que leer la pantalla (solo capturas, sin clics) o que él lo dicte.
        - Su proyecto de FL está a **130 BPM**, con la grabación "desde la primera nota" en el compás 1 (= segundo 3,1 de la grabación).
        - Tiempo de la app = segundo en FL + 2,253 s (el tiempo 0 de la app es el segundo 0,847 de la grabación).
      - Sonido elegido por Álvaro (2026-12-01): opción **B**, violines + violas de VSCO grabados haciendo trémolo (CC0).
        - Muestras en `muestras/violines_trem` ("ViolinEnsTrem") y `muestras/violas_trem` ("ViolaEnsTrem"), 15 + 17 MB.
        - Se arman con `armar_muestras.py --fuerza 90 --duracion 8` (violines `--desde 55 --hasta 90`, violas `--desde 48 --hasta 90`).
        - Comparación: `pruebas/comparar_tremolos.ck` → `tremolo_A_violines.wav` / `tremolo_B_violines_y_violas.wav`.
        - Descartados: mi trémolo sintético sobre violines sostenidos ("es cualquier sonido") y DSoundFont "Tremolo Strings".
      - `lib/violin_tremolo.ck` (clase `ViolinTremolo`): dos `Muestreador` juntos, sin eco, sala 0,10.
        - Lee `partituras/white_violin_curvas.txt` (`vol t valor` / `pitch t semitonos`) y las aplica con `aplicarCurvas(t)`. La app lo hace cada 5 ms con el tiempo de la canción.
      - `lib/muestreador.ck` ganó dos cosas, apagadas por defecto (el cello y la caja musical no cambian):
        - **bucle**: dos lectores por voz y fundido cruzado desde `bucleDesde` (2 s), empezando antes del final suave de 0,8 s. Así las notas duran más que la muestra.
        - **bend(semitonos)**: cambia el pitch de lo que está sonando.
      - `herramientas/armar_white_violin.py` guarda en NOTAS los datos del pattern de Álvaro (compás de inicio a 130 BPM, largo, nota, curvas) y escribe `partituras/white_violin.txt` y `white_violin_curvas.txt`.
        - Primera nota (leída de la pantalla, 2026-12-01): G#5. En el pattern empieza en 5,375 y dura 9,875 compases.
        - En el Playlist empieza en el compás ~20,6 a 130 BPM: ~36,2 s de FL = 38,44 s de la app.
        - Volumen: entra suave, máximo de 3,07 a 5,09 compases, 0 en 7,6. Coincide con el violín real medido (máximo 41,8–45,4 s FL).
        - Álvaro: la nota entra suave fuera de un tiempo fijo; hay que respetar su posición exacta, no redondear a compases.
        - **Pitch en vivo** (pedido de Álvaro, 2026-12-03): no va escrito. En la app, mientras suena, arrastrar el mouse o trackpad en la zona de juego baja hasta medio tono (G#5 → G5), y hacia arriba vuelve.
          - `PIXELES_SEMITONO` 250, `PITCH_MIN_VIOLIN_W` -1. El panel tiene un control "Pitch" y un botón "Pitch a 0".
          - Al empezar a tocar, el pitch vuelve a 0.
          - `ViolinTremolo.bend()` y `aplicarCurvas()` solo pisan el pitch si el archivo de curvas trae puntos "pitch".
        - Su pattern de FL se perdió: FL se cerró y la versión de prueba no guarda notas. Quedan la nota y el volumen, ya leídos.
        - `fl/White - violin nota 1 (G#5).mid` tiene la nota en su posición (compás 20,625 a 130 BPM), por si hay que rehacerla en FL.
        - Las muestras de VSCO suenan ~30 cents altas (423 Hz para G#5); el violín original también medía ~30 cents alto.
      - Nivel: `mezcla` 0,30/√2. Con volumen 1, la meseta queda 2–4 dB debajo de la grabación (fondo a 0,5).
      - **Se toca libre** (pedido de Álvaro, 2026-12-03): sin partitura, sin bloques y sin curvas, porque todavía no está la pauta de cuándo tocar. Pantalla propia (`pantalla` 4, `pantallaViolin` / `actualizarViolin`, escena `raizViolin`).
        - Tecla **1 = G#5**, tecla **2 = A#5** (nombres de FL). Suenan mientras se mantienen.
        - Mouse o trackpad en la zona izquierda, sin clic: **arriba → abajo** baja el pitch (abajo del todo llegan a G5: rangos -1 y -3 semitonos); **izquierda → derecha** sube la intensidad (izquierda = silencio).
        - `ViolinTremolo.intensidad(v)` se suaviza en ~25 ms y aplica v^1,5.
        - Tablas `TECLA_VIOLIN_W`, `NOTA_VIOLIN_W`, `RANGO_VIOLIN_W` en app.ck. Para agregar notas, sumar ahí.
        - Se borraron `partituras/white_violin*.txt`. `armar_white_violin.py` queda para cuando haya pauta, y también la curva de volumen que dibujó.
      - App: instrumento 7 "Violín (trémolo)" en la Sección 1. Panel: Empezar/Detener, fondo, estado (nota, pitch, intensidad), Volumen, Sala y Saltar a Red.
      - Prueba: `chuck --silent pruebas/prueba_violin_white.ck [desde] [hasta]` → `pruebas/prueba_violin_white.wav` (sobre la grabación) y `_solo.wav`. Usa la partitura y las curvas reales.
    - Nota continua Re#6 (nombres de FL = MIDI 75) después de las 2 vueltas de la caja (~1:08), cuando lo pida.
    - Que Álvaro pruebe de oído la caja musical y el paso White → Red (`LARGO_WHITE` 155 puede necesitar ajuste).
    - Nada commiteado todavía: no hacer commit ni push hasta que él pruebe la app y lo apruebe.
  - Cello: `lib/muestreador.ck` (sampler genérico + eco estéreo + sala) con `muestras/cello` = VSCO "CelloEnsSusVib" (CC0), preparado con `herramientas/armar_muestras.py` (sirve para cualquier .sfz).
  - Guitarra: `lib/guitarra.ck`, síntesis (2 sierras + cuadrada sub → chugin Overdrive → filtro de parlante). Batería: `lib/bateria.ck`, síntesis con mapa General MIDI.
  - Prueba: `chuck --silent pruebas/prueba_instrumento.ck:cello` (o guitarra / bateria) → `pruebas/prueba_NOMBRE.wav`.
- Partituras: `herramientas/exportar_partitura.py` saca una pista del MIDI (`songs/The World Looks White - The World Looks Red.mid` de la app Python) a .txt; Red empieza en el segundo 160.5 del MIDI.
- Archivos .ck: guardar en UTF-8 **sin BOM** (ChucK falla con BOM; ojo con Set-Content de PowerShell 5).
- Referencia de audio (no se sube): `referencia/`, stems de RipX en `Documentos\RipX\Stems\`.

## Estado anterior (orquesta.ck, prototipo sin UI)
- ChucK 1.5.5.9 instalado en `C:\Program Files\ChucK` (revisar si `chuck` está en el PATH; si no, usar la ruta completa a `chuck.exe`).
- `orquesta.ck`: arranca sin errores (probado 2026-11-26 con el rol drone). Falta que Álvaro lo escuche y opine.
  - Uso: `chuck --bufsize:256 orquesta.ck:ROL` → usa MIDI 0 si existe; si no, el teclado del computador (`Hid`). `orquesta.ck:ROL:teclado` fuerza el teclado; `orquesta.ck:ROL:N` usa el MIDI N.
  - Teclado: Z S X D C V G B H N J M (octava base) y Q 2 W 3 E R 5 T 6 Y 7 U (octava +1); O/P cambian octava; 9/0 bajan/suben la intensidad.
  - Roles:
    - `drone`: 2 sierras desafinadas + sub, filtro, Envelope con ataque de 4 s y salida de 3 s.
    - `violin`: STK `Bowed`, suena mientras se mantiene la tecla.
    - `spiccato`: `Bowed`, se corta solo a los 0,12 s.
    - `pizz`: STK `Mandolin`.
  - Cualquier CC del MIDI (excepto el 64) controla la "intensidad" (volumen + brillo del filtro), suavizada. Se imprime el número de CC para después asignar perillas específicas.
  - Los ajustes están al principio del archivo.
- `tocar.bat`: lanzador con doble clic que pide el rol.

## Samples disponibles (licencia CC0, se pueden usar directo con `SndBuf`)
Ruta base: `C:\Users\IKILL\Downloads\Samples\` (se puede mover a Documentos)
- `VSCO-2-CE-1.1.0\`: archivos .sfz + carpetas de WAV.
  - Cello en sección: `CelloEnsSpic`, `CelloEnsPizz`, `CelloEnsSusVib`, `CelloEnsTrem`.
  - Violín solista: `SViolinSpic`, `SViolinPizz`, `SViolin-KS`.
  - Contrabajo, `OrganLoud` / `OrganQuiet`, `Glockenspiel`, `Marimba`, `Harp`, vientos y percusión.
  - No trae viola ni cello solistas.
- `VCSL-1.2.2-RC\`:
  - Órganos: `Aerophones\Edge-blown Aerophones\` (Pipe Organ, Renaissance Organ).
  - `Idiophones\Struck Idiophones\`: Vibraphone (con mazas y con arco), Xylophone, Tubular Bells, Glockenspiel.
- Los .sfz indican qué WAV va en cada nota (`sample=`, `lokey`, `hikey`, `pitch_keycenter`). Se pueden leer para armar un sampler multinota en ChucK.
- `sfizz` (plugin VST3) está instalado para que Álvaro escuche los .sfz dentro de FL Studio.

## Otros archivos útiles
- En `C:\Users\IKILL\Downloads\` hay un MIDI de la canción (`The World Looks Red-Ultrakill 8.7-1.mid`). Sirve para sacar la tonalidad y las notas, y repartir las partes entre los roles.

## Próximos pasos sugeridos
1. Correr `orquesta.ck` con cada rol, corregir errores y medir qué tan responsivo se siente con el T1.
2. Decidir cómo se controla la intensidad del drone sin perilla (teclas 9/0 por ahora; ¿mouse/trackpad?).
3. Agregar roles con samples CC0: violín spiccato real, cello, órgano, vibráfono, xilófono.
4. Analizar el MIDI de la canción y proponer un reparto de partes.
5. Sincronizar al grupo por red con OSC (un laptop director que marca el pulso y las secciones).
6. ~~Rol con el teclado del computador~~ (hecho: es el modo por defecto sin MIDI).
