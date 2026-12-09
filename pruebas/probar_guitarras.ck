// Graba un tramo de la guitarra de Red con muestras de una guitarra real (carpeta con indice.txt, como lib/muestreador.ck).
// Para elegir el sonido de la guitarra (2026-12-08). El segundo 0 del wav = DESDE de la partitura.
// Uso (rutas relativas a la carpeta del proyecto; ChucK corta los argumentos en ":"):
//   chuck --silent pruebas/probar_guitarras.ck:CARPETA:PARTITURA:SALIDA.wav:DESDE[:CARPETA2:PARTITURA2]
// Con CARPETA2/PARTITURA2 suena una segunda guitarra a la vez (p. ej. power chords largos + golpes apagados).
@import "../lib/muestreador.ck"
@import "../lib/partitura.ck"
me.dir() + "../" => string raiz;
me.arg(0) => string carpeta; me.arg(1) => string partitura; me.arg(2) => string salida;
Std.atof(me.arg(3)) => float desde;

dac => WvOut2 w => blackhole; raiz + salida => w.wavFilename;
Muestreador g[2]; Partitura p[2];
fun void preparar(int k, string c, string part)
{
    g[k].conectar(dac); g[k].cargar(raiz + c + "/");
    0.003 => g[k].ataqueSeg; 0.07 => g[k].releaseSeg; 0.0 => g[k].pisoFuerza; 1.6 => g[k].factorFuerza;
    g[k].eco(0.25, 0.1, 0.0); g[k].cantidadSala(0.05);
    p[k].cargar(raiz + part);
}
fun void tocar(int k, int i)
{
    (p[k].inicio[i] - desde)::second => now;
    g[k].notaOn(p[k].nota[i], p[k].fuerza[i]);
    p[k].duracion[i]::second => now;
    g[k].notaOff(p[k].nota[i]);
}
preparar(0, carpeta, partitura);
1 => int n; if (me.args() > 5) { preparar(1, me.arg(4), me.arg(5)); 2 => n; }
0.0 => float fin;
for (0 => int k; k < n; k++)
    for (0 => int i; i < p[k].nota.size(); i++)
    {
        spork ~ tocar(k, i);
        Math.max(fin, p[k].inicio[i] + p[k].duracion[i] - desde) => fin;
    }
(fin + 1.5)::second => now;
w.closeFile();
<<< "listo:", salida >>>;
