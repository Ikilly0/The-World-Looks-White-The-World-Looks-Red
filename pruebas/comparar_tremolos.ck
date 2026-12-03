// Compara trémolos de cuerdas grabados de verdad (licencia CC0) para el violín de White.
// Toca el mismo acorde (La bemol: G#5 C6 D#6 en nombres de FL) con cada uno, 6 s, creciendo y apagándose.
// Uso (desde la carpeta del proyecto): chuck --silent pruebas/comparar_tremolos.ck
//   -> pruebas/tremolo_A_violines.wav, tremolo_B_violines_y_violas.wav
//      y pruebas/tremolo_todos.wav (A y B seguidos)
@import "../lib/muestreador.ck"

[68, 72, 75] @=> int ACORDE[];
6.0 => float LARGO;

WvOut2 todos => blackhole; me.dir() + "tremolo_todos.wav" => todos.wavFilename;

fun Muestreador nuevo(string carpeta)
{
    Muestreador m;
    m.cargar(me.dir() + "../muestras/" + carpeta + "/");
    0.08 => m.ataqueSeg; 0.25 => m.releaseSeg;
    m.eco(0.25, 0.16, 0.0); m.cantidadSala(0.10);
    return m;
}

fun void tocar(Muestreador capas[], string archivo)
{
    WvOut2 w => blackhole; me.dir() + archivo => w.wavFilename;
    for (0 => int c; c < capas.size(); c++) { capas[c].conectar(w); capas[c].conectar(todos); }
    for (0 => int c; c < capas.size(); c++)
        for (0 => int j; j < ACORDE.size(); j++) capas[c].notaOn(ACORDE[j], 0.8);
    // crece y se apaga (como el volumen que dibuja Álvaro)
    now => time t0;
    while (now - t0 < LARGO::second)
    {
        ((now - t0) / second) / LARGO => float x;
        Math.sin(Math.PI * x) => float v;
        for (0 => int c; c < capas.size(); c++) capas[c].volumen((0.25 + 0.75 * v) / Math.sqrt(capas.size()));
        10::ms => now;
    }
    for (0 => int c; c < capas.size(); c++) capas[c].todoOff();
    1::second => now;
    w.closeFile();
    for (0 => int c; c < capas.size(); c++) { capas[c].limIzq =< todos.chan(0); capas[c].limDer =< todos.chan(1); }
}

[nuevo("violines_trem")] @=> Muestreador a[];
tocar(a, "tremolo_A_violines.wav");
[nuevo("violines_trem"), nuevo("violas_trem")] @=> Muestreador b[];
tocar(b, "tremolo_B_violines_y_violas.wav");
// (la opción C, "Tremolo Strings" de DSoundFont, se descartó: Álvaro eligió la B el 2026-12-01)
todos.closeFile();
<<< "listo: pruebas/tremolo_A_violines.wav, tremolo_B_violines_y_violas.wav, tremolo_todos.wav" >>>;
