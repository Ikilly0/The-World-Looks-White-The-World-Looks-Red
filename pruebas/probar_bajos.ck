// Graba candidatos de bajo tocando partituras/red_bajo.txt (pedido de Álvaro, 2026-12-09: "más cuerpo, menos agudo,
// menos pinch"). Uso (desde la carpeta del proyecto; rutas relativas porque ChucK corta los argumentos en ":"):
//   chuck --silent pruebas/probar_bajos.ck:CARPETA:ATAQUE_MS:LPF_HZ:SUB:SALIDA[:CARPETA2:MEZCLA2[:DESDE:HASTA]]
//   CARPETA = carpeta de muestras (p. ej. muestras/bajo) o "medido" (aditivo con los armónicos del bajo original)
//   ATAQUE_MS = ataque de cada nota (más largo = menos "pinch"); LPF_HZ = filtro pasa-bajos (0 = sin filtro)
//   SUB = volumen de una senoidal en la fundamental (cuerpo); CARPETA2/MEZCLA2 = un segundo bajo mezclado
@import "../lib/muestreador.ck"

me.dir() + "../" => string raiz;
me.arg(0) => string carpeta; Std.atof(me.arg(1)) => float ataque; Std.atof(me.arg(2)) => float corte;
Std.atof(me.arg(3)) => float sub; me.arg(4) => string salida;
"" => string carpeta2; 0.0 => float mezcla2;
if (me.args() > 6) { me.arg(5) => carpeta2; Std.atof(me.arg(6)) => mezcla2; }
0.0 => float DESDE; 40.0 => float HASTA;
if (me.args() > 8) { Std.atof(me.arg(7)) => DESDE; Std.atof(me.arg(8)) => HASTA; }

Gain suma[2]; LPF filtro[2]; Gain fin[2];
for (0 => int c; c < 2; c++) { suma[c] => filtro[c] => fin[c] => dac.chan(c); (corte > 0 ? corte : 20000.0) => filtro[c].freq; 0.707 => filtro[c].Q; }
Pan2 entrada; entrada.left => suma[0]; entrada.right => suma[1];

// --- bajo de muestras
Muestreador m1; Muestreador m2; 0 => int hay1; 0 => int hay2;
if (carpeta != "medido")
{
    m1.cargar(raiz + carpeta + "/") => hay1;
    ataque / 1000.0 => m1.ataqueSeg; 0.12 => m1.releaseSeg; m1.eco(0.25, 0.1, 0.0); m1.cantidadSala(0.03);
    m1.conectar(suma[0]); m1.conectar(suma[1]);   // mono a los dos lados (conectar a un UGen mono suma L+R)
}
if (carpeta2 != "")
{
    m2.cargar(raiz + carpeta2 + "/") => hay2;
    ataque / 1000.0 => m2.ataqueSeg; 0.12 => m2.releaseSeg; m2.eco(0.25, 0.1, 0.0); m2.cantidadSala(0.03); m2.volumen(mezcla2);
    m2.conectar(suma[0]); m2.conectar(suma[1]);
}

// --- aditivo "medido": armónicos del bajo original (stem RipX, 0:00-0:40), en dB respecto al más fuerte
[-6.0, -13, -15, -19, -16, -26, -22, -33, -33, -36, -33, -38] @=> float ARM[];
class VozMedida
{
    SinOsc o[12]; ADSR env; Gain g;
    for (0 => int i; i < 12; i++) { o[i] => g; Math.dbtorms(100 + ARM[i]) => o[i].gain; }
    g => env; 0.18 => g.gain;
    fun void on(int nota, float vel, float atq)
    {
        Std.mtof(nota) => float f;
        for (0 => int i; i < 12; i++) { f * (i + 1) => o[i].freq; }
        env.set(atq::ms, 80::ms, 0.85, 150::ms); vel => env.gain; env.keyOn();
    }
}
VozMedida vm[6]; int notaVm[6]; for (0 => int i; i < 6; i++) { vm[i].env => entrada; -1 => notaVm[i]; }
0 => int sigVm;

// --- sub: senoidal en la fundamental
SinOsc so[6]; ADSR se[6]; int notaSo[6];
for (0 => int i; i < 6; i++) { so[i] => se[i] => entrada; 0 => so[i].gain; -1 => notaSo[i]; }
0 => int sigSo;

fun void tocar(float a, float d, int n, float v)
{
    a::second => now;
    if (hay1) m1.notaOn(n, v);
    if (hay2) m2.notaOn(n, v);
    -1 => int iv; -1 => int is;
    if (carpeta == "medido") { sigVm => iv; (sigVm + 1) % 6 => sigVm; n => notaVm[iv]; vm[iv].on(n, v, ataque); }
    if (sub > 0)
    {
        sigSo => is; (sigSo + 1) % 6 => sigSo; n => notaSo[is];
        Std.mtof(n) => so[is].freq; sub * 0.25 => so[is].gain; se[is].set((ataque + 10)::ms, 50::ms, 0.9, 150::ms); v => se[is].gain; se[is].keyOn();
    }
    d::second => now;
    if (hay1) m1.notaOff(n);
    if (hay2) m2.notaOff(n);
    if (iv >= 0 && notaVm[iv] == n) vm[iv].env.keyOff();
    if (is >= 0 && notaSo[is] == n) se[is].keyOff();
}

dac => WvOut2 w => blackhole; me.dir() + "../" + salida => w.wavFilename;
FileIO f; f.open(raiz + "partituras/red_bajo.txt", FileIO.READ);
while (f.more())
{
    f.readLine() => string l; if (l.length() < 3 || l.substring(0, 1) == "#") continue;
    StringTokenizer tk; tk.set(l);
    Std.atof(tk.next()) => float a; Std.atof(tk.next()) => float d; Std.atoi(tk.next()) => int n; Std.atoi(tk.next()) / 127.0 => float v;
    if (a + d < DESDE || a >= HASTA) continue;
    if (a < DESDE) { d - (DESDE - a) => d; DESDE => a; }
    spork ~ tocar(a - DESDE, d, n, v);
}
(HASTA - DESDE + 1)::second => now;
w.closeFile();
<<< "listo", salida >>>;
