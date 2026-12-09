// Graba el Sol agudo (OrganoSintetico, G5 de FL = MIDI 67) sostenido 165 s, para usarlo como muestra en FL
// (Álvaro escribe ahí el volumen y el pitch). Nivel: el de la app (~ -38 dB RMS), parecido al Sol de la grabación con el volumen del canal de FL por defecto.
// Uso: chuck --silent pruebas/grabar_sol_largo.ck  -> referencia/fl_white_sol/Sol agudo G5 (ChucK, nivel real).wav
@import "../lib/organo_sintetico.ck"
OrganoSintetico o; o.conectar(dac); o.volumen(1.0); o.ataque(20::ms);
dac => WvOut2 w => blackhole; me.dir() + "../referencia/fl_white_sol/Sol agudo G5 (ChucK, nivel real).wav" => w.wavFilename;
o.notaOn(67, 1.0);
165::second => now;
o.notaOff(67); o.salidaLenta(50::ms);
100::ms => now;
w.closeFile();
<<< "listo" >>>;
