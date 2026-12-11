// =====================================================================
//  ORQUESTA DE LAPTOPS - app principal (ChucK + ChuGL)
//  Abrir con tocar.bat (Windows) o tocar.command (Mac), doble clic. A mano:  chuck app.ck:MI_IP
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
//  Inicio -> "Escuchar ejemplo": la obra completa tocada perfecta con lo que ya está hecho (lib/ejemplo.ck).
// =====================================================================
@import "lib/organo.ck"
@import "lib/violin.ck"
@import "lib/violin_red.ck"
@import "lib/piano.ck"
@import "lib/muestreador.ck"
@import "lib/violin_tremolo.ck"
@import "lib/guitarra.ck"
@import "lib/guitarra_5150.ck"
@import "lib/bateria_original.ck"
@import "lib/bateria.ck"
@import "lib/bajo.ck"
@import "lib/zumbido.ck"
@import "lib/synth_vibrato.ck"
@import "lib/organo_sintetico.ck"
@import "lib/curvas_white.ck"
@import "lib/partitura.ck"
@import "lib/juego.ck"
@import "lib/red.ck"
@import "lib/ejemplo.ck"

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
155.0 => float LARGO_WHITE;        // s en que ENTRA RED (2:35,0). Álvaro, 2026-12-10: White se corta en 2:34,0 (medido) y hay
                                   // 1 s de silencio antes de Red (en la grabación Red entra ~3,6 s después del corte).
                                   // (2026-12-09 había pedido "0 segundos": Red entraba en 2:34 justo con el corte)
154.0 => float CORTE_WHITE;        // s en que se corta White: desde aquí hasta LARGO_WHITE no suena nada (el instrumento de White se calla)
8.0 => float PREVIA_RED;           // s antes de Red en que la pantalla pasa a Red si el de White ya terminó (ver pasarARedCon)
15.0 => float AVISO_RED;           // s antes de Red en que aparece "Prepárate" (ver avisoPreparate)
500 => int MAX_GRUPOS;            // bloques como máximo por partitura
int bloqueVisible[MAX_GRUPOS];     // para esconder cada bloque una sola vez (y no tocar los que no se ven)
int comboVisible[MAX_GRUPOS];
3.0 => float CUENTA_SEG;           // cuenta regresiva antes de empezar
0.27 => float PANEL_INICIAL;       // ancho inicial del panel derecho (fracción de la ventana)
0.35 => float ANTES;               // se puede apretar hasta esto antes de tiempo (s)
0.50 => float DESPUES;             // ... y hasta esto después (s)
2.5 => float TARDE_MAX;            // los bloques largos se pueden apretar hasta la mitad de su largo tarde (máx. esto): entran a tiempo
0.35 => float JUNTAS;              // las dos teclas de un combo: con esta diferencia como máximo (s)
1.5 => float NIVEL_EJEMPLO_WHITE;  // volumen general del ejemplo en White (solo la caja musical)
0.20 => float NIVEL_EJEMPLO_RED;   // 2026-12-09: con todos los instrumentos de Red (cello incluido), igual que pruebas/prueba_ejemplo.ck (0,36 antes)
// --------------------------------------------------------------------

"" => string miIp;
if (me.args() > 0) me.arg(0) => miIp;
// los argumentos, guardados al partir: dentro de un proceso lanzado con spork, me.arg() no los ve
string ARGV[0];
for (0 => int i; i < me.args(); i++) ARGV << me.arg(i);
"" => string sufijoNombre;          // (prueba_invitado con varios clientes en un mismo computador: "Laptop 9-c3")
if (miIp == "") "(desconocida: abre la app con tocar.bat o tocar.command)" => miIp;

["Do", "Do#", "Re", "Re#", "Mi", "Fa", "Fa#", "Sol", "Sol#", "La", "La#", "Si"] @=> string NOMBRES_NOTA[];
fun string nombreNota(int n) { return NOMBRES_NOTA[n % 12] + (n / 12 - 1); }

// ------------------------- AUDIO ------------------------------------
// BUSES (2026-12-09, Álvaro: "el órgano se rompe, suena saturado", "el piano suena con estática", "uno se laggea y se salta
// compases"): no era volumen sino PROCESADOR. Los 15 instrumentos (cada uno con su sala, coro y compresor) se calculaban
// siempre, aunque estuvieran callados: ~30 % de un núcleo sin tocar nada. En los Mac más lentos el audio no alcanzaba
// (estática) y el reloj de ese laptop se atrasaba (la sala lo corregía de golpe: compases saltados).
// Ahora cada instrumento suena por su propio bus estéreo (Pan2 con panType 0 = pasa tal cual) y solo los buses que se
// usan van conectados a la salida: en ChucK lo que no llega a dac no se calcula. Ver actualizarBuses().
15 => int NBUS;
Pan2 bus[NBUS];
for (0 => int b; b < NBUS; b++) 0 => bus[b].panType;
0 => int B_ORGANO; 1 => int B_VIOLIN; 2 => int B_VIOLIN_RED; 3 => int B_PIANO; 4 => int B_CELLO; 5 => int B_GUITARRA;
6 => int B_GUIT5150; 7 => int B_BATERIA; 8 => int B_BAT_ORIG; 9 => int B_CAJA; 10 => int B_VIOLIN_W; 11 => int B_SYNTH;
12 => int B_BAJO; 13 => int B_ORGSINT; 14 => int B_ZUMBIDO;
int busConectado[NBUS];
time busHasta[NBUS];
// VOLUMEN AL TOCAR (2026-12-10, Álvaro: "se rompía el sonido del órgano y del piano"). Los niveles de los instrumentos se
// ajustaron para la mezcla de "Escuchar ejemplo" (que después baja todo Red a 0,20); tocando, cada laptop suena sola y
// cuatro instrumentos pasaban el máximo. Medido tocando la parte completa solo, al volumen de la app (pico):
// piano 1,85 (+5,4 dB), guitarra 1,69 (+4,5), batería 1,33 (+2,4), bajo 2,08 (+6,4; 4,5 % del tiempo recortado);
// órgano 0,57, violín 0,73, cello 0,80, synth 0,68, caja 0,41, zumbido 0,46, Synth 1 0,31, violín W 0,15 (bien).
// Al tocar, esos cuatro se bajan para que su pico quede en 0,8. En "Escuchar ejemplo" van a 1 (la mezcla aprobada no cambia).
float GANANCIA_TOCAR[NBUS];
0 => int modoDemo;
0 => int planoSimulado;            // (prueba_voz) la prueba mueve el "mouse" del plano: no se lee el mouse real                 // (demo_transicion) todos los buses a 1: la mezcla del ejemplo, como si tocara todo el grupo
for (0 => int b; b < NBUS; b++) 1.0 => GANANCIA_TOCAR[b];
0.8 / 1.85 => GANANCIA_TOCAR[B_PIANO];
0.8 / 1.69 => GANANCIA_TOCAR[B_GUIT5150]; 0.8 / 1.69 => GANANCIA_TOCAR[B_GUITARRA];
0.8 / 1.33 => GANANCIA_TOCAR[B_BAT_ORIG];
0.8 / 2.08 => GANANCIA_TOCAR[B_BAJO];
// todos los buses -> limitador final -> salida: red de seguridad para que nada pase del máximo (subir un volumen
// del panel a 1,5 o sumar muchas notas no satura; solo actúa sobre 0,9, así que lo normal suena igual)
Pan2 mezcla; 0 => mezcla.panType;
Pan2 general; 0 => general.panType; mezcla => general;   // volumen general ("Escuchar ejemplo" lo cambia por tramo, antes del limitador)
Pan2 volSala; 0 => volSala.panType; general => volSala;   // el volumen que le pone el anfitrión a este laptop (sala)
volSala.chan(0) => Dyno limiteIzq => dac.chan(0);
volSala.chan(1) => Dyno limiteDer => dac.chan(1);
limiteIzq.limit(); limiteDer.limit();
0.9 => limiteIzq.thresh => limiteDer.thresh;
1::ms => limiteIzq.attackTime => limiteDer.attackTime;
150::ms => limiteIzq.releaseTime => limiteDer.releaseTime;
Organo organo;   organo.conectar(bus[B_ORGANO]); organo.volumen(0.7);   // 2026-12-09: Álvaro pidió el órgano más bajo (-3 dB), también en el ejemplo
Violin violin;   violin.conectar(bus[B_VIOLIN]);
// violín de Red (2026-12-09): VSCO solista + spiccato (CC0); si faltan las muestras queda el sintetizado
1.8 => float NIVEL_VIOLIN_RED;   // medido en la mezcla (igual que pruebas/prueba_ejemplo.ck)
ViolinRed violinRed; violinRed.cargar(me.dir() + "muestras/"); violinRed.conectar(bus[B_VIOLIN_RED]); violinRed.volumen(NIVEL_VIOLIN_RED);
Piano piano;     piano.conectar(bus[B_PIANO]);  piano.cargar(me.dir() + MUESTRAS_PIANO);
1.25 => float NIVEL_CELLO;        // 2026-12-09: medido, deja el cello al nivel del violín
Muestreador cello; cello.conectar(bus[B_CELLO]); cello.cargar(me.dir() + MUESTRAS_CELLO); cello.volumen(NIVEL_CELLO);
Guitarra guitarra; guitarra.conectar(bus[B_GUITARRA]);
// guitarra de Red elegida por Álvaro (2026-12-09): guitarra real limpia (FreePats, CC0) por un amplificador real
// capturado (NAM, Peavey 5150 con boost), un acorde grabado por forma (muestras/guitarra_5150/)
1.6 => float NIVEL_GUITARRA;      // 2026-12-09: Álvaro pidió guitarra y bajo más fuertes (+4 dB), igual que en pruebas/prueba_ejemplo.ck
Guitarra5150 guitarra5150; guitarra5150.conectar(bus[B_GUIT5150]); guitarra5150.cargar(me.dir() + "muestras/guitarra_5150/"); guitarra5150.volumen(NIVEL_GUITARRA);
Bateria bateria;   bateria.conectar(bus[B_BATERIA]);
// batería de Red "tal cual" (Álvaro, 2026-12-09: el MIDI de batería está malo): la batería original por compases
3.2 => float NIVEL_BATERIA_ORIG;   // 2026-12-09: Álvaro pidió la batería más fuerte (+4 dB) y después el doble (+6 dB más)
BateriaOriginal bateriaOrig; bateriaOrig.conectar(bus[B_BAT_ORIG]); bateriaOrig.cargar(me.dir() + "muestras/bateria_original/bateria_red.wav"); bateriaOrig.volumen(NIVEL_BATERIA_ORIG);
Muestreador musicbox; musicbox.conectar(bus[B_CAJA]); musicbox.cargar(me.dir() + MUESTRAS_MUSICBOX);
0.003 => musicbox.ataqueSeg; 0.7 => musicbox.releaseSeg;   // al soltar se apaga como en FL (unos 24 dB por segundo)
0.0 => musicbox.pisoFuerza;   // velocity sin piso: los golpecitos suaves de 1:08-1:35 bajan hasta ~-25 dB
musicbox.eco(0.25, 0.16, 0.0); musicbox.cantidadSala(0.10);
ViolinTremolo violinWhite; violinWhite.conectar(bus[B_VIOLIN_W]); violinWhite.cargar(me.dir() + "muestras/");   // VSCO violines + violas en trémolo (CC0)
SynthVibrato synthVib; synthVib.conectar(bus[B_SYNTH]);   // el synth con vibrato del comienzo de Red (fagot sintético)
// bajo de Red (2026-12-09, elegido por Álvaro): Finger Bass sin caída + senoidal grave, constante (lib/bajo.ck, CC0)
2.29 => float NIVEL_BAJO;         // medido: mismo volumen que tenía el Picked en la mezcla
Bajo bajo; bajo.conectar(bus[B_BAJO]); bajo.cargar(me.dir() + "muestras/bajo_finger/"); bajo.volumen(NIVEL_BAJO);
OrganoSintetico orgSint; orgSint.conectar(bus[B_ORGSINT]);   // el Sol agudo y bajito de White (por ahora solo en el ejemplo)
["Órgano", "Violín", "Piano", "Cello", "Guitarra", "Batería", "Caja musical", "Violín (trémolo)", "Synth (vibrato)", "Synth 1", "Bajo", "Ninguno"] @=> string NOMBRE_INST[];
["órgano", "violín", "piano", "cello", "guitarra", "batería", "caja musical", "violín (trémolo)", "synth", "synth 1", "bajo", "ninguno"] @=> string NOMBRE_INST_MIN[];
["Órgano", "Violín", "Piano", "Cello", "Guitarra", "Batería", "Synth (vibrato)", "Bajo", "Ninguno"] @=> string NOMBRE_INST_RED[];   // los de la sección 2 ("Ninguno" = no toca en Red, 2026-12-09)
// "Ninguno" (Álvaro, 2026-12-09: "en la primera o en la segunda quiero poder no elegir instrumento"): esa sección no se toca,
// solo se sigue el reloj de la obra (sin bloques ni sonido) y la app pasa sola a la otra sección.
11 => int NINGUNO;
Instrumento nada;                  // no suena (Instrumento base: todo vacío)
Partitura partNada;                // sin notas
// índice de la lista de Red -> número de instrumento (el synth es el 8, el bajo el 10, "Ninguno" el 11)
fun int instDeRed(int i) { if (i == 6) return 8; if (i == 7) return 10; if (i == 8) return NINGUNO; return i; }
// 1 = en el juego, las notas pegadas (legato) van en la misma frase: los pasajes largos quedan en pocas teclas (combos).
// 2026-12-09, Álvaro: "que todo sea sencillo de tocar; las secciones largas de la guitarra, con combos".
// órgano, violín, piano, cello, guitarra, batería, caja, violín W, synth, synth 1, bajo, ninguno
[0, 1, 0, 1, 1, 0, 0, 0, 0, 0, 1, 0] @=> int LEGATO_INST[];
0 => int SYNTH_LIBRE;              // 0 = el synth con vibrato se toca con bloques (partitura de sus 3 entradas); 1 = libre (pantalla 6)
0 => int instActual;               // 0 órgano, 1 violín, 2 piano, 3 cello, 4 guitarra, 5 batería, 6 caja musical (White), 7 violín con trémolo (White), 8 synth con vibrato (Red), 9 Synth 1 (White), 10 bajo (Red)
organo @=> Instrumento @ inst;     // el instrumento que se está tocando
Zumbido zumbido; zumbido.conectar(bus[B_ZUMBIDO]); zumbido.cargar(me.dir() + "muestras/zumbido/");   // el Menacing Hum que eligió Álvaro
spork ~ zumbido.motor();
Red red;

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
Partitura partBateriaTramos; partBateriaTramos.cargar(me.dir() + "partituras/red_bateria_tramos.txt");   // un bloque = 2 compases
Partitura partMusicbox; partMusicbox.cargar(me.dir() + PARTITURA_MUSICBOX);
Partitura partViolinWhite;          // vacía: el violín de White se toca libre (pantalla 4), sin bloques
Partitura partSynth; partSynth.cargar(me.dir() + "partituras/red_synth_vibrato.txt");   // sus 3 entradas (0:00, 1:42, 4:31)
Partitura partBajo; partBajo.cargar(me.dir() + "partituras/red_bajo.txt");

