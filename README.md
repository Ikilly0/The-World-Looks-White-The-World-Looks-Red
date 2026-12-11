# The World Looks White / The World Looks Red (ChucK)

App para tocar en vivo *The World Looks White* y *The World Looks Red* (Heaven Pierce Her, soundtrack de ULTRAKILL)
en una orquesta de laptops (ramo Orquesta de Laptops UC).
Cada persona elige un instrumento y lo toca con el teclado del computador, el mouse/trackpad o un teclado MIDI.
Todos en la misma Wi-Fi pueden entrar a una sala y partir juntos.

## Tres versiones (respaldos para el concierto)

Hay **tres versiones** hechas de formas distintas, para que si una falla funcione otra. Las tres tienen sala:
uno aprieta **Crear sala** y los demás **Unirse a sala** (entran solos). Todos en la sala usan **la misma versión**.

| | Cómo se abre | Sonido | Sala |
|---|---|---|---|
| **1. `Orquesta TWLR.app`** (`app.ck`) | doble clic | instrumentos calculados en vivo | Wi-Fi local |
| **2. `Orquesta TWLR v2.app`** (`respaldo/liviana.ck`, Windows: `tocar_v2.bat`) | doble clic | partes ya grabadas (apretar un bloque abre ese tramo) | Wi-Fi local, otra forma de sincronizar |
| **3. `respaldo/navegador/index.html`** | doble clic (Safari) | partes grabadas en AAC, audio del navegador | **por internet** (servidores públicos MQTT) |

- Si la 1 suena con estática o se traba: la **2** (casi no usa procesador).
- Si la Wi-Fi no deja que los laptops se vean: hotspot de un celular, o la **3** (por internet).
- Las partes de la 2 y la 3 se graban con `respaldo/armar/` (mismos instrumentos y volúmenes de la app).
  La parte del zumbido sale de la grabación original: no está en este repo (solo en el T3 del curso).

## Instalar

### Mac (lo más fácil)

1. Clona este repositorio (o bájalo con **Code → Download ZIP**).
2. Doble clic en **`Orquesta TWLR.app`**. No hace falta instalar ChucK: la app lo trae adentro.
   - Si bajaste el ZIP, la primera vez macOS avisa que es de un desarrollador no identificado:
     clic derecho en la app → *Abrir* → *Abrir* (o *Ajustes del Sistema → Privacidad y seguridad → Abrir igualmente*).
     Con `git clone` no pregunta.
   - Si macOS pregunta si puede buscar dispositivos en la red local o aceptar conexiones: *Permitir* (es para la sala).
3. **No saques la app de su carpeta** (necesita `app.ck`, `lib`, `muestras` y `partituras` al lado).
   La carpeta completa sí se puede mover o renombrar (por ejemplo `Obras/The World Looks Red/`).
   Para abrirla desde otro lugar (Dock, Escritorio, otra carpeta): clic derecho → *Crear alias* y mueve el alias.

Si algo falla, el registro queda en `~/Library/Logs/Orquesta TWLR.log`.

### Windows (y Mac sin la .app)

1. Instala **ChucK 1.5.5 o más nuevo** (trae ChuGL, la parte gráfica): <https://chuck.stanford.edu/release/>
2. Descarga este repositorio: botón verde **Code → Download ZIP** (y descomprímelo), o `git clone`.
3. Abrir:
   - **Windows:** doble clic en **`tocar.bat`**.
   - **Mac:** doble clic en **`tocar.command`**. La primera vez, si macOS no lo deja: clic derecho → *Abrir* → *Abrir*.
     Si dice que no tiene permiso, en Terminal dentro de la carpeta: `chmod +x tocar.command`.

## Usar

1. **Inicio:**
   - *Practicar:* **Tocar solo**, o **Ejemplo de obra** (la obra completa, 9 minutos, tocada sola y perfecta con todos los instrumentos).
   - *Tocar en red* (todos en la misma Wi-Fi): **Crear sala**, si eres quien dirige (tu IP aparece en tu pantalla),
     o **Unirse a sala**: la app encuentra sola la sala en la red y entra (si hay más de una, eliges cuál).
     Si no la encuentra, puedes escribir la IP del anfitrión a mano.
