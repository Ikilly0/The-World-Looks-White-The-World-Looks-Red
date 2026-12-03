// =====================================================================
//  ORQUESTA DE LAPTOPS - app principal (ChucK + ChuGL)
//  Abrir con tocar.bat (doble clic). A mano:  chuck app.ck:MI_IP
//
//  Pantallas:  Inicio -> Elegir instrumento -> Tocar
//  Al tocar, la pantalla se divide en dos:
//    izquierda  carriles con bloques que caen hacia las teclas
//    derecha    panel de control (se agranda o achica arrastrando su borde)
//  Instrumentos:
//    Órgano   versión simplificada tipo juego (lib/juego.ck): pocas teclas,
//             y la app toca el acorde o el arpegio completo del MIDI.
//             Un teclado MIDI, si hay, toca el órgano directo.
//    Zumbido  se arrastra el mouse/trackpad para subir o bajar la intensidad.
//    Caja musical (sección 1, White): igual que el órgano, con las notas de Álvaro.
//  La obra se toca de corrido: White (sección 1) y, al terminar, Red (sección 2).
// =====================================================================
@import "lib/organo.ck"
@import "lib/violin.ck"
@import "lib/piano.ck"
@import "lib/muestreador.ck"
@import "lib/violin_tremolo.ck"
@import "lib/guitarra.ck"
@import "lib/bateria.ck"
@import "lib/zumbido.ck"
@import "lib/partitura.ck"
@import "lib/juego.ck"
@import "lib/red.ck"

// ------------------------- AJUSTES ----------------------------------
"partituras/red_organo.txt" => string PARTITURA_ORGANO;
"partituras/red_violin.txt" => string PARTITURA_VIOLIN;
"partituras/red_piano.txt" => string PARTITURA_PIANO;
"muestras/piano/" => string MUESTRAS_PIANO;
"partituras/red_cello.txt" => string PARTITURA_CELLO;
"partituras/red_guitarra.txt" => string PARTITURA_GUITARRA;
"partituras/red_bateria.txt" => string PARTITURA_BATERIA;
"muestras/cello/" => string MUESTRAS_CELLO;
"partituras/white_musicbox.txt" => string PARTITURA_MUSICBOX;   // White: caja musical (notas de Álvaro)
"muestras/musicbox/" => string MUESTRAS_MUSICBOX;   // DSoundFont V4 "Music Box" (licencia CC0)
"referencia/fondo_white.wav" => string FONDO_WHITE;  // grabación de White de Álvaro (no se sube a GitHub)
155.0 => float LARGO_WHITE;        // s que dura White (en la grabación la música se corta en el segundo 155); después sigue Red
500 => int MAX_GRUPOS;            // bloques como máximo por partitura
3.0 => float CUENTA_SEG;           // cuenta regresiva antes de empezar
0.27 => float PANEL_INICIAL;       // ancho inicial del panel derecho (fracción de la ventana)
0.35 => float ANTES;               // se puede apretar hasta esto antes de tiempo (s)
0.50 => float DESPUES;             // ... y hasta esto después (s)
0.35 => float JUNTAS;              // las dos teclas de un combo: con esta diferencia como máximo (s)
"referencia/fondo_red.wav" => string CANCION_FONDO;   // grabación para tocar encima (no se sube a GitHub)
0.058 => float DESFASE_FONDO;      // la grabación va 0,058 s detrás del MIDI (medido golpe a golpe con la batería)
329.0 => float SALTO_FONDO;        // cerca de 5:29 la grabación se atrasa 0,04 s más que el MIDI
0.04 => float SALTO_FONDO_SEG;
// --------------------------------------------------------------------

"" => string miIp;
if (me.args() > 0) me.arg(0) => miIp;
if (miIp == "") "(desconocida: abre la app con tocar.bat)" => miIp;

["Do", "Do#", "Re", "Re#", "Mi", "Fa", "Fa#", "Sol", "Sol#", "La", "La#", "Si"] @=> string NOMBRES_NOTA[];
fun string nombreNota(int n) { return NOMBRES_NOTA[n % 12] + (n / 12 - 1); }

// ------------------------- AUDIO ------------------------------------
Organo organo;   organo.conectar(dac);
Violin violin;   violin.conectar(dac);
Piano piano;     piano.conectar(dac);  piano.cargar(me.dir() + MUESTRAS_PIANO);
Muestreador cello; cello.conectar(dac); cello.cargar(me.dir() + MUESTRAS_CELLO);
Guitarra guitarra; guitarra.conectar(dac);
Bateria bateria;   bateria.conectar(dac);
Muestreador musicbox; musicbox.conectar(dac); musicbox.cargar(me.dir() + MUESTRAS_MUSICBOX);
0.003 => musicbox.ataqueSeg; 0.7 => musicbox.releaseSeg;   // al soltar se apaga como en FL (unos 24 dB por segundo)
musicbox.eco(0.25, 0.16, 0.0); musicbox.cantidadSala(0.10);
ViolinTremolo violinWhite; violinWhite.conectar(dac); violinWhite.cargar(me.dir() + "muestras/");   // VSCO violines + violas en trémolo (CC0)
["Órgano", "Violín", "Piano", "Cello", "Guitarra", "Batería", "Caja musical", "Violín (trémolo)"] @=> string NOMBRE_INST[];
["órgano", "violín", "piano", "cello", "guitarra", "batería", "caja musical", "violín (trémolo)"] @=> string NOMBRE_INST_MIN[];
["Órgano", "Violín", "Piano", "Cello", "Guitarra", "Batería"] @=> string NOMBRE_INST_RED[];   // los de la sección 2
0 => int instActual;               // 0 órgano, 1 violín, 2 piano, 3 cello, 4 guitarra, 5 batería, 6 caja musical (White), 7 violín con trémolo (White)
organo @=> Instrumento @ inst;     // el instrumento que se está tocando
Zumbido zumbido; zumbido.conectar(dac);
spork ~ zumbido.motor();
Red red;

// canción de fondo: la grabación original, bajita, para tocar encima
SndBuf2 fondo => Gain volFondo => dac;
0 => fondo.rate;
0 => int fondoCargado;             // 1 = cargado, -1 = no existe el archivo
CANCION_FONDO => string archivoFondo;   // Red o White, según la sección
fun void elegirFondo(string ruta)
{
    if (ruta == archivoFondo) return;
    0 => fondo.rate;
    ruta => archivoFondo;
    0 => fondoCargado;
}
fun void cargarFondo()
{
    if (fondoCargado != 0) return;
    FileIO f;
    if (!f.open(me.dir() + archivoFondo, FileIO.READ)) { -1 => fondoCargado; return; }
    f.close();
    44100 => fondo.chunks;         // lee el archivo de a poco (no traba la app)
    me.dir() + archivoFondo => fondo.read;
    0 => fondo.rate;
    1 => fondoCargado;
}

// teclado MIDI opcional (si hay uno conectado, toca el órgano directo)
"sin teclado MIDI" => string midiNombre;
fun void escucharMidi()
{
    MidiIn min; MidiMsg mm;
    if (!min.open(0)) return;
    min.name() => midiNombre;
    <<< "Teclado MIDI:", midiNombre >>>;
    while (true)
    {
        min => now;
        while (min.recv(mm))
        {
            mm.data1 & 0xF0 => int tipo;
            if (tipo == 0x90 && mm.data3 > 0) inst.notaOn(mm.data2, mm.data3 / 127.0);
            else if (tipo == 0x80 || (tipo == 0x90 && mm.data3 == 0)) inst.notaOff(mm.data2);
        }
    }
}
spork ~ escucharMidi();

