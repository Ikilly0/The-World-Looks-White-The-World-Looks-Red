// La guitarra original de Red (lib/guitarra_original.ck) tocada con su partitura, como en el modo juego
// (cada nota avisa su tiempo y abre el trozo de la grabación). Para comparar con el stem.
// Uso: chuck --silent pruebas/prueba_guitarra_original.ck[:desde[:hasta]]  -> pruebas/prueba_guitarra_original.wav
@import "../lib/guitarra_original.ck"
@import "../lib/partitura.ck"
0.0 => float desde; 40.0 => float hasta;
if (me.args() > 0) Std.atof(me.arg(0)) => desde;
if (me.args() > 1) Std.atof(me.arg(1)) => hasta;
GuitarraOriginal g; g.conectar(dac);
if (!g.cargar(me.dir() + "../muestras/guitarra_original/guitarra_red.wav")) me.exit();
Partitura p; p.cargar(me.dir() + "../partituras/red_guitarra.txt");
dac => WvOut2 w => blackhole; me.dir() + "prueba_guitarra_original.wav" => w.wavFilename;
fun void tocar(int i)
{
    (p.inicio[i] - desde)::second => now;
    g.tiempo(p.inicio[i]); g.notaOn(p.nota[i], p.fuerza[i]);
    p.duracion[i]::second => now;
    g.notaOff(p.nota[i]);
}
for (0 => int i; i < p.nota.size(); i++) if (p.inicio[i] >= desde && p.inicio[i] < hasta) spork ~ tocar(i);
(hasta - desde + 0.5)::second => now;
w.closeFile();
<<< "listo: pruebas/prueba_guitarra_original.wav", desde, hasta >>>;
