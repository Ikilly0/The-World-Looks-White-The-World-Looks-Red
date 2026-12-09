// Toca las notas del synth con vibrato del comienzo de Red (0:00-0:14) con un set de muestras
// (carpeta hecha con armar_muestras.py o armar_muestras_sf2.py), para elegir un sonido de referencia.
// Uso: chuck --silent pruebas/probar_vientos.ck:CARPETA:SALIDA.wav:CENTS[:CARPETA2[:TRANSPONER[:CHORUS]]]
//   CENTS = ancho del vibrato que se agrega (5,5 Hz, ±CENTS); 0 = tal cual (muestras que ya traen vibrato).
//   CARPETA2 (opcional, "-" = ninguna) = un segundo instrumento que suena junto (capas).
//   TRANSPONER (opcional) = semitonos para las muestras (p. ej. 12 = una octava arriba).
//   CHORUS (opcional, 1) = dos copias apenas desafinadas a los lados (más "sintético" y ancho).
//   Rutas relativas: ChucK corta los argumentos en ":".
@import "../lib/muestreador.ck"

me.arg(0) => string carpeta; me.arg(1) => string salida;
Std.atof(me.arg(2)) => float cents;
"-" => string carpeta2; if (me.args() > 3) me.arg(3) => carpeta2;
0 => int transp; if (me.args() > 4) Std.atoi(me.arg(4)) => transp;
0 => int chorus; if (me.args() > 5) Std.atoi(me.arg(5)) => chorus;

Muestreador capas[0];
fun void agregar(string c)
{
    Muestreador m;
    if (!m.cargar(c + "/")) { <<< "no pude cargar", c >>>; me.exit(); }
    m.conectar(dac);
    1 => m.bucle; 0.08 => m.ataqueSeg; 0.30 => m.releaseSeg; m.cantidadSala(0.15);
    1.0 => float v;
    if (chorus) 0.7 *=> v;
    if (carpeta2 != "-") 0.6 *=> v;   // dos instrumentos juntos: que no sature
    m.volumen(v);
    capas << m;
}
fun void cargarTodo() { agregar(carpeta); if (carpeta2 != "-") agregar(carpeta2); }
cargarTodo(); if (chorus) cargarTodo();
dac => WvOut2 w => blackhole; salida => w.wavFilename;

// vibrato (y desafinación del chorus: la mitad de las capas -8 cents, la otra +8)
fun void vibrato()
{
    0.0 => float f;
    while (true)
    {
        f + 2 * Math.PI * 5.5 * 0.005 => f;
        for (0 => int i; i < capas.size(); i++)
        {
            0.0 => float d;
            if (chorus) (i < capas.size() / 2 ? -0.08 : 0.08) => d;
            capas[i].bend(cents / 100.0 * Math.sin(f + (chorus && i >= capas.size() / 2 ? 0.7 : 0.0)) + d);
        }
        5::ms => now;
    }
}
spork ~ vibrato();
fun void on(int n) { for (0 => int i; i < capas.size(); i++) capas[i].notaOn(n + transp, 0.85); }
fun void off(int n) { for (0 => int i; i < capas.size(); i++) capas[i].notaOff(n + transp); }

[[0.10, 2.24, 60.0], [2.25, 4.93, 59.0], [5.20, 7.58, 62.0], [7.60, 12.88, 60.0], [12.98, 14.05, 59.0]] @=> float NOTAS[][];
now => time t0;
for (0 => int i; i < NOTAS.size(); i++)
{
    (t0 + NOTAS[i][0]::second) - now => dur e; if (e > 0::samp) e => now;
    on(NOTAS[i][2] $ int);
    if (i > 0 && NOTAS[i][0] - NOTAS[i-1][1] < 0.05) off(NOTAS[i-1][2] $ int);
    if (i == NOTAS.size() - 1 || NOTAS[i+1][0] - NOTAS[i][1] >= 0.05)
    {
        (t0 + NOTAS[i][1]::second) - now => dur e2; if (e2 > 0::samp) e2 => now;
        off(NOTAS[i][2] $ int);
    }
}
1.2::second => now;
w.closeFile();
