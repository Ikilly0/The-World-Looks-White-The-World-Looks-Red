// Muestra cómo queda la caja musical de White en el modo juego (sin ventana).
// Uso: chuck --silent pruebas/prueba_juego_caja.ck
@import "../lib/partitura.ck"
@import "../lib/juego.ck"
Partitura p; p.cargar(me.dir() + "../partituras/white_musicbox.txt") => int n;
for (1 => int filas; filas <= 2; filas++)
{
    Juego j; j.armar(p, filas);
    0 => int combos; for (0 => int k; k < j.grupos(); k++) if (j.gAncho[k] == 2) combos++;
    <<< "filas", filas, ":", n, "notas ->", j.grupos(), "presiones,", combos, "combos,", j.nCarriles, "carriles" >>>;
}
Juego j; j.armar(p, 1);
0 => int rapidas;
for (0 => int k; k < j.grupos(); k++)
    if (j.gIni[k] > 90) { rapidas++; if (rapidas <= 5 || rapidas > 14) <<< j.gIni[k], "->", j.gUltimo[k], "notas", j.gUltima[k] - j.gPrimera[k] + 1, "tecla", j.teclas(k) >>>; }
<<< "presiones en los compases 25-32:", rapidas >>>;
