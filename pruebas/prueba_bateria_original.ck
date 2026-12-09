// Batería original de Red por compases (lib/bateria_original.ck), en un modo, como la toca el modo juego.
// Uso: chuck --silent pruebas/prueba_bateria_original.ck[:modo[:desde[:hasta]]]  -> pruebas/prueba_bateria_<modo>.wav
//   modo 0 = batería + platillos, 1 = solo batería, 2 = solo platillos
@import "../lib/bateria_original.ck"
@import "../lib/partitura.ck"
0 => int modo; 20.0 => float desde; 45.0 => float hasta;
if (me.args() > 0) Std.atoi(me.arg(0)) => modo;
if (me.args() > 1) Std.atof(me.arg(1)) => desde;
if (me.args() > 2) Std.atof(me.arg(2)) => hasta;
BateriaOriginal b; b.conectar(dac);
if (!b.cargar(me.dir() + "../muestras/bateria_original/bateria_red.wav")) me.exit();
b.ponerModo(modo);
Partitura p; p.cargar(me.dir() + "../partituras/red_bateria_tramos.txt");
dac => WvOut2 w => blackhole; me.dir() + "prueba_bateria_" + modo + ".wav" => w.wavFilename;
// eventos ordenados: los apagados antes que los encendidos del mismo instante (como sonarGrupo)
float t[0]; int nota[0]; int on[0];
for (0 => int i; i < p.nota.size(); i++)
    if (p.inicio[i] >= desde && p.inicio[i] < hasta)
    { t << p.inicio[i]; nota << p.nota[i]; on << 1; t << p.inicio[i] + p.duracion[i]; nota << p.nota[i]; on << 0; }
for (1 => int x; x < t.size(); x++)
    for (x => int y; y > 0 && (t[y] < t[y-1] || (t[y] == t[y-1] && on[y] < on[y-1])); y--)
    { t[y] => float a; t[y-1] => t[y]; a => t[y-1]; nota[y] => int c; nota[y-1] => nota[y]; c => nota[y-1]; on[y] => int d; on[y-1] => on[y]; d => on[y-1]; }
now => time t0;
for (0 => int e; e < t.size(); e++)
{
    (t0 + (t[e] - desde)::second) - now => dur espera; if (espera > 0::samp) espera => now;
    if (on[e]) { b.tiempo(t[e]); b.notaOn(nota[e], 0.8); } else b.notaOff(nota[e]);
}
0.5::second => now;
w.closeFile();
<<< "listo modo", modo >>>;