// ------------------------- PARTITURA Y JUEGO ------------------------
Partitura partOrgano;  partOrgano.cargar(me.dir() + PARTITURA_ORGANO);
Partitura partViolin;  partViolin.cargar(me.dir() + PARTITURA_VIOLIN);
Partitura partPiano;   partPiano.cargar(me.dir() + PARTITURA_PIANO);
Partitura partCello;   partCello.cargar(me.dir() + PARTITURA_CELLO);
Partitura partGuitarra; partGuitarra.cargar(me.dir() + PARTITURA_GUITARRA);
Partitura partBateria; partBateria.cargar(me.dir() + PARTITURA_BATERIA);
Partitura partMusicbox; partMusicbox.cargar(me.dir() + PARTITURA_MUSICBOX);
Partitura partViolinWhite;          // vacía: el violín de White se toca libre (pantalla 4), sin bloques
partOrgano @=> Partitura @ part;   // la partitura del instrumento actual
part.nota.size() => int nNotas;
UI_Int filasTeclas(0);             // 0 = una fila (números), 1 = dos filas (números + QWERTY)
["1 fila: ` 1 2 ... 0 - =", "2 filas: + Q W E ... P [ ]"] @=> string NOMBRE_FILAS[];
Juego juego;
juego.armar(part, 1);
<<< "Órgano:", nNotas, "notas ->", juego.grupos(), "presiones" >>>;
juego.grupos() => int nGrupos;
// también hay que guardar: 25 carriles como máximo
25 => int MAX_CARRILES;

// ------------------------- VENTANA ----------------------------------
GWindow.title("The World Looks White / The World Looks Red");
GWindow.maximize();
GG.camera().orthographic();
GG.camera().viewSize(10);          // la vista mide 10 de alto: y va de -5 a 5
GG.camera().posZ(10);
GG.scene().backgroundColor(@(0.04, 0.04, 0.07));

// medidas de la pantalla (se recalculan cada cuadro; sirven al cambiar el tamaño)
0.0 => float anchoVentana;         // en píxeles
0.0 => float altoVentana;
0.0 => float anchoPanel;           // píxeles del panel derecho
0.0 => float anchoIzq;             // ancho de la zona izquierda, en unidades de escena
0.0 => float camX;
0 => int arrastrandoBorde;
-1.0 => float anchoIzqArmado;      // para reubicar los carriles solo si cambió
-1 => int carrilesArmados;

// ------------------------- ESCENA DEL ÓRGANO ------------------------
GGen raizOrgano;
GGen raizZumbido;
GGen raizViolin;                   // violín de White: tocar libre
-3.4 => float LINEA_Y;             // donde los bloques "llegan"
-5.0 => float PISO_Y;              // borde de abajo de la ventana

// color de cada carril (de grave a agudo: del violeta al naranjo)
fun vec3 colorCarril(int c, float brillo)
{
    (c $ float) / Math.max(1, juego.nCarriles - 1) => float u;
    return @((0.35 + 0.6 * u) * brillo, (0.35 + 0.25 * Math.sin(u * 3.14)) * brillo, (0.95 - 0.7 * u) * brillo);
}

float carrilX[MAX_CARRILES];
0.0 => float carrilAncho;
GPlane teclaPlano[MAX_CARRILES];   FlatMaterial teclaMat[MAX_CARRILES];
GPlane guiaPlano[MAX_CARRILES];    FlatMaterial guiaMat[MAX_CARRILES];   // franja de cada carril
GText teclaTexto[MAX_CARRILES];
GText notaTexto[MAX_CARRILES];
int teclaAntes[MAX_CARRILES];      // estado de la tecla en el cuadro anterior
time apretadaEn[MAX_CARRILES];     // última vez que se apretó
int sonandoCarril[MAX_CARRILES];   // nota que suena por tocar libre (-1 = ninguna)
int brilloCarril[MAX_CARRILES];    // carril con un grupo sonando
for (0 => int c; c < MAX_CARRILES; c++)
{
    teclaPlano[c].mat(teclaMat[c]); teclaPlano[c] --> raizOrgano;
    guiaPlano[c].mat(guiaMat[c]);   guiaPlano[c] --> raizOrgano;
    teclaTexto[c] --> raizOrgano;   notaTexto[c] --> raizOrgano;
    teclaTexto[c].color(@(1, 1, 1)); notaTexto[c].color(@(0.6, 0.6, 0.7));
    -1 => sonandoCarril[c];
}

// línea donde llegan los bloques
GPlane linea; FlatMaterial lineaMat; linea.mat(lineaMat);
lineaMat.color(@(1.0, 0.35, 0.3));
linea --> raizOrgano;

// bloques que caen: cabeza (lo que se aprieta) y cola (lo que la app toca después)
GPlane cabeza[MAX_GRUPOS];  FlatMaterial cabezaMat[MAX_GRUPOS];
GPlane cola[MAX_GRUPOS];    FlatMaterial colaMat[MAX_GRUPOS];
GText comboTexto[MAX_GRUPOS];
int estado[MAX_GRUPOS];               // 0 espera, 1 acertado, 2 perdido
for (0 => int k; k < MAX_GRUPOS; k++)
{
    cabeza[k].mat(cabezaMat[k]); cabeza[k] --> raizOrgano; cabeza[k].sca(@(0, 0, 1));
    cola[k].mat(colaMat[k]);     cola[k] --> raizOrgano;   cola[k].sca(@(0, 0, 1));
    comboTexto[k] --> raizOrgano; comboTexto[k].color(@(1, 1, 1)); comboTexto[k].sca(@(0, 0, 0));
}

GText textoCentro --> raizOrgano;
textoCentro.size(1.0);
textoCentro.pos(@(0, 1.5, 0.5));
textoCentro.color(@(1, 1, 1));

// ubica carriles y teclas según el ancho disponible
fun void ubicarCarriles(float W)
{
    juego.nCarriles => int n;
    W * 0.96 => float total;
    total / Math.max(1, n) => carrilAncho;
    for (0 => int c; c < MAX_CARRILES; c++)
    {
        if (c >= n)
        {
            teclaPlano[c].sca(@(0, 0, 1)); guiaPlano[c].sca(@(0, 0, 1));
            teclaTexto[c].sca(@(0, 0, 0)); notaTexto[c].sca(@(0, 0, 0));
            continue;
        }
        -total / 2 + (c + 0.5) * carrilAncho => carrilX[c];
        teclaPlano[c].sca(@(carrilAncho * 0.92, 1.3, 1));
        teclaPlano[c].pos(@(carrilX[c], PISO_Y + 0.8, 0.0));
        guiaPlano[c].sca(@(carrilAncho * 0.96, 5.0 - LINEA_Y, 1));
        guiaPlano[c].pos(@(carrilX[c], (5.0 + LINEA_Y) / 2, -0.1));
        guiaMat[c].color(colorCarril(c, 0.12));
        teclaTexto[c].sca(@(1, 1, 1)); notaTexto[c].sca(@(1, 1, 1));
        teclaTexto[c].text(juego.etiqueta[c]);
        teclaTexto[c].size(Math.min(0.55, carrilAncho * 0.55));
        teclaTexto[c].pos(@(carrilX[c], PISO_Y + 0.95, 0.2));
        notaTexto[c].text(nombreNota(juego.notaCarril[c]));
        notaTexto[c].size(Math.min(0.2, carrilAncho * 0.25));
        notaTexto[c].pos(@(carrilX[c], PISO_Y + 0.35, 0.2));
    }
    linea.sca(@(W, 0.05, 1));
    linea.pos(@(0, LINEA_Y, 0.3));
    for (0 => int k; k < nGrupos; k++) comboTexto[k].size(Math.min(0.32, carrilAncho * 0.4));
    W => anchoIzqArmado;
    juego.nCarriles => carrilesArmados;
}

// borde arrastrable entre la zona de juego y el panel
GPlane borde; FlatMaterial bordeMat; borde.mat(bordeMat);
borde --> GG.scene();
borde.sca(@(0, 0, 1));

// ------------------------- ESCENA DEL ZUMBIDO -----------------------
GPlane barraFondo; FlatMaterial barraFondoMat; barraFondo.mat(barraFondoMat);
GPlane barra;      FlatMaterial barraMat;      barra.mat(barraMat);
barraFondoMat.color(@(0.12, 0.12, 0.16));
barraFondo.sca(@(2.2, 8.0, 1)); barraFondo.pos(@(0, -0.6, 0));
barraFondo --> raizZumbido; barra --> raizZumbido;
GText textoZumbido --> raizZumbido;
textoZumbido.size(0.4); textoZumbido.pos(@(0, 3.9, 0.5));

