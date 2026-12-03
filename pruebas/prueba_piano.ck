// Toca el comienzo de la partitura del piano y lo graba en pruebas/prueba_piano.wav
// Uso: chuck --silent pruebas/prueba_piano.ck   (desde la carpeta del proyecto)
@import "../lib/piano.ck"
@import "../lib/partitura.ck"

86.0 => float HASTA;

WvOut2 w => blackhole;
me.dir() + "prueba_piano.wav" => w.wavFilename;
Piano piano;
piano.conectar(w);
<<< "muestras:", piano.cargar(me.dir() + "../muestras/piano/") >>>;

Partitura p;
p.cargar(me.dir() + "../partituras/red_piano.txt");
<<< "notas:", p.nota.size() >>>;

fun void tocar(int i)
{
    (p.inicio[i])::second => now;
    piano.notaOn(p.nota[i], p.fuerza[i]);
    (p.duracion[i])::second => now;
    piano.notaOff(p.nota[i]);
}

now => time t0;
for (0 => int i; i < p.nota.size(); i++) if (p.inicio[i] < HASTA) spork ~ tocar(i);
(HASTA + 1.5)::second => now;
w.closeFile();
<<< "listo:", me.dir() + "prueba_piano.wav" >>>;
