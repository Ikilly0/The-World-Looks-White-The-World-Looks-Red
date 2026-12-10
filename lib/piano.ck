// =====================================================================
//  PIANO (muestras del piano de cola Steinway B de VCSL, licencia CC0)
//  Las muestras están en muestras/piano/ (las prepara herramientas/armar_piano.py):
//  capa de fuerza media, en estéreo.
//  Sonido de referencia elegido por Álvaro: FLEX "KEY Grand Piano" (solo referencia).
//  Medido contra esa referencia, se le suma cuerpo en los graves (filtro paralelo)
//  y una sala. El tiritón (segunda copia apenas desafinada), el chorus y el realce
//  de agudos vienen apagados, pero se pueden subir en vivo desde el panel derecho:
//    volumen, graves, tiritón (cents y 2.º piano), chorus, brillo y sala
// =====================================================================
@import "instrumento.ck"

class TeclaPiano
{
    SndBuf2 a; SndBuf2 b;
    a.chan(0) => Gain izq; a.chan(1) => Gain der;
    b.chan(0) => izq;      b.chan(1) => der;
    izq => ADSR envIzq => Gain outIzq;
    der => ADSR envDer => Gain outDer;
    "" => string archivo;
    0 => a.rate => b.rate;

    fun void on(string ruta, float rate, float cents, float doble, float vel, dur release)
    {
        if (ruta != archivo) { ruta => a.read; ruta => b.read; ruta => archivo; }
        0 => a.pos; 0 => b.pos;
        // las dos copias se separan ±cents/2, pero centradas según su volumen: con el 2.º piano en 0,
        // la única copia que suena queda afinada (antes quedaba +cents/2 = +6 cents arriba)
        (cents / 2.0) * (1.0 - doble) / (1.0 + doble) => float centro;
        rate * Math.pow(2, (cents / 2.0 - centro) / 1200.0) => a.rate;
        rate * Math.pow(2, (-cents / 2.0 - centro) / 1200.0) => b.rate;
        1.0 / (1.0 + doble) => a.gain;
        doble / (1.0 + doble) => b.gain;
        vel => outIzq.gain => outDer.gain;
        envIzq.set(1::ms, 1::ms, 1.0, release); envDer.set(1::ms, 1::ms, 1.0, release);
        envIzq.keyOn(); envDer.keyOn();
    }
    fun void off() { envIzq.keyOff(); envDer.keyOff(); }
    fun void silencio() { 0 => a.rate => b.rate; }
}

public class Piano extends Instrumento
{
    // ------------------------- AJUSTES (el panel los cambia) ---------------
    12.0 => float tiritonCents;    // distancia entre las dos copias de cada nota
    0.0 => float doble;            // volumen de la segunda copia (0 = sin tiritón)
    0.35 => float releaseSeg;      // cuánto tarda en apagarse al soltar
    1.8 => float FACTOR_FUERZA;    // el MIDI trae el piano muy suave (velocity ~44)
    // ----------------------------------------------------------------------

    // indice de muestras
    int centro[0]; int desde[0]; int hasta[0]; float afinacion[0]; string ruta[0];

    // voces -> bus izquierdo/derecho
    Gain busIzq; Gain busDer;
    busIzq => Gain mezIzq; busDer => Gain mezDer;
    // graves: copia filtrada en paralelo (el "cuerpo" del piano de referencia)
    busIzq => LPF graveIzq => Gain cuerpoIzq => mezIzq;
    busDer => LPF graveDer => Gain cuerpoDer => mezDer;
    400 => graveIzq.freq => graveDer.freq;
    // realce de agudos (apagado por defecto)
    busIzq => HPF agudoIzq => Gain brilloIzq => mezIzq;
    busDer => HPF agudoDer => Gain brilloDer => mezDer;
    1500 => agudoIzq.freq => agudoDer.freq;
    // chorus estéreo (cada lado a otra velocidad)
    mezIzq => Chorus chIzq => NRev salaIzq => Gain finIzq;
    mezDer => Chorus chDer => NRev salaDer => Gain finDer;
    0.8 => chIzq.modFreq; 1.1 => chDer.modFreq;
    0.35 => chIzq.modDepth => chDer.modDepth;
    finIzq => Dyno limIzq; finDer => Dyno limDer;
    limIzq.limit(); limDer.limit();
    0.9 => limIzq.thresh => limDer.thresh;

    0 => int cargado;

    16 => int VOCES;
    TeclaPiano voz[VOCES];
    int notaDeVoz[VOCES];
    int conectada[VOCES];
    time finApagado[VOCES];
    time inicio[VOCES];
    int vozDeNota[128];
    int vecesNota[128];            // encendidas sin apagar de cada nota (ver notaOff)
    for (0 => int i; i < VOCES; i++) { -1 => notaDeVoz[i]; now => finApagado[i]; }
    for (0 => int n; n < 128; n++) -1 => vozDeNota[n];

    graves(0.5); chorus(0.0); brillo(0.0); cantidadSala(0.12); volumen(1.0);
    spork ~ limpiar();

    // lee muestras/piano/indice.txt (carpeta con / al final)
    fun int cargar(string carpeta)
    {
        FileIO f;
        if (!f.open(carpeta + "indice.txt", FileIO.READ)) { <<< "Piano: no encuentro", carpeta + "indice.txt" >>>; return 0; }
        while (f.more())
        {
            f.readLine() => string linea;
            if (linea.length() == 0 || linea.charAt(0) == '#') continue;
            StringTokenizer tok; tok.set(linea);
            centro << Std.atoi(tok.next()); desde << Std.atoi(tok.next()); hasta << Std.atoi(tok.next());
            afinacion << Std.atof(tok.next()); ruta << carpeta + tok.next();
        }
        f.close();
        // deja todas las muestras en memoria desde ya (después tocar no lee el disco)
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

    fun void volumen(float v) { 0.9 * v => finIzq.gain => finDer.gain; }
    fun void graves(float g) { 1.5 * g => cuerpoIzq.gain => cuerpoDer.gain; }
    fun void chorus(float m) { m => chIzq.mix => chDer.mix; }
    fun void brillo(float b) { 1.2 * b => brilloIzq.gain => brilloDer.gain; }
    fun void cantidadSala(float m) { m => salaIzq.mix => salaDer.mix; }

    // la muestra más cercana a la nota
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
        Math.min(1.0, vel * FACTOR_FUERZA) => float v;
        voz[i].on(ruta[m], rate, tiritonCents, doble, 0.15 + 0.85 * Math.pow(v, 1.4), releaseSeg::second);
        nota => notaDeVoz[i]; i => vozDeNota[nota]; now => inicio[i];
    }

    // Se suelta solo cuando se apagaron todas las veces que se encendió (2026-12-10, Álvaro: "se rompía el sonido del
    // órgano y del piano"). Cuando la misma nota termina en un bloque justo cuando empieza en el siguiente (arpegios), el
    // apagado de la primera podía llegar después del encendido de la segunda y cortarla al nacer; con los ajustes de reloj
    // de la sala (milisegundos) eso cambiaba de una vez a otra. Lo mismo que ya tenían el Muestreador y la guitarra.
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

    fun void limpiar()
    {
        while (true)
        {
            50::ms => now;
            for (0 => int i; i < VOCES; i++)
                if (conectada[i] && notaDeVoz[i] < 0 && now >= finApagado[i])
                { voz[i].silencio(); voz[i].outIzq =< busIzq; voz[i].outDer =< busDer; 0 => conectada[i]; }
        }
    }
}
