// Cuántas presiones tiene cada instrumento en modo juego y qué tan seguidas van (para que sea fácil de tocar).
// Uso: chuck --silent pruebas/prueba_dificultad.ck[:LEGATO]   (LEGATO 1 = prueba Juego.unirLegato en todos)
@import "../lib/partitura.ck"
@import "../lib/juego.ck"
0 => int LEG; if (me.args() > 0) Std.atoi(me.arg(0)) => LEG;
["white_musicbox", "red_organo", "red_violin", "red_piano", "red_cello", "red_guitarra", "red_bateria_tramos", "red_bajo", "red_synth_vibrato"] @=> string P[];
for (0 => int i; i < P.size(); i++)
{
    Partitura p; p.cargar(me.dir() + "../partituras/" + P[i] + ".txt") => int n;
    Juego j; LEG => j.unirLegato; j.armar(p, 1);
    0 => int combos; 99.0 => float minHueco; 0 => int seguidas;
    for (0 => int k; k < j.grupos(); k++)
    {
        if (j.gAncho[k] == 2) combos++;
        if (k > 0) { j.gIni[k] - j.gIni[k - 1] => float h; Math.min(minHueco, h) => minHueco; if (h < 0.5) seguidas++; }
    }
    (p.largo / 60.0) => float min;
    <<< P[i], ":", n, "notas ->", j.grupos(), "presiones,", combos, "combos | por minuto", (j.grupos() / min), "| hueco mínimo", minHueco >>>;
}
