// =====================================================================
//  MUESTREADOR: instrumento genérico hecho con muestras (licencia CC0).
//  Lee una carpeta preparada por herramientas/armar_muestras.py (indice.txt + WAV
//  estéreo, una muestra cada pocas notas) y la toca a la altura pedida.
//  Lo usa el cello (muestras/cello, VSCO "CelloEnsSusVib").
//  Efectos: delay estéreo (como el preset de referencia de Álvaro) y sala.
// =====================================================================
@import "instrumento.ck"

// Una voz: dos lectores del mismo archivo. Normalmente suena solo el primero; si el
// muestreador tiene "bucle" activado, al acercarse el final de la grabación el otro
// lector empieza desde bucleDesde y se cruzan (fundido de igual potencia): así una nota
// puede durar más que la muestra (lo usan las cuerdas en trémolo de White).
class VozMuestra
{
    SndBuf2 buf[2];
    Gain gI[2]; Gain gD[2];
    ADSR envIzq => Gain outIzq;
    ADSR envDer => Gain outDer;
    for (0 => int k; k < 2; k++)
    {
        buf[k].chan(0) => gI[k] => envIzq; buf[k].chan(1) => gD[k] => envDer;
        0 => buf[k].rate;
    }
    "" => string archivo;
    0 => int act;                      // lector que suena
    1.0 => float rate;
    0 => int cruzando; time tCruce; 0 => int sig;

    fun void on(string ruta, float r, float vel, dur ataque, dur release)
    {
        if (ruta != archivo) { ruta => buf[0].read; ruta => buf[1].read; ruta => archivo; }
        0 => act; 0 => cruzando; r => rate;
        0 => buf[0].pos; r => buf[0].rate; 0 => buf[1].rate;
        1 => gI[0].gain => gD[0].gain; 0 => gI[1].gain => gD[1].gain;
        vel => outIzq.gain => outDer.gain;
        envIzq.set(ataque, 1::ms, 1.0, release); envDer.set(ataque, 1::ms, 1.0, release);
        envIzq.keyOn(); envDer.keyOn();
    }
    fun void off() { envIzq.keyOff(); envDer.keyOff(); }
    fun void silencio() { 0 => buf[0].rate => buf[1].rate; 0 => cruzando; }
    fun void velocidad(float r)
    {
        r => rate;
        for (0 => int k; k < 2; k++) if (buf[k].rate() != 0) r => buf[k].rate;
    }
    // se llama cada pocos ms mientras la voz suena (solo si el bucle está activado)
    fun void servicio(float desdeSeg, float cruceSeg, float finSeg)
    {
        if (buf[act].rate() == 0) return;
        if (!cruzando)
        {
            // empieza a cruzar antes del final suave que traen las muestras (finSeg)
            ((cruceSeg * rate + finSeg + 0.05) * 44100) $ int => int margen;
            if (buf[act].pos() >= buf[act].samples() - margen)
            {
                1 - act => sig;
                (desdeSeg * 44100) $ int => buf[sig].pos; rate => buf[sig].rate;
                now => tCruce; 1 => cruzando;
            }
        }
        if (cruzando)
        {
            Math.min(1.0, ((now - tCruce) / second) / cruceSeg) => float x;
            Math.sin(x * Math.PI / 2) => gI[sig].gain => gD[sig].gain;
            Math.cos(x * Math.PI / 2) => gI[act].gain => gD[act].gain;
            if (x >= 1.0) { 0 => buf[act].rate; sig => act; 0 => cruzando; }
        }
    }
}

public class Muestreador extends Instrumento
{
    // ------------------------- AJUSTES -----------------------------------
    0.04 => float ataqueSeg;
    0.30 => float releaseSeg;
    1.0 => float factorFuerza;
    0.2 => float pisoFuerza;           // volumen de la nota más suave (0 = la velocity escala de 0 a 1, sin piso)
    0 => int bucle;                   // 1 = las notas largas siguen sonando más allá de la muestra
    2.0 => float bucleDesde;           // s de la muestra desde donde se repite
    0.5 => float bucleCruce;           // s del fundido cruzado
    0.8 => float bucleFin;             // s de final suave que trae cada muestra (armar_muestras.py: FINAL)
    // ----------------------------------------------------------------------
    int centro[0]; int desde[0]; int hasta[0]; float afinacion[0]; string ruta[0];

    Gain busIzq; Gain busDer;
    // delay estéreo: cada lado se realimenta (eco suave)
    busIzq => Gain secoIzq => Gain mezIzq; busDer => Gain secoDer => Gain mezDer;
    busIzq => Delay dIzq => Gain ecoIzq => mezIzq; dIzq => Gain fbIzq => dIzq;
    busDer => Delay dDer => Gain ecoDer => mezDer; dDer => Gain fbDer => dDer;
    1::second => dIzq.max => dDer.max;
    mezIzq => NRev salaIzq => Gain finIzq => Dyno limIzq;
    mezDer => NRev salaDer => Gain finDer => Dyno limDer;
    limIzq.limit(); limDer.limit(); 0.9 => limIzq.thresh => limDer.thresh;

    0 => int cargado;
    12 => int VOCES;
    VozMuestra voz[VOCES];
    int notaDeVoz[VOCES]; int conectada[VOCES]; time finApagado[VOCES]; time inicio[VOCES];
    float rateBase[VOCES];             // velocidad de lectura sin el cambio de pitch
    0.0 => float bendSemitonos;        // cambio de pitch actual (semitonos, puede ser fraccionario)
    int vozDeNota[128];
    int vecesNota[128];                // encendidas sin apagar de cada nota
    for (0 => int i; i < VOCES; i++) { -1 => notaDeVoz[i]; now => finApagado[i]; }
    for (0 => int n; n < 128; n++) -1 => vozDeNota[n];
    eco(0.25, 0.16, 0.30); cantidadSala(0.08); volumen(1.0);
    spork ~ limpiar();

