// La guitarra de Red (5150, lib/guitarra_5150.ck) tocando su partitura entre dos segundos.
// Uso: chuck --silent pruebas/prueba_guitarra_5150.ck[:desde[:hasta]]  -> pruebas/prueba_guitarra_5150.wav
@import "../lib/guitarra_5150.ck"
@import "../lib/partitura.ck"
0.0 => float desde; 40.0 => float hasta;
if (me.args() > 0) Std.atof(me.arg(0)) => desde;
if (me.args() > 1) Std.atof(me.arg(1)) => hasta;
Guitarra5150 g; g.conectar(dac);
if (!g.cargar(me.dir() + "../muestras/guitarra_5150/")) me.exit();
Partitura p; p.cargar(me.dir() + "../partituras/red_guitarra.txt");
dac => WvOut2 w => blackhole; me.dir() + "prueba_guitarra_5150.wav" => w.wavFilename;
// como sonarGrupo de la app: eventos ordenados, los apagados antes que los encendidos del mismo instante
float t[0]; int nota[0]; int on[0]; float vel[0];
for (0 => int i; i < p.nota.size(); i++)
    if (p.inicio[i] >= desde && p.inicio[i] < hasta)
    {
        t << p.inicio[i]; nota << p.nota[i]; on << 1; vel << p.fuerza[i];
        t << p.inicio[i] + p.duracion[i]; nota << p.nota[i]; on << 0; vel << 0;
    }
for (1 => int x; x < t.size(); x++)
    for (x => int y; y > 0 && (t[y] < t[y-1] || (t[y] == t[y-1] && on[y] < on[y-1])); y--)
    { t[y] => float a; t[y-1] => t[y]; a => t[y-1]; nota[y] => int b; nota[y-1] => nota[y]; b => nota[y-1];
      on[y] => int c; on[y-1] => on[y]; c => on[y-1]; vel[y] => float d; vel[y-1] => vel[y]; d => vel[y-1]; }
now => time t0;
for (0 => int e; e < t.size(); e++)
{
    (t0 + (t[e] - desde)::second) - now => dur espera; if (espera > 0::samp) espera => now;
    if (on[e]) { g.tiempo(t[e]); g.notaOn(nota[e], vel[e]); } else g.notaOff(nota[e]);
}
1::second => now;
w.closeFile();
<<< "listo: pruebas/prueba_guitarra_5150.wav", desde, hasta >>>;