// "Escuchar ejemplo": la obra completa tocada perfecta con lo que ya tiene partitura.
// Suenan los instrumentos que Álvaro ya aprobó: caja musical + zumbido + Sol agudo (White); órgano, violín, piano, cello,
// guitarra, batería, bajo y synth con vibrato (Red). Mismos niveles que pruebas/prueba_ejemplo.ck.
// El zumbido y el Sol agudo (órgano sintético) entran y salen de a poco: siguen curvas (partituras/white_curvas.txt,
// con los tiempos que dictó Álvaro y la forma medida en la grabación).
// Guitarra de Red: guitarra real por el 5150 (elegida por Álvaro, 2026-12-09).
// Violín de Red (2026-12-09, Álvaro: "termina el violín"): VSCO solista + spiccato. Cello: todavía no decidido.
// El violín de White y el zumbido se tocan libres (sin partitura): tampoco suenan.
Ejemplo ejemplo;
ejemplo.agregar(musicbox, partMusicbox, 0.0);
ejemplo.agregar(organo, partOrgano, LARGO_WHITE);
ejemplo.agregar(piano, partPiano, LARGO_WHITE);
if (bateriaOrig.cargado) ejemplo.agregar(bateriaOrig, partBateriaTramos, LARGO_WHITE);
if (guitarra5150.cargado) ejemplo.agregar(guitarra5150, partGuitarra, LARGO_WHITE);
if (violinRed.cargado) ejemplo.agregar(violinRed, partViolin, LARGO_WHITE);
// 2026-12-09 (Álvaro: "todo está aprobado"): cello, bajo y synth con vibrato también (igual que pruebas/prueba_ejemplo.ck)
ejemplo.agregar(cello, partCello, LARGO_WHITE);
ejemplo.agregar(bajo, partBajo, LARGO_WHITE);
ejemplo.agregar(synthVib, partSynth, LARGO_WHITE);
CurvasWhite curvasWhite; curvasWhite.cargar(me.dir() + "partituras/white_curvas.txt");
zumbido @=> curvasWhite.zumbido.z; orgSint @=> curvasWhite.sol.o;
ejemplo.agregarCurva(curvasWhite.zumbido);
ejemplo.agregarCurva(curvasWhite.sol);
general @=> ejemplo.destinoNivel;   // el volumen por tramo va antes del limitador final
ejemplo.nivel(0.0, NIVEL_EJEMPLO_WHITE);
ejemplo.nivel(LARGO_WHITE, NIVEL_EJEMPLO_RED);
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
GGen raizSynth;                    // synth con vibrato de Red: tocar libre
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
// cartel "Prepárate" (avisoPreparate): siempre en la escena, escondido con escala 0 cuando no hace falta
GText avisoTitulo --> GG.scene(); avisoTitulo.color(@(1.0, 0.68, 0.25)); avisoTitulo.sca(@(0, 0, 0));
GText avisoLinea --> GG.scene();  avisoLinea.color(@(1, 1, 1));         avisoLinea.sca(@(0, 0, 0));
"" => string avisoTituloAct; "" => string avisoLineaAct; 0 => int avisoVisible;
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
// ---- el plano lo usan el violín de White y el Synth 1 (mismo modo de tocar) ----
0 => int planoInst;                        // 0 = violín (trémolo), 1 = Synth 1
// Synth 1 (Álvaro, 2026-12-08): tecla 1 = G#5 que baja a G5 (lo que escribió en FL, compases 4-8);
// tecla 2 = A#5 que baja en glissando hasta G5 (su segunda parte; primero dijo B5 -> G#5, pero en su FL
// el pitch del canal estaba corrido un semitono arriba). Arriba del marco = la nota, abajo = la de abajo.
[49, 50] @=> int TECLA_SYNTH1[];           // teclas 1 y 2
[68, 70] @=> int NOTA_SYNTH1[];            // G#5, A#5 (FL)
["G#5", "A#5"] @=> string NOMBRE_NOTA_SYNTH1[];
[-1.0, -3.0] @=> float RANGO_SYNTH1[];     // abajo del todo: las dos llegan a G5
TECLA_VIOLIN_W @=> int TECLAS_P[];
NOTA_VIOLIN_W @=> int NOTAS_P[];
NOMBRE_NOTA_VIOLIN_W @=> string NOMBRES_P[];
RANGO_VIOLIN_W @=> float RANGOS_P[];
UI_Float volumenSynth1(4.0);               // 1 = nivel de la grabación (muy bajito); 4 = +12 dB para tocarlo
UI_Float desafineSynth1(1.0);
fun void usarPlano(int cual)
{
    planoTodoOff();
    cual => planoInst;
    if (cual == 0)
    {
        TECLA_VIOLIN_W @=> TECLAS_P; NOTA_VIOLIN_W @=> NOTAS_P; NOMBRE_NOTA_VIOLIN_W @=> NOMBRES_P; RANGO_VIOLIN_W @=> RANGOS_P;
    }
    else
    {
        TECLA_SYNTH1 @=> TECLAS_P; NOTA_SYNTH1 @=> NOTAS_P; NOMBRE_NOTA_SYNTH1 @=> NOMBRES_P; RANGO_SYNTH1 @=> RANGOS_P;
        orgSint.volumen(volumenSynth1.val());
    }
    ayudaViolin.text(textoTeclasPlano("    ") + "    |    arriba/abajo: pitch    izquierda/derecha: intensidad");
    0 => ultimaTeclaViolinW;
    for (0 => int i; i < teclaViolinAntes.size(); i++) 0 => teclaViolinAntes[i];
}
// "tecla 1 = G#5 (baja a G5)" para cada tecla del instrumento del plano (las teclas son de la fila de números)
fun string textoTeclasPlano(string sep)
{
    "" => string s;
    for (0 => int k; k < TECLAS_P.size(); k++)
    {
        if (k > 0) sep +=> s;
        "tecla " + (TECLAS_P[k] - 48) + " = " + NOMBRES_P[k] + " (baja a " + nombreFL(NOTAS_P[k] + (RANGOS_P[k] $ int)) + ")" +=> s;
    }
    return s;
}
fun void planoOn(int n) { if (planoInst == 0) violinWhite.notaOn(n, 0.8); else orgSint.notaOn(n, 1.0); }
fun void planoOff(int n) { if (planoInst == 0) violinWhite.notaOff(n); else orgSint.notaOff(n); }
fun void planoBend(float st) { if (planoInst == 0) violinWhite.bend(st); else orgSint.bend(st); }
fun void planoIntensidad(float v) { if (planoInst == 0) violinWhite.intensidad(v); else orgSint.intensidad(Math.pow(v, 1.5)); }
fun void planoTodoOff()
{
    -1 => tocandoViolinW;
    violinWhite.todoOff();
    orgSint.todoOff(); orgSint.bend(0.0); orgSint.intensidad(1.0);   // el ejemplo lo usa con intensidad 1 y sin bend
}

// guías de notas en la zona (pedido de Álvaro, 2026-12-08): una línea por semitono con su nombre,
// y una línea tenue en la mitad entre dos notas (el umbral: desde ahí suena más cerca de la otra)
// el plano donde se toca va enmarcado, con margen a los cuatro lados (pedido de Álvaro, 2026-12-08)
3.3 => float PLANO_ARRIBA;                 // y del borde de arriba (deja lugar al texto de estado)
-3.7 => float PLANO_ABAJO;                 // y del borde de abajo (deja lugar a la ayuda)
0.9 => float PLANO_MARGEN_X;               // margen a izquierda y derecha
0.45 => float PLANO_PAD_Y;                 // las líneas de las notas van adentro, separadas del marco
PLANO_ARRIBA - PLANO_PAD_Y => float NOTA_ARRIBA_Y;   // y de la nota de la tecla
PLANO_ABAJO + PLANO_PAD_Y => float NOTA_ABAJO_Y;     // y de la nota más baja
GPlane planoFondo; FlatMaterial planoFondoMat; planoFondo.mat(planoFondoMat);
planoFondoMat.color(@(0.10, 0.11, 0.15)); planoFondo --> raizViolin;
GPlane planoBorde[4]; FlatMaterial planoBordeMat; planoBordeMat.color(@(0.70, 0.72, 0.85));
for (0 => int i; i < 4; i++) { planoBorde[i].mat(planoBordeMat); planoBorde[i] --> raizViolin; }
4 => int MAX_GUIAS_VIOLIN_W;               // hasta 3 semitonos de rango -> 4 notas
GPlane guiaNotaW[MAX_GUIAS_VIOLIN_W]; FlatMaterial guiaNotaWMat[MAX_GUIAS_VIOLIN_W];
GText guiaNotaWTxt[MAX_GUIAS_VIOLIN_W];
GPlane umbralW[MAX_GUIAS_VIOLIN_W]; FlatMaterial umbralWMat;
umbralWMat.color(@(0.30, 0.30, 0.38));
for (0 => int i; i < MAX_GUIAS_VIOLIN_W; i++)
{
    guiaNotaW[i].mat(guiaNotaWMat[i]); guiaNotaW[i] --> raizViolin;
    umbralW[i].mat(umbralWMat); umbralW[i] --> raizViolin;
    guiaNotaWTxt[i] --> raizViolin; guiaNotaWTxt[i].size(0.32);
}
0 => int ultimaTeclaViolinW;               // las guías muestran el rango de la última tecla tocada
["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"] @=> string NOTAS_FL[];
fun string nombreFL(int midi) { return NOTAS_FL[midi % 12] + (midi / 12); }   // FL: 60 = C5

// ------------------------- SYNTH CON VIBRATO DE RED: TOCAR LIBRE ----
// Sin bloques ni partitura: las notas las escribe Álvaro (2026-12-07). Por ahora, las del comienzo:
//   tecla 1 = B4, tecla 2 = C5, tecla 3 = D5 (nombres de FL), suenan mientras se mantienen.
//   Suena en Red 0:00-0:14, 1:44-2:07 y ~4:31-4:57. Para agregar notas, sumar en estas tablas.
[49, 50, 51] @=> int TECLA_SYNTH[];          // códigos de las teclas 1, 2 y 3
[59, 60, 62] @=> int NOTA_SYNTH[];           // B4, C5, D5 (FL)
["B4", "C5", "D5"] @=> string NOMBRE_NOTA_SYNTH[];
int teclaSynthAntes[3];
-1 => int tocandoSynth;                      // índice de la nota que suena (-1 = ninguna)
GText textoSynth --> raizSynth;
textoSynth.size(0.5); textoSynth.pos(@(0, 1.0, 0.5));
GText ayudaSynth --> raizSynth;
ayudaSynth.size(0.25); ayudaSynth.pos(@(0, -4.4, 0.5));
ayudaSynth.text("tecla 1 = B4    tecla 2 = C5    tecla 3 = D5    (mantener)");
UI_Float volumenSynth(1.0);
UI_Float vibratoSynth(40.0);
UI_Float salaSynth(0.15);

// ------------------------- ESTADO DE LA APP -------------------------
0 => int pantalla;                 // 0 inicio, 1 elegir, 2 tocar con bloques, 3 tocar zumbido, 4 violín de White libre, 5 escuchar ejemplo, 6 synth de Red libre
UI_String ipHost("192.168.");
0 => int pidiendoIp;               // 1 = en el inicio se apretó "Unirse a sala": se buscan salas solas (y se puede escribir la IP)
0 => int verIpManual;              // 1 = se abrió "Escribir la IP a mano"
0 => int idBusqueda;               // cambia con cada búsqueda (la que quedó vieja no entra sola)
"" => string ipAutoEntrar;         // sala encontrada sola: entra el ciclo principal (ver entrarSiHayUna)
// en la sala cada laptop se muestra con el final de su IP (ya no se pide nombre)
fun string nombreLaptop()
{
    miIp.rfind(".") => int p;
    if (p < 0 || miIp.charAt(0) == '(') return "Laptop";
    return "Laptop " + miIp.substring(p + 1) + sufijoNombre;
}
UI_Bool guia(false);
UI_Int velocidad(2);               // 0 = 50%, 1 = 75%, 2 = 100%
[0.5, 0.75, 1.0] @=> float FACTOR_VEL[];
["50 %", "75 %", "100 %"] @=> string NOMBRE_VEL[];
UI_Float velocidadCaida(2.2);      // unidades de pantalla por segundo
UI_Float volumenOrgano(0.7);
UI_Int notaZumbido(0);
UI_Int octavaZumbido(1);           // octava 1 + Do = MIDI 24 (Do1): el zumbido suena tal cual la grabación
UI_Float intensidadUI(0.0);
UI_Bool desdeOrgano(false);        // practicar desde donde entra el órgano (si no, la canción completa)

0 => int reproduciendo;
1 => int seccionActual;            // 1 = The World Looks White, 2 = The World Looks Red (se pasa sola de 1 a 2)
UI_Bool empezarEnRed(false);      // solo para practicar: saltarse White
UI_Int instSeccion1(0);            // 0 caja musical, 1 violín con trémolo, 2 zumbido, 3 Synth 1
["Caja musical", "Violín (trémolo)", "Zumbido", "Synth 1", "Ninguno"] @=> string NOMBRE_SECCION1[];   // el pitido se quitó (Álvaro no lo va a hacer)
UI_Int instSeccion2(0);            // índice en NOMBRE_INST_RED
UI_Int modoBateria(0);             // 0 batería + platillos, 1 solo batería, 2 solo platillos
["Batería + platillos", "Solo batería", "Solo platillos"] @=> string NOMBRE_MODO_BATERIA[];
time tInicio;
0.0 => float desde;                // segundo de la canción donde se empezó
0 => int generacion;               // cambia al detener: corta los grupos que estaban sonando
0 => int aciertos;
0 => int perdidos;

// en sala siempre al 100 % (todos tienen que ir al mismo ritmo)
fun float factorVel() { return red.modo != 0 ? 1.0 : FACTOR_VEL[velocidad.val()]; }

fun float tiempoCancion()
{
    if (!reproduciendo) return desde - CUENTA_SEG;
    return desde + ((now - tInicio) / second) * factorVel() - CUENTA_SEG;
}

// ---- reloj común de la obra (sala por Wi-Fi, lib/red.ck) ----
// tiempo de la obra = segundos desde que empieza White (en Red se le suma LARGO_WHITE)
fun float obraActual() { return (seccionActual == 2 ? LARGO_WHITE : 0.0) + tiempoCancion(); }
// le avisa a la red dónde está el reloj (después de cada cambio)
fun void marcarReloj()
{
    reproduciendo => red.corriendo;
    if (reproduciendo) now - obraActual()::second => red.ancla;
}
// mueve el reloj para que la obra vaya en el segundo T (lo usa el invitado para seguir al anfitrión)
fun void ponerObra(float T)
{
    if (!reproduciendo) return;
    T => float tc;
    if (seccionActual == 2) T - LARGO_WHITE => tc;
    if (tc < -CUENTA_SEG - PREVIA_RED - 1.0) return;   // (el anfitrión volvió a White: lo arregla "empezar")
    now - ((tc + CUENTA_SEG - desde) / factorVel())::second => tInicio;
    marcarReloj();
    // si el reloj saltó hacia adelante (unirse tarde, seguir al anfitrión), los bloques que ya pasaron no cuentan
    if (pantalla == 2) for (0 => int k; k < nGrupos; k++) if (estado[k] == 0 && juego.gIni[k] + tarde(k) < tc) 3 => estado[k];
}
fun void esperarAjuste() { while (true) { red.ajustar => now; ponerObra(obraActual() + red.correccion); } }
fun void esperarUnirse()
{
    while (true)
    {
        red.unirseEnCurso => now;
        // solo si ya está en una pantalla de tocar (si está eligiendo instrumento, parte cuando entre)
        if (reproduciendo || !(pantalla == 2 || pantalla == 3 || pantalla == 4 || pantalla == 6)) continue;
        empezarLocal();
        ponerObra(red.obraAnfitrion);
        <<< "Sala: me uní en curso, obra en", red.obraAnfitrion >>>;
    }
}
spork ~ esperarAjuste();
spork ~ esperarUnirse();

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
    marcarReloj();
}