// ------------------------- VIOLÍN DE WHITE: TOCAR LIBRE -------------
// Sin bloques ni partitura (todavía no está la pauta de cuándo tocar): pedido de Álvaro (2026-12-03).
//   tecla 1 = G#5 y tecla 2 = A#5 (nombres de FL), suenan mientras se mantienen
//   mouse/trackpad en la zona izquierda: arriba -> abajo baja el pitch hasta G5,
//                                        izquierda -> derecha sube la intensidad (izquierda = silencio)
[49, 50] @=> int TECLA_VIOLIN_W[];         // códigos de las teclas 1 y 2
["1", "2"] @=> string TECLA_VIOLIN_W_TXT[];
[68, 70] @=> int NOTA_VIOLIN_W[];          // G#5, A#5 (FL)
["G#5", "A#5"] @=> string NOMBRE_NOTA_VIOLIN_W[];
[-1.0, -3.0] @=> float RANGO_VIOLIN_W[];   // cuánto baja abajo del todo: las dos llegan a G5
int teclaViolinAntes[2];
-1 => int tocandoViolinW;                  // índice de la nota que suena (-1 = ninguna)
0.0 => float pitchFracViolinW;             // 0 = arriba (nota escrita), 1 = abajo (G5)
0.0 => float intensidadViolinW;
GText textoViolin --> raizViolin;
textoViolin.size(0.4); textoViolin.pos(@(0, 3.9, 0.5));
GText ayudaViolin --> raizViolin;
ayudaViolin.size(0.25); ayudaViolin.pos(@(0, -4.4, 0.5));
ayudaViolin.text("tecla 1 = G#5    tecla 2 = A#5    |    arriba/abajo: pitch    izquierda/derecha: intensidad");
GPlane puntoViolin; FlatMaterial puntoViolinMat; puntoViolin.mat(puntoViolinMat);
puntoViolin.sca(@(0.3, 0.3, 1)); puntoViolin --> raizViolin;

// ------------------------- ESTADO DE LA APP -------------------------
0 => int pantalla;                 // 0 inicio, 1 elegir, 2 tocar con bloques, 3 tocar zumbido, 4 violín de White libre
UI_String nombre("Jugador");
UI_String ipHost("192.168.");
UI_Bool guia(false);
UI_Int velocidad(2);               // 0 = 50%, 1 = 75%, 2 = 100%
[0.5, 0.75, 1.0] @=> float FACTOR_VEL[];
["50 %", "75 %", "100 %"] @=> string NOMBRE_VEL[];
UI_Float velocidadCaida(2.2);      // unidades de pantalla por segundo
UI_Float volumenOrgano(1.0);
UI_Int notaZumbido(0);
UI_Int octavaZumbido(2);
UI_Float intensidadUI(0.0);
UI_Bool desdeOrgano(false);        // practicar desde donde entra el órgano (si no, la canción completa)
UI_Bool conFondo(true);            // sonar la canción original de fondo (si está en este computador)
cargarFondo();
if (fondoCargado != 1) false => conFondo.val;
UI_Float volumenFondo(0.15);
volumenFondo.val() => volFondo.gain;

0 => int reproduciendo;
1 => int seccionActual;            // 1 = The World Looks White, 2 = The World Looks Red (se pasa sola de 1 a 2)
UI_Bool empezarEnRed(false);      // solo para practicar: saltarse White
UI_Int instSeccion1(0);            // 0 caja musical, 1 violín con trémolo, 2 zumbido
["Caja musical", "Violín (trémolo)", "Zumbido"] @=> string NOMBRE_SECCION1[];
UI_Int instSeccion2(0);            // índice en NOMBRE_INST_RED
time tInicio;
0.0 => float desde;                // segundo de la canción donde se empezó
0 => int generacion;               // cambia al detener: corta los grupos que estaban sonando
0 => int aciertos;
0 => int perdidos;

fun float tiempoCancion()
{
    if (!reproduciendo) return desde - CUENTA_SEG;
    return desde + ((now - tInicio) / second) * FACTOR_VEL[velocidad.val()] - CUENTA_SEG;
}

// pone la grabación en el punto de la canción donde va el juego
fun void sincronizarFondo()
{
    if (!reproduciendo || !conFondo.val() || fondoCargado != 1) { 0 => fondo.rate; return; }
    tiempoCancion() => float t;
    if (t < 0) { 0 => fondo.rate; return; }
    DESFASE_FONDO => float desfase;
    if (t >= SALTO_FONDO) SALTO_FONDO_SEG +=> desfase;
    if (archivoFondo == FONDO_WHITE) 0.0 => desfase;   // la partitura de White sale de la misma grabación
    ((t + desfase) * (second / samp)) $ int => fondo.pos;
    FACTOR_VEL[velocidad.val()] => fondo.rate;
}

// espera el fin de la cuenta regresiva y arranca la grabación
fun void arrancarFondo(int gen)
{
    (desde - tiempoCancion()) / FACTOR_VEL[velocidad.val()] => float espera;
    if (espera > 0) espera::second => now;
    if (gen != generacion) return;
    sincronizarFondo();
    // al pasar por SALTO_FONDO se vuelve a sincronizar (salta 0,04 s de la grabación)
    if (tiempoCancion() < SALTO_FONDO)
    {
        ((SALTO_FONDO - tiempoCancion()) / FACTOR_VEL[velocidad.val()])::second => now;
        if (gen == generacion) sincronizarFondo();
    }
}

fun void soltarLibres()
{
    for (0 => int c; c < MAX_CARRILES; c++)
        if (sonandoCarril[c] >= 0) { inst.notaOff(sonandoCarril[c]); -1 => sonandoCarril[c]; }
}

fun void empezarLocal()
{
    generacion++;
    soltarLibres();
    inst.todoOff();
    now => tInicio;
    0.0 => desde;
    // solo (sin sala): se puede saltar a donde entra el órgano
    if (red.modo == 0 && pantalla == 2 && desdeOrgano.val() && nNotas > 0) Math.max(0.0, part.inicio[0] - 2.0) => desde;
    for (0 => int k; k < nGrupos; k++) 0 => estado[k];
    0 => aciertos; 0 => perdidos;
    1 => reproduciendo;
    0 => fondo.rate;
    spork ~ arrancarFondo(generacion);
}

fun void detenerLocal()
{
    0 => reproduciendo;
    generacion++;
    0 => fondo.rate;
    soltarLibres();
    inst.todoOff();
    for (0 => int c; c < MAX_CARRILES; c++) 0 => brilloCarril[c];
}

// rearma el juego con 1 o 2 filas de teclas
fun void cambiarFilas()
{
    detenerLocal();
    juego.armar(part, filasTeclas.val() + 1);
    -1.0 => anchoIzqArmado;
}

// eventos de la red (empezar/detener que vienen del anfitrión)
fun void esperarEmpezar() { while (true) { red.empezar => now; empezarLocal(); } }
fun void esperarDetener() { while (true) { red.detener => now; detenerLocal(); } }
spork ~ esperarEmpezar();
spork ~ esperarDetener();

// cambia el instrumento que se toca (y su partitura y su juego)
fun void elegirInstrumento(int k)
{
    inst.todoOff();
    k => instActual;
    if (k == 0) { organo @=> inst; partOrgano @=> part; }
    else if (k == 1) { violin @=> inst; partViolin @=> part; }
    else if (k == 2) { piano @=> inst; partPiano @=> part; }
    else if (k == 3) { cello @=> inst; partCello @=> part; }
    else if (k == 4) { guitarra @=> inst; partGuitarra @=> part; }
    else if (k == 5) { bateria @=> inst; partBateria @=> part; }
    else if (k == 6) { musicbox @=> inst; partMusicbox @=> part; }
    else { violinWhite @=> inst; partViolinWhite @=> part; }
    elegirFondo(k >= 6 ? FONDO_WHITE : CANCION_FONDO);
    cargarFondo();
    (fondoCargado == 1) => conFondo.val;
    part.nota.size() => nNotas;
    juego.armar(part, filasTeclas.val() + 1);
    Math.min(juego.grupos(), MAX_GRUPOS) $ int => nGrupos;
    for (0 => int g; g < MAX_GRUPOS; g++) { cabeza[g].sca(@(0, 0, 1)); cola[g].sca(@(0, 0, 1)); comboTexto[g].sca(@(0, 0, 0)); 0 => estado[g]; }
    -1.0 => anchoIzqArmado;
    <<< NOMBRE_INST[k], ":", nNotas, "notas ->", nGrupos, "presiones" >>>;
}

