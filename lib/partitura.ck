// Lee una partitura .txt exportada con herramientas/exportar_partitura.py
// Formato: una nota por línea -> inicio_seg duracion_seg nota_midi [velocity [grupo]]  (líneas con # se ignoran)
// grupo (opcional): las notas seguidas con el mismo número distinto de 0 se tocan con UNA tecla en el modo juego
// (p. ej. un pasaje rápido de a 4 notas por tecla). 0 = la app agrupa sola.
public class Partitura
{
    float inicio[0];
    float duracion[0];
    int nota[0];
    float fuerza[0];           // velocity 0-1 (0.75 si el archivo no la trae)
    int grupo[0];              // grupo forzado para el modo juego (0 = ninguno)
    int teclaDeNota[128];      // índice de tecla del computador asignada a cada nota (-1 = ninguna)
    int notasUsadas[0];        // alturas distintas, de grave a agudo
    0 => int menor;
    0 => int mayor;
    0.0 => float largo;

    fun int cargar(string ruta)
    {
        FileIO f;
        if (!f.open(ruta, FileIO.READ)) return 0;
        while (f.more())
        {
            f.readLine() => string linea;
            if (linea.length() == 0 || linea.charAt(0) == '#') continue;
            StringTokenizer tok;
            tok.set(linea);
            if (!tok.more()) continue;
            Std.atof(tok.next()) => float a;
            Std.atof(tok.next()) => float d;
            Std.atoi(tok.next()) => int n;
            0.75 => float v;
            if (tok.more()) Std.atoi(tok.next()) / 127.0 => v;
            0 => int gr;
            if (tok.more()) Std.atoi(tok.next()) => gr;
            inicio << a; duracion << d; nota << n; fuerza << v; grupo << gr;
            if (a + d > largo) a + d => largo;
        }
        f.close();
        // alturas distintas
        int usada[128];
        for (0 => int i; i < nota.size(); i++) 1 => usada[nota[i]];
        for (0 => int n; n < 128; n++) { -1 => teclaDeNota[n]; if (usada[n]) notasUsadas << n; }
        if (notasUsadas.size() > 0)
        {
            notasUsadas[0] => menor;
            notasUsadas[notasUsadas.size() - 1] => mayor;
        }
        return nota.size();
    }
}
