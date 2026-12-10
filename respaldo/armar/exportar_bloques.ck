// =====================================================================
//  RESPALDO (versiones 2 y 3): exporta los bloques del modo juego de cada instrumento, iguales a los de la app
//  (lib/juego.ck, 1 fila de teclas, mismas notas pegadas = LEGATO_INST de app.ck).
//  Uso: chuck --silent respaldo/armar/exportar_bloques.ck  ->  respaldo/bloques/NOMBRE.txt
//  Formato: "# carriles" + una línea con las teclas; después una línea por bloque: inicio fin carril ancho nota
//  (nota MIDI que lo representa: la usa el aviso "Prepárate" para decir qué suena)
// =====================================================================
@import "../../lib/partitura.ck"
@import "../../lib/juego.ck"
me.dir() + "../../" => string raiz;
["caja", "organo", "violin", "piano", "cello", "guitarra", "bateria", "synth", "bajo"] @=> string NOMBRE[];
["white_musicbox.txt", "red_organo.txt", "red_violin.txt", "red_piano.txt", "red_cello.txt", "red_guitarra.txt", "red_bateria_tramos.txt", "red_synth_vibrato.txt", "red_bajo.txt"] @=> string PART[];
[0, 0, 1, 0, 1, 1, 0, 0, 1] @=> int LEGATO[];    // igual que LEGATO_INST en app.ck
for (0 => int k; k < NOMBRE.size(); k++)
{
    Partitura p; p.cargar(raiz + "partituras/" + PART[k]);
    Juego j; LEGATO[k] => j.unirLegato; j.armar(p, 1);
    FileIO f; f.open(raiz + "respaldo/bloques/" + NOMBRE[k] + ".txt", FileIO.WRITE);
    f <= "# " <= NOMBRE[k] <= ": " <= j.grupos() <= " bloques, " <= j.nCarriles <= " carriles\n";
    for (0 => int c; c < j.nCarriles; c++) f <= j.etiqueta[c] <= (c < j.nCarriles - 1 ? " " : "\n");
    for (0 => int g; g < j.grupos(); g++) f <= j.gIni[g] <= " " <= j.gFin[g] <= " " <= j.gCarril[g] <= " " <= j.gAncho[g] <= " " <= j.gNota[g] <= "\n";
    f.close();
    <<< NOMBRE[k], j.grupos(), "bloques", j.nCarriles, "carriles" >>>;
}