fun void irA(int p)
{
    if (pantalla == 2) { detenerLocal(); raizOrgano.detach(); }
    if (pantalla == 3) { zumbido.intensidad(0); raizZumbido.detach(); }
    if (pantalla == 4) { violinWhite.todoOff(); -1 => tocandoViolinW; raizViolin.detach(); }
    p => pantalla;
    if (p == 2) { raizOrgano --> GG.scene(); red.elegirInstrumento(NOMBRE_INST[instActual]); }
    if (p == 3) { raizZumbido --> GG.scene(); red.elegirInstrumento("Zumbido"); }
    if (p == 4) { raizViolin --> GG.scene(); red.elegirInstrumento("Violín (trémolo)"); }
}

// ------------------------- LA OBRA: WHITE Y DESPUÉS RED -------------
// Se toca de corrido: la sección 1 (White) con su instrumento y, cuando White termina
// (LARGO_WHITE), la app pasa sola a la sección 2 (Red) con el otro instrumento, sin parar.
fun void irSeccion1()
{
    1 => seccionActual;
    if (instSeccion1.val() == 0) { elegirInstrumento(6); irA(2); }
    else if (instSeccion1.val() == 1)
    {
        // violín de White: tocar libre (teclas 1 y 2 + mouse), sin bloques
        inst.todoOff(); 7 => instActual; violinWhite @=> inst;
        elegirFondo(FONDO_WHITE); cargarFondo(); (fondoCargado == 1) => conFondo.val;
        irA(4);
    }
    else if (instSeccion1.val() == 2)
    {
        elegirFondo(FONDO_WHITE); cargarFondo(); (fondoCargado == 1) => conFondo.val;
        irA(3);
    }
}
fun void irSeccion2()
{
    2 => seccionActual;
    elegirInstrumento(instSeccion2.val());
    irA(2);
}
// cambia a Red sin detener la canción (todos los computadores lo hacen en el mismo segundo)
fun void pasarARed()
{
    generacion++;
    soltarLibres();
    inst.todoOff();
    zumbido.intensidad(0); 0 => intensidadUI.val;
    2 => seccionActual;
    elegirInstrumento(instSeccion2.val());     // partitura, juego y grabación de Red
    if (pantalla == 3) { raizZumbido.detach(); 2 => pantalla; raizOrgano --> GG.scene(); }
    if (pantalla == 4) { violinWhite.todoOff(); -1 => tocandoViolinW; raizViolin.detach(); 2 => pantalla; raizOrgano --> GG.scene(); }
    red.elegirInstrumento(NOMBRE_INST[instActual]);
    0.0 => desde;
    now - (CUENTA_SEG / FACTOR_VEL[velocidad.val()])::second => tInicio;   // Red parte en su segundo 0, ahora
    1 => reproduciendo;
    0 => fondo.rate;
    spork ~ arrancarFondo(generacion);
}
fun float largoSeccion() { return seccionActual == 1 ? LARGO_WHITE : part.largo; }
fun string nombreSeccion() { return seccionActual == 1 ? "White" : "Red"; }

// ------------------------- TOCAR UN GRUPO ---------------------------
// Toca las notas del grupo k a su tiempo exacto en la canción. Si se apretó
// tarde, se salta lo que ya pasó (pero el primer acorde suena igual, al tiro).
fun void sonarGrupo(int k, int gen)
{
    juego.gPrimera[k] => int i0;
    juego.gUltima[k] => int i1;
    i1 - i0 + 1 => int n;
    // eventos: encender y apagar, ordenados por tiempo
    float tEv[0]; int notaEv[0]; int prende[0]; float velEv[0];
    for (i0 => int i; i <= i1; i++)
    {
        part.inicio[i] => float a;
        if (a < tiempoCancion() - 0.12 && a > juego.gIni[k] + 0.01) continue;   // ya pasó
        tEv << a; notaEv << part.nota[i]; prende << 1; velEv << part.fuerza[i];
        tEv << a + part.duracion[i]; notaEv << part.nota[i]; prende << 0; velEv << 0;
    }
    // orden por tiempo (los apagados antes que los encendidos si coinciden)
    for (1 => int x; x < tEv.size(); x++)
        for (x => int y; y > 0 && (tEv[y] < tEv[y - 1] || (tEv[y] == tEv[y - 1] && prende[y] < prende[y - 1])); y--)
        {
            tEv[y] => float tf; tEv[y - 1] => tEv[y]; tf => tEv[y - 1];
            notaEv[y] => int ni; notaEv[y - 1] => notaEv[y]; ni => notaEv[y - 1];
            prende[y] => int pr; prende[y - 1] => prende[y]; pr => prende[y - 1];
            velEv[y] => float vf; velEv[y - 1] => velEv[y]; vf => velEv[y - 1];
        }
    1 => brilloCarril[juego.gCarril[k]];
    if (juego.gAncho[k] == 2) 1 => brilloCarril[juego.gCarril[k] + 1];
    for (0 => int e; e < tEv.size(); e++)
    {
        (tEv[e] - tiempoCancion()) / FACTOR_VEL[velocidad.val()] => float espera;
        if (espera > 0) espera::second => now;
        if (gen != generacion) return;
        if (prende[e]) inst.notaOn(notaEv[e], velEv[e]);
        else inst.notaOff(notaEv[e]);
    }
    0 => brilloCarril[juego.gCarril[k]];
    if (juego.gAncho[k] == 2) 0 => brilloCarril[juego.gCarril[k] + 1];
}

fun void acertar(int k)
{
    1 => estado[k];
    aciertos++;
    spork ~ sonarGrupo(k, generacion);
}

// ------------------------- DISTRIBUCIÓN -----------------------------
// zona izquierda (juego) + panel derecho de ancho ajustable
fun void distribuir()
{
    GWindow.windowSize() => vec2 v;
    if (v.x < 10 || v.y < 10) return;
    v.x => anchoVentana; v.y => altoVentana;
    if (anchoPanel <= 0) PANEL_INICIAL * anchoVentana => anchoPanel;
    Math.max(260.0, Math.min(anchoVentana * 0.6, anchoPanel)) => anchoPanel;

    10.0 / altoVentana => float k;                 // unidades de escena por píxel
    (anchoVentana - anchoPanel) * k => anchoIzq;
    anchoPanel * k / 2 => camX;                     // la zona izquierda queda centrada en x = 0
    if (pantalla < 2) 0 => camX;
    GG.camera().posX(camX);
    if (Math.fabs(anchoIzq - anchoIzqArmado) > 0.001 || carrilesArmados != juego.nCarriles) ubicarCarriles(anchoIzq);

    // borde arrastrable
    UI.getMousePos() => vec2 m;
    anchoVentana - anchoPanel => float xBorde;
    (pantalla >= 2 && Math.fabs(m.x - xBorde) < 7) => int encima;
    if (encima && GWindow.mouseLeftDown()) 1 => arrastrandoBorde;
    if (!GWindow.mouseLeft()) 0 => arrastrandoBorde;
    if (arrastrandoBorde) anchoVentana - m.x => anchoPanel;
    if (encima || arrastrandoBorde) UI.setMouseCursor(UI_MouseCursor.ResizeEW);

    if (pantalla >= 2)
    {
        borde.sca(@(arrastrandoBorde || encima ? 0.08 : 0.04, 10, 1));
        borde.pos(@(anchoIzq / 2, 0, 0.6));
        bordeMat.color(arrastrandoBorde || encima ? @(1.0, 0.45, 0.35) : @(0.3, 0.3, 0.38));
    }
    else borde.sca(@(0, 0, 1));
}

// ------------------------- PANTALLAS (UI) ---------------------------
fun void ventanaCentral(string titulo, float ancho, float alto)
{
    UI.setNextWindowPosEx(@(GWindow.windowSize().x / 2, GWindow.windowSize().y / 2), UI_Cond.Always, @(0.5, 0.5));
    UI.setNextWindowSize(@(ancho, alto), UI_Cond.Always);
    UI.begin(titulo, null, UI_WindowFlags.NoResize | UI_WindowFlags.NoMove | UI_WindowFlags.NoCollapse);
}

