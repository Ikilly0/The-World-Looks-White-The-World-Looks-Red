// Muestra cómo queda la versión simplificada del órgano (sin ventana)
@import "../lib/partitura.ck"
@import "../lib/juego.ck"
Partitura p; p.cargar(me.dir() + "../partituras/red_organo.txt") => int n;
for (1 => int filas; filas <= 2; filas++)
{
    Juego j; j.armar(p, filas);
    0 => int combos; for (0 => int k; k < j.grupos(); k++) if (j.gAncho[k] == 2) combos++;
    <<< "filas", filas, ":", n, "notas ->", j.grupos(), "presiones,", combos, "combos,", j.nCarriles, "carriles" >>>;
    "" => string s; for (0 => int c; c < j.nCarriles; c++) s + j.etiqueta[c] + "=" + j.notaCarril[c] + " " => s;
    <<< s >>>;
}
Juego j; j.armar(p, 1);
for (0 => int k; k < 12; k++)
    <<< j.gIni[k], "->", j.gUltimo[k], "notas", j.gUltima[k] - j.gPrimera[k] + 1, "tecla", j.teclas(k) >>>;
