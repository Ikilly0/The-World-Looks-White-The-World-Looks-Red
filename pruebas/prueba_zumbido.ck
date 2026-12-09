// Prueba del zumbido (Menacing Hum): sube la intensidad, pasa a la parte que se repite (a los 8 s),
// cambia de nota y vuelve, se apaga y vuelve a partir.
// Uso: chuck --silent pruebas/prueba_zumbido.ck  -> pruebas/prueba_zumbido.wav
@import "../lib/zumbido.ck"
Zumbido z; z.conectar(dac); z.cargar(me.dir() + "../muestras/zumbido/");
spork ~ z.motor();
dac => WvOut2 w => blackhole; me.dir() + "prueba_zumbido.wav" => w.wavFilename;
for (0 => int i; i <= 100; i++) { z.intensidad(i / 100.0); 20::ms => now; }   // sube en 2 s
14::second => now;                       // pasa al bucle a los 8 s y se repite
z.cambiarNota(31); 3::second => now;     // Sol1
z.cambiarNota(24); 3::second => now;     // Do1
z.intensidad(0); 1::second => now;       // silencio
z.intensidad(1); 4::second => now;       // vuelve a partir desde el segundo 9 del archivo
z.intensidad(0); 1::second => now;
w.closeFile();
<<< "listo: pruebas/prueba_zumbido.wav" >>>;