fun void pantallaInicio()
{
    ventanaCentral("The World Looks White / The World Looks Red", 440, 400);
    UI.text("The World Looks White / Red - Heaven Pierce Her");
    UI.separator(); UI.spacing();
    UI.inputText("Tu nombre", nombre);
    UI.spacing();
    if (UI.button("Tocar solo", @(-1, 48))) { 0 => red.modo; irA(1); }
    UI.spacing();
    UI.separatorText("Tocar en red (misma Wi-Fi)");
    if (UI.button("Crear sala", @(-1, 40))) { red.crearSala(nombre.val(), miIp); irA(1); }
    UI.spacing();
    UI.inputText("IP del anfitrión", ipHost);
    if (UI.button("Unirse a la sala", @(-1, 40))) { red.unirse(nombre.val(), miIp, ipHost.val()); irA(1); }
    UI.spacing(); UI.separator();
    UI.textWrapped("Tu IP: " + miIp);
    UI.end();
}

fun void panelSala()
{
    if (red.modo == 0) return;
    UI.separatorText(red.modo == 1 ? "Tu sala (eres el anfitrión)" : "Sala");
    UI.textWrapped(red.estado);
    UI.text(red.resumen());
}

// Sección 1 = The World Looks White (caja musical con las notas de Álvaro, o el zumbido)
// Sección 2 = The World Looks Red (los 6 instrumentos)
fun void pantallaElegir()
{
    ventanaCentral("Elige tus instrumentos", 820, 560);
    UI.text("The World Looks White / The World Looks Red se toca de corrido:");
    UI.textWrapped("primero White con el instrumento de la izquierda y, cuando White termina, la app pasa sola a Red con el de la derecha.");
    UI.spacing();
    if (UI.beginTable("secciones", 2, UI_TableFlags.BordersInnerV))
    {
        UI.tableNextColumn();
        UI.separatorText("Sección 1 - The World Looks White");
        UI.setNextItemWidth(-1);
        UI.combo("##instrumento1", instSeccion1, NOMBRE_SECCION1);
        if (instSeccion1.val() == 0) UI.textWrapped("Caja musical (DSoundFont V4, licencia CC0): la melodía de White, 2 veces, después de la intro.");
        if (instSeccion1.val() == 1)
        {
            UI.textWrapped("Violines y violas en trémolo, grabados de verdad (VSCO, licencia CC0). Se toca libre: tecla 1 = G#5, tecla 2 = A#5; el mouse o trackpad de arriba a abajo baja el pitch y de izquierda a derecha sube la intensidad.");
        }
        if (instSeccion1.val() == 2) UI.textWrapped("Zumbido (Menacing Hum): arrastra el mouse o el trackpad hacia arriba para que crezca y hacia abajo para que se apague.");
        UI.tableNextColumn();
        UI.separatorText("Sección 2 - The World Looks Red");
        UI.setNextItemWidth(-1);
        UI.combo("##instrumento2", instSeccion2, NOMBRE_INST_RED);
        if (instSeccion2.val() == 0) UI.textWrapped("Órgano de iglesia (aditivo), con el órgano agudo de 0:42 y 3:33.");
        if (instSeccion2.val() == 1) UI.textWrapped("Violín principal. En el panel cambias el vibrato y el sonido.");
        if (instSeccion2.val() == 2) UI.textWrapped("Piano (Steinway, licencia CC0) con el arpa del comienzo.");
        if (instSeccion2.val() == 3) UI.textWrapped("Cello (sección de cellos de VSCO, licencia CC0) con un eco suave.");
        if (instSeccion2.val() == 4) UI.textWrapped("Guitarra distorsionada (power chords).");
        if (instSeccion2.val() == 5) UI.textWrapped("Batería: bombo, caja, platillos y toms.");
        UI.endTable();
    }
    UI.spacing(); UI.spacing();
    if (UI.button("Tocar  -  The World Looks White / The World Looks Red", @(-1, 56)))
    {
        if (red.modo == 0 && empezarEnRed.val()) irSeccion2();
        else irSeccion1();
    }
    if (red.modo == 0) UI.checkbox("Empezar directo en Red (para practicar)", empezarEnRed);
    UI.textWrapped("En los instrumentos con notas: bloques que caen; aprietas la tecla de cada bloque y la app toca el acorde, el arpegio o el ritmo completo.");
    UI.spacing();
    panelSala();
    UI.spacing();
    if (UI.button("Volver al inicio", @(-1, 30))) { red.salir(); irA(0); }
    UI.end();
}

fun void abrirPanel(string titulo)
{
    UI.setNextWindowPos(@(anchoVentana - anchoPanel, 0), UI_Cond.Always);
    UI.setNextWindowSize(@(anchoPanel, altoVentana), UI_Cond.Always);
    UI.begin(titulo, null, UI_WindowFlags.NoResize | UI_WindowFlags.NoMove | UI_WindowFlags.NoCollapse);
}

fun string reloj(float s)
{
    Math.max(0.0, s) $ int => int seg;
    return (seg / 60) + ":" + (seg % 60 < 10 ? "0" : "") + (seg % 60);
}

UI_Float volumenViolin(1.0);
UI_Float vibCents(18.0);
UI_Float vibVel(5.5);
UI_Float vibRetardo(0.25);
UI_Float brilloViolin(0.55);
UI_Float ataqueViolin(0.06);
UI_Float salaViolin(0.12);

fun void panelViolin()
{
    UI.setNextItemWidth(-110);
    if (UI.slider("Volumen", volumenViolin, 0.0, 1.5)) violin.volumen(volumenViolin.val());
    UI.text("Vibrato");
    UI.setNextItemWidth(-110);
    if (UI.slider("Profundidad", vibCents, 0.0, 60.0)) violin.vibrato(vibCents.val(), vibVel.val(), vibRetardo.val());
    UI.setNextItemWidth(-110);
    if (UI.slider("Velocidad Hz", vibVel, 1.0, 9.0)) violin.vibrato(vibCents.val(), vibVel.val(), vibRetardo.val());
    UI.setNextItemWidth(-110);
    if (UI.slider("Retardo s", vibRetardo, 0.0, 1.0)) violin.vibrato(vibCents.val(), vibVel.val(), vibRetardo.val());
    UI.text("Sonido");
    UI.setNextItemWidth(-110);
    if (UI.slider("Brillo", brilloViolin, 0.0, 1.0)) brilloViolin.val() => violin.brilloRel;
    UI.setNextItemWidth(-110);
    if (UI.slider("Ataque s", ataqueViolin, 0.005, 0.4)) ataqueViolin.val() => violin.ataqueSeg;
    UI.setNextItemWidth(-110);
    if (UI.slider("Sala", salaViolin, 0.0, 0.5)) violin.cantidadSala(salaViolin.val());
    if (UI.button("Valores por defecto", @(-1, 26)))
    {
        1.0 => volumenViolin.val; 18.0 => vibCents.val; 5.5 => vibVel.val; 0.25 => vibRetardo.val;
        0.55 => brilloViolin.val; 0.06 => ataqueViolin.val; 0.12 => salaViolin.val;
        violin.volumen(1.0); violin.vibrato(18.0, 5.5, 0.25); 0.55 => violin.brilloRel; 0.06 => violin.ataqueSeg; violin.cantidadSala(0.12);
    }
}

// valores por defecto: medidos contra el FLEX "KEY Grand Piano" (referencia elegida por Álvaro)
UI_Float volumenPiano(1.0);
UI_Float gravesPiano(0.5);
UI_Float tiritonPiano(12.0);
UI_Float doblePiano(0.0);
UI_Float chorusPiano(0.0);
UI_Float brilloPiano(0.0);
UI_Float salaPiano(0.12);

