// Carga todas las muestras de la app con las mismas clases que usa app.ck, desde donde esté la carpeta
// (sirve para probar rutas largas, p. ej. en un Mac de GitHub o una carpeta de Descargas muy adentro).
// No graba nada (WvOut falla con rutas de más de ~128 caracteres; la app no lo usa).
// Uso: chuck --silent pruebas/prueba_rutas_largas.ck
@import "../lib/piano.ck"
@import "../lib/muestreador.ck"
@import "../lib/guitarra_5150.ck"
@import "../lib/bateria_original.ck"
@import "../lib/bajo.ck"
@import "../lib/violin_red.ck"
@import "../lib/violin_tremolo.ck"
@import "../lib/zumbido.ck"
me.dir() + "../muestras/" => string m;
<<< "carpeta de muestras:", m, "(largo", m.length(), ")" >>>;
0 => int fallas;
fun void ver(string que, int n) { <<< que, n > 0 ? "OK" : "FALLA", n >>>; if (n <= 0) fallas++; }
Piano piano; ver("piano", piano.cargar(m + "piano/"));
Muestreador cello; ver("cello", cello.cargar(m + "cello/"));
Muestreador caja; ver("caja musical", caja.cargar(m + "musicbox/"));
Guitarra5150 g; ver("guitarra 5150", g.cargar(m + "guitarra_5150/"));
BateriaOriginal b; ver("batería original", b.cargar(m + "bateria_original/bateria_red.wav"));
Bajo bajo; ver("bajo", bajo.cargar(m + "bajo_finger/"));
ViolinRed v; ver("violín de Red", v.cargar(m));
ViolinTremolo vw; vw.cargar(m); <<< "violín de White: cargado" >>>;
// que suene algo de cada uno (sin grabar): se mide el nivel en el dac
dac => Gain medir => blackhole;
piano.conectar(dac); g.conectar(dac); bajo.conectar(dac); v.conectar(dac);
piano.notaOn(60, 0.8); g.notaOn(40, 0.8); bajo.notaOn(36, 0.8); v.notaOn(67, 0.8);
0.0 => float pico;
repeat (44100) { Math.max(pico, Std.fabs(dac.last())) => pico; 1::samp => now; }
<<< "sonido en el dac, pico:", pico, pico > 0.01 ? "OK" : "FALLA" >>>;
if (pico <= 0.01) fallas++;
<<< "FIN rutas largas, fallas:", fallas >>>;
