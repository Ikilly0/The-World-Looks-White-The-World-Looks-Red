// Prueba del violín de White tal como sonará en la app: violines + violas en trémolo (VSCO, CC0),
// con las notas de partituras/white_violin.txt y las curvas de volumen y pitch de white_violin_curvas.txt
// (las arma herramientas/armar_white_violin.py desde el pattern de Álvaro en FL), encima de la grabación.
// Uso (desde la carpeta del proyecto): chuck --silent pruebas/prueba_violin_white.ck [desde_seg] [hasta_seg]
//   (tiempos de la app; por defecto 30 a 60)
//   -> pruebas/prueba_violin_white.wav (violín + grabación) y prueba_violin_white_solo.wav
@import "../lib/violin_tremolo.ck"
@import "../lib/partitura.ck"

30.0 => float DESDE; 60.0 => float HASTA;
if (me.args() > 0) Std.atof(me.arg(0)) => DESDE;
if (me.args() > 1) Std.atof(me.arg(1)) => HASTA;
0.5 => float FONDO;                      // volumen de la grabación (como en prueba_white.ck)

WvOut2 mezcla => blackhole; me.dir() + "prueba_violin_white.wav" => mezcla.wavFilename;
WvOut2 solo => blackhole;   me.dir() + "prueba_violin_white_solo.wav" => solo.wavFilename;
Gain bus[2]; bus[0] => mezcla.chan(0); bus[1] => mezcla.chan(1);

ViolinTremolo vl; vl.cargar(me.dir() + "../muestras/");
<<< "curvas:", vl.cargarCurvas(me.dir() + "../partituras/white_violin_curvas.txt"), "puntos" >>>;
vl.conectar(solo); vl.outIzq => bus[0]; vl.outDer => bus[1];

SndBuf2 fondo; FONDO => fondo.gain;
me.dir() + "../referencia/fondo_white.wav" => fondo.read;
(DESDE * 44100) $ int => fondo.pos;
fondo.chan(0) => bus[0]; fondo.chan(1) => bus[1];

Partitura p; p.cargar(me.dir() + "../partituras/white_violin.txt");
<<< "violín:", p.nota.size(), "notas" >>>;
now => time t0;
fun float t() { return DESDE + (now - t0) / second; }
fun void curvas() { while (true) { vl.aplicarCurvas(t()); 5::ms => now; } }
spork ~ curvas();
fun void tocar(int i)
{
    Math.max(0, p.inicio[i] - DESDE)::second => now;
    vl.notaOn(p.nota[i], p.fuerza[i]);
    (p.inicio[i] + p.duracion[i] - Math.max(DESDE, p.inicio[i]))::second => now;
    vl.notaOff(p.nota[i]);
}
for (0 => int i; i < p.nota.size(); i++)
    if (p.inicio[i] + p.duracion[i] > DESDE && p.inicio[i] < HASTA) spork ~ tocar(i);
(HASTA - DESDE)::second => now;
mezcla.closeFile(); solo.closeFile();
<<< "listo: pruebas/prueba_violin_white.wav y prueba_violin_white_solo.wav", DESDE, "a", HASTA, "s" >>>;
