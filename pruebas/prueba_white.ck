// Graba la caja musical de White (partituras/white_musicbox.txt) encima de la grabación de Álvaro.
// Uso (desde la carpeta del proyecto): chuck --silent pruebas/prueba_white.ck
//   -> pruebas/prueba_white.wav (caja + fondo) y pruebas/prueba_white_sola.wav (solo la caja)
//   argumento opcional: segundos (por defecto 70)
@import "../lib/muestreador.ck"
@import "../lib/partitura.ck"

70.0 => float HASTA;
if (me.args() > 0) Std.atof(me.arg(0)) => HASTA;

WvOut2 mezcla => blackhole; me.dir() + "prueba_white.wav" => mezcla.wavFilename;
WvOut2 sola => blackhole;   me.dir() + "prueba_white_sola.wav" => sola.wavFilename;
Gain bus[2]; bus[0] => mezcla.chan(0); bus[1] => mezcla.chan(1);

Muestreador caja;
caja.cargar(me.dir() + "../muestras/musicbox/");
0.003 => caja.ataqueSeg; 0.7 => caja.releaseSeg; 0.0 => caja.pisoFuerza; caja.eco(0.25, 0.16, 0.0); caja.cantidadSala(0.10);
caja.conectar(sola);
caja.limIzq => bus[0]; caja.limDer => bus[1];

SndBuf2 fondo; 0.5 => fondo.gain;
me.dir() + "../referencia/fondo_white.wav" => fondo.read;
fondo.chan(0) => bus[0]; fondo.chan(1) => bus[1];

Partitura p; p.cargar(me.dir() + "../partituras/white_musicbox.txt");
<<< "caja musical:", p.nota.size(), "notas; primera en", p.inicio[0], "s" >>>;
fun void tocar(int i)
{
    p.inicio[i]::second => now;
    caja.notaOn(p.nota[i], p.fuerza[i]);
    p.duracion[i]::second => now;
    caja.notaOff(p.nota[i]);
}
for (0 => int i; i < p.nota.size(); i++) if (p.inicio[i] < HASTA) spork ~ tocar(i);
HASTA::second => now;
mezcla.closeFile(); sola.closeFile();
<<< "listo: pruebas/prueba_white.wav y pruebas/prueba_white_sola.wav" >>>;
