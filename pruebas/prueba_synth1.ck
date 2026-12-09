// Synth 1 (OrganoSintetico) tocado como en el plano: G#5, intensidad que sube, bend hasta -1 (G5);
// después la tecla 2: A#5 con bend hasta -3 (G5).
// Uso: chuck --silent pruebas/prueba_synth1.ck  -> pruebas/prueba_synth1.wav
@import "../lib/organo_sintetico.ck"
OrganoSintetico o; o.conectar(dac); o.volumen(16.0);
dac => WvOut2 w => blackhole; me.dir() + "prueba_synth1.wav" => w.wavFilename;
o.intensidad(0.0);
o.notaOn(68, 1.0);
for (0 => int i; i < 200; i++) { o.intensidad(i / 200.0); 10::ms => now; }   // 2 s: sube la intensidad
2::second => now;                                                            // G#5 parejo
for (0 => int i; i <= 200; i++) { o.bend(-i / 200.0); 10::ms => now; }      // 2 s: baja a G5
2::second => now;
o.notaOff(68); 1::second => now;
// tecla 2: A#5 que baja en glissando hasta G5 (-3 semitonos)
o.bend(0.0); o.notaOn(70, 1.0);
2::second => now;                                                            // A#5 parejo
for (0 => int i; i <= 300; i++) { o.bend(-3.0 * i / 300.0); 10::ms => now; } // 3 s: baja a G5
2::second => now;
o.notaOff(70); 1::second => now;
w.closeFile();
<<< "listo: pruebas/prueba_synth1.wav" >>>;
