// Graba el "Escuchar ejemplo" de la app: la obra completa tocada perfecta con lo que ya está hecho
// (White: caja musical, zumbido y Sol agudo; Red: órgano y piano. Los demás no están decididos y solo se graban con "parte").
// Uso (desde la carpeta del proyecto): chuck --silent pruebas/prueba_ejemplo.ck[:desde_seg[:hasta_seg[:parte]]]
//   parte (opcional) = 0 caja, 1 órgano, 2 violín, 3 piano, 4 cello, 5 guitarra, 6 batería: graba solo esa
//   -> pruebas/prueba_ejemplo.wav
@import "../lib/organo.ck"
@import "../lib/bajo.ck"
@import "../lib/violin.ck"
@import "../lib/violin_red.ck"
@import "../lib/piano.ck"
@import "../lib/muestreador.ck"
@import "../lib/guitarra.ck"
@import "../lib/guitarra_5150.ck"
@import "../lib/bateria_original.ck"
@import "../lib/bateria.ck"
@import "../lib/curvas_white.ck"
@import "../lib/partitura.ck"
@import "../lib/ejemplo.ck"
@import "../lib/synth_vibrato.ck"

155.0 => float LARGO_WHITE;   // Red entra en 2:35,0: White se corta en 2:34,0 y hay 1 s de silencio (Álvaro, 2026-12-10; igual que la app)
0.0 => float DESDE; -1.0 => float HASTA; -1 => int SOLO;
if (me.args() > 0) Std.atof(me.arg(0)) => DESDE;
if (me.args() > 1) Std.atof(me.arg(1)) => HASTA;
if (me.args() > 2) Std.atoi(me.arg(2)) => SOLO;

dac => WvOut2 w => blackhole; me.dir() + "prueba_ejemplo.wav" => w.wavFilename;
me.dir() + "../" => string raiz;
Organo organo;   organo.conectar(dac); organo.volumen(0.7);   // 2026-12-09: Álvaro pidió el órgano más bajo (−3 dB)
// violín de Red (2026-12-09): VSCO solista + spiccato (lib/violin_red.ck); sin muestras, el sintetizado
1.8 => float VOL_VIOLIN;   // medido: deja el violín ~16 dB bajo la mezcla, como la línea del stem "other" en la grabación (0:42-1:26)
Violin violinSint; ViolinRed violinRed; Instrumento @ violin;
if (violinRed.cargar(raiz + "muestras/")) { violinRed.conectar(dac); violinRed.volumen(VOL_VIOLIN); violinRed @=> violin; }
else { violinSint.conectar(dac); violinSint @=> violin; }
Piano piano;     piano.conectar(dac);  piano.cargar(raiz + "muestras/piano/");
Muestreador cello; cello.conectar(dac); cello.cargar(raiz + "muestras/cello/"); cello.volumen(1.25);   // 2026-12-09: medido, al nivel del violín
Guitarra guitarraSint; guitarraSint.conectar(dac);
Guitarra5150 guitarra; guitarra.conectar(dac); guitarra.cargar(raiz + "muestras/guitarra_5150/");
1.6 => float VOL_GUITARRA;             // 2026-12-09: Álvaro pidió guitarra y bajo más fuertes (+4 dB)
guitarra.volumen(VOL_GUITARRA);
Bateria bateriaSint;   bateriaSint.conectar(dac);
// batería de Red: la original por compases (2026-12-09)
BateriaOriginal bateria; bateria.conectar(dac); bateria.cargar(raiz + "muestras/bateria_original/bateria_red.wav"); bateria.volumen(3.2);   // 2026-12-09: Álvaro pidió la batería más fuerte (+4 dB) y después el doble (+6 dB más)
SynthVibrato synthVib; synthVib.conectar(dac);
// bajo de Red (2026-12-09): DSoundFont "Picked Bass" (CC0), una nota por golpe (partituras/red_bajo.txt)
13.3 => float VOL_BAJO;  /* 2026-12-09: +3 dB más (antes 9,4) */  /* antes 5,9: +4 dB a pedido de Álvaro (2026-12-09) */               // medido: deja el bajo 8 dB sobre la guitarra, como en la grabación (stems RipX)
// 2026-12-09: Álvaro cambió el bajo por "Finger suave + sub", constante (lib/bajo.ck). El Picked queda en muestras/bajo.
2.29 => float VOL_BAJO_FINGER;  // medido: mismo volumen (RMS) que tenía el Picked con VOL_BAJO 13,3
Bajo bajo; bajo.conectar(dac); bajo.cargar(raiz + "muestras/bajo_finger/"); bajo.volumen(VOL_BAJO_FINGER);
Muestreador musicbox; musicbox.conectar(dac); musicbox.cargar(raiz + "muestras/musicbox/");
0.003 => musicbox.ataqueSeg; 0.7 => musicbox.releaseSeg; 0.0 => musicbox.pisoFuerza; musicbox.eco(0.25, 0.16, 0.0); musicbox.cantidadSala(0.10);

OrganoSintetico orgSint; orgSint.conectar(dac);
Zumbido zumbido; zumbido.conectar(dac); zumbido.cargar(raiz + "muestras/zumbido/"); spork ~ zumbido.motor();
CurvasWhite curvas; curvas.cargar(raiz + "partituras/white_curvas.txt");
zumbido @=> curvas.zumbido.z; orgSint @=> curvas.sol.o;

fun Partitura leer(string nombre) { Partitura p; p.cargar(raiz + "partituras/" + nombre); return p; }
Ejemplo ej;
[musicbox $ Instrumento, organo, violin, piano, cello, guitarra, bateria, synthVib, bajo] @=> Instrumento @ INST[];
["white_musicbox.txt", "red_organo.txt", "red_violin.txt", "red_piano.txt", "red_cello.txt", "red_guitarra.txt", "red_bateria_tramos.txt", "red_synth_vibrato.txt", "red_bajo.txt"] @=> string PART[];
[1, 1, 1, 1, 1, 1, 1, 1, 1] @=> int DECIDIDO[];   // 2026-12-09: todo aprobado (cello también)   // + violín (2026-12-09, Álvaro: "termina el violín")   // caja musical, órgano, piano, guitarra (5150), synth vibrato y bajo (+ curvas del zumbido y el Sol agudo)
for (0 => int k; k < INST.size(); k++)
    if ((SOLO < 0 && DECIDIDO[k]) || SOLO == k) ej.agregar(INST[k], leer(PART[k]), k == 0 ? 0.0 : LARGO_WHITE);
if (SOLO < 0) { ej.agregarCurva(curvas.zumbido); ej.agregarCurva(curvas.sol); }   // zumbido y Sol agudo de White
ej.nivel(0.0, 1.5); ej.nivel(LARGO_WHITE, 0.20);   // 0,20 con todo (cello incluido): con 0,23 tocaba 0 dB en 4:47   // Red con guitarra y bajo: 0,55 saturaba; 0,23 con la batería al doble (con 0,26 tocaba 0 dB en 4:47)   // igual que en la app
if (HASTA < 0) ej.largo + 3 => HASTA;
<<< "ejemplo:", ej.largo, "s; grabando", DESDE, "a", HASTA >>>;
ej.tocar(DESDE);
(HASTA - DESDE)::second => now;
ej.detener(); 1::second => now;
w.closeFile();
<<< "listo: pruebas/prueba_ejemplo.wav" >>>;
