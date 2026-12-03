// Toca el comienzo de la partitura de un instrumento y lo graba en pruebas/prueba_NOMBRE.wav
// Uso (desde la carpeta del proyecto): chuck --silent pruebas/prueba_instrumento.ck:cello
//   NOMBRE = cello | guitarra | bateria      (segundo argumento opcional: segundos, por defecto 30)
@import "../lib/muestreador.ck"
@import "../lib/guitarra.ck"
@import "../lib/bateria.ck"
@import "../lib/partitura.ck"

"cello" => string nombre;
if (me.args() > 0) me.arg(0) => nombre;
30.0 => float HASTA;
if (me.args() > 1) Std.atof(me.arg(1)) => HASTA;

WvOut2 w => blackhole;
me.dir() + "prueba_" + nombre + ".wav" => w.wavFilename;
Instrumento @ inst;
Muestreador cello; Guitarra guitarra; Bateria bateria;
if (nombre == "cello") { cello.cargar(me.dir() + "../muestras/cello/"); cello @=> inst; }
else if (nombre == "guitarra") guitarra @=> inst;
else bateria @=> inst;
inst.conectar(w);

Partitura p; p.cargar(me.dir() + "../partituras/red_" + nombre + ".txt");
<<< nombre, "notas:", p.nota.size() >>>;
// salta hasta donde empieza a tocar
p.inicio[0] => float t0;
fun void tocar(int i)
{
    (p.inicio[i] - t0)::second => now;
    inst.notaOn(p.nota[i], p.fuerza[i]);
    (p.duracion[i])::second => now;
    inst.notaOff(p.nota[i]);
}
for (0 => int i; i < p.nota.size(); i++) if (p.inicio[i] - t0 < HASTA) spork ~ tocar(i);
(HASTA + 1.5)::second => now;
w.closeFile();
<<< "listo:", me.dir() + "prueba_" + nombre + ".wav" >>>;
