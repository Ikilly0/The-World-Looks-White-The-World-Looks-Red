// =====================================================================
//  CURVAS DE WHITE para "Escuchar ejemplo": el zumbido y el Sol agudo
//  (órgano sintético) no son notas: aparecen y se desvanecen de a poco.
//  Los puntos están en partituras/white_curvas.txt ("zumbido t valor" /
//  "sol t valor"), armado con herramientas/armar_white_curvas.py.
//   - zumbido: intensidad 0..1 (volumen = intensidad², como al tocarlo);
//     "zumbido_bucle_desde t": desde ahí nace directo fuerte (sin la entrada que crece)
//   - sol: volumen del Sol agudo (1 = su nivel medido en 1:16-1:36)
// =====================================================================
@import "curva.ck"
@import "zumbido.ck"
@import "organo_sintetico.ck"

public class CurvaZumbido extends Curva
{
    Zumbido @ z;
    100000.0 => float bucleDesde;   // desde este segundo, el zumbido nace directo en el bucle (las ondas)
    fun void aplicar(float x)
    {
        (ahora >= bucleDesde) => z.soloBucle;
        if (x > 0 && z.nota != 24) z.cambiarNota(24);   // tal cual la grabación (Do, C2 de FL)
        z.intensidad(x);
    }
    fun void apagar() { if (z != null) { z.intensidad(0.0); 0 => z.soloBucle; } }
}

public class CurvaSol extends Curva
{
    OrganoSintetico @ o;
    67 => int nota;          // G5 de FL; el G6 es su armónico
    0.787 => float fuerza;   // con volumen 1 queda ~14 dB bajo la caja, como en la grabación
    0 => int sonando;
    fun void aplicar(float x)
    {
        if (x > 0.0005)
        {
            o.volumen(x);
            if (!sonando) { o.notaOn(nota, fuerza); 1 => sonando; }
        }
        else if (sonando) { o.volumen(0.0); o.notaOff(nota); 0 => sonando; }
    }
    fun void apagar()
    {
        if (o == null) return;
        if (sonando) { o.volumen(0.0); o.notaOff(nota); 0 => sonando; }
    }
}

public class CurvasWhite
{
    CurvaZumbido zumbido;
    CurvaSol sol;
    fun int cargar(string ruta)
    {
        FileIO f;
        if (!f.open(ruta, FileIO.READ)) { <<< "No pude abrir", ruta >>>; return 0; }
        while (f.more())
        {
            f.readLine() => string linea;
            if (linea.length() == 0 || linea.substring(0, 1) == "#") continue;
            StringTokenizer tok; tok.set(linea);
            if (!tok.more()) continue;
            tok.next() => string tipo;
            Std.atof(tok.next()) => float t;
            0.0 => float v; if (tok.more()) Std.atof(tok.next()) => v;
            if (tipo == "zumbido") zumbido.punto(t, v);
            else if (tipo == "sol") sol.punto(t, v);
            else if (tipo == "zumbido_bucle_desde") t => zumbido.bucleDesde;
        }
        return 1;
    }
}