fun void detenerLocal()
{
    0 => reproduciendo;
    generacion++;
    soltarLibres();
    inst.todoOff();
    for (0 => int c; c < MAX_CARRILES; c++) 0 => brilloCarril[c];
    marcarReloj();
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
    else if (k == 1) { if (violinRed.cargado) violinRed @=> inst; else violin @=> inst; partViolin @=> part; }
    else if (k == 2) { piano @=> inst; partPiano @=> part; }
    else if (k == 3) { cello @=> inst; partCello @=> part; }
    else if (k == 4) { if (guitarra5150.cargado) guitarra5150 @=> inst; else guitarra @=> inst; partGuitarra @=> part; }
    else if (k == 5)
    {
        if (bateriaOrig.cargado) { bateriaOrig.ponerModo(modoBateria.val()); bateriaOrig @=> inst; partBateriaTramos @=> part; }
        else { bateria @=> inst; partBateria @=> part; }
    }
    else if (k == 6) { musicbox @=> inst; partMusicbox @=> part; }
    else if (k == 7) { violinWhite @=> inst; partViolinWhite @=> part; }
    else if (k == 10) { bajo @=> inst; partBajo @=> part; }
    else if (k == NINGUNO) { nada @=> inst; partNada @=> part; }
    else { synthVib @=> inst; partSynth @=> part; }
    part.nota.size() => nNotas;
    LEGATO_INST[k] => juego.unirLegato;
    juego.armar(part, filasTeclas.val() + 1);
    Math.min(juego.grupos(), MAX_GRUPOS) $ int => nGrupos;
    for (0 => int g; g < MAX_GRUPOS; g++) { cabeza[g].sca(@(0, 0, 1)); cola[g].sca(@(0, 0, 1)); comboTexto[g].sca(@(0, 0, 0)); 0 => estado[g]; 0 => bloqueVisible[g]; 0 => comboVisible[g]; }
    -1.0 => anchoIzqArmado;
    // si la canción ya va andando (sala que partió mientras se elegía), lo que ya pasó no cuenta como perdido
    if (reproduciendo) for (0 => int g; g < nGrupos; g++) if (juego.gIni[g] + tarde(g) < tiempoCancion()) 3 => estado[g];
    <<< NOMBRE_INST[k], ":", nNotas, "notas ->", nGrupos, "presiones" >>>;
}

fun void irA(int p)
{
    if (pantalla == 2) { detenerLocal(); raizOrgano.detach(); }
    if (pantalla == 3) { zumbido.intensidad(0); raizZumbido.detach(); }
    if (pantalla == 4) { planoTodoOff(); raizViolin.detach(); }
    if (pantalla == 5) ejemplo.detener();
    if (pantalla == 6) { detenerLocal(); synthVib.todoOff(); -1 => tocandoSynth; raizSynth.detach(); }
    p => pantalla;
    if (p == 2) { raizOrgano --> GG.scene(); red.elegirInstrumento(NOMBRE_INST[instActual]); }
    if (p == 3) { raizZumbido --> GG.scene(); red.elegirInstrumento("Zumbido"); }
    if (p == 4) { raizViolin --> GG.scene(); red.elegirInstrumento(planoInst == 0 ? "Violín (trémolo)" : "Synth 1"); }
    if (p == 6) { raizSynth --> GG.scene(); red.elegirInstrumento("Synth (vibrato)"); }
}

// ------------------------- LA OBRA: WHITE Y DESPUÉS RED -------------
// Se toca de corrido: la sección 1 (White) con su instrumento y, cuando White termina
// (LARGO_WHITE), la app pasa sola a la sección 2 (Red) con el otro instrumento, sin parar.
fun void irSeccion1()
{
    1 => seccionActual;
    calcularPrimerasRed();
    if (instSeccion1.val() == 0) { elegirInstrumento(6); irA(2); }
    else if (instSeccion1.val() == 1)
    {
        // violín de White: tocar libre (teclas 1 y 2 + mouse), sin bloques
        inst.todoOff(); 7 => instActual; violinWhite @=> inst;
        usarPlano(0);
        irA(4);
    }
    else if (instSeccion1.val() == 3)
    {
        // Synth 1 (el Sol agudo de White): se toca en el plano, igual que el violín
        inst.todoOff(); 9 => instActual; orgSint @=> inst;
        usarPlano(1);
        irA(4);
    }
    else if (instSeccion1.val() == 2)
    {
        irA(3);
    }
    else { elegirInstrumento(NINGUNO); irA(2); }   // "Ninguno": solo el reloj hasta que entra Red
}
fun void irSeccion2()
{
    calcularPrimerasRed();
    2 => seccionActual;
    elegirInstrumento(instDeRed(instSeccion2.val()));
    irA(instActual == 8 && SYNTH_LIBRE ? 6 : 2);
}
// SILENCIO ANTES DE RED (2026-12-10, Álvaro): entre CORTE_WHITE (2:34) y LARGO_WHITE (2:35) el instrumento de White no suena,
// aunque la persona siga apretando o moviendo el mouse. Se llama en cada cuadro de ese segundo.
fun void callarWhite()
{
    soltarLibres();
    if (pantalla == 4) planoTodoOff();
    inst.todoOff();
    zumbido.intensidad(0); 0 => intensidadUI.val;
}
// cambia a Red sin detener la canción (todos los computadores lo hacen en el mismo segundo)
fun void pasarARed() { pasarARedCon(Math.max(0.0, tiempoCancion() - LARGO_WHITE)); }
// PREPARARSE PARA RED (2026-12-10, Álvaro: "Red empieza de golpe; que la gente vea que viene, 'prepárate', y sepa qué tecla
// tocar"). Si el instrumento de White ya no tiene nada que tocar (la caja termina en 2:06; "Ninguno" no toca), la pantalla
// pasa a Red PREVIA_RED s antes: se ven caer los bloques de Red con cuenta regresiva y el primero llega a la línea justo
// cuando Red entra. tRed = segundo de Red en que queda (negativo = faltan esos segundos). El reloj de la obra no cambia.
fun void pasarARedCon(float tRed)
{
    generacion++;
    soltarLibres();
    inst.todoOff();
    zumbido.intensidad(0); 0 => intensidadUI.val;
    2 => seccionActual;
    // primero el reloj de Red y después el juego: elegirInstrumento marca como "ya pasados" los bloques anteriores al
    // reloj actual; con el reloj de White (154 s) marcaba los primeros 2,5 min de Red (2026-12-10, se vio en la demo)
    0.0 => desde;
    now - ((CUENTA_SEG + tRed) / factorVel())::second => tInicio;
    elegirInstrumento(instDeRed(instSeccion2.val()));     // partitura y juego de Red
    (instActual == 8 && SYNTH_LIBRE ? 6 : 2) => int destino;   // el synth (si se toca libre) tiene su propia pantalla
    if (pantalla != destino)
    {
        if (pantalla == 2) raizOrgano.detach();
        if (pantalla == 3) raizZumbido.detach();
        if (pantalla == 4) { planoTodoOff(); raizViolin.detach(); }
        destino => pantalla;
        if (destino == 2) raizOrgano --> GG.scene(); else raizSynth --> GG.scene();
    }
    red.elegirInstrumento(NOMBRE_INST[instActual]);
    // (Red parte en tRed: 0 = justo al empezar; si el reloj ya iba pasado de LARGO_WHITE se respeta lo que lleva de más;
    // negativo = la pantalla pasó antes y la cuenta regresiva muestra cuánto falta)
    1 => reproduciendo;
    marcarReloj();
}
// ---- buses de audio: solo se calculan los instrumentos que pueden sonar ----
fun int busDeInst(int k)
{
    if (k == NINGUNO) return -1;
    if (k == 0) return B_ORGANO;
    if (k == 1) return violinRed.cargado ? B_VIOLIN_RED : B_VIOLIN;
    if (k == 2) return B_PIANO;
    if (k == 3) return B_CELLO;
    if (k == 4) return guitarra5150.cargado ? B_GUIT5150 : B_GUITARRA;
    if (k == 5) return bateriaOrig.cargado ? B_BAT_ORIG : B_BATERIA;
    if (k == 6) return B_CAJA;
    if (k == 7) return B_VIOLIN_W;
    if (k == 9) return B_ORGSINT;
    if (k == 10) return B_BAJO;
    return B_SYNTH;
}
fun int busWhite()
{
    instSeccion1.val() => int w;
    if (w == 1) return B_VIOLIN_W;
    if (w == 2) return B_ZUMBIDO;
    if (w == 3) return B_ORGSINT;
    if (w == 4) return -1;
    return B_CAJA;
}
fun string busesConectados()
{
    "" => string r; 0 => int n;
    for (0 => int b; b < NBUS; b++) if (busConectado[b]) { n++; r + " " + b => r; }
    return n + " (" + r + " )";
}
// ¿estamos en el segundo de silencio entre el corte de White (CORTE_WHITE) y la entrada de Red (LARGO_WHITE)?
// Tocando (también en sala) y en "Escuchar ejemplo". En ese segundo los buses de White quedan en 0.
fun int silencioAntesDeRed()
{
    if (pantalla == 5) { ejemplo.tiempo() => float te; return ejemplo.sonando && te >= CORTE_WHITE && te < LARGO_WHITE; }
    if (!reproduciendo || seccionActual != 1 || pantalla < 2) return 0;
    tiempoCancion() => float t;
    return t >= CORTE_WHITE && t < LARGO_WHITE;
}
fun int esBusWhite(int b) { return b == B_CAJA || b == B_VIOLIN_W || b == B_ORGSINT || b == B_ZUMBIDO; }
// se llama en cada cuadro. Tocando: el instrumento de White y el de Red (el paso a Red no corta nada);
// "Escuchar ejemplo": todos; en el resto, el instrumento elegido (por si hay un teclado MIDI).
// Un bus que ya no se usa se desconecta 2 s después (deja terminar las colas y las salas).
fun void actualizarBuses()
{
    int quiero[NBUS];
    busDeInst(instActual) => int b1; busWhite() => int bw; busDeInst(instDeRed(instSeccion2.val())) => int br;
    if (b1 >= 0) 1 => quiero[b1];
    if (pantalla == 5 || modoDemo) for (0 => int b; b < NBUS; b++) 1 => quiero[b];
    else if (pantalla >= 2) { if (bw >= 0) 1 => quiero[bw]; if (br >= 0) 1 => quiero[br]; }
    silencioAntesDeRed() => int callar;
    for (0 => int b; b < NBUS; b++)
    {
        (pantalla == 5 || modoDemo ? 1.0 : GANANCIA_TOCAR[b]) => float g;
        if (callar && esBusWhite(b)) 0.0 => g;   // corte de 2:34: se apaga de golpe, también la cola del eco y la sala
        if (Math.fabs(bus[b].gain() - g) > 0.0001) g => bus[b].gain;
        if (quiero[b])
        {
            now + 2::second => busHasta[b];
            if (!busConectado[b]) { bus[b] => mezcla; 1 => busConectado[b]; }
        }
        else if (busConectado[b] && now > busHasta[b]) { bus[b] =< mezcla; 0 => busConectado[b]; }
    }
}
// ¿el instrumento de White todavía tiene bloques por tocar o sonando? (si no, la pantalla puede pasar antes a Red)
fun int quedanBloques(float t)
{
    for (0 => int k; k < nGrupos; k++) if (juego.gFin[k] + 1.0 > t) return 1;
    return 0;
}
// las primeras teclas del instrumento de Red (se calculan al apretar Tocar, para el aviso)
"" => string primerasRed;
fun Partitura partDeInst(int k)
{
    if (k == 0) return partOrgano;
    if (k == 1) return partViolin;
    if (k == 2) return partPiano;
    if (k == 3) return partCello;
    if (k == 4) return partGuitarra;
    if (k == 5) return bateriaOrig.cargado ? partBateriaTramos : partBateria;
    if (k == 8) return partSynth;
    if (k == 10) return partBajo;
    return partNada;
}
fun void calcularPrimerasRed()
{
    instDeRed(instSeccion2.val()) => int k;
    Juego jr; LEGATO_INST[k] => jr.unirLegato; jr.armar(partDeInst(k), filasTeclas.val() + 1);
    "" => primerasRed;
    if (jr.grupos() == 0) { "no tocas en Red" => primerasRed; return; }
    for (0 => int g; g < Math.min(3, jr.grupos()) $ int; g++)
        primerasRed + (g > 0 ? "   ·   " : "") + jr.teclas(g) + " (" + nombreNota(jr.gNota[g]) + ", en " + reloj(jr.gIni[g]) + ")" => primerasRed;
}
// cartel arriba al centro en los últimos AVISO_RED s de White (y mientras cuenta antes de Red)
fun void avisoPreparate()
{
    if (!reproduciendo || pantalla < 2 || pantalla == 5) { esconderAviso(); return; }
    tiempoCancion() => float t;
    "" => string titulo; "" => string linea2;
    if (seccionActual == 1 && LARGO_WHITE - t <= AVISO_RED && LARGO_WHITE - t > 0)
    {
        "PREPÁRATE  ·  Red entra en " + (Math.ceil(LARGO_WHITE - t) $ int) + " s" => titulo;
        NOMBRE_INST_RED[instSeccion2.val()] + ":  " + primerasRed => linea2;
    }
    else if (seccionActual == 2 && t < 0)
    {
        "¡RED EN " + (Math.ceil(-t) $ int) + "!" => titulo;
        NOMBRE_INST_RED[instSeccion2.val()] + ":  " + primerasRed => linea2;
    }
    else if (seccionActual == 2 && t < 2.5) { "¡RED!" => titulo; }
    if (titulo == "") { esconderAviso(); return; }
    if (titulo != avisoTituloAct) { titulo => avisoTituloAct; avisoTitulo.text(titulo); }
    if (linea2 != avisoLineaAct) { linea2 => avisoLineaAct; avisoLinea.text(linea2); }
    Math.min(0.42, anchoIzq / 26.0) => float tam;
    avisoTitulo.size(tam); avisoLinea.size(tam * 0.5);
    avisoTitulo.pos(@(0, 3.9, 1.0)); avisoLinea.pos(@(0, 3.9 - tam * 1.1, 1.0));
    if (!avisoVisible) { avisoTitulo.sca(@(1, 1, 1)); avisoLinea.sca(@(1, 1, 1)); 1 => avisoVisible; }
}
fun void esconderAviso() { if (avisoVisible) { avisoTitulo.sca(@(0, 0, 0)); avisoLinea.sca(@(0, 0, 0)); 0 => avisoVisible; } }
fun float largoSeccion() { return seccionActual == 1 ? LARGO_WHITE : (instActual == NINGUNO ? partOrgano.largo : part.largo); }
fun string nombreSeccion() { return seccionActual == 1 ? "White" : "Red"; }