fun void panelPiano()
{
    UI.setNextItemWidth(-110);
    if (UI.slider("Volumen", volumenPiano, 0.0, 1.5)) piano.volumen(volumenPiano.val());
    UI.setNextItemWidth(-110);
    if (UI.slider("Graves", gravesPiano, 0.0, 1.0)) piano.graves(gravesPiano.val());
    UI.text("Tiritón (dos pianos apenas desafinados)");
    UI.setNextItemWidth(-110);
    if (UI.slider("Cents", tiritonPiano, 0.0, 40.0)) tiritonPiano.val() => piano.tiritonCents;
    UI.setNextItemWidth(-110);
    if (UI.slider("2.º piano", doblePiano, 0.0, 1.0)) doblePiano.val() => piano.doble;
    UI.text("Sonido");
    UI.setNextItemWidth(-110);
    if (UI.slider("Chorus", chorusPiano, 0.0, 1.0)) piano.chorus(chorusPiano.val());
    UI.setNextItemWidth(-110);
    if (UI.slider("Brillo", brilloPiano, 0.0, 1.0)) piano.brillo(brilloPiano.val());
    UI.setNextItemWidth(-110);
    if (UI.slider("Sala", salaPiano, 0.0, 0.5)) piano.cantidadSala(salaPiano.val());
    if (UI.button("Valores por defecto", @(-1, 26)))
    {
        1.0 => volumenPiano.val; 0.5 => gravesPiano.val; 12.0 => tiritonPiano.val; 0.0 => doblePiano.val;
        0.0 => chorusPiano.val; 0.0 => brilloPiano.val; 0.12 => salaPiano.val;
        piano.volumen(1.0); piano.graves(0.5); 12.0 => piano.tiritonCents; 0.0 => piano.doble;
        piano.chorus(0.0); piano.brillo(0.0); piano.cantidadSala(0.12);
    }
}

UI_Float volumenCello(1.0); UI_Float ecoCello(0.30); UI_Float salaCello(0.08);
UI_Float volumenGuitarra(1.0); UI_Float distGuitarra(0.42);
UI_Float volumenBateria(1.0);
UI_Float volumenMusicbox(1.0); UI_Float salaMusicbox(0.10);
UI_Float volumenViolinW(1.0); UI_Float salaViolinW(0.10);
fun void panelSimple()
{
    if (instActual == 3)
    {
        UI.setNextItemWidth(-110);
        if (UI.slider("Volumen", volumenCello, 0.0, 1.5)) cello.volumen(volumenCello.val());
        UI.setNextItemWidth(-110);
        if (UI.slider("Eco", ecoCello, 0.0, 1.0)) cello.eco(0.25, 0.16, ecoCello.val());
        UI.setNextItemWidth(-110);
        if (UI.slider("Sala", salaCello, 0.0, 0.5)) cello.cantidadSala(salaCello.val());
    }
    else if (instActual == 4)
    {
        UI.setNextItemWidth(-110);
        if (UI.slider("Volumen", volumenGuitarra, 0.0, 1.5)) guitarra.volumen(volumenGuitarra.val());
        UI.setNextItemWidth(-110);
        if (UI.slider("Distorsión", distGuitarra, 0.0, 1.0)) guitarra.distorsion(distGuitarra.val());
    }
    else if (instActual == 5)
    {
        UI.setNextItemWidth(-110);
        if (UI.slider("Volumen", volumenBateria, 0.0, 1.5)) bateria.volumen(volumenBateria.val());
    }
    else if (instActual == 7)
    {
        UI.setNextItemWidth(-110);
        if (UI.slider("Volumen", volumenViolinW, 0.0, 1.5)) violinWhite.volumen(volumenViolinW.val());
        UI.setNextItemWidth(-110);
        if (UI.slider("Sala", salaViolinW, 0.0, 0.5)) violinWhite.cantidadSala(salaViolinW.val());
    }
    else
    {
        UI.setNextItemWidth(-110);
        if (UI.slider("Volumen", volumenMusicbox, 0.0, 1.5)) musicbox.volumen(volumenMusicbox.val());
        UI.setNextItemWidth(-110);
        if (UI.slider("Sala", salaMusicbox, 0.0, 0.5)) musicbox.cantidadSala(salaMusicbox.val());
    }
}

fun void pantallaOrgano()
{
    abrirPanel(nombreSeccion() + " - " + NOMBRE_INST[instActual]);

    UI.separatorText("Canción (" + (seccionActual == 1 ? "sección 1: White" : "sección 2: Red") + ")");
    if (red.modo == 2)
        UI.textWrapped(reproduciendo ? "Tocando (manda el anfitrión)" : "Esperando que el anfitrión dé Empezar...");
    else
    {
        if (!reproduciendo) { if (UI.button("Empezar", @(-1, 40))) { if (red.modo == 1) red.darEmpezar(); else empezarLocal(); } }
        else { if (UI.button("Detener", @(-1, 40))) { if (red.modo == 1) red.darDetener(); else detenerLocal(); } }
    }
    tiempoCancion() => float t;
    UI.progressBar(Math.max(0.0, Math.min(1.0, t / Math.max(1.0, largoSeccion()))), @(-1, 0), reloj(t) + " / " + reloj(largoSeccion()));
    UI.setNextItemWidth(-90);
    if (UI.combo("Velocidad", velocidad, NOMBRE_VEL) && reproduciendo) { detenerLocal(); }
    UI.checkbox("Guía: la app aprieta por ti", guia);
    if (red.modo == 0 && nNotas > 0)
        UI.checkbox("Empezar donde entra el " + NOMBRE_INST_MIN[instActual] + " (" + reloj(part.inicio[0]) + ")", desdeOrgano);
    if (UI.checkbox("Canción original de fondo", conFondo))
    {
        if (conFondo.val()) cargarFondo();
        if (reproduciendo && tiempoCancion() >= desde) sincronizarFondo();
    }
    if (fondoCargado == -1) UI.textWrapped("No está la grabación (" + archivoFondo + ") en este computador.");
    if (conFondo.val() && fondoCargado == 1)
    {
        UI.setNextItemWidth(-90);
        if (UI.slider("Fondo", volumenFondo, 0.0, 1.0)) volumenFondo.val() => volFondo.gain;
    }

    UI.separatorText("Puntaje");
    UI.text("Aciertos: " + aciertos + "    Perdidos: " + perdidos + "    de " + nGrupos);

    UI.separatorText("Instrumento");
    if (instActual == 0)
    {
        UI.setNextItemWidth(-90);
        if (UI.slider("Volumen", volumenOrgano, 0.0, 1.5)) organo.volumen(volumenOrgano.val());
    }
    else if (instActual == 1) panelViolin();
    else if (instActual == 2) panelPiano();
    else panelSimple();
    UI.setNextItemWidth(-1);
    if (UI.combo("##filas", filasTeclas, NOMBRE_FILAS)) cambiarFilas();

    UI.separatorText("Vista");
    UI.setNextItemWidth(-90);
    UI.slider("Caída", velocidadCaida, 1.0, 5.0);

    UI.separatorText("Cómo tocar");
    UI.textWrapped("Cuando un bloque toca la línea roja, aprieta su tecla. La app toca el acorde o el arpegio completo, a tiempo.");
    UI.textWrapped("Los bloques anchos con dos teclas (por ejemplo 1 + 2) se aprietan juntas.");
    UI.textWrapped(nNotas + " notas del MIDI -> " + nGrupos + " teclas para apretar.");
    UI.textWrapped("Fuera de la canción, cada tecla toca su nota para probar.");
    UI.textWrapped("MIDI: " + midiNombre);

    panelSala();
    UI.spacing();
    if (seccionActual == 1 && red.modo == 0 && UI.button("Saltar a Red (" + NOMBRE_INST_RED[instSeccion2.val()] + ")", @(-1, 34)))
    { if (reproduciendo) pasarARed(); else irSeccion2(); }
    if (UI.button("Cambiar instrumento", @(-1, 34))) irA(1);
    UI.end();
}

