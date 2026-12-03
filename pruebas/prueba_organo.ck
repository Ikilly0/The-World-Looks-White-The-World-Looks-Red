// Prueba sin ventana: toca unos acordes del órgano y los graba en pruebas/prueba_organo.wav
@import "../lib/organo.ck"

Organo org;
org.conectar(dac);
dac => WvOut2 w => blackhole;
me.dir() + "prueba_organo.wav" => w.wavFilename;

[[48, 60, 63, 67], [44, 56, 60, 63], [46, 58, 62, 65], [43, 55, 59, 62]] @=> int acordes[][];
for (0 => int i; i < acordes.size(); i++)
{
    for (0 => int j; j < acordes[i].size(); j++) org.notaOn(acordes[i][j], 0.8);
    1.2::second => now;
    for (0 => int j; j < acordes[i].size(); j++) org.notaOff(acordes[i][j]);
    0.15::second => now;
}
// melodía
[72, 74, 75, 77, 79, 77, 75, 74, 72] @=> int mel[];
for (0 => int i; i < mel.size(); i++) { org.notaOn(mel[i], 0.8); 0.25::second => now; org.notaOff(mel[i]); }
2::second => now;
w.closeFile();
<<< "ok" >>>;