// ------------------------- TOCAR UN GRUPO ---------------------------
// Toca las notas del grupo k a su tiempo exacto en la canción (el reloj de la canción es el mismo en todos los
// computadores de la sala): da lo mismo si se apretó un poco antes o después, las notas caen a tiempo y juntas.
// Si se apretó tarde (2026-12-09, para que nadie tenga que ser experto en el ritmo):
//   - las notas que en la canción ya terminaron no suenan (salvo el primer acorde si el atraso es chico);
//   - las que todavía suenan en la canción ENTRAN AHORA con lo que les queda, en su lugar: así una nota larga,
//     un compás de batería o de guitarra se suman a tiempo aunque se aprieten 1-2 s tarde.
fun void sonarGrupo(int k, int gen)
{
    juego.gPrimera[k] => int i0;
    juego.gUltima[k] => int i1;
    i1 - i0 + 1 => int n;
    tiempoCancion() => float ahora;
    // eventos: encender y apagar, ordenados por tiempo
    float tEv[0]; int notaEv[0]; int prende[0]; float velEv[0];
    for (i0 => int i; i <= i1; i++)
    {
        part.inicio[i] => float a;
        a + part.duracion[i] => float fin;
        if (a < ahora - 0.12)
        {
            (a <= juego.gIni[k] + 0.01 && ahora - a <= DESPUES) => int primerAcorde;
            if (fin > ahora + 0.05) ahora => a;                        // sigue sonando: entra ahora, en su lugar
            else if (!primerAcorde) continue;                          // ya terminó
            else { ahora => a; Math.max(fin, ahora + 0.15) => fin; }   // el primer acorde suena igual, cortito
        }
        tEv << a; notaEv << part.nota[i]; prende << 1; velEv << part.fuerza[i];
        tEv << fin; notaEv << part.nota[i]; prende << 0; velEv << 0;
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
    // si el reloj salta hacia adelante mientras el bloque suena (la sala corrigió un laptop atrasado), las notas que
    // quedaron atrás más de 0,15 s no se tocan: antes sonaban todas juntas de golpe (2026-12-10). Su apagado también se salta.
    int saltada[128];
    for (0 => int e; e < tEv.size(); e++)
    {
        (tEv[e] - tiempoCancion()) / factorVel() => float espera;
        if (espera > 0) espera::second => now;
        if (gen != generacion) return;
        if (prende[e])
        {
            if (tiempoCancion() - tEv[e] > 0.15) { saltada[notaEv[e]]++; continue; }
            inst.tiempo(Math.max(tEv[e], tiempoCancion())); inst.notaOn(notaEv[e], velEv[e]);   // la batería/guitarra original: el trozo de AHORA
        }
        else if (saltada[notaEv[e]] > 0) saltada[notaEv[e]]--;
        else inst.notaOff(notaEv[e]);
    }
    0 => brilloCarril[juego.gCarril[k]];
    if (juego.gAncho[k] == 2) 0 => brilloCarril[juego.gCarril[k] + 1];
}

// segundo donde empieza el primer bloque de un carril (para tocar libre la guitarra original)
fun float primerTiempoCarril(int c)
{
    for (0 => int k; k < juego.grupos(); k++) if (juego.gCarril[k] == c) return juego.gIni[k];
    return 0.0;
}

0 => int registrarAciertos;          // (pruebas) imprime cada bloque que se toca con el tiempo de la obra
fun void acertar(int k)
{
    if (registrarAciertos) <<< "ACIERTO", NOMBRE_INST_MIN[instActual], "bloque", k, "debía", juego.gIni[k], "t", tiempoCancion(), "obra", obraActual(), "error reloj ms", red.errorReloj * 1000 >>>;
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

// ---- lo que hace cada botón de la sala (lo usan las pantallas y las pruebas de flujo) ----
fun int dosNinguno() { return instSeccion1.val() == 4 && instDeRed(instSeccion2.val()) == NINGUNO; }
fun void accionTocarSolo() { 0 => red.modo; irA(1); }
fun void accionCrearSala() { 0 => pidiendoIp; red.crearSala("Anfitrión", miIp); irA(1); }
fun void accionUnirse(string ip) { 0 => pidiendoIp; red.unirse(nombreLaptop(), miIp, ip); irA(1); }
// "Unirse a sala": busca anfitriones en la red; si hay uno solo, entra solo
fun void accionBuscar()
{
    1 => pidiendoIp;
    idBusqueda++;
    if (red.buscarSalas(miIp)) spork ~ entrarSiHayUna(idBusqueda);
    else 1 => verIpManual;
}
fun void entrarSiHayUna(int id)
{
    100::ms => now;
    while (red.buscando) 50::ms => now;
    // OJO: aquí NO se llama a accionUnirse: en ChucK, lo que este shred lance (saludar, preguntar la hora)
    // muere cuando este shred termina. Lo hace el ciclo principal, que vive siempre.
    if (id == idBusqueda && pidiendoIp && pantalla == 0 && red.salasIp.size() == 1) red.salasIp[0] => ipAutoEntrar;
}
fun void accionTocar()
{
    if (dosNinguno()) return;   // no hay nada que tocar (la pantalla lo avisa)
    if (red.modo == 0 && empezarEnRed.val()) irSeccion2();
    else irSeccion1();
}
fun void accionEmpezar() { if (red.modo == 1) red.darEmpezar(); else empezarLocal(); }
fun void accionDetener() { if (red.modo == 1) red.darDetener(); else detenerLocal(); }
fun void accionVolverInicio() { red.salir(); irA(0); }
// al anfitrión, mientras toca: su IP y cuántos hay (para quien llegue tarde)
fun void infoAnfitrion()
{
    if (red.modo == 1) UI.textWrapped("Sala: " + red.cuantos() + (red.cuantos() == 1 ? " laptop" : " laptops") + " · tu IP " + miIp);
}

fun void pantallaInicio()
{
    ventanaCentral("The World Looks White / The World Looks Red", 440, pidiendoIp ? 430 + 42 * red.salasIp.size() + 40 * verIpManual : 340);
    UI.separatorText("Practicar");
    if (UI.button("Tocar solo", @(-1, 44))) accionTocarSolo();
    UI.spacing();
    if (UI.button("Ejemplo de obra", @(-1, 44))) { irA(5); ejemplo.tocar(0.0); }
    UI.spacing(); UI.spacing();
    UI.separatorText("Tocar en red");
    if (UI.button("Crear sala", @(-1, 44))) accionCrearSala();
    UI.spacing();
    if (!pidiendoIp)
    {
        if (UI.button("Unirse a sala", @(-1, 44))) accionBuscar();
    }
    else
    {
        if (red.buscando) UI.text("Buscando salas en esta red...");
        else if (red.salasIp.size() == 0)
            UI.textWrapped("No encontré ninguna sala. Revisa que el anfitrión ya haya apretado \"Crear sala\" y que estén en la misma Wi-Fi.");
        else UI.text("Elige la sala:");
        for (0 => int i; i < red.salasIp.size(); i++)
        {
            red.salasCuantos[i] => int n;
            if (UI.button("Entrar a la sala de " + red.salasIp[i] + "  (" + n + (n == 1 ? " laptop)" : " laptops)"), @(-1, 36)))
                accionUnirse(red.salasIp[i]);
        }
        if (!red.buscando)
        {
            if (UI.button("Buscar otra vez", @(200, 36))) accionBuscar();
            UI.sameLine();
        }
        if (UI.button("Cancelar", @(-1, 36))) { 0 => pidiendoIp; 0 => verIpManual; idBusqueda++; }
        UI.spacing();
        if (!verIpManual)
        {
            if (UI.button("Escribir la IP a mano", @(-1, 30))) 1 => verIpManual;
        }
        else
        {
            UI.text("IP del anfitrión (sale en su pantalla):");
            UI.setNextItemWidth(-90);
            UI.inputText("##iphost", ipHost);
            UI.sameLine();
            if (UI.button("Entrar##manual", @(-1, 0))) accionUnirse(ipHost.val());
        }
    }
    UI.end();
}

// "Escuchar ejemplo": la obra tocada perfecta con lo que ya está hecho
fun void pantallaEjemplo()
{
    ventanaCentral("Ejemplo de obra", 540, 440);
    UI.textWrapped("La obra completa tocada sola por la app, perfecta, con todos sus instrumentos (como debería sonar la orquesta):");
    UI.bulletText("White: caja musical, zumbido y Sol agudo.");
    UI.bulletText("Red: órgano, violín, piano, cello, guitarra, batería, bajo y synth con vibrato.");
    UI.spacing();
    ejemplo.tiempo() => float t;
    (t < LARGO_WHITE) => int enWhite;
    UI.separatorText(enWhite ? "Sección 1 - The World Looks White" : "Sección 2 - The World Looks Red");
    (enWhite ? t : t - LARGO_WHITE) => float ts;
    (enWhite ? LARGO_WHITE : ejemplo.largo - LARGO_WHITE) => float ls;
    UI.progressBar(Math.max(0.0, Math.min(1.0, ts / Math.max(1.0, ls))), @(-1, 0), reloj(ts) + " / " + reloj(ls));
    UI.progressBar(Math.max(0.0, Math.min(1.0, t / Math.max(1.0, ejemplo.largo))), @(-1, 0), "obra completa  " + reloj(t) + " / " + reloj(ejemplo.largo));
    UI.spacing();
    if (!ejemplo.sonando) { if (UI.button(t > 0 ? "Seguir" : "Escuchar", @(-1, 44))) ejemplo.tocar(t); }
    else { if (UI.button("Pausa", @(-1, 44))) ejemplo.detener(); }
    if (UI.button("Desde el comienzo (White)", @(-1, 32))) ejemplo.tocar(0.0);
    if (UI.button("Saltar a Red", @(-1, 32))) ejemplo.tocar(LARGO_WHITE);
    UI.spacing();
    if (UI.button("Volver al inicio", @(-1, 30))) irA(0);
    UI.end();
}

fun void panelSala()
{
    if (red.modo == 0) return;
    UI.separatorText(red.modo == 1 ? "Tu sala (eres el anfitrión)" : "Sala");
    UI.textWrapped(red.estado);
    if (red.modo == 2) UI.textWrapped(red.textoReloj());
    if (red.modo == 1) volumenesSala();
    else
    {
        UI.text(red.resumen());
        if (Math.fabs(red.miVolumen - 1.0) > 0.005) UI.textWrapped("Tu volumen lo puso el anfitrión en " + ((red.miVolumen * 100 + 0.5) $ int) + " %.");
    }
}
// el anfitrión: un volumen por laptop (llega a cada una en menos de medio segundo)
UI_Float volLaptop[32];
fun void volumenesSala()
{
    UI.textWrapped("Volumen de cada laptop (100 % = normal):");
    for (0 => int i; i < Math.min(red.cuantos(), 32) $ int; i++)
    {
        red.nombres[i] => string n;
        red.volumenDe(n) => volLaptop[i].val;
        UI.setNextItemWidth(-150);
        if (UI.slider(n + " - " + red.instrumentos[i] + "##vol" + i, volLaptop[i], 0.0, 2.0))
            red.ponerVolumen(n, volLaptop[i].val());
    }
}
// cada cuadro: el volumen de este laptop en la sala (solo = siempre normal)
fun void aplicarVolumenSala()
{
    1.0 => float v;
    if (red.modo == 2) red.miVolumen => v;
    else if (red.modo == 1 && red.cuantos() > 0) red.volumenDe(red.nombres[0]) => v;
    if (Math.fabs(volSala.gain() - v) > 0.0001) volSala.gain() + (v - volSala.gain()) * 0.3 => volSala.gain;   // sin clics
}

// ---- íconos al elegir instrumento: cómo se toca cada uno ----
// 0 = con teclado (mini teclado), 1 = con el plano del mouse/trackpad (mini plano cartesiano:
// izquierda-derecha la intensidad, arriba-abajo la nota), -1 = sin ícono (todavía no está hecho)
[0, 1, 1, 1, -1] @=> int CONTROL_SECCION1[];       // caja musical, violín (trémolo), zumbido, Synth 1, ninguno (sin ícono)
[0, 0, 0, 0, 0, 0, 0, 0, -1] @=> int CONTROL_RED[]; // órgano, violín, piano, cello, guitarra, batería, synth (vibrato), bajo, ninguno

// mini teclado: 7 teclas blancas con sus negras (como un teclado MIDI chico)
fun void iconoTeclado(vec2 p, float alto)
{
    alto * 1.6 => float ancho;
    ancho / 7.0 => float tb;
    UI_DrawList.addRectFilled(p, p + @(ancho, alto), @(0.93, 0.93, 0.93, 1.0), 2.0, 0);
    for (1 => int i; i < 7; i++)
        UI_DrawList.addLine(p + @(i * tb, 0), p + @(i * tb, alto), @(0.35, 0.35, 0.35, 1.0), 1.0);
    [1, 2, 4, 5, 6] @=> int NEGRAS[];
    for (0 => int k; k < NEGRAS.size(); k++)
    {
        NEGRAS[k] * tb - tb * 0.32 => float x;
        UI_DrawList.addRectFilled(p + @(x, 0), p + @(x + tb * 0.64, alto * 0.6), @(0.08, 0.08, 0.08, 1.0));
    }
    UI_DrawList.addRect(p, p + @(ancho, alto), @(0.35, 0.35, 0.35, 1.0), 2.0, 0, 1.0);
}

// mini plano cartesiano: eje vertical (nota) y horizontal (intensidad) con flechas, y un punto
fun void iconoPlano(vec2 p, float alto)
{
    alto * 1.6 => float ancho;
    @(0.85, 0.85, 0.85, 1.0) => vec4 c;
    p + @(3, alto - 3) => vec2 o;                       // origen (abajo a la izquierda)
    UI_DrawList.addRectFilled(p, p + @(ancho, alto), @(0.20, 0.22, 0.27, 1.0), 2.0, 0);
    UI_DrawList.addLine(o, @(o.x, p.y + 2), c, 1.5);                    // eje de la nota
    UI_DrawList.addLine(o, @(p.x + ancho - 2, o.y), c, 1.5);            // eje de la intensidad
    UI_DrawList.addTriangleFilled(@(o.x, p.y + 1), @(o.x + 2.5, p.y + 5), @(o.x - 2.5, p.y + 5), c);
    UI_DrawList.addTriangleFilled(@(p.x + ancho - 1, o.y), @(p.x + ancho - 5, o.y + 2.5), @(p.x + ancho - 5, o.y - 2.5), c);
    // líneas de guía hasta el punto
    p + @(ancho * 0.62, alto * 0.38) => vec2 q;
    UI_DrawList.addLine(@(o.x, q.y), q, @(0.55, 0.55, 0.55, 1.0), 1.0);
    UI_DrawList.addLine(@(q.x, o.y), q, @(0.55, 0.55, 0.55, 1.0), 1.0);
    UI_DrawList.addCircleFilled(q, alto * 0.14, @(0.95, 0.35, 0.35, 1.0), 0);
}

fun void iconoControl(int tipo, vec2 p, float alto)
{
    if (tipo == 0) iconoTeclado(p, alto);
    else if (tipo == 1) iconoPlano(p, alto);
}
fun string ayudaControl(int tipo)
{
    if (tipo == 0) return "Se toca con el teclado";
    if (tipo == 1) return "Se toca con el plano: el mouse o trackpad de izquierda a derecha cambia la intensidad y de arriba a abajo la nota";
    if (tipo == -1) return "No tocas en esta sección: solo sigues el reloj";
    return "Todavía no está hecho";
}

// combo de instrumentos con el ícono de cómo se toca, en cada opción y al lado de lo elegido
fun void comboConIconos(string id, UI_Int sel, string nombres[], int tipos[])
{
    UI.getFrameHeight() => float fh;
    fh - 6 => float alto;                               // alto del ícono
    alto * 1.6 + 10 => float espacio;                   // ancho que ocupa el ícono al lado
    UI.setNextItemWidth(UI.getContentRegionAvail().x - espacio);
    if (UI.beginCombo(id, nombres[sel.val()], 0))
    {
        for (0 => int i; i < nombres.size(); i++)
        {
            if (UI.selectable(nombres[i] + "##op" + i, i == sel.val(), 0, @(0, fh))) sel.val(i);
            UI.getItemRectMin() => vec2 mn; UI.getItemRectMax() => vec2 mx;
            iconoControl(tipos[i], @(mx.x - alto * 1.6 - 4, mn.y + 3), alto);
            if (i == sel.val()) UI.setItemDefaultFocus();
        }
        UI.endCombo();
    }
    UI.sameLine();
    UI.getCursorScreenPos() => vec2 p;
    UI.dummy(@(alto * 1.6 + 2, fh));
    iconoControl(tipos[sel.val()], @(p.x + 2, p.y + 3), alto);
    UI.itemTooltip(ayudaControl(tipos[sel.val()]));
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
        comboConIconos("##instrumento1", instSeccion1, NOMBRE_SECCION1, CONTROL_SECCION1);
        if (instSeccion1.val() == 0) UI.textWrapped("Caja musical (DSoundFont V4, licencia CC0): la melodía de White, 2 veces, después de la intro.");
        if (instSeccion1.val() == 1)
        {
            UI.textWrapped("Violines y violas en trémolo, grabados de verdad (VSCO, licencia CC0). Se toca libre: tecla 1 = G#5, tecla 2 = A#5; el mouse o trackpad de arriba a abajo baja el pitch y de izquierda a derecha sube la intensidad.");
        }
        if (instSeccion1.val() == 2) UI.textWrapped("Zumbido (Menacing Hum): arrastra el mouse o el trackpad hacia arriba para que crezca y hacia abajo para que se apague.");
        if (instSeccion1.val() == 4) UI.textWrapped("Ninguno: no tocas en White. Ves el reloj y, cuando White termina, pasas solo a Red con tu instrumento.");
        if (instSeccion1.val() == 3) UI.textWrapped("Synth 1: el Sol agudo y bajito de White (órgano sintético hecho en ChucK). Se toca en el plano: tecla 1 = G#5 y tecla 2 = A#5; el mouse o trackpad de arriba a abajo baja las dos hasta G5 y de izquierda a derecha sube la intensidad.");
        UI.tableNextColumn();
        UI.separatorText("Sección 2 - The World Looks Red");
        comboConIconos("##instrumento2", instSeccion2, NOMBRE_INST_RED, CONTROL_RED);
        if (instSeccion2.val() == 0) UI.textWrapped("Órgano de iglesia (aditivo), con los arpegios de 0:20, 0:42, 3:11 y 3:33.");
        if (instSeccion2.val() == 1) UI.textWrapped(violinRed.cargado ? "Violín (violín real de VSCO, licencia CC0): la melodía en octavas de 0:42 y 3:33 y el resto de su parte." : "Violín sintetizado (faltan las muestras en muestras/violin_red_solista/). En el panel cambias el vibrato y el sonido.");
        if (instSeccion2.val() == 2) UI.textWrapped("Piano (Steinway, licencia CC0), con las notas del MIDI que elegiste.");
        if (instSeccion2.val() == 3) UI.textWrapped("Cello (sección de cellos de VSCO, licencia CC0) con un eco suave. Los pasajes largos se tocan con 2 teclas juntas.");
        if (instSeccion2.val() == 4) UI.textWrapped(guitarra5150.cargado ? "Guitarra eléctrica real por un amplificador de metal real (Peavey 5150). Los pasajes largos se tocan con 2 teclas juntas." : "Guitarra distorsionada (sintetizada). Faltan las muestras en muestras/guitarra_5150/.");
        if (instSeccion2.val() == 5)
        {
            if (bateriaOrig.cargado)
            {
                UI.textWrapped("Batería original de la canción: cada bloque son 2 compases y se toca con 2 teclas juntas.");
                UI.setNextItemWidth(-1);
                UI.combo("##modoBateria", modoBateria, NOMBRE_MODO_BATERIA);
            }
            else UI.textWrapped("Batería: bombo, caja, platillos y toms (sintetizada; falta muestras/bateria_original/).");
        }
        if (instSeccion2.val() == 6) UI.textWrapped("Synth con vibrato (la nota larga del comienzo, suena como un fagot agudo). Entra en 0:00, 1:42 y 4:31: pocas teclas.");
        if (instSeccion2.val() == 8) UI.textWrapped("Ninguno: no tocas en Red. Al terminar White ves el reloj de Red hasta el final.");
        if (instSeccion2.val() == 7) UI.textWrapped("Bajo (Finger Bass de DSoundFont, licencia CC0, con una onda grave debajo): constante y grueso. Los pasajes largos se tocan con 2 teclas juntas.");
        UI.endTable();
    }
    UI.spacing(); UI.spacing();
    if (UI.button("Tocar  -  The World Looks White / The World Looks Red", @(-1, 56))) accionTocar();
    if (dosNinguno()) UI.textWrapped("Elegiste \"Ninguno\" en las dos secciones: elige un instrumento en al menos una.");
    if (red.modo == 0) UI.checkbox("Empezar directo en Red (para practicar)", empezarEnRed);
    UI.textWrapped("En los instrumentos con notas: bloques que caen; aprietas la tecla de cada bloque y la app toca el acorde, el arpegio o el ritmo completo.");
    UI.spacing();
    panelSala();
    UI.spacing();
    if (UI.button("Volver al inicio", @(-1, 30))) accionVolverInicio();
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

UI_Float volumenViolinRed(1.0);
fun void panelViolin()
{
    if (violinRed.cargado)
    {
        UI.setNextItemWidth(-110);
        if (UI.slider("Volumen", volumenViolinRed, 0.0, 2.0)) violinRed.volumen(NIVEL_VIOLIN_RED * volumenViolinRed.val());
        return;
    }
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
UI_Float volumenBajo(1.0);
UI_Float volumenMusicbox(1.0); UI_Float salaMusicbox(0.10);
UI_Float volumenViolinW(1.0); UI_Float salaViolinW(0.10);
fun void panelSimple()
{
    if (instActual == 3)
    {
        UI.setNextItemWidth(-110);
        if (UI.slider("Volumen", volumenCello, 0.0, 1.5)) cello.volumen(NIVEL_CELLO * volumenCello.val());
        UI.setNextItemWidth(-110);
        if (UI.slider("Eco", ecoCello, 0.0, 1.0)) cello.eco(0.25, 0.16, ecoCello.val());
        UI.setNextItemWidth(-110);
        if (UI.slider("Sala", salaCello, 0.0, 0.5)) cello.cantidadSala(salaCello.val());
    }
    else if (instActual == 4)
    {
        UI.setNextItemWidth(-110);
        if (UI.slider("Volumen", volumenGuitarra, 0.0, 1.5)) { guitarra.volumen(volumenGuitarra.val()); guitarra5150.volumen(NIVEL_GUITARRA * volumenGuitarra.val()); }
        UI.setNextItemWidth(-110);
        if (!guitarra5150.cargado && UI.slider("Distorsión", distGuitarra, 0.0, 1.0)) guitarra.distorsion(distGuitarra.val());
    }
    else if (instActual == 5)
    {
        UI.setNextItemWidth(-110);
        if (UI.slider("Volumen", volumenBateria, 0.0, 1.5)) { bateria.volumen(volumenBateria.val()); bateriaOrig.volumen(NIVEL_BATERIA_ORIG * volumenBateria.val()); }
        if (bateriaOrig.cargado)
        {
            UI.setNextItemWidth(-110);
            if (UI.combo("Qué suena", modoBateria, NOMBRE_MODO_BATERIA)) bateriaOrig.ponerModo(modoBateria.val());
        }
    }
    else if (instActual == 8)
    {
        UI.setNextItemWidth(-110);
        if (UI.slider("Volumen", volumenSynth, 0.0, 1.5)) synthVib.volumen(volumenSynth.val());
        UI.setNextItemWidth(-110);
        if (UI.slider("Vibrato", vibratoSynth, 0.0, 100.0)) vibratoSynth.val() => synthVib.vibratoCents;
    }
    else if (instActual == 10)
    {
        UI.setNextItemWidth(-110);
        if (UI.slider("Volumen", volumenBajo, 0.0, 2.0)) bajo.volumen(NIVEL_BAJO * volumenBajo.val());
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
    {
        UI.textWrapped(reproduciendo ? "Tocando (manda el anfitrión)" : "Esperando que el anfitrión dé Empezar...");
        UI.textWrapped(red.textoReloj());
    }
    else
    {
        if (!reproduciendo) { if (UI.button("Empezar", @(-1, 40))) accionEmpezar(); }
        else { if (UI.button("Detener", @(-1, 40))) accionDetener(); }
        infoAnfitrion();
    }
    tiempoCancion() => float t;
    UI.progressBar(Math.max(0.0, Math.min(1.0, t / Math.max(1.0, largoSeccion()))), @(-1, 0), reloj(t) + " / " + reloj(largoSeccion()));
    UI.setNextItemWidth(-90);
    if (red.modo == 0) { if (UI.combo("Velocidad", velocidad, NOMBRE_VEL) && reproduciendo) detenerLocal(); }   // en sala siempre 100 %
    UI.checkbox("Guía: la app aprieta por ti", guia);
    if (red.modo == 0 && nNotas > 0)
        UI.checkbox("Empezar donde entra el " + NOMBRE_INST_MIN[instActual] + " (" + reloj(part.inicio[0]) + ")", desdeOrgano);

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
    else if (instActual == NINGUNO) UI.textWrapped("Ninguno: en esta sección no tocas, solo sigues el reloj.");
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
    {
        UI.textWrapped(reproduciendo ? "Tocando (manda el anfitrión)" : "Esperando que el anfitrión dé Empezar...");
        UI.textWrapped(red.textoReloj());
    }
    else
    {
        if (!reproduciendo) { if (UI.button("Empezar", @(-1, 40))) accionEmpezar(); }
        else { if (UI.button("Detener", @(-1, 40))) accionDetener(); }
        infoAnfitrion();
    }
    tiempoCancion() => float tz;
    UI.progressBar(Math.max(0.0, Math.min(1.0, tz / LARGO_WHITE)), @(-1, 0), reloj(tz) + " / " + reloj(LARGO_WHITE));
    UI.textWrapped("Al terminar White pasas solo a Red con: " + NOMBRE_INST_RED[instSeccion2.val()] + ".");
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
    abrirPanel(planoInst == 0 ? "White - Violín (trémolo)" : "White - Synth 1");
    UI.separatorText("Canción (sección 1: White)");
    if (red.modo == 2)
    {
        UI.textWrapped(reproduciendo ? "Tocando (manda el anfitrión)" : "Esperando que el anfitrión dé Empezar...");
        UI.textWrapped(red.textoReloj());
    }
    else
    {
        if (!reproduciendo) { if (UI.button("Empezar", @(-1, 40))) accionEmpezar(); }
        else { if (UI.button("Detener", @(-1, 40))) accionDetener(); }
        infoAnfitrion();
    }
    tiempoCancion() => float tv;
    UI.progressBar(Math.max(0.0, Math.min(1.0, tv / LARGO_WHITE)), @(-1, 0), reloj(tv) + " / " + reloj(LARGO_WHITE));
    UI.textWrapped("Al terminar White pasas solo a Red con: " + NOMBRE_INST_RED[instSeccion2.val()] + ".");
    UI.separatorText("Cómo tocar");
    UI.textWrapped(textoTeclasPlano("\n") + "\nSuenan mientras las mantienes.");
    UI.textWrapped("Mueve el mouse o el trackpad dentro del marco: arriba suena la nota de la tecla y hacia abajo baja el pitch, hasta la nota de la flecha; de izquierda a derecha sube la intensidad (a la izquierda no suena).");
    UI.separatorText("Ahora");
    UI.text(tocandoViolinW >= 0 ? "Suena: " + NOMBRES_P[tocandoViolinW] : "Suena: nada");
    UI.progressBar(pitchFracViolinW, @(-1, 0), "pitch -" + Std.ftoa(pitchFracViolinW * (tocandoViolinW >= 0 ? -RANGOS_P[tocandoViolinW] : 1.0), 2) + " semitonos");
    UI.progressBar(intensidadViolinW, @(-1, 0), "intensidad " + ((intensidadViolinW * 100) $ int) + " %");
    UI.separatorText("Instrumento");
    if (planoInst == 0)
    {
        UI.setNextItemWidth(-90);
        if (UI.slider("Volumen", volumenViolinW, 0.0, 1.5)) violinWhite.volumen(volumenViolinW.val());
        UI.setNextItemWidth(-90);
        if (UI.slider("Sala", salaViolinW, 0.0, 0.5)) violinWhite.cantidadSala(salaViolinW.val());
    }
    else
    {
        UI.setNextItemWidth(-90);
        if (UI.slider("Volumen", volumenSynth1, 0.0, 10.0)) orgSint.volumen(volumenSynth1.val());
        UI.setNextItemWidth(-90);
        if (UI.slider("Chorus", desafineSynth1, 0.0, 2.0)) desafineSynth1.val() => orgSint.desafine;
    }
    panelSala();
    UI.spacing();
    if (red.modo == 0 && UI.button("Saltar a Red (" + NOMBRE_INST_RED[instSeccion2.val()] + ")", @(-1, 34)))
    { if (reproduciendo) pasarARed(); else { planoTodoOff(); irSeccion2(); } }
    if (UI.button("Cambiar instrumento", @(-1, 34))) irA(1);
    UI.end();
}

// teclas 1/2 y mouse del violín de White
fun void actualizarViolin()
{
    for (0 => int k; k < TECLAS_P.size(); k++)
    {
        GWindow.key(TECLAS_P[k]) => int apretada;
        if (apretada && !teclaViolinAntes[k])
        {
            if (tocandoViolinW >= 0) planoOff(NOTAS_P[tocandoViolinW]);
            k => tocandoViolinW; k => ultimaTeclaViolinW;
            planoBend(RANGOS_P[k] * pitchFracViolinW);
            planoOn(NOTAS_P[k]);
        }
        if (!apretada && teclaViolinAntes[k] && tocandoViolinW == k)
        {
            planoOff(NOTAS_P[k]);
            -1 => tocandoViolinW;
        }
        apretada => teclaViolinAntes[k];
    }

    // mouse / trackpad sobre la zona izquierda: x = intensidad, y = pitch, medidos dentro del marco
    // (fuera del marco se queda en el borde más cercano)
    UI.getMousePos() => vec2 m;
    anchoVentana - anchoPanel => float zonaW;
    10.0 / altoVentana => float k;
    zonaW * k => float anchoZ;
    -anchoZ / 2 + PLANO_MARGEN_X => float pIzq;
    anchoZ / 2 - PLANO_MARGEN_X => float pDer;
    if (!planoSimulado && m.x >= 0 && m.x <= zonaW && m.y >= 0 && m.y <= altoVentana && !arrastrandoBorde && zonaW > 10)
    {
        (m.x / zonaW - 0.5) * anchoZ => float sx;               // posición del mouse en la escena
        (0.5 - m.y / altoVentana) * 10.0 => float sy;
        Math.max(0.0, Math.min(1.0, (sx - pIzq) / (pDer - pIzq))) => intensidadViolinW;
        Math.max(0.0, Math.min(1.0, (NOTA_ARRIBA_Y - sy) / (NOTA_ARRIBA_Y - NOTA_ABAJO_Y))) => pitchFracViolinW;
    }
    planoIntensidad(intensidadViolinW);
    if (tocandoViolinW >= 0) planoBend(RANGOS_P[tocandoViolinW] * pitchFracViolinW);

    // dibujo: el marco, un punto donde está el mouse y el estado arriba
    PLANO_ARRIBA - PLANO_ABAJO => float altoP;
    NOTA_ARRIBA_Y - NOTA_ABAJO_Y => float altoN;                // alto entre la nota de arriba y la de abajo
    pDer - pIzq => float anchoP;
    (PLANO_ARRIBA + PLANO_ABAJO) / 2 => float yMedio;
    0.07 => float gB;                                           // grosor del marco
    planoFondo.sca(@(anchoP, altoP, 1)); planoFondo.pos(@(0, yMedio, 0.0));
    planoBorde[0].sca(@(anchoP + gB, gB, 1)); planoBorde[0].pos(@(0, PLANO_ARRIBA, 0.15));
    planoBorde[1].sca(@(anchoP + gB, gB, 1)); planoBorde[1].pos(@(0, PLANO_ABAJO, 0.15));
    planoBorde[2].sca(@(gB, altoP, 1)); planoBorde[2].pos(@(pIzq, yMedio, 0.15));
    planoBorde[3].sca(@(gB, altoP, 1)); planoBorde[3].pos(@(pDer, yMedio, 0.15));
    puntoViolin.pos(@(pIzq + intensidadViolinW * anchoP, NOTA_ARRIBA_Y - pitchFracViolinW * altoN, 0.2));
    puntoViolinMat.color(tocandoViolinW >= 0 ? @(1.0, 0.55, 0.3) : @(0.5, 0.5, 0.6));

    // guías: notas del rango de la tecla (la que suena, o la última que se tocó)
    ultimaTeclaViolinW => int tg;
    Math.fabs(RANGOS_P[tg]) => float rango;
    (rango + 0.5) $ int => int pasos;
    NOTAS_P[tg] + RANGOS_P[tg] * pitchFracViolinW => float notaAhora;
    Math.round(notaAhora) $ int => int cercana;
    for (0 => int i; i < MAX_GUIAS_VIOLIN_W; i++)
    {
        if (i <= pasos && rango > 0)
        {
            (i $ float) / rango => float f;                      // fracción vertical de esa nota
            NOTA_ARRIBA_Y - f * altoN => float y;
            NOTAS_P[tg] - i => int n;
            (n == cercana && tocandoViolinW >= 0) => int activa;
            guiaNotaW[i].sca(@(anchoP, activa ? 0.05 : 0.025, 1));
            guiaNotaW[i].pos(@(0, y, 0.12));
            guiaNotaWMat[i].color(activa ? @(1.0, 0.55, 0.3) : @(0.55, 0.55, 0.68));
            guiaNotaWTxt[i].text(nombreFL(n));
            guiaNotaWTxt[i].color(activa ? @(1.0, 0.65, 0.4) : @(0.75, 0.75, 0.85));
            guiaNotaWTxt[i].pos(@(pIzq - 0.45, y, 0.3));             // el nombre, a la izquierda del marco
            // umbral entre esta nota y la siguiente (más abajo)
            if (i < pasos)
            {
                umbralW[i].sca(@(anchoP, 0.012, 1));
                umbralW[i].pos(@(0, NOTA_ARRIBA_Y - (i + 0.5) / rango * altoN, 0.1));
            }
            else umbralW[i].sca(@(0, 0, 0));
        }
        else
        {
            guiaNotaW[i].sca(@(0, 0, 0)); umbralW[i].sca(@(0, 0, 0)); guiaNotaWTxt[i].text("");
        }
    }

    if (tocandoViolinW >= 0)
    {
        Math.round((notaAhora - cercana) * 100) $ int => int cents;
        textoViolin.text("suena " + nombreFL(cercana) + (cents == 0 ? "" : (cents > 0 ? "  +" : "  ") + cents + " cents")
                         + "   (tecla " + NOMBRES_P[tocandoViolinW] + ")   intensidad " + ((intensidadViolinW * 100) $ int) + " %");
    }
    else
    {
        "Aprieta" => string s;
        for (0 => int k; k < TECLAS_P.size(); k++)
            (k == 0 ? " " : " o ") + (TECLAS_P[k] - 48) + " (" + NOMBRES_P[k] + ")" +=> s;
        textoViolin.text(s);
    }
}

fun void pantallaSynth()
{
    abrirPanel("Red - Synth (vibrato)");
    UI.separatorText("Canción (sección 2: Red)");
    if (red.modo == 2)
    {
        UI.textWrapped(reproduciendo ? "Tocando (manda el anfitrión)" : "Esperando que el anfitrión dé Empezar...");
        UI.textWrapped(red.textoReloj());
    }
    else
    {
        if (!reproduciendo) { if (UI.button("Empezar", @(-1, 40))) accionEmpezar(); }
        else { if (UI.button("Detener", @(-1, 40))) accionDetener(); }
        infoAnfitrion();
    }
    tiempoCancion() => float tv;
    partOrgano.largo => float largoRed;
    UI.progressBar(Math.max(0.0, Math.min(1.0, tv / largoRed)), @(-1, 0), reloj(tv) + " / " + reloj(largoRed));
    UI.textWrapped("Entra en 0:00-0:14, 1:44-2:07 y 4:31-4:57.");
    UI.separatorText("Cómo tocar");
    UI.textWrapped("Tecla 1 = B4, tecla 2 = C5, tecla 3 = D5: suenan mientras las mantienes. El vibrato ya viene incluido.");
    UI.separatorText("Ahora");
    UI.text(tocandoSynth >= 0 ? "Suena: " + NOMBRE_NOTA_SYNTH[tocandoSynth] : "Suena: nada");
    UI.separatorText("Instrumento");
    UI.setNextItemWidth(-90);
    if (UI.slider("Volumen", volumenSynth, 0.0, 1.5)) synthVib.volumen(volumenSynth.val());
    UI.setNextItemWidth(-90);
    if (UI.slider("Vibrato", vibratoSynth, 0.0, 100.0)) vibratoSynth.val() => synthVib.vibratoCents;
    UI.setNextItemWidth(-90);
    if (UI.slider("Sala", salaSynth, 0.0, 0.5)) synthVib.cantidadSala(salaSynth.val());
    panelSala();
    UI.spacing();
    if (UI.button("Cambiar instrumento", @(-1, 34))) irA(1);
    UI.end();
}

// teclas 1/2/3 del synth de Red
fun void actualizarSynth()
{
    for (0 => int k; k < TECLA_SYNTH.size(); k++)
    {
        GWindow.key(TECLA_SYNTH[k]) => int apretada;
        if (apretada && !teclaSynthAntes[k])
        {
            if (tocandoSynth >= 0) synthVib.notaOff(NOTA_SYNTH[tocandoSynth]);
            k => tocandoSynth;
            synthVib.notaOn(NOTA_SYNTH[k], 0.85);
        }
        if (!apretada && teclaSynthAntes[k] && tocandoSynth == k)
        {
            synthVib.notaOff(NOTA_SYNTH[k]);
            -1 => tocandoSynth;
        }
        apretada => teclaSynthAntes[k];
    }
    if (tocandoSynth >= 0) textoSynth.text(NOMBRE_NOTA_SYNTH[tocandoSynth]);
    else textoSynth.text("Aprieta 1 (B4), 2 (C5) o 3 (D5)");
}

// ------------------------- CUADRO A CUADRO --------------------------
// grupo en espera más cercano que se toca con el carril c en el tiempo t (-1 si no hay)
// hasta cuándo se puede apretar el bloque k: DESPUES, o más si el bloque es largo (se suma a tiempo, ver sonarGrupo)
fun float tarde(int k) { return Math.max(DESPUES, Math.min(TARDE_MAX, 0.5 * (juego.gFin[k] - juego.gIni[k]))); }

fun int grupoPara(int c, float t)
{
    // de los bloques de esa tecla que se pueden apretar ahora, el más cercano al momento justo
    -1 => int mejor; 999.0 => float dMejor;
    for (0 => int k; k < nGrupos; k++)
    {
        if (juego.gIni[k] > t + ANTES) break;           // están ordenados por tiempo
        if (estado[k] != 0 || t > juego.gIni[k] + tarde(k)) continue;
        juego.gCarril[k] => int c0;
        if (c == c0 || (juego.gAncho[k] == 2 && c == c0 + 1))
            if (Math.fabs(t - juego.gIni[k]) < dMejor) { Math.fabs(t - juego.gIni[k]) => dMejor; k => mejor; }
    }
    return mejor;
}

// la tecla a la izquierda del 1: en Windows y en teclados de Mac en inglés es GRAVE (96); en los Mac con teclado
// ISO (español), GLFW la entrega como WORLD_1 (161). Se aceptan las dos.
fun int teclaApretada(int cod)
{
    if (cod == 96) return GWindow.key(96) || GWindow.key(161);
    return GWindow.key(cod);
}

// ---- la pantalla sin trabas (2026-12-09, Álvaro: "las teclas deben ir en el tempo correcto visualmente, la UI no puede
// laggearse") ----
// El reloj de audio de ChucK avanza a saltos de un buffer (~10 ms): si los bloques se dibujan con él, un cuadro avanzan
// uno y otro cuadro dos, y bajan a tirones. tiempoVisual() avanza con el tiempo real de cada cuadro (GG.dt) y se acerca de a
// poco al de la música (10 % por cuadro; si se separan más de 80 ms, salta): así bajan parejos y llegan a la línea a tiempo.
0.0 => float tVis; 0 => int tVisListo;
0 => int visN; 0.0 => float visTaAntes; 0.0 => float visA; 0.0 => float visA2; 0.0 => float visV; 0.0 => float visV2; 0.0 => float visMaxDif;
fun float tiempoVisual()
{
    tiempoCancion() => float ta;
    if (!reproduciendo) { 0 => tVisListo; return ta; }
    if (!tVisListo) { ta => tVis; 1 => tVisListo; return tVis; }
    tVis => float antes;
    tVis + GG.dt() * factorVel() => tVis;
    ta - tVis => float d;
    if (Math.fabs(d) > 0.08) ta => tVis; else tVis + d * 0.1 => tVis;
    // medición (la muestran las pruebas): paso de cada cuadro del reloj de audio y del visual, y su diferencia
    if (visN > 0) { ta - visTaAntes => float pa; tVis - antes => float pv; pa * pa +=> visA2; pa +=> visA; pv * pv +=> visV2; pv +=> visV; }
    visN++; ta => visTaAntes;
    Math.max(visMaxDif, Math.fabs(ta - tVis)) => visMaxDif;
    return tVis;
}
fun void visReiniciar() { 0 => visN; 0.0 => visA => visA2 => visV => visV2 => visMaxDif; }
fun string visResumen()
{
    (visN > 1 ? visN - 1 : 1) => int n;
    Math.sqrt(Math.max(0.0, visA2 / n - (visA / n) * (visA / n))) * 1000 => float da;
    Math.sqrt(Math.max(0.0, visV2 / n - (visV / n) * (visV / n))) * 1000 => float dv;
    return visN + " cuadros, paso medio " + (visV / n * 1000) + " ms | irregularidad del paso: reloj de audio " + da + " ms, bloques " + dv + " ms | máxima diferencia con la música " + (visMaxDif * 1000) + " ms";
}
"" => string textoCentroActual; -1.0 => float tamCentroActual;
fun void centroTexto(string x) { if (x != textoCentroActual) { x => textoCentroActual; textoCentro.text(x); } }
fun void centroTam(float x) { if (Math.fabs(x - tamCentroActual) > 0.0005) { x => tamCentroActual; textoCentro.size(x); } }

fun void actualizarOrgano()
{
    tiempoCancion() => float t;          // reloj de la música: decide aciertos, perdidos y la guía
    tiempoVisual() => float tv;          // reloj de la pantalla: el mismo, pero sin tirones (ver tiempoVisual)
    juego.nCarriles => int n;

    // teclas de los carriles
    for (0 => int c; c < n; c++)
    {
        teclaApretada(juego.codigo[c]) => int apretada;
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
                    if (teclaApretada(juego.codigo[otra]) || (now - apretadaEn[otra]) / second < JUNTAS) acertar(k);
                }
            }
            else if (!reproduciendo)
            {
                // tocar libre, para probar cómo suena cada carril
                juego.notaCarril[c] => sonandoCarril[c];
                inst.tiempo(primerTiempoCarril(c));          // la guitarra original toca el primer trozo de esa tecla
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
    centroTam(Math.min(1.0, anchoIzq / 22.0));
    if (reproduciendo && t < desde) centroTexto("" + (Math.ceil(desde - t) $ int));
    else if (!reproduciendo) centroTexto(red.modo == 2 ? "Esperando al anfitrión" : "Presiona Empezar");
    else if (instActual == NINGUNO)
    {
        centroTam(Math.min(0.5, anchoIzq / 36.0));
        if (seccionActual == 1) centroTexto("No tocas en White\nRed entra en " + reloj(Math.max(0.0, LARGO_WHITE - t)));
        else if (t < partOrgano.largo) centroTexto("No tocas en Red\n" + reloj(t) + " / " + reloj(partOrgano.largo));
        else centroTexto("Fin");
    }
    else if (seccionActual == 1 && LARGO_WHITE - t <= AVISO_RED) centroTexto("");   // (lo dice el cartel "Prepárate")
    else if (seccionActual == 1 && t > part.largo + 1)
    {
        centroTam(Math.min(0.5, anchoIzq / 36.0));
        centroTexto("Red entra en " + (Math.max(0.0, LARGO_WHITE - t) $ int) + " s");
    }
    else if (t > part.largo + 1) centroTexto("Fin");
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
        if (msj != "") centroTam(Math.min(0.5, anchoIzq / 36.0));
        centroTexto(msj);
    }

    // bloques
    velocidadCaida.val() => float vel;
    for (0 => int k; k < nGrupos; k++)
    {
        juego.gIni[k] => float a;
        // guía: la app aprieta sola
        if (reproduciendo && guia.val() && estado[k] == 0 && t >= a && t <= a + tarde(k)) acertar(k);
        if (reproduciendo && estado[k] == 0 && t > a + tarde(k)) { 2 => estado[k]; perdidos++; }

        LINEA_Y + (a - tv) * vel => float yCabeza;
        LINEA_Y + (juego.gUltimo[k] - tv) * vel => float yCola;
        if (yCabeza > 5.5 || yCola < LINEA_Y - 0.4)
        {
            // fuera de la pantalla: se esconde una sola vez (antes se hacía con los ~240 bloques en cada cuadro)
            if (bloqueVisible[k]) { cabeza[k].sca(@(0, 0, 1)); cola[k].sca(@(0, 0, 1)); comboTexto[k].sca(@(0, 0, 0)); 0 => bloqueVisible[k]; 0 => comboVisible[k]; }
            continue;
        }
        1 => bloqueVisible[k];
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
        if (estado[k] >= 2) { cabezaMat[k].color(@(0.3, 0.3, 0.32)); colaMat[k].color(@(0.2, 0.2, 0.22)); }
        else if (estado[k] == 1) colaMat[k].color(colorCarril(c, 1.2));
        else { cabezaMat[k].color(colorCarril(c, 1.0)); colaMat[k].color(colorCarril(c, 0.5)); }
        // texto del combo
        if (w == 2 && estado[k] == 0 && yCabeza >= LINEA_Y - 0.15)
        {
            // el texto se escribe solo al aparecer (reescribir un texto en cada cuadro es caro)
            if (!comboVisible[k]) { comboTexto[k].sca(@(1, 1, 1)); comboTexto[k].text(juego.teclas(k)); 1 => comboVisible[k]; }
            comboTexto[k].pos(@(x, Math.max(yCabeza, LINEA_Y - 0.15) + 0.16, 0.1));
        }
        else if (comboVisible[k]) { comboTexto[k].sca(@(0, 0, 0)); 0 => comboVisible[k]; }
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

// ------------------------- BOTÓN SALIR ------------------------------
// Arriba a la derecha (de la zona de juego cuando hay panel), en todas las pantallas.
// Pide confirmación para no cerrar la app por accidente en medio de la obra.
// (En Mac también sirve el botón rojo de la ventana; GWindow.close() cierra ChucK entero.)
0 => int confirmarSalir;
fun void botonSalir()
{
    // solo las pantallas de tocar (2, 3, 4 y 6) tienen el panel a la derecha; inicio, elegir y ejemplo no
    (pantalla == 2 || pantalla == 3 || pantalla == 4 || pantalla == 6) => int hayPanel;
    (hayPanel ? anchoVentana - anchoPanel : anchoVentana) => float derecha;
    UI.setNextWindowPosEx(@(derecha - 10, 10), UI_Cond.Always, @(1, 0));
    UI.begin("##salir", null, UI_WindowFlags.NoTitleBar | UI_WindowFlags.NoResize | UI_WindowFlags.NoMove
             | UI_WindowFlags.NoCollapse | UI_WindowFlags.NoScrollbar | UI_WindowFlags.AlwaysAutoResize
             | UI_WindowFlags.NoSavedSettings);
    if (!confirmarSalir)
    {
        if (UI.button("Salir")) 1 => confirmarSalir;
    }
    else
    {
        UI.text("¿Cerrar la app?");
        UI.sameLine();
        if (UI.button("Sí, salir")) GWindow.close();
        UI.sameLine();
        if (UI.button("No")) 0 => confirmarSalir;
    }
    UI.end();
}

// PRUEBA TEMPORAL (depuración): recorre piano de Red -> elegir -> caja de White y muestra el estado
fun void estadoPrueba(string cuando)
{
    <<< "PRUEBA", cuando, "pantalla", pantalla, "seccion", seccionActual, "inst", instActual, "carriles", juego.nCarriles,
        "grupos", nGrupos, "camX", camX, "anchoIzq", anchoIzq, "armado", anchoIzqArmado, "raizOrgano en escena", (raizOrgano.parent() != null),
        "tecla0", teclaPlano[0].sca(), teclaPlano[0].pos(), "texto", textoCentro.text() >>>;
}
fun void pruebaNavegar()
{
    60::ms => now; estadoPrueba("inicio");
    2 => instSeccion2.val; irSeccion2(); 30::ms => now; estadoPrueba("piano");
    empezarLocal(); 3::second => now; estadoPrueba("piano tocando");
    irA(1); 30::ms => now; estadoPrueba("elegir");
    0 => instSeccion1.val; irSeccion1(); 60::ms => now; estadoPrueba("caja");
    empezarLocal(); 12::second => now; estadoPrueba("caja tocando");
}
if (me.args() > 1 && me.arg(1) == "prueba_nav") spork ~ pruebaNavegar();
// prueba de todos los instrumentos (chuck app.ck:IP:prueba_todo): cada uno de Red y White con la guía (la app aprieta),
// graba pruebas/app_todo_N.wav y además aprieta un bloque 1 s tarde para revisar que entra a tiempo. Al final cierra.
fun void pruebaTodo()
{
    100::ms => now;
    1 => guia.val; 1 => desdeOrgano.val;
    for (0 => int i; i < NOMBRE_INST_RED.size() - 1; i++)     // (el último es "Ninguno")
    {
        i => instSeccion2.val; irSeccion2(); 50::ms => now;
        dac => WvOut2 w => blackhole; me.dir() + "pruebas/app_todo_" + i + ".wav" => w.wavFilename;
        empezarLocal(); 1::second => now; visReiniciar(); 9::second => now;
        <<< "PRUEBA_TODO", NOMBRE_INST_RED[i], "notas", nNotas, "presiones", nGrupos, "aciertos", aciertos, "t", tiempoCancion() >>>;
        <<< "PRUEBA_VISUAL", NOMBRE_INST_RED[i], visResumen() >>>;
        detenerLocal(); 300::ms => now; w.closeFile(); dac =< w;
    }
    // el órgano otra vez, ya con la app andando hace rato (el primero coincide con el arranque)
    0 => instSeccion2.val; irSeccion2(); 50::ms => now; empezarLocal(); 1::second => now; visReiniciar(); 9::second => now;
    <<< "PRUEBA_VISUAL Órgano (otra vez)", visResumen() >>>;
    detenerLocal(); 300::ms => now;
    // apretar tarde: batería, bloque de 0:42 apretado 1 s tarde (la guía apagada)
    0 => guia.val; 5 => instSeccion2.val; irSeccion2(); 50::ms => now;
    dac => WvOut2 w2 => blackhole; me.dir() + "pruebas/app_todo_tarde.wav" => w2.wavFilename;
    0 => desdeOrgano.val; empezarLocal(); now - ((CUENTA_SEG + 40.0) * second) => tInicio;   // canción en el segundo 37
    -1 => int kk; for (0 => int k; k < nGrupos; k++) if (juego.gIni[k] > 40.0) { k => kk; break; }
    <<< "PRUEBA_TARDE bloque", kk, "debía en", juego.gIni[kk], "ventana tarde", tarde(kk) >>>;
    while (tiempoCancion() < juego.gIni[kk] + 1.0) 5::ms => now;
    grupoPara(juego.gCarril[kk], tiempoCancion()) => int g; <<< "PRUEBA_TARDE apreté en", tiempoCancion(), "-> bloque", g >>>;
    if (g >= 0) acertar(g);
    4::second => now; detenerLocal(); 300::ms => now; w2.closeFile();
    <<< "PRUEBA_TODO fin" >>>;
    GWindow.close();
}
if (me.args() > 1 && me.arg(1) == "prueba_todo") spork ~ pruebaTodo();
// pantalla de elegir con cada opción (para revisar que se dibuja sin errores): chuck app.ck:IP:prueba_elegir
fun void pruebaElegir()
{
    200::ms => now; irA(1);
    for (0 => int i; i < NOMBRE_SECCION1.size(); i++) { i => instSeccion1.val; 150::ms => now; }
    for (0 => int i; i < NOMBRE_INST_RED.size(); i++) { i => instSeccion2.val; 150::ms => now; }
    <<< "PRUEBA_ELEGIR ok", NOMBRE_SECCION1.size(), NOMBRE_INST_RED.size(), CONTROL_SECCION1.size(), CONTROL_RED.size() >>>;
    // y la pantalla de tocar de cada instrumento de Red, un momento
    for (0 => int i; i < NOMBRE_INST_RED.size(); i++) { i => instSeccion2.val; irSeccion2(); 300::ms => now; irA(1); }
    for (0 => int i; i < NOMBRE_SECCION1.size(); i++) { i => instSeccion1.val; irSeccion1(); 300::ms => now; irA(1); }
    // "Ninguno" en White: solo el reloj, y al terminar White pasa solo a Red con su instrumento (2026-12-09)
    4 => instSeccion1.val; 0 => instSeccion2.val; irSeccion1(); empezarLocal(); ponerObra(LARGO_WHITE - 1.0);
    300::ms => now;
    <<< "PRUEBA_NINGUNO white: inst", NOMBRE_INST[instActual], "carriles", juego.nCarriles, "buses", busesConectados() >>>;
    1500::ms => now;
    <<< "PRUEBA_NINGUNO paso a Red:", seccionActual, "inst", NOMBRE_INST[instActual], "buses", busesConectados() >>>;
    detenerLocal(); irA(1);
    // "Ninguno" en Red: después de White, el reloj de Red hasta el final
    0 => instSeccion1.val; 8 => instSeccion2.val; irSeccion1(); empezarLocal(); ponerObra(LARGO_WHITE - 1.0);
    1500::ms => now;
    <<< "PRUEBA_NINGUNO red: seccion", seccionActual, "inst", NOMBRE_INST[instActual], "largo", largoSeccion(), "carriles", juego.nCarriles, "buses", busesConectados() >>>;
    detenerLocal(); irA(1);
    // los dos en "Ninguno": Tocar no hace nada
    4 => instSeccion1.val; accionTocar(); 200::ms => now;
    <<< "PRUEBA_NINGUNO los dos: pantalla", pantalla >>>;
    0 => instSeccion1.val; 0 => instSeccion2.val;
    irA(0); 2500::ms => now;
    <<< "PRUEBA_BUSES en el inicio:", busesConectados() >>>;
    <<< "PRUEBA_ELEGIR fin" >>>;
    GWindow.close();
}
if (me.args() > 1 && me.arg(1) == "prueba_elegir") spork ~ pruebaElegir();
// DEMO DE LA TRANSICIÓN (2026-12-10, pedido de Álvaro: "ver cómo sería alguien tocando, 20 s antes de Red y 20 s después,
// con todo el grupo sonando"): chuck app.ck:IP:demo_transicion[:W[:R]]   (W = instrumento de White, R = de Red; por
// defecto caja musical y guitarra). Esta persona toca con la guía; el resto del grupo lo toca "Escuchar ejemplo" (sin las
// partes de esta persona). Graba el audio en pruebas/demo_transicion.wav e imprime "DEMO empieza" con la hora, para
// juntarlo con una grabación de la pantalla.
fun void demoTransicion()
{
    0 => int w; 4 => int r;
    if (ARGV.size() > 2) Std.atoi(ARGV[2]) => w;
    if (ARGV.size() > 3) Std.atoi(ARGV[3]) => r;
    1::second => now;
    GWindow.windowed(1280, 720);
    1 => modoDemo;
    w => instSeccion1.val; r => instSeccion2.val; 1 => guia.val; 0 => desdeOrgano.val;
    // las partes de esta persona no las toca el ejemplo (las toca el juego)
    for (0 => int k; k < ejemplo.inst.size(); k++)
    {
        if (w == 0 && ejemplo.inst[k] == musicbox) nada @=> ejemplo.inst[k];
        busDeInst(instDeRed(r)) => int bR;
        if ((r == 0 && ejemplo.inst[k] == organo) || (r == 2 && ejemplo.inst[k] == piano) || (r == 3 && ejemplo.inst[k] == cello)
            || (r == 4 && ejemplo.inst[k] == guitarra5150) || (r == 5 && ejemplo.inst[k] == bateriaOrig) || (r == 1 && ejemplo.inst[k] == violinRed)
            || (r == 6 && ejemplo.inst[k] == synthVib) || (r == 7 && ejemplo.inst[k] == bajo)) nada @=> ejemplo.inst[k];
    }
    irSeccion1(); 3::second => now;           // (que la ventana termine de acomodarse)
    LARGO_WHITE - 20.0 => float desdeObra;
    dac => WvOut2 grab => blackhole; me.dir() + "pruebas/demo_transicion.wav" => grab.wavFilename;
    <<< "DEMO empieza", Std.ftoa(Machine.timeOfDay(), 3) >>>;
    empezarLocal(); ponerObra(desdeObra);
    ejemplo.tocar(desdeObra);
    for (0 => int i; i < 40; i++) { 1::second => now; if (i % 5 == 4) <<< "DEMO obra", obraActual(), "sección", seccionActual, "pantalla", pantalla, "aciertos", aciertos, NOMBRE_INST[instActual] >>>; }
    <<< "DEMO termina", Std.ftoa(Machine.timeOfDay(), 3) >>>;
    grab.closeFile(); ejemplo.detener(); detenerLocal();
    1::second => now; GWindow.close();
}
if (me.args() > 1 && me.arg(1) == "demo_transicion") spork ~ demoTransicion();
// PRUEBA DE ESCUCHA VOZ POR VOZ (2026-12-10, Álvaro: "prueba todas las voces una por una en mi laptop, que no se corte,
// tropiece, pegue ni sature; si se rompe te interrumpo y necesito que sepas en qué punto"):
//   chuck --bufsize:512 app.ck:IP:prueba_voz:NOMBRE[:DESDE]
//   NOMBRE = caja | zumbido | synth1 | violinw  (White)  o  organo | violin | piano | cello | guitarra | bateria | synth | bajo (Red)
// Toca esa voz sola, como en un laptop de la sala (mismo volumen), por el camino real de la app: los de bloques con la guía
// (aprieta todo a tiempo), el zumbido siguiendo su curva, Synth 1 y el violín de White con sus teclas y el plano.
// Graba pruebas/voz_NOMBRE.wav e imprime cada segundo "VOZ ... obra m:ss ... hora EPOCH" (para saber dónde iba).
fun void pruebaVoz()
{
    // prueba_voz:BLANCA:ROJA[:DESDE]  (pares White + Red, de corrido como en la presentación; "-" = ninguno)
    // prueba_voz:ROJA[:DESDE]         (solo esa voz de Red)
    ["caja", "violinw", "zumbido", "synth1"] @=> string WHITE[];        // índices de NOMBRE_SECCION1
    ["organo", "violin", "piano", "cello", "guitarra", "bateria", "synth", "bajo"] @=> string RED[];
    (ARGV.size() > 2 ? ARGV[2] : "") => string a; (ARGV.size() > 3 ? ARGV[3] : "") => string b;
    -1 => int w; -1 => int r; 0.0 => float d;
    for (0 => int i; i < WHITE.size(); i++) if (WHITE[i] == a) i => w;
    for (0 => int i; i < RED.size(); i++) { if (RED[i] == a) i => r; if (RED[i] == b) i => r; }
    if (w < 0 && r >= 0 && ARGV.size() > 3) Std.atof(ARGV[3]) => d;
    if (w >= 0 && ARGV.size() > 4) Std.atof(ARGV[4]) => d;
    a + (b != "" && w >= 0 ? "+" + b : "") => string nombre;
    1::second => now;
    1 => guia.val; 0 => desdeOrgano.val;
    (r >= 0 ? r : 8) => instSeccion2.val;                               // 8 = Ninguno
    0.0 => float fin;
    if (w >= 0) { (w == 3 ? 3 : w) => instSeccion1.val; irSeccion1(); }
    else if (r >= 0) irSeccion2();
    else { <<< "VOZ no conozco", a, b >>>; GWindow.close(); return; }
    500::ms => now;
    // dónde termina (segundo de la obra): White + Red, o solo Red
    calcularPrimerasRed();
    (r >= 0 ? partDeInst(instDeRed(r)).largo : 0.0) => float largoRed;
    (r >= 0 ? LARGO_WHITE + largoRed + 1.5 : LARGO_WHITE + 1.0) => fin;
    dac => WvOut2 grab => blackhole; me.dir() + "pruebas/voz_" + nombre + ".wav" => grab.wavFilename;
    empezarLocal(); now - ((CUENTA_SEG + d) / factorVel())::second => tInicio; marcarReloj();
    <<< "VOZ empieza", nombre, "desde", d, "hora", Std.ftoa(Machine.timeOfDay(), 2) >>>;
    if (w == 2) spork ~ vozZumbido();
    if (w == 1 || w == 3) spork ~ vozPlano();
    while (reproduciendo && obraActual() < fin)
    {
        1::second => now;
        <<< "VOZ", nombre, "obra", reloj(obraActual()), "(" + Std.ftoa(obraActual(), 1) + ")", nombreSeccion(), NOMBRE_INST[instActual], "aciertos", aciertos, "perdidos", perdidos, "hora", Std.ftoa(Machine.timeOfDay(), 2) >>>;
    }
    <<< "VOZ termina", nombre, "aciertos", aciertos, "perdidos", perdidos, "hora", Std.ftoa(Machine.timeOfDay(), 2) >>>;
    grab.closeFile(); detenerLocal(); zumbido.intensidad(0); planoTodoOff(); 800::ms => now; GWindow.close();
}
// el zumbido como lo tocaría alguien perfecto: su curva (la misma de "Escuchar ejemplo"), por la pantalla de tocar
fun void vozZumbido()
{
    while (reproduciendo && seccionActual == 1)
    {
        tiempoCancion() => float t;
        t => curvasWhite.zumbido.ahora;
        curvasWhite.zumbido.aplicar(curvasWhite.zumbido.en(t));
        intensidadZumbido() => intensidadUI.val;
        10::ms => now;
    }
}
fun float intensidadZumbido() { return zumbido.actual; }
// (prueba_invitado) espera a que la canción parta y toca la curva del zumbido (0) o del Synth 1 (1)
fun void cuandoParta(int cual)
{
    while (!reproduciendo) 20::ms => now;
    if (cual == 0) vozZumbido(); else vozSol();
}
// Synth 1 como alguien perfecto: la curva del Sol de "Escuchar ejemplo", al volumen de tocar (volumenSynth1, 4 = +12 dB)
fun void vozSol()
{
    1 => planoSimulado; 1.0 => intensidadViolinW; 0.0 => pitchFracViolinW;
    while (reproduciendo && seccionActual == 1)
    {
        tiempoCancion() => float t;
        t => curvasWhite.sol.ahora;
        curvasWhite.sol.en(t) => float x;
        curvasWhite.sol.aplicar(x);
        if (x > 0.0005) orgSint.volumen(x * volumenSynth1.val());
        10::ms => now;
    }
    curvasWhite.sol.apagar();
}
// Synth 1 / violín de White, como alguien que lo toca: aprieta la tecla 1, mueve el mouse a la derecha (crece), abajo (baja
// al tono de abajo), vuelve arriba, a la izquierda (se apaga) y suelta; después lo mismo con la tecla 2
fun void vozPlano()
{
    1 => planoSimulado;
    0.0 => intensidadViolinW; 0.0 => pitchFracViolinW;
    3::second => now;
    for (0 => int k; k < 2; k++)
    {
        k => tocandoViolinW; k => ultimaTeclaViolinW; planoBend(0.0); planoOn(NOTAS_P[k]);
        for (0 => int i; i <= 100; i++) { i / 100.0 => intensidadViolinW; 30::ms => now; }
        3::second => now;
        for (0 => int i; i <= 100; i++) { i / 100.0 => pitchFracViolinW; 30::ms => now; }
        3::second => now;
        for (100 => int i; i >= 0; i--) { i / 100.0 => pitchFracViolinW; 20::ms => now; }
        for (100 => int i; i >= 0; i--) { i / 100.0 => intensidadViolinW; 20::ms => now; }
        planoOff(NOTAS_P[k]); -1 => tocandoViolinW;
        2::second => now;
    }
}
if (me.args() > 1 && me.arg(1) == "prueba_voz") spork ~ pruebaVoz();
// INVITADO DE PRUEBA EN UNA SALA DE VERDAD (2026-12-10: la torre de Álvaro crea la sala, este laptop entra solo por el
// hotspot del celular): chuck --bufsize:512 app.ck:IP:prueba_invitado[:W[:R]]   (W, R = índices de White y Red)
// Busca la sala, entra solo, elige, aprieta Tocar con la guía y espera que el anfitrión dé Empezar. Cada segundo anota
// el segundo de la obra, la diferencia con el reloj del anfitrión y lo que tarda el Wi-Fi. Graba pruebas/invitado.wav.
fun void pruebaInvitado()
{
    0 => int w; 0 => int r; -1 => int k;
    if (ARGV.size() > 2) Std.atoi(ARGV[2]) => w;
    if (ARGV.size() > 3) Std.atoi(ARGV[3]) => r;
    // varios clientes en el mismo computador (prueba de carga): cada uno con su nombre y su puerto
    if (ARGV.size() > 4) { Std.atoi(ARGV[4]) => k; if (k > 0) { "-c" + k => sufijoNombre; 47901 + k => red.PUERTO_INVITADO; } }
    // volumen de esta copia (varias copias en un mismo parlante: bajarlas para que la suma no sature)
    if (ARGV.size() > 5) Std.atof(ARGV[5]) => general.gain;
    1::second => now;
    now => time t0;
    accionBuscar();
    <<< "INV buscando sala...", red.estado >>>;
    while ((pantalla == 0 || !red.conectado) && now - t0 < 60::second) 100::ms => now;
    if (!red.conectado) { <<< "INV no encontré la sala en 60 s:", red.estado, "| salas:", red.salasIp.size() >>>; return; }
    <<< "INV entré a la sala de", red.ipAnfitrion, "en", (now - t0) / second, "s ·", red.resumen() >>>;
    w => instSeccion1.val; r => instSeccion2.val; 1 => guia.val;
    accionTocar();
    // los de White que no tienen bloques los toca "alguien perfecto": el zumbido y el Synth 1 siguen su curva
    if (w == 2) spork ~ cuandoParta(0);
    if (w == 3) spork ~ cuandoParta(1);
    dac => WvOut2 grab => blackhole; me.dir() + "pruebas/invitado" + sufijoNombre + ".wav" => grab.wavFilename;
    0 => int antes;
    while (true)
    {
        1::second => now;
        if (reproduciendo != antes)
        {
            <<< "INV", reproduciendo ? "EMPEZÓ (lo dio el anfitrión)" : "SE DETUVO (el anfitrión dio Detener)", "hora", Std.ftoa(Machine.timeOfDay(), 2) >>>;
            if (!reproduciendo) { grab.closeFile(); 2::second => now; GWindow.close(); }
            reproduciendo => antes;
        }
        <<< "INV obra", reloj(obraActual()), "(" + Std.ftoa(obraActual(), 1) + ")", nombreSeccion(), NOMBRE_INST[instActual],
            "| sala:", red.conectado ? "conectado" : "SIN CONEXIÓN", "| Wi-Fi", (red.latencia * 1000) $ int, "ms | diferencia con el anfitrión",
            (Math.fabs(red.errorReloj) * 1000) $ int, "ms | aciertos", aciertos, "| hora", Std.ftoa(Machine.timeOfDay(), 2) >>>;
    }
}
if (me.args() > 1 && me.arg(1) == "prueba_invitado") spork ~ pruebaInvitado();
// ANFITRIÓN DE PRUEBA EN UNA SALA DE VERDAD (2026-12-10; lo corre otra máquina, p. ej. la torre de Álvaro):
//   chuck --bufsize:512 app.ck:IP:prueba_anfitrion[:W[:R[:ESPERA[:DESDE]]]]
// Crea la sala, elige W/R (índices de White y Red), aprieta Tocar con la guía, espera a que entre al menos un invitado,
// espera ESPERA s más (10) y da Empezar; si DESDE > 0, salta la obra a ese segundo (los invitados lo siguen solos).
// Cada segundo anota el segundo de la obra y quiénes están en la sala. Graba pruebas/anfitrion.wav. Termina al final de Red.
fun void pruebaAnfitrion()
{
    0 => int w; 0 => int r; 10.0 => float espera; 0.0 => float desde;
    if (ARGV.size() > 2) Std.atoi(ARGV[2]) => w;
    if (ARGV.size() > 3) Std.atoi(ARGV[3]) => r;
    if (ARGV.size() > 4) Std.atof(ARGV[4]) => espera;
    if (ARGV.size() > 5) Std.atof(ARGV[5]) => desde;
    1::second => now;
    accionCrearSala();
    w => instSeccion1.val; r => instSeccion2.val; 1 => guia.val;
    accionTocar();
    <<< "ANF sala creada en", miIp, "· esperando invitados (", red.estado, ")" >>>;
    while (red.cuantos() < 2) { 1::second => now; <<< "ANF esperando... en la sala:", red.cuantos(), "hora", Std.ftoa(Machine.timeOfDay(), 2) >>>; }
    <<< "ANF entró:", red.resumen() >>>;
    espera::second => now;
    accionEmpezar();
    <<< "ANF EMPEZAR dado, hora", Std.ftoa(Machine.timeOfDay(), 2) >>>;
    // la canción parte red.retardo s después de Empezar: antes de eso todavía no está "tocando"
    now => time tE; while (!reproduciendo && now - tE < 5::second) 50::ms => now;
    if (desde > 0) { (red.retardo + CUENTA_SEG + 0.5)::second => now; ponerObra(desde); <<< "ANF salté la obra a", desde >>>; }
    dac => WvOut2 grab => blackhole; me.dir() + "pruebas/anfitrion.wav" => grab.wavFilename;
    LARGO_WHITE + partDeInst(instDeRed(r)).largo + 2.0 => float fin;
    while (obraActual() < fin && reproduciendo)
    {
        1::second => now;
        <<< "ANF obra", reloj(obraActual()), "(" + Std.ftoa(obraActual(), 1) + ")", nombreSeccion(), NOMBRE_INST[instActual], "| en la sala:", red.cuantos(),
            "| aciertos", aciertos, "| hora", Std.ftoa(Machine.timeOfDay(), 2) >>>;
    }
    accionDetener(); grab.closeFile();
    <<< "ANF termina (dio Detener), hora", Std.ftoa(Machine.timeOfDay(), 2) >>>;
    2::second => now; GWindow.close();
}
if (me.args() > 1 && me.arg(1) == "prueba_anfitrion") spork ~ pruebaAnfitrion();
// "Escuchar la obra completa" dentro de la app: graba 12 s de White y 12 s de Red (chuck app.ck:IP:prueba_obra)
fun void pruebaObra()
{
    200::ms => now; irA(5);
    dac => WvOut2 w => blackhole; me.dir() + "pruebas/app_obra.wav" => w.wavFilename;
    ejemplo.tocar(60.0); 12::second => now;
    ejemplo.tocar(LARGO_WHITE + 60.0); 12::second => now;
    ejemplo.detener(); 500::ms => now; w.closeFile();
    <<< "PRUEBA_OBRA fin, volumen general al detener:", general.gain() >>>;
    GWindow.close();
}
if (me.args() > 1 && me.arg(1) == "prueba_obra") spork ~ pruebaObra();
// FLUJO DE LA SALA como lo hace una persona (cada paso llama a la misma función que su botón):
//   chuck app.ck:127.0.0.1:prueba_flujo_host   y   chuck app.ck:127.0.0.1:prueba_flujo_inv
fun void flujo(string quien, string que) { <<< "FLUJO", quien, que, "| pantalla", pantalla, "sonando", reproduciendo, "obra", obraActual(), "sala", red.cuantos(), "volumen", volSala.gain(), "|", red.estado >>>; }
fun void pruebaFlujoHost()
{
    500::ms => now;
    accionCrearSala(); flujo("anfitrión", "apretó Crear sala");
    0 => instSeccion1.val; 5 => instSeccion2.val; accionTocar(); flujo("anfitrión", "eligió caja + batería y apretó Tocar");
    while (red.cuantos() < 2) 100::ms => now;
    flujo("anfitrión", "ve al invitado en la sala: " + red.resumen());
    // el anfitrión le baja el volumen al invitado a la mitad (y a sí mismo lo deja en 80 %)
    for (1 => int i; i < red.cuantos(); i++) red.ponerVolumen(red.nombres[i], 0.5);
    red.ponerVolumen(red.nombres[0], 0.8);
    1::second => now;
    accionEmpezar(); 1200::ms => now; flujo("anfitrión", "apretó Empezar (el invitado todavía está eligiendo)");
    10::second => now; flujo("anfitrión", "a los 10 s");
    accionDetener(); 2::second => now; flujo("anfitrión", "apretó Detener");
    accionEmpezar(); 1200::ms => now; flujo("anfitrión", "apretó Empezar otra vez");
    6::second => now; flujo("anfitrión", "a los 6 s");
    accionDetener(); 1::second => now; flujo("anfitrión", "apretó Detener (fin)");
    2::second => now; GWindow.close();
}
fun void pruebaFlujoInv()
{
    500::ms => now;
    1 => pidiendoIp; "10.255.255.1" => ipHost.val; accionUnirse(ipHost.val()); flujo("invitado", "escribió una IP equivocada y apretó Entrar");
    3::second => now; flujo("invitado", "a los 3 s con la IP equivocada");
    accionVolverInicio(); flujo("invitado", "apretó Volver al inicio");
    1 => pidiendoIp; "127.0.0.1" => ipHost.val; accionUnirse(ipHost.val()); flujo("invitado", "escribió la IP correcta y apretó Entrar");
    while (!red.conectado) 50::ms => now;
    flujo("invitado", "conectado; ve: " + red.resumen());
    0 => instSeccion1.val; 7 => instSeccion2.val;
    while (!reproduciendo) 50::ms => now;
    flujo("invitado", "le llegó Empezar mientras elegía (pantalla 1)");
    4::second => now;
    accionTocar(); 300::ms => now; flujo("invitado", "apretó Tocar 4 s tarde (caja + bajo)");
    0 => int pasados; for (0 => int k; k < nGrupos; k++) if (estado[k] == 3) pasados++;
    <<< "FLUJO invitado: bloques que ya habían pasado (no cuentan como perdidos):", pasados, "| perdidos", perdidos >>>;
    while (reproduciendo) 50::ms => now; flujo("invitado", "se detuvo con el anfitrión");
    while (!reproduciendo) 50::ms => now; flujo("invitado", "partió otra vez con el anfitrión");
    while (reproduciendo) 50::ms => now; flujo("invitado", "se detuvo con el anfitrión (fin)");
    <<< "FLUJO invitado: reloj", red.textoReloj() >>>;
    1::second => now; GWindow.close();
}
// invitado que NO escribe IP: aprieta "Unirse a sala" y la app encuentra sola al anfitrión
//   chuck app.ck:IP:prueba_flujo_host   y   chuck app.ck:IP:prueba_auto_inv   (IP = 127.0.0.1 o la de la Wi-Fi)
fun void pruebaAutoInv()
{
    500::ms => now;
    now => time t0;
    accionBuscar(); flujo("invitado", "apretó Unirse a sala (sin escribir IP)");
    while (!red.conectado && now - t0 < 20::second) 50::ms => now;
    if (!red.conectado) { <<< "FLUJO invitado: FALLÓ, no entró. Salas:", red.salasIp.size(), "buscando", red.buscando, "modo", red.modo, red.estado >>>; GWindow.close(); return; }
    flujo("invitado", "entró solo a la sala de " + red.ipAnfitrion + " en " + ((now - t0) / ms) + " ms; ve: " + red.resumen());
    0 => instSeccion1.val; 7 => instSeccion2.val; accionTocar();
    while (!reproduciendo) 50::ms => now; flujo("invitado", "partió con el anfitrión");
    // 2026-12-09 (Álvaro: "si me salgo de la sala ya no me deja volver a entrar"): sale con la canción andando y vuelve
    2::second => now;
    accionVolverInicio(); 500::ms => now; flujo("invitado", "apretó Volver al inicio con la canción andando");
    now => time t1;
    accionBuscar(); while (pantalla == 0 && now - t1 < 10::second) 50::ms => now;
    while (!red.conectado && now - t1 < 10::second) 50::ms => now;
    flujo("invitado", "VOLVIÓ a entrar solo en " + ((now - t1) / ms) + " ms (conectado " + red.conectado + ")");
    accionTocar();
    while (!reproduciendo && now - t1 < 10::second) 50::ms => now;
    flujo("invitado", "se unió a la canción en curso: " + (reproduciendo ? "sí" : "NO"));
    while (reproduciendo) 50::ms => now; flujo("invitado", "se detuvo con el anfitrión");
    <<< "FLUJO invitado: reloj", red.textoReloj(), "| volumen que puso el anfitrión", red.miVolumen >>>;
    1::second => now; GWindow.close();
}
if (me.args() > 1 && me.arg(1) == "prueba_auto_inv") spork ~ pruebaAutoInv();
if (me.args() > 1 && me.arg(1) == "prueba_flujo_host") spork ~ pruebaFlujoHost();
if (me.args() > 1 && me.arg(1) == "prueba_flujo_inv") spork ~ pruebaFlujoInv();
// prueba de la sala con dos copias de la app en este computador (127.0.0.1):
//   chuck app.ck:127.0.0.1:prueba_sala_host   y   chuck app.ck:127.0.0.1:prueba_sala_inv
// El anfitrión toca caja (White) y batería (Red); el invitado caja y bajo, los dos con la guía. El anfitrión empieza,
// a los 4 s salta al segundo 150 de la obra (el invitado lo tiene que seguir solo) y los dos pasan a Red en el 155 (LARGO_WHITE).
fun void pruebaSala(int anfitrion)
{
    200::ms => now;
    1 => guia.val; 1 => registrarAciertos;
    0 => instSeccion1.val;
    if (anfitrion) { 5 => instSeccion2.val; red.crearSala("Anfitrión", "127.0.0.1"); }
    else { 7 => instSeccion2.val; red.unirse("Laptop 1", "127.0.0.1", "127.0.0.1"); }
    irSeccion1(); 100::ms => now;
    if (anfitrion)
    {
        while (red.ips.size() < 2) 100::ms => now;
        2::second => now;
        red.darEmpezar();
        while (!reproduciendo) 10::ms => now;
        4::second => now;
        <<< "SALA anfitrión: salto al segundo 150 de la obra" >>>;
        ponerObra(150.0);
    }
    else while (!reproduciendo) 10::ms => now;
    now => time t0;
    while ((now - t0) / second < 32)
    {
        <<< "SALA", anfitrion ? "anfitrión" : "invitado", "obra", obraActual(), "sección", seccionActual, "inst", NOMBRE_INST_MIN[instActual],
            "aciertos", aciertos, "error reloj ms", red.errorReloj * 1000, "ida+vuelta ms", red.latencia * 1000 >>>;
        2::second => now;
    }
    if (anfitrion) { red.darDetener(); 1::second => now; }
    else 3::second => now;
    <<< "SALA fin", reproduciendo >>>;
    GWindow.close();
}
if (me.args() > 1 && me.arg(1) == "prueba_sala_host") spork ~ pruebaSala(1);
if (me.args() > 1 && me.arg(1) == "prueba_sala_inv") spork ~ pruebaSala(0);

// ------------------------- BUCLE PRINCIPAL --------------------------
while (true)
{
    GG.nextFrame() => now;
    distribuir();
    actualizarBuses();
    aplicarVolumenSala();
    if (ipAutoEntrar != "") { ipAutoEntrar => string ip; "" => ipAutoEntrar; if (pantalla == 0 && pidiendoIp) accionUnirse(ip); }
    if (pantalla == 0) pantallaInicio();
    else if (pantalla == 1) pantallaElegir();
    else if (pantalla == 2) { pantallaOrgano(); actualizarOrgano(); }
    else if (pantalla == 3) { pantallaZumbido(); actualizarZumbido(); }
    else if (pantalla == 4) { pantallaViolin(); actualizarViolin(); }
    else if (pantalla == 5) pantallaEjemplo();
    else if (pantalla == 6) { pantallaSynth(); actualizarSynth(); }
    if (reproduciendo && seccionActual == 1 && pantalla >= 2)
    {
        tiempoCancion() => float tw;
        if (tw >= CORTE_WHITE && tw < LARGO_WHITE) callarWhite();   // el segundo de silencio antes de Red
        if (tw >= LARGO_WHITE) pasarARed();
        else if (pantalla == 2 && tw >= LARGO_WHITE - PREVIA_RED && !quedanBloques(tw)) pasarARedCon(tw - LARGO_WHITE);
    }
    avisoPreparate();
    botonSalir();
}