fun void pantallaZumbido()
{
    abrirPanel("White - Zumbido");
    UI.separatorText("Canción (sección 1: White)");
    if (red.modo == 2)
        UI.textWrapped(reproduciendo ? "Tocando (manda el anfitrión)" : "Esperando que el anfitrión dé Empezar...");
    else
    {
        if (!reproduciendo) { if (UI.button("Empezar", @(-1, 40))) { if (red.modo == 1) red.darEmpezar(); else empezarLocal(); } }
        else { if (UI.button("Detener", @(-1, 40))) { if (red.modo == 1) red.darDetener(); else detenerLocal(); } }
    }
    tiempoCancion() => float tz;
    UI.progressBar(Math.max(0.0, Math.min(1.0, tz / LARGO_WHITE)), @(-1, 0), reloj(tz) + " / " + reloj(LARGO_WHITE));
    UI.textWrapped("Al terminar White pasas solo a Red con: " + NOMBRE_INST_RED[instSeccion2.val()] + ".");
    if (UI.checkbox("Canción original de fondo", conFondo))
    {
        if (conFondo.val()) cargarFondo();
        if (reproduciendo && tiempoCancion() >= desde) sincronizarFondo();
    }
    if (fondoCargado == -1) UI.textWrapped("No está la grabación (" + archivoFondo + ") en este computador.");
    if (conFondo.val() && fondoCargado == 1)
    {
        UI.setNextItemWidth(-90);
        if (UI.slider("Fondo", volumenFondo, 0.0, 1.0)) volumenFondo.val() => volFondo.gain;
    }
    UI.separatorText("Nota");
    UI.setNextItemWidth(-90);
    if (UI.combo("Nota", notaZumbido, NOMBRES_NOTA)) zumbido.cambiarNota(12 * (octavaZumbido.val() + 1) + notaZumbido.val());
    UI.setNextItemWidth(-90);
    if (UI.slider("Octava", octavaZumbido, 1, 4)) zumbido.cambiarNota(12 * (octavaZumbido.val() + 1) + notaZumbido.val());
    UI.separatorText("Intensidad");
    UI.setNextItemWidth(-90);
    if (UI.slider("Intensidad", intensidadUI, 0.0, 1.0)) zumbido.intensidad(intensidadUI.val());
    if (UI.button("Silencio", @(-1, 34))) { 0 => intensidadUI.val; zumbido.intensidad(0); }
    UI.textWrapped("Arrastra el mouse o el trackpad hacia arriba o abajo en la zona izquierda. También con las flechas.");
    panelSala();
    UI.spacing();
    if (red.modo == 0 && UI.button("Saltar a Red (" + NOMBRE_INST_RED[instSeccion2.val()] + ")", @(-1, 34)))
    { if (reproduciendo) pasarARed(); else { zumbido.intensidad(0); irSeccion2(); } }
    if (UI.button("Cambiar instrumento", @(-1, 34))) irA(1);
    UI.end();
}

fun void pantallaViolin()
{
    abrirPanel("White - Violín (trémolo)");
    UI.separatorText("Canción (sección 1: White)");
    if (red.modo == 2)
        UI.textWrapped(reproduciendo ? "Tocando (manda el anfitrión)" : "Esperando que el anfitrión dé Empezar...");
    else
    {
        if (!reproduciendo) { if (UI.button("Empezar", @(-1, 40))) { if (red.modo == 1) red.darEmpezar(); else empezarLocal(); } }
        else { if (UI.button("Detener", @(-1, 40))) { if (red.modo == 1) red.darDetener(); else detenerLocal(); } }
    }
    tiempoCancion() => float tv;
    UI.progressBar(Math.max(0.0, Math.min(1.0, tv / LARGO_WHITE)), @(-1, 0), reloj(tv) + " / " + reloj(LARGO_WHITE));
    UI.textWrapped("Al terminar White pasas solo a Red con: " + NOMBRE_INST_RED[instSeccion2.val()] + ".");
    if (UI.checkbox("Canción original de fondo", conFondo))
    {
        if (conFondo.val()) cargarFondo();
        if (reproduciendo && tiempoCancion() >= desde) sincronizarFondo();
    }
    if (fondoCargado == -1) UI.textWrapped("No está la grabación (" + archivoFondo + ") en este computador.");
    if (conFondo.val() && fondoCargado == 1)
    {
        UI.setNextItemWidth(-90);
        if (UI.slider("Fondo", volumenFondo, 0.0, 1.0)) volumenFondo.val() => volFondo.gain;
    }
    UI.separatorText("Cómo tocar");
    UI.textWrapped("Tecla 1 = G#5 y tecla 2 = A#5: suenan mientras las mantienes.");
    UI.textWrapped("Mueve el mouse o el trackpad en la zona izquierda: de arriba hacia abajo baja el pitch (abajo del todo llegan a G5); de izquierda a derecha sube la intensidad (a la izquierda no suena).");
    UI.separatorText("Ahora");
    UI.text(tocandoViolinW >= 0 ? "Suena: " + NOMBRE_NOTA_VIOLIN_W[tocandoViolinW] : "Suena: nada");
    UI.progressBar(pitchFracViolinW, @(-1, 0), "pitch -" + Std.ftoa(pitchFracViolinW * (tocandoViolinW >= 0 ? -RANGO_VIOLIN_W[tocandoViolinW] : 1.0), 2) + " semitonos");
    UI.progressBar(intensidadViolinW, @(-1, 0), "intensidad " + ((intensidadViolinW * 100) $ int) + " %");
    UI.separatorText("Instrumento");
    UI.setNextItemWidth(-90);
    if (UI.slider("Volumen", volumenViolinW, 0.0, 1.5)) violinWhite.volumen(volumenViolinW.val());
    UI.setNextItemWidth(-90);
    if (UI.slider("Sala", salaViolinW, 0.0, 0.5)) violinWhite.cantidadSala(salaViolinW.val());
    panelSala();
    UI.spacing();
    if (red.modo == 0 && UI.button("Saltar a Red (" + NOMBRE_INST_RED[instSeccion2.val()] + ")", @(-1, 34)))
    { if (reproduciendo) pasarARed(); else { violinWhite.todoOff(); irSeccion2(); } }
    if (UI.button("Cambiar instrumento", @(-1, 34))) irA(1);
    UI.end();
}

// teclas 1/2 y mouse del violín de White
fun void actualizarViolin()
{
    for (0 => int k; k < TECLA_VIOLIN_W.size(); k++)
    {
        GWindow.key(TECLA_VIOLIN_W[k]) => int apretada;
        if (apretada && !teclaViolinAntes[k])
        {
            if (tocandoViolinW >= 0) violinWhite.notaOff(NOTA_VIOLIN_W[tocandoViolinW]);
            k => tocandoViolinW;
            violinWhite.bend(RANGO_VIOLIN_W[k] * pitchFracViolinW);
            violinWhite.notaOn(NOTA_VIOLIN_W[k], 0.8);
        }
        if (!apretada && teclaViolinAntes[k] && tocandoViolinW == k)
        {
            violinWhite.notaOff(NOTA_VIOLIN_W[k]);
            -1 => tocandoViolinW;
        }
        apretada => teclaViolinAntes[k];
    }

    // mouse / trackpad sobre la zona izquierda: x = intensidad, y = pitch
    UI.getMousePos() => vec2 m;
    anchoVentana - anchoPanel => float zonaW;
    if (m.x >= 0 && m.x <= zonaW && m.y >= 0 && m.y <= altoVentana && !arrastrandoBorde && zonaW > 10)
    {
        Math.max(0.0, Math.min(1.0, m.x / zonaW)) => intensidadViolinW;
        Math.max(0.0, Math.min(1.0, m.y / altoVentana)) => pitchFracViolinW;
    }
    violinWhite.intensidad(intensidadViolinW);
    if (tocandoViolinW >= 0) violinWhite.bend(RANGO_VIOLIN_W[tocandoViolinW] * pitchFracViolinW);

    // dibujo: un punto donde está el mouse y el estado arriba
    10.0 / altoVentana => float k;
    puntoViolin.pos(@((intensidadViolinW - 0.5) * zonaW * k, (0.5 - pitchFracViolinW) * 10.0, 0.2));
    puntoViolinMat.color(tocandoViolinW >= 0 ? @(1.0, 0.55, 0.3) : @(0.5, 0.5, 0.6));
    if (tocandoViolinW >= 0)
        textoViolin.text(NOMBRE_NOTA_VIOLIN_W[tocandoViolinW] + "   pitch -" + Std.ftoa(-RANGO_VIOLIN_W[tocandoViolinW] * pitchFracViolinW, 1)
                         + "   intensidad " + ((intensidadViolinW * 100) $ int) + " %");
    else textoViolin.text("Aprieta 1 (G#5) o 2 (A#5)");
}

