// Toca con SynthVibrato las notas del comienzo de Red (0:00-0:14, medidas en el stem "vocals" de RipX)
// para compararlo con el original.
// Uso (desde la carpeta del proyecto): chuck --silent pruebas/comparar_synth_vibrato.ck
//   -> referencia/ck_synth_vibrato.wav
@import "../lib/synth_vibrato.ck"

SynthVibrato s; s.conectar(dac);
dac => WvOut2 w => blackhole; me.dir() + "../referencia/ck_synth_vibrato.wav" => w.wavFilename;

// inicio (s), fin (s), nota MIDI (FL nombra una octava más: 60 = C5 de FL)
[[0.10, 2.24, 60.0], [2.25, 4.93, 59.0], [5.20, 7.58, 62.0], [7.60, 12.88, 60.0], [12.98, 14.05, 59.0]] @=> float NOTAS[][];

now => time t0;
for (0 => int i; i < NOTAS.size(); i++)
{
    (t0 + NOTAS[i][0]::second) - now => dur e; if (e > 0::samp) e => now;
    NOTAS[i][2] $ int => int n;
    s.notaOn(n, 0.85);
    // se suelta la anterior justo después (legato), o al final si hay silencio después
    if (i > 0 && NOTAS[i][0] - NOTAS[i-1][1] < 0.05) s.notaOff(NOTAS[i-1][2] $ int);
    if (i == NOTAS.size() - 1 || NOTAS[i+1][0] - NOTAS[i][1] >= 0.05)
    {
        (t0 + NOTAS[i][1]::second) - now => dur e2; if (e2 > 0::samp) e2 => now;
        s.notaOff(n);
    }
}
1::second => now;
w.closeFile();
<<< "listo: referencia/ck_synth_vibrato.wav" >>>;
