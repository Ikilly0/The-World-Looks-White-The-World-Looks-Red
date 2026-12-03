// =====================================================================
//  CUERDAS CON TRÉMOLO (violín de The World Looks White).
//  Grabaciones reales de violines y violas en sección haciendo trémolo
//  (VSCO "ViolinEnsTrem" y "ViolaEnsTrem", licencia CC0, en muestras/violines_trem
//  y muestras/violas_trem), tocadas juntas: es el tipo de sonido de "STR All Tremolo"
//  de FL, que Álvaro usa como referencia (2026-12-01 eligió esta mezcla de oído).
//
//  El pitch lo toca Álvaro en vivo (app: arrastrar hacia abajo baja hasta medio tono, con bend()).
//  La intensidad (y el pitch, si el archivo lo trae) siguen las curvas de
//  partituras/white_violin_curvas.txt:
//      vol    tiempo_seg  valor          (0 = silencio, 1 = máximo)
//      pitch  tiempo_seg  semitonos      (0 = la nota escrita, -1 = un semitono abajo)
//  Entre dos puntos se interpola en línea recta. La app llama a aplicarCurvas(t) en cada
//  cuadro con el tiempo de la canción.
// =====================================================================
@import "muestreador.ck"

public class ViolinTremolo extends Instrumento
{
    Muestreador vln; Muestreador vla;
    Gain curvaIzq; Gain curvaDer;      // volumen que dibuja la curva
    Gain outIzq; Gain outDer;          // volumen general (panel)
    curvaIzq => outIzq; curvaDer => outDer;
    vln.limIzq => curvaIzq; vln.limDer => curvaDer;
    vla.limIzq => curvaIzq; vla.limDer => curvaDer;
    0.08 => vln.ataqueSeg => vla.ataqueSeg;
    0.25 => vln.releaseSeg => vla.releaseSeg;
    vln.eco(0.25, 0.16, 0.0); vla.eco(0.25, 0.16, 0.0);     // sin eco
    vln.cantidadSala(0.10); vla.cantidadSala(0.10);
    // las notas de White duran más que las grabaciones (~8 s): se repite desde el segundo 2
    1 => vln.bucle => vla.bucle;
    2.0 => vln.bucleDesde => vla.bucleDesde;
    0.5 => vln.bucleCruce => vla.bucleCruce;
    // dos capas (por eso 1/√2) y bajito: con volumen 1 queda unos dB debajo de la grabación de fondo
    // (en FL la meseta de Álvaro estaba al ~55 % del carril de volumen)
    0.30 / Math.sqrt(2) => float mezcla;
    volumen(1.0);

    float volT[0]; float volV[0]; float pitchT[0]; float pitchV[0];
    1 => int sinCurvas;

    fun int cargar(string carpetaMuestras)
    {
        vln.cargar(carpetaMuestras + "violines_trem/");
        return vla.cargar(carpetaMuestras + "violas_trem/");
    }
    fun int cargarCurvas(string ruta)
    {
        volT.clear(); volV.clear(); pitchT.clear(); pitchV.clear();
        FileIO f;
        if (!f.open(ruta, FileIO.READ)) { 1 => sinCurvas; return 0; }
        while (f.more())
        {
            f.readLine() => string linea;
            if (linea.length() == 0 || linea.charAt(0) == '#') continue;
            StringTokenizer tok; tok.set(linea);
            if (!tok.more()) continue;
            tok.next() => string tipo;
            Std.atof(tok.next()) => float t; Std.atof(tok.next()) => float v;
            if (tipo == "vol") { volT << t; volV << v; }
            else if (tipo == "pitch") { pitchT << t; pitchV << v; }
        }
        f.close();
        (volT.size() == 0 && pitchT.size() == 0) => sinCurvas;
        return volT.size() + pitchT.size();
    }
    fun float interpolar(float ts[], float vs[], float t, float siVacio)
    {
        if (ts.size() == 0) return siVacio;
        if (t <= ts[0]) return vs[0];
        for (1 => int i; i < ts.size(); i++)
            if (t <= ts[i])
                return vs[i - 1] + (vs[i] - vs[i - 1]) * (t - ts[i - 1]) / Math.max(0.0001, ts[i] - ts[i - 1]);
        return vs[vs.size() - 1];
    }
    // t = segundo de la canción (el mismo tiempo de la partitura)
    fun void aplicarCurvas(float t)
    {
        if (sinCurvas) return;
        interpolar(volT, volV, t, 1.0) => curvaIzq.gain => curvaDer.gain;
        // el pitch solo lo manda la curva si la trae; si no, lo toca el músico (bend)
        if (pitchT.size() > 0) bend(interpolar(pitchT, pitchV, t, 0.0));
    }
    fun void sinCurva() { 1.0 => curvaIzq.gain => curvaDer.gain; bend(0); }

    // intensidad en vivo (0 = silencio, 1 = máximo), p. ej. con la posición del mouse.
    // Se suaviza (~25 ms) para que mover el mouse no haga clics.
    0 => int modoLibre; 0.0 => float intensidadObj; 0.0 => float intensidadAct;
    fun void intensidad(float v)
    {
        Math.max(0.0, Math.min(1.0, v)) => intensidadObj;
        if (!modoLibre) { 1 => modoLibre; spork ~ suavizarIntensidad(); }
    }
    fun float intensidadActual() { return intensidadAct; }
    fun void suavizarIntensidad()
    {
        while (modoLibre)
        {
            2::ms => now;
            intensidadAct + (intensidadObj - intensidadAct) * 0.08 => intensidadAct;
            Math.pow(intensidadAct, 1.5) => curvaIzq.gain => curvaDer.gain;   // más natural al oído
        }
    }
    // cambio de pitch en vivo (semitonos; -1 = medio tono abajo), sin cortar la nota
    fun void bend(float semitonos) { if (semitonos != vln.bendSemitonos) { vln.bend(semitonos); vla.bend(semitonos); } }
    fun float pitchActual() { return vln.bendSemitonos; }

    fun void conectar(UGen destino)
    {
        if (destino.channels() >= 2) { outIzq => destino.chan(0); outDer => destino.chan(1); }
        else { outIzq => destino; outDer => destino; }
    }
    fun void volumen(float v) { v * mezcla => outIzq.gain => outDer.gain; }
    fun void cantidadSala(float s) { vln.cantidadSala(s); vla.cantidadSala(s); }
    fun void notaOn(int nota, float vel) { vln.notaOn(nota, vel); vla.notaOn(nota, vel); }
    fun void notaOff(int nota) { vln.notaOff(nota); vla.notaOff(nota); }
    fun void todoOff() { vln.todoOff(); vla.todoOff(); }
}
