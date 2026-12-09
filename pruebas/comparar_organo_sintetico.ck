// Toca el Sol agudo de White (G5 de FL = MIDI 67) con OrganoSintetico, 20 s,
// para compararlo con lo separado de la grabación (74-96 s de "White grabacion.wav").
// Uso (desde la carpeta del proyecto): chuck --silent pruebas/comparar_organo_sintetico.ck
//   -> referencia/ck_organo_sintetico.wav
@import "../lib/organo_sintetico.ck"

OrganoSintetico o; o.conectar(dac);
dac => WvOut2 w => blackhole; me.dir() + "../referencia/ck_organo_sintetico.wav" => w.wavFilename;

o.notaOn(67, 1.0); o.volumen(16.0);   // más fuerte que en la app, para comparar el timbre
20::second => now;
o.notaOff(67);
3::second => now;
w.closeFile();
<<< "listo: referencia/ck_organo_sintetico.wav" >>>;
