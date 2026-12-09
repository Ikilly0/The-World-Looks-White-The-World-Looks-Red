// =====================================================================
//  JUEGO: versión simplificada de una partitura para tocar con pocas teclas.
//  Lo que SUENA es la partitura completa del MIDI; lo que TOCA la persona es
//  mucho más simple:
//   - un acorde (notas que parten juntas) = 1 tecla;
//   - un pasaje rápido (arpegio) = 1 tecla por frase: al apretarla, la app
//     toca la frase entera a tiempo;
//   - las frases largas se tocan con 2 teclas vecinas juntas (combo).
//  Las teclas son la fila de los números (` 1 2 ... 0 - =) y, si hacen falta
//  más, también Q W E ... P [ ]. Los carriles van de grave (izquierda) a
//  agudo (derecha) siguiendo la posición real de las teclas, en zigzag:
//  ` 1 Q 2 W 3 E ...  (nunca hay un salto de la P al 1).
// =====================================================================
public class Juego
{
    // ------------------------- AJUSTES -------------------------------
    0.05 => float ACORDE;       // notas que parten a menos de esto son un mismo acorde (s)
    0.35 => float HUECO;        // si entre dos notas hay menos que esto, siguen en la misma frase (s)
    5.333 => float MAX_FRASE;   // largo máximo de una frase (2 compases a 90 BPM)
    1.5 => float COMBO;         // frases más largas que esto se tocan con 2 teclas
    0 => int unirLegato;        // 1 = las notas que se tocan pegadas (una empieza cuando termina la anterior) también siguen
                                // en la misma frase: los pasajes largos y sostenidos quedan en pocas teclas (combos)
    // ------------------------------------------------------------------

    // códigos de tecla GLFW: van por POSICIÓN física (sirven con teclado en
    // español o inglés); la etiqueta es la del teclado en inglés
    [96, 49, 50, 51, 52, 53, 54, 55, 56, 57, 48, 45, 61] @=> int FILA_NUM[];
    ["`", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "="] @=> string FILA_NUM_TXT[];
    [96, 49, 81, 50, 87, 51, 69, 52, 82, 53, 84, 54, 89, 55, 85, 56, 73, 57, 79, 48, 80, 45, 91, 61, 93] @=> int ZIGZAG[];
    ["`", "1", "Q", "2", "W", "3", "E", "4", "R", "5", "T", "6", "Y", "7", "U", "8", "I", "9", "O", "0", "P", "-", "[", "=", "]"] @=> string ZIGZAG_TXT[];

    // grupos (lo que se aprieta)
    float gIni[0];       // cuándo hay que apretar (s de la canción)
    float gUltimo[0];    // inicio de la última nota del grupo
    float gFin[0];       // cuándo termina de sonar
    int gPrimera[0];     // primera y última nota de la partitura que toca
    int gUltima[0];
    int gNota[0];        // nota que lo representa (la más aguda del primer acorde)
    int gCarril[0];      // carril (el de la izquierda si es combo)
    int gAncho[0];       // 1 = una tecla, 2 = combo de dos teclas vecinas

    // carriles
    0 => int nCarriles;
    int codigo[0];       // tecla de cada carril
    string etiqueta[0];
    int notaCarril[0];   // nota que suena al apretar el carril fuera de la canción

    Partitura @ part;

    // filas = 1 (solo números) o 2 (números + QWERTY)
    fun void armar(Partitura p, int filas)
    {
        p @=> part;
        gIni.clear(); gUltimo.clear(); gFin.clear(); gPrimera.clear(); gUltima.clear();
        gNota.clear(); gCarril.clear(); gAncho.clear();
        p.nota.size() => int n;
        if (n == 0) { 0 => nCarriles; codigo.clear(); etiqueta.clear(); notaCarril.clear(); return; }   // sin notas ("Ninguno")

        // 1) agrupar: acordes y frases rápidas
        -1 => int g;
        0.0 => float inicioAcorde;
        0 => int grupoForzado;      // número de grupo de la partitura del grupo actual (0 = ninguno)
        for (0 => int i; i < n; i++)
        {
            p.inicio[i] => float a;
            p.grupo[i] => int gr;
            if (gr != 0 && g >= 0 && gr == grupoForzado)
            {
                // la partitura dice que esta nota va en la misma tecla que la anterior
                Math.max(gUltimo[g], a) => gUltimo[g]; i => gUltima[g];
                Math.max(gFin[g], a + p.duracion[i]) => gFin[g];
                a => inicioAcorde;
                continue;
            }
            if (gr == 0 && grupoForzado == 0 && g >= 0 && a - inicioAcorde < ACORDE)
            {
                // mismo acorde
                i => gUltima[g];
                Math.max(gFin[g], a + p.duracion[i]) => gFin[g];
                if (gUltimo[g] == gIni[g]) Math.max(gNota[g], p.nota[i]) $ int => gNota[g];
                continue;
            }
            if (gr == 0 && grupoForzado == 0 && g >= 0 && (a - gUltimo[g] < HUECO || (unirLegato && a - gFin[g] < HUECO)) && a - gIni[g] < MAX_FRASE)
            {
                // sigue la frase
                a => gUltimo[g]; i => gUltima[g];
                Math.max(gFin[g], a + p.duracion[i]) => gFin[g];
                a => inicioAcorde;
                continue;
            }
            // grupo nuevo
            gIni << a; gUltimo << a; gFin << a + p.duracion[i];
            gPrimera << i; gUltima << i; gNota << p.nota[i];
            gCarril << 0; gAncho << 1;
            gIni.size() - 1 => g;
            a => inicioAcorde;
            gr => grupoForzado;
        }

        // 2) carriles: las notas representativas, de grave a agudo
        int usada[128];
        for (0 => int k; k < gNota.size(); k++) 1 => usada[gNota[k]];
        int distintas[0];
        for (0 => int m; m < 128; m++) if (usada[m]) distintas << m;
        (filas == 1 ? FILA_NUM.size() : ZIGZAG.size()) => int maximo;
        Math.min(distintas.size(), maximo) $ int => nCarriles;
        int carrilDeNota[128];
        for (0 => int r; r < distintas.size(); r++)
            (r * nCarriles / distintas.size()) => carrilDeNota[distintas[r]];

        codigo.clear(); etiqueta.clear(); notaCarril.clear();
        for (0 => int c; c < nCarriles; c++)
        {
            if (filas == 1) { codigo << FILA_NUM[c]; etiqueta << FILA_NUM_TXT[c]; }
            else { codigo << ZIGZAG[c]; etiqueta << ZIGZAG_TXT[c]; }
            notaCarril << 0;
        }
        for (distintas.size() - 1 => int r; r >= 0; r--) distintas[r] => notaCarril[carrilDeNota[distintas[r]]];

        // 3) cada grupo a su carril; las frases largas, combo de dos teclas
        for (0 => int k; k < gIni.size(); k++)
        {
            carrilDeNota[gNota[k]] => gCarril[k];
            if (nCarriles >= 2 && gUltimo[k] - gIni[k] >= COMBO)
            {
                2 => gAncho[k];
                if (gCarril[k] >= nCarriles - 1) nCarriles - 2 => gCarril[k];
            }
        }
    }

    fun int grupos() { return gIni.size(); }

    // texto de las teclas de un grupo ("4" o "4 + 5")
    fun string teclas(int k)
    {
        if (gAncho[k] == 1) return etiqueta[gCarril[k]];
        return etiqueta[gCarril[k]] + " + " + etiqueta[gCarril[k] + 1];
    }
}