// ------------------------- CUADRO A CUADRO --------------------------
// grupo en espera más cercano que se toca con el carril c en el tiempo t (-1 si no hay)
fun int grupoPara(int c, float t)
{
    for (0 => int k; k < nGrupos; k++)
    {
        if (juego.gIni[k] > t + ANTES) return -1;      // están ordenados por tiempo
        if (estado[k] != 0 || t > juego.gIni[k] + DESPUES) continue;
        juego.gCarril[k] => int c0;
        if (c == c0 || (juego.gAncho[k] == 2 && c == c0 + 1)) return k;
    }
    return -1;
}

fun void actualizarOrgano()
{
    tiempoCancion() => float t;
    juego.nCarriles => int n;

    // teclas de los carriles
    for (0 => int c; c < n; c++)
    {
        GWindow.key(juego.codigo[c]) => int apretada;
        if (apretada && !teclaAntes[c])
        {
            now => apretadaEn[c];
            -1 => int k;
            if (reproduciendo) grupoPara(c, t) => k;
            if (k >= 0)
            {
                if (juego.gAncho[k] == 1) acertar(k);
                else
                {
                    // combo: la otra tecla tiene que estar apretada o recién apretada
                    juego.gCarril[k] => int c0;
                    (c == c0 ? c0 + 1 : c0) => int otra;
                    if (GWindow.key(juego.codigo[otra]) || (now - apretadaEn[otra]) / second < JUNTAS) acertar(k);
                }
            }
            else if (!reproduciendo)
            {
                // tocar libre, para probar cómo suena cada carril
                juego.notaCarril[c] => sonandoCarril[c];
                inst.notaOn(sonandoCarril[c], 0.8);
            }
        }
        if (!apretada && sonandoCarril[c] >= 0) { inst.notaOff(sonandoCarril[c]); -1 => sonandoCarril[c]; }
        apretada => teclaAntes[c];

        // color de la tecla
        if (apretada) teclaMat[c].color(colorCarril(c, 1.3));
        else if (brilloCarril[c]) teclaMat[c].color(colorCarril(c, 0.9));
        else teclaMat[c].color(colorCarril(c, 0.35));
        guiaMat[c].color(colorCarril(c, brilloCarril[c] ? 0.3 : 0.12));
    }

    // cuenta regresiva y mensajes
    textoCentro.size(Math.min(1.0, anchoIzq / 22.0));
    if (reproduciendo && t < desde) textoCentro.text("" + (Math.ceil(desde - t) $ int));
    else if (!reproduciendo) textoCentro.text(red.modo == 2 ? "Esperando al anfitrión" : "Presiona Empezar");
    else if (seccionActual == 1 && t > part.largo + 1)
    {
        textoCentro.size(Math.min(0.5, anchoIzq / 36.0));
        textoCentro.text("Red entra en " + (Math.max(0.0, LARGO_WHITE - t) $ int) + " s");
    }
    else if (t > part.largo + 1) textoCentro.text("Fin");
    else
    {
        // en los silencios largos del órgano: avisar cuándo vuelve
        "" => string msj;
        for (0 => int k; k < nGrupos; k++)
            if (juego.gIni[k] > t)
            {
                if (juego.gIni[k] - t > 6) "Entra en " + ((juego.gIni[k] - t) $ int) + " s (" + reloj(juego.gIni[k]) + ")" => msj;
                break;
            }
        if (msj != "") textoCentro.size(Math.min(0.5, anchoIzq / 36.0));
        textoCentro.text(msj);
    }

    // bloques
    velocidadCaida.val() => float vel;
    for (0 => int k; k < nGrupos; k++)
    {
        juego.gIni[k] => float a;
        // guía: la app aprieta sola
        if (reproduciendo && guia.val() && estado[k] == 0 && t >= a) acertar(k);
        if (reproduciendo && estado[k] == 0 && t > a + DESPUES) { 2 => estado[k]; perdidos++; }

        LINEA_Y + (a - t) * vel => float yCabeza;
        LINEA_Y + (juego.gUltimo[k] - t) * vel => float yCola;
        if (yCabeza > 5.5 || yCola < LINEA_Y - 0.4)
        {
            cabeza[k].sca(@(0, 0, 1)); cola[k].sca(@(0, 0, 1)); comboTexto[k].sca(@(0, 0, 0));
            continue;
        }
        juego.gCarril[k] => int c;
        juego.gAncho[k] => int w;
        carrilX[c] + (w - 1) * carrilAncho / 2 => float x;
        carrilAncho * (w - 0.1) => float ancho;
        // cola: lo que la app toca después de apretar (más angosta)
        Math.max(yCabeza, LINEA_Y) => float colaAbajo;
        if (yCola > colaAbajo + 0.01)
        {
            cola[k].sca(@(ancho * 0.35, yCola - colaAbajo, 1));
            cola[k].pos(@(x, (yCola + colaAbajo) / 2, 0.04));
        }
        else cola[k].sca(@(0, 0, 1));
        // cabeza: se esconde al pasar la línea
        if (yCabeza >= LINEA_Y - 0.15 && estado[k] != 1)
        {
            cabeza[k].sca(@(ancho, 0.32, 1));
            cabeza[k].pos(@(x, Math.max(yCabeza, LINEA_Y - 0.15) + 0.16, 0.05));
        }
        else cabeza[k].sca(@(0, 0, 1));
        // colores
        if (estado[k] == 2) { cabezaMat[k].color(@(0.3, 0.3, 0.32)); colaMat[k].color(@(0.2, 0.2, 0.22)); }
        else if (estado[k] == 1) colaMat[k].color(colorCarril(c, 1.2));
        else { cabezaMat[k].color(colorCarril(c, 1.0)); colaMat[k].color(colorCarril(c, 0.5)); }
        // texto del combo
        if (w == 2 && estado[k] == 0 && yCabeza >= LINEA_Y - 0.15)
        {
            comboTexto[k].sca(@(1, 1, 1));
            comboTexto[k].text(juego.teclas(k));
            comboTexto[k].pos(@(x, Math.max(yCabeza, LINEA_Y - 0.15) + 0.16, 0.1));
        }
        else comboTexto[k].sca(@(0, 0, 0));
    }
}

fun void actualizarZumbido()
{
    // arrastrar con el botón izquierdo (o con el trackpad) sube/baja la intensidad
    if (GWindow.mouseLeft() && !arrastrandoBorde && !UI.isAnyItemActive() && !UI.isWindowHovered(UI_HoveredFlags.AnyWindow))
    {
        GWindow.mouseDeltaPos().y => float dy;
        Math.max(0.0, Math.min(1.0, intensidadUI.val() - dy / 350.0)) => intensidadUI.val;
        zumbido.intensidad(intensidadUI.val());
    }
    // también con las flechas
    if (GWindow.key(GWindow.KEY_UP)) { Math.min(1.0, intensidadUI.val() + 0.01) => intensidadUI.val; zumbido.intensidad(intensidadUI.val()); }
    if (GWindow.key(GWindow.KEY_DOWN)) { Math.max(0.0, intensidadUI.val() - 0.01) => intensidadUI.val; zumbido.intensidad(intensidadUI.val()); }

    zumbido.actual => float v;
    8.0 * v => float alto;
    barra.sca(@(2.2, Math.max(alto, 0.001), 1));
    barra.pos(@(0, -4.6 + alto / 2, 0.1));
    barraMat.color(@(0.3 + 0.7 * v, 0.15 + 0.2 * v, 0.1));
    textoZumbido.text(NOMBRES_NOTA[notaZumbido.val()] + (octavaZumbido.val() + 1) + "   intensidad " + ((v * 100) $ int) + " %");
}

// ------------------------- BUCLE PRINCIPAL --------------------------
while (true)
{
    GG.nextFrame() => now;
    distribuir();
    if (pantalla == 0) pantallaInicio();
    else if (pantalla == 1) pantallaElegir();
    else if (pantalla == 2) { pantallaOrgano(); actualizarOrgano(); }
    else if (pantalla == 3) { pantallaZumbido(); actualizarZumbido(); }
    else if (pantalla == 4) { pantallaViolin(); actualizarViolin(); }
    if (reproduciendo && seccionActual == 1 && pantalla >= 2 && tiempoCancion() >= LARGO_WHITE) pasarARed();
}
