// Graba la partitura del violín de Red (partituras/red_violin.txt) con un juego de muestras, para elegir/medir su sonido.
// Uso: chuck --silent pruebas/probar_violin_red.ck:CARPETA:SALIDA:DESDE:HASTA[:ATAQUE_MS[:RELEASE_MS]]   (rutas relativas)
@import "../lib/muestreador.ck"
me.dir() + "../" => string raiz;
me.arg(0) => string carpeta; me.arg(1) => string salida; Std.atof(me.arg(2)) => float DESDE; Std.atof(me.arg(3)) => float HASTA;
30.0 => float atq; 300.0 => float rel;
if (me.args() > 4) Std.atof(me.arg(4)) => atq;
if (me.args() > 5) Std.atof(me.arg(5)) => rel;
Muestreador v; v.conectar(dac); v.cargar(raiz + carpeta + "/");
atq / 1000.0 => v.ataqueSeg; rel / 1000.0 => v.releaseSeg; v.eco(0.25, 0.16, 0.15); v.cantidadSala(0.12);
dac => WvOut2 w => blackhole; raiz + salida => w.wavFilename;
fun void tocar(float a, float d, int n, float vel) { a::second => now; v.notaOn(n, vel); d::second => now; v.notaOff(n); }
FileIO f; f.open(raiz + "partituras/red_violin.txt", FileIO.READ);
while (f.more())
{
    f.readLine() => string l; if (l.length() < 3 || l.substring(0, 1) == "#") continue;
    StringTokenizer tk; tk.set(l);
    Std.atof(tk.next()) => float a; Std.atof(tk.next()) => float d; Std.atoi(tk.next()) => int n; Std.atoi(tk.next()) / 127.0 => float vel;
    if (a < DESDE || a >= HASTA) continue;
    spork ~ tocar(a - DESDE, d, n, vel);
}
(HASTA - DESDE + 1.5)::second => now; w.closeFile(); <<< "listo", salida >>>;
