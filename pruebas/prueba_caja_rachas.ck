// Graba la caja musical de White sola (como en la app) desde una partitura, entre dos segundos.
// Sirve para comparar con la grabación las rachas de golpecitos de 1:08-1:37.
// Uso: chuck --silent pruebas/prueba_caja_rachas.ck[:desde[:hasta[:partitura]]]
//      -> pruebas/prueba_caja_rachas.wav (el segundo 0 del wav = "desde")
@import "../lib/partitura.ck"
@import "../lib/muestreador.ck"
66.0 => float desde; 98.5 => float hasta;
"../partituras/white_musicbox.txt" => string ruta;
if (me.args() > 0) Std.atof(me.arg(0)) => desde;
if (me.args() > 1) Std.atof(me.arg(1)) => hasta;
if (me.args() > 2) me.arg(2) => ruta;

Muestreador mb; mb.conectar(dac); mb.cargar(me.dir() + "../muestras/musicbox/");
0.003 => mb.ataqueSeg; 0.7 => mb.releaseSeg; 0.0 => mb.pisoFuerza;   // igual que en app.ck
mb.eco(0.25, 0.16, 0.0); mb.cantidadSala(0.10);
Partitura p; p.cargar(me.dir() + ruta) => int n;
dac => WvOut2 w => blackhole; me.dir() + "prueba_caja_rachas.wav" => w.wavFilename;

fun void tocar(int i)
{
    (p.inicio[i] - desde)::second => now;
    mb.notaOn(p.nota[i], p.fuerza[i]);
    p.duracion[i]::second => now;
    mb.notaOff(p.nota[i]);
}
for (0 => int i; i < n; i++)
    if (p.inicio[i] >= desde - 0.001 && p.inicio[i] < hasta) spork ~ tocar(i);
(hasta - desde + 1.5)::second => now;
w.closeFile();
<<< "listo: pruebas/prueba_caja_rachas.wav", desde, "->", hasta >>>;
