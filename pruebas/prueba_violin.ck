// Prueba sin ventana: toca un trozo de la partitura del violín y lo graba en pruebas/prueba_violin.wav
@import "../lib/partitura.ck"
@import "../lib/violin.ck"
Violin v; v.conectar(dac);
dac => WvOut2 w => blackhole; me.dir() + "prueba_violin.wav" => w.wavFilename;
Partitura p; p.cargar(me.dir() + "../partituras/red_violin.txt");
42.0 => float desde; 62.0 => float hasta;
fun void tocar(float a, float d, int n, float vel) { (a - desde)::second => now; v.notaOn(n, vel); d::second => now; v.notaOff(n); }
for (0 => int i; i < p.nota.size(); i++)
    if (p.inicio[i] >= desde && p.inicio[i] < hasta) spork ~ tocar(p.inicio[i], p.duracion[i], p.nota[i], p.fuerza[i]);
(hasta - desde + 2)::second => now;
w.closeFile();
<<< "ok" >>>;