2. **Elige tu instrumento** para cada sección y aprieta **Tocar**. La obra se toca de corrido: al terminar White
   la app pasa sola a Red (en una sala, todos en el mismo segundo).
   - **Cuándo entra Red:** White se corta de golpe en **2:34**, hay **1 segundo de silencio** (nadie suena) y
     **Red entra en 2:35**. Los últimos 15 s de White la app muestra arriba *PREPÁRATE · Red entra en N s* con tus
     primeras teclas de Red, y al entrar, *¡RED!*. Las tres versiones lo hacen igual. Junto a cada instrumento, un ícono dice cómo se toca:
   **teclado** (bloques que caen) o **plano** (mouse/trackpad).
   - **Sección 1 (White):**
     - **Caja musical** (teclado): las notas caen y cada una dice qué tecla apretar.
     - **Violín (trémolo)** y **Synth 1** (plano): tecla `1` / `2` para la nota; con el mouse o trackpad en la zona
       izquierda (sin hacer clic), de izquierda a derecha sube la intensidad y de arriba hacia abajo baja el pitch.
     - **Zumbido** (plano): arrastra el mouse o el trackpad hacia arriba para que crezca y hacia abajo para apagarlo.
   - **Ninguno** (en White o en Red): esa sección no la tocas; ves el reloj y la app te pasa sola a la otra.
   - **Sección 2 (Red):** Órgano, Violín, Piano, Cello, Guitarra, Batería, Synth (vibrato) y Bajo, en modo juego:
     suena la parte completa, pero tú tocas una versión simplificada (un acorde o una frase es una sola tecla; los
     pasajes largos, dos teclas juntas). La **batería** es la original de la canción, de a 2 compases por bloque
     (puedes elegir batería + platillos, solo batería o solo platillos).
     Teclas: la fila de números (`` ` `` `1` … `=`); con *2 filas* se suma `Q` … `]`.
     *Guía* hace que la app toque por ti, para practicar. *Velocidad* baja el tempo (solo tocando solo).
   - **No hace falta ser exacto:** cada bloque suena en su segundo justo de la canción aunque lo aprietes un poco
     antes o después. Si lo aprietas tarde, lo que todavía debía sonar entra a tiempo.
3. **Empezar:** en una sala, solo el anfitrión da *Empezar* y todos parten a la vez, con cuenta regresiva.
   El anfitrión tiene además un **volumen para cada laptop** (en el panel de la sala): le llega a cada una al tiro.
   Si alguien sale de la sala (*Volver al inicio*) o se le cierra la app, aprieta *Unirse a sala* y vuelve solo,
   aunque la canción ya vaya andando: entra donde va el anfitrión.
   Tocando solo puedes usar *Empezar directo en Red* o *Saltar a Red*.

Para cerrar la app: botón **Salir**, arriba a la derecha.

## Tocar en sala (Wi-Fi)

Todos tocan contra el **reloj del anfitrión**: cada laptop le pregunta la hora 4 veces por segundo, mide cuánto se
demora la Wi-Fi y corrige su reloj de a poco. Así las notas de todos caen juntas (en pruebas, a ±5 ms). Si a alguien
no le llega el *Empezar* (o entra tarde a la pantalla de tocar), se une solo donde va la obra; si no le llega el
*Detener*, se detiene solo. Los invitados ven en su pantalla "Reloj sincronizado con el anfitrión".

Si no se encuentran en la red: la primera vez Windows pregunta por el Firewall, acepta *Permitir acceso*
(redes privadas); en Mac, si pregunta si `chuck` puede aceptar conexiones entrantes, acepta *Permitir*. Algunas redes de universidad no dejan que los computadores se hablen: usen el hotspot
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

## Muestras

- Piano: Steinway B de [VCSL](https://github.com/sgossner/VCSL) (CC0).
- Cello, violín de Red (solista + spiccato), violines y violas en trémolo: [VSCO 2 Community Edition](https://github.com/sgossner/VSCO-2-CE) (CC0).
- Caja musical y bajo (Finger Bass): DSoundFont V4 (dominio público).
- Guitarra: guitarra eléctrica limpia de FreePats (CC0) pasada por la captura de un amplificador Peavey 5150 (Neural Amp Modeler).
- Batería: la batería de la grabación original, separada (un trozo de la canción, solo para la presentación del ramo).

Los demás sonidos (órgano, Synth 1, synth con vibrato, zumbido de respaldo) son síntesis propia en ChucK.
