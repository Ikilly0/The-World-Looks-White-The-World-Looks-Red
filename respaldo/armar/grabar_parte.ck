// =====================================================================
//  RESPALDO (versiones 2 y 3): graba la parte "perfecta" de UN instrumento, con los mismos instrumentos, partituras
//  y volúmenes con que suena tocando en la app (incluida GANANCIA_TOCAR), para que las versiones 2 y 3 la toquen
//  como grabación (sin calcular nada en vivo).
//  Uso (desde la carpeta del proyecto): chuck --silent respaldo/armar/grabar_parte.ck:NOMBRE:SALIDA.wav
//    NOMBRE = caja | zumbido | sol | organo | violin | piano | cello | guitarra | bateria | synth | bajo
//  White (caja, zumbido, sol) van desde el segundo 0 de la obra; Red, desde el segundo 0 de Red.
// =====================================================================
@import "../../lib/organo.ck"
@import "../../lib/bajo.ck"
@import "../../lib/violin_red.ck"
@import "../../lib/piano.ck"
@import "../../lib/muestreador.ck"
@import "../../lib/guitarra_5150.ck"
@import "../../lib/bateria_original.ck"
@import "../../lib/curvas_white.ck"
@import "../../lib/partitura.ck"
@import "../../lib/ejemplo.ck"
@import "../../lib/synth_vibrato.ck"

me.arg(0) => string cual;
me.arg(1) => string salida;
me.dir() + "../../" => string raiz;

Pan2 nivel; 0 => nivel.panType;            // el volumen al tocar de la app (GANANCIA_TOCAR)
Pan2 etapa; 0 => etapa.panType;            // la que mueve Ejemplo (queda en 1: sin tramos)
nivel => etapa => dac;
dac => WvOut2 w => blackhole; salida => w.wavFilename;

Organo organo; ViolinRed violinRed; Piano piano; Muestreador cello; Guitarra5150 guitarra; BateriaOriginal bateria;
SynthVibrato synth; Bajo bajo; Muestreador caja; Zumbido zumbido; OrganoSintetico sol;
Ejemplo ej;
fun Partitura leer(string nombre) { Partitura p; p.cargar(raiz + "partituras/" + nombre); return p; }
1.0 => float g;
if (cual == "organo") { organo.conectar(nivel); organo.volumen(0.7); ej.agregar(organo, leer("red_organo.txt"), 0.0); }
else if (cual == "violin") { violinRed.cargar(raiz + "muestras/"); violinRed.conectar(nivel); violinRed.volumen(1.8); ej.agregar(violinRed, leer("red_violin.txt"), 0.0); }
else if (cual == "piano") { piano.cargar(raiz + "muestras/piano/"); piano.conectar(nivel); ej.agregar(piano, leer("red_piano.txt"), 0.0); 0.8 / 1.85 => g; }
else if (cual == "cello") { cello.conectar(nivel); cello.cargar(raiz + "muestras/cello/"); cello.volumen(1.25); ej.agregar(cello, leer("red_cello.txt"), 0.0); }
else if (cual == "guitarra") { guitarra.conectar(nivel); guitarra.cargar(raiz + "muestras/guitarra_5150/"); guitarra.volumen(1.6); ej.agregar(guitarra, leer("red_guitarra.txt"), 0.0); 0.8 / 1.69 => g; }
else if (cual == "bateria") { bateria.conectar(nivel); bateria.cargar(raiz + "muestras/bateria_original/bateria_red.wav"); bateria.volumen(3.2); ej.agregar(bateria, leer("red_bateria_tramos.txt"), 0.0); 0.8 / 1.33 => g; }
else if (cual == "synth") { synth.conectar(nivel); ej.agregar(synth, leer("red_synth_vibrato.txt"), 0.0); }
else if (cual == "bajo") { bajo.conectar(nivel); bajo.cargar(raiz + "muestras/bajo_finger/"); bajo.volumen(2.29); ej.agregar(bajo, leer("red_bajo.txt"), 0.0); 0.8 / 2.08 => g; }
else if (cual == "caja")
{
    caja.conectar(nivel); caja.cargar(raiz + "muestras/musicbox/");
    0.003 => caja.ataqueSeg; 0.7 => caja.releaseSeg; 0.0 => caja.pisoFuerza; caja.eco(0.25, 0.16, 0.0); caja.cantidadSala(0.10);
    ej.agregar(caja, leer("white_musicbox.txt"), 0.0);
}
else if (cual == "zumbido" || cual == "sol")
{
    // las curvas de "Escuchar ejemplo" (lo que tocaría alguien perfecto con el mouse)
    zumbido.conectar(nivel); zumbido.cargar(raiz + "muestras/zumbido/"); spork ~ zumbido.motor();
    sol.conectar(nivel); sol.volumen(4.0);    // Synth 1 al volumen de la app (4 = +12 dB sobre la grabación)
    CurvasWhite curvas; curvas.cargar(raiz + "partituras/white_curvas.txt");
    zumbido @=> curvas.zumbido.z; sol @=> curvas.sol.o;
    if (cual == "zumbido") ej.agregarCurva(curvas.zumbido); else ej.agregarCurva(curvas.sol);
}
else { <<< "no conozco", cual >>>; me.exit(); }
g => nivel.gain;
etapa @=> ej.destinoNivel;      // (Ejemplo la deja en 1: no tiene tramos)
Math.min(ej.largo, cual == "caja" || cual == "zumbido" || cual == "sol" ? 154.0 : 999.0) => float largo;
<<< "grabando", cual, largo, "s, ganancia", g >>>;
ej.tocar(0.0);
(largo + 2.0)::second => now;
ej.detener();
200::ms => now;
w.closeFile();
<<< "listo", cual >>>;