    fun int cargar(string carpeta)
    {
        FileIO f;
        if (!f.open(carpeta + "indice.txt", FileIO.READ)) { <<< "Muestreador: no encuentro", carpeta + "indice.txt" >>>; return 0; }
        while (f.more())
        {
            f.readLine() => string linea;
            if (linea.length() == 0 || linea.charAt(0) == '#') continue;
            StringTokenizer tok; tok.set(linea);
            centro << Std.atoi(tok.next()); desde << Std.atoi(tok.next()); hasta << Std.atoi(tok.next());
            afinacion << Std.atof(tok.next()); ruta << carpeta + tok.next();
        }
        f.close();
        SndBuf2 previa;
        for (0 => int i; i < ruta.size(); i++) ruta[i] => previa.read;
        1 => cargado;
        return ruta.size();
    }

    fun void conectar(UGen destino)
    {
        if (destino.channels() >= 2) { limIzq => destino.chan(0); limDer => destino.chan(1); }
        else { limIzq => destino; limDer => destino; }
    }
    fun void volumen(float v) { 0.55 * v => finIzq.gain => finDer.gain; }
    fun void cantidadSala(float m) { m => salaIzq.mix => salaDer.mix; }
    // eco: tiempo (s), realimentación (0-0,9), cantidad (0-1)
    fun void eco(float t, float fb, float mezcla)
    {
        t::second => dIzq.delay; (t * 1.13)::second => dDer.delay;
        fb => fbIzq.gain => fbDer.gain;
        mezcla => ecoIzq.gain => ecoDer.gain;
    }

    fun int muestraPara(int nota)
    {
        0 => int mejor;
        for (0 => int i; i < centro.size(); i++)
        {
            if (nota >= desde[i] && nota <= hasta[i]) return i;
            if (Std.abs(centro[i] - nota) < Std.abs(centro[mejor] - nota)) i => mejor;
        }
        return mejor;
    }
    fun int buscarVoz()
    {
        for (0 => int i; i < VOCES; i++) if (notaDeVoz[i] < 0 && now >= finApagado[i]) return i;
        -1 => int mejor;
        for (0 => int i; i < VOCES; i++)
            if (notaDeVoz[i] < 0 && (mejor < 0 || finApagado[i] < finApagado[mejor])) i => mejor;
        if (mejor >= 0) return mejor;
        0 => mejor;
        for (1 => int i; i < VOCES; i++) if (inicio[i] < inicio[mejor]) i => mejor;
        return mejor;
    }
    fun void notaOn(int nota, float vel)
    {
        if (!cargado || nota < 0 || nota > 127) return;
        vecesNota[nota]++;
        if (vozDeNota[nota] >= 0) soltarVoz(nota);      // la misma nota otra vez: la anterior se suelta
        buscarVoz() => int i;
        if (notaDeVoz[i] >= 0) -1 => vozDeNota[notaDeVoz[i]];
        if (!conectada[i]) { voz[i].outIzq => busIzq; voz[i].outDer => busDer; 1 => conectada[i]; }
        muestraPara(nota) => int m;
        Math.pow(2, (nota - centro[m] + afinacion[m] / 100.0) / 12.0) => float rate;
        Math.min(1.0, vel * factorFuerza) => float v;
        rate => rateBase[i];
        voz[i].on(ruta[m], rate * Math.pow(2, bendSemitonos / 12.0), pisoFuerza + (1.0 - pisoFuerza) * v, ataqueSeg::second, releaseSeg::second);
        nota => notaDeVoz[i]; i => vozDeNota[nota]; now => inicio[i];
    }
    // Se suelta solo cuando se apagaron todas las veces que se encendió. Si una nota termina justo cuando empieza otra
    // igual, el apagado de la primera podía llegar después y cortar la segunda (2026-12-09: el bajo de 0:20,8-0:23,5
    // quedaba en silencio; antes pasó con la caja musical).
    fun void notaOff(int nota)
    {
        if (nota < 0 || nota > 127 || vecesNota[nota] <= 0) return;
        vecesNota[nota]--;
        if (vecesNota[nota] == 0) soltarVoz(nota);
    }
    fun void soltarVoz(int nota)
    {
        if (nota < 0 || nota > 127 || vozDeNota[nota] < 0) return;
        vozDeNota[nota] => int i;
        -1 => vozDeNota[nota]; -1 => notaDeVoz[i];
        voz[i].off();
        now + (releaseSeg + 0.05)::second => finApagado[i];
    }
    fun void todoOff() { for (0 => int n; n < 128; n++) { 0 => vecesNota[n]; soltarVoz(n); } }
    // cambia el pitch de todo lo que suena (como la rueda de pitch): semitonos, 0 = afinado
    fun void bend(float semitonos)
    {
        semitonos => bendSemitonos;
        Math.pow(2, semitonos / 12.0) => float f;
        for (0 => int i; i < VOCES; i++) if (conectada[i]) voz[i].velocidad(rateBase[i] * f);
    }
    fun void repetir()
    {
        while (true)
        {
            5::ms => now;
            if (bucle) for (0 => int i; i < VOCES; i++) if (conectada[i]) voz[i].servicio(bucleDesde, bucleCruce, bucleFin);
        }
    }
    fun void limpiar()
    {
        spork ~ repetir();
        while (true)
        {
            50::ms => now;
            for (0 => int i; i < VOCES; i++)
                if (conectada[i] && notaDeVoz[i] < 0 && now >= finApagado[i])
                { voz[i].silencio(); voz[i].outIzq =< busIzq; voz[i].outDer =< busDer; 0 => conectada[i]; }
        }
    }
}
