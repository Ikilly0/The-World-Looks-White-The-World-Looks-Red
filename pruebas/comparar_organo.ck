// Toca pruebas/muestra_organo.txt (las mismas notas exportadas de FL) y lo graba
// en referencia/ck_organo.wav para compararlo con la referencia.
@import "../lib/organo.ck"

Organo org;
org.conectar(dac);
dac => WvOut2 w => blackhole;
me.dir() + "../referencia/ck_organo.wav" => w.wavFilename;

FileIO f;
f.open(me.dir() + "muestra_organo.txt", FileIO.READ);
float ini[0]; float largo[0]; int nota[0]; float vel[0];
while (f.more())
{
    f.readLine() => string l;
    if (l.length() < 3) continue;
    StringTokenizer tk; tk.set(l);
    ini << Std.atof(tk.next()); largo << Std.atof(tk.next()); nota << Std.atoi(tk.next()); vel << Std.atoi(tk.next()) / 127.0;
}

fun void tocar(float a, float d, int n, float v)
{
    a::second => now;
    org.notaOn(n, v);
    d::second => now;
    org.notaOff(n);
}
0.0 => float fin;
for (0 => int i; i < ini.size(); i++) { spork ~ tocar(ini[i], largo[i], nota[i], vel[i]); Math.max(fin, ini[i] + largo[i]) => fin; }
(fin + 4)::second => now;
w.closeFile();
<<< "ok", ini.size(), "notas" >>>;
