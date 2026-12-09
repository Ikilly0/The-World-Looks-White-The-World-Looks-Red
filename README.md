# The World Looks White / The World Looks Red (ChucK)

App para tocar en vivo *The World Looks White* y *The World Looks Red* (Heaven Pierce Her, soundtrack de ULTRAKILL)
en una orquesta de laptops (ramo Orquesta de Laptops UC).
Cada persona elige un instrumento y lo toca con el teclado del computador, el mouse/trackpad o un teclado MIDI.
Todos en la misma Wi-Fi pueden entrar a una sala y partir juntos.

## Instalar

1. Instala **ChucK 1.5.5 o más nuevo** (trae ChuGL, la parte gráfica): <https://chuck.stanford.edu/release/>
2. Descarga este repositorio: botón verde **Code → Download ZIP** (y descomprímelo), o `git clone`.
3. Abrir:
   - **Windows:** doble clic en **`tocar.bat`**.
   - **Mac:** doble clic en **`tocar.command`**. La primera vez, si macOS no lo deja: clic derecho → *Abrir* → *Abrir*.
     Si dice que no tiene permiso, en Terminal dentro de la carpeta: `chmod +x tocar.command`.

## Usar

1. **Inicio:**
   - *Practicar:* **Tocar solo**, o **Escuchar ejemplo** (la obra completa tocada perfecta con lo que ya está hecho en la app).
   - *Tocar en red* (todos en la misma Wi-Fi): **Crear sala**, si eres quien dirige (tu IP aparece en tu pantalla),
     o **Unirse a sala**, escribiendo la IP del anfitrión.
2. **Elige tu instrumento** para cada sección y aprieta **Tocar**. La obra se toca de corrido: al terminar White
   la app pasa sola a Red (en una sala, todos en el mismo segundo).
   - **Sección 1 (White):**
     - **Caja musical:** las notas caen y cada una dice qué tecla apretar.
     - **Violín (trémolo):** se toca libre. Tecla `1` = Sol#, tecla `2` = La#. Con el mouse o trackpad en la zona
       izquierda (sin hacer clic): de izquierda a derecha sube la intensidad; de arriba hacia abajo baja el pitch.
     - **Zumbido:** arrastra el mouse o el trackpad hacia arriba para que crezca y hacia abajo para apagarlo.
   - **Sección 2 (Red):** Órgano, Violín, Piano, Cello, Guitarra y Batería, en modo juego: suena la parte completa,
     pero tú tocas una versión simplificada (un acorde o una frase rápida es una sola tecla).
     Teclas: la fila de números (`` ` `` `1` … `=`); con *2 filas* se suma `Q` … `]`.
     *Guía* hace que la app toque por ti, para practicar. *Velocidad* baja el tempo.
     - **Synth (vibrato):** la nota larga del comienzo de Red. Se toca libre: tecla `1` = B4, `2` = C5, `3` = D5
       (nombres de FL), mientras las mantienes. Entra en 0:00, 1:44 y 4:31.
3. **Empezar:** en una sala, solo el anfitrión da *Empezar* y todos parten a la vez, con cuenta regresiva.
   Tocando solo puedes usar *Empezar directo en Red* o *Saltar a Red*.

Para cerrar la app: botón **Salir**, arriba a la derecha.

Si no se encuentran en la red: la primera vez Windows pregunta por el Firewall, acepta *Permitir acceso*
(redes privadas). Algunas redes de universidad no dejan que los computadores se hablen: usen el hotspot
de un celular. Puertos: UDP 47900 (anfitrión) y 47901 (invitados).

## Archivos

| Archivo | Qué es |
| --- | --- |
| `app.ck` | La app: pantallas, notas que caen, salas |
| `lib/*.ck` | Instrumentos (órgano, piano, violín, guitarra, batería, zumbido, sampler), modo juego y red (OSC) |
| `partituras/*.txt` | Notas de cada instrumento |
| `muestras/` | Muestras de instrumentos con licencia CC0 (ver abajo) |
| `herramientas/*.py` | Scripts para armar partituras y muestras (no hacen falta para tocar) |
| `pruebas/*.ck` | Pruebas que graban un WAV de cada instrumento (`chuck --silent pruebas/...`) |

## Muestras (CC0)

- Piano: Steinway B de [VCSL](https://github.com/sgossner/VCSL).
- Cello, violines y violas en trémolo: [VSCO 2 Community Edition](https://github.com/sgossner/VSCO-2-CE).
- Caja musical: DSoundFont V4 (dominio público).

Los demás sonidos (órgano, violín de Red, guitarra, batería, synth con vibrato, zumbido) son síntesis propia en ChucK.
