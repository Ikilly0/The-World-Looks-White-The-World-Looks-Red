// =====================================================================
//  GUITARRA DE RED (elegida por Álvaro, 2026-12-09: "me convence la Helga B 5150")
//  Guitarra real grabada limpia (FreePats, CC0) pasada por un amplificador
//  real capturado (Neural Amp Modeler, Peavey 5150 con boost) y el color de
//  parlante de la guitarra original. Cada acorde viene grabado entero (la
//  distorsión de un acorde no es la suma de sus notas): muestras/guitarra_5150/,
//  hechas con herramientas/armar_guitarra_5150.py.
//  Las notas que llegan en el mismo instante se juntan en un acorde y suena la
//  muestra de esa forma (nota grave + intervalos). Si no está, la más parecida
//  transportada; si tampoco, la nota suelta más cercana.
// =====================================================================
@import "instrumento.ck"

class VozGuitarra
{
    SndBuf2 buf; buf.chan(0) => Gain gI => ADSR envI => Gain outI; buf.chan(1) => Gain gD => ADSR envD => Gain outD;
    0 => buf.rate; 0 => gI.gain => gD.gain;
    "" => string archivo;
    0 => int gen;
    fun void on(string ruta, float rate, float vel, dur soltar)
    {
        gen++;
        if (ruta != archivo) { ruta => buf.read; ruta => archivo; }
        0 => buf.pos; rate => buf.rate; 1 => gI.gain => gD.gain;
        vel => outI.gain => outD.gain;
        envI.set(1::ms, 1::ms, 1.0, soltar); envD.set(1::ms, 1::ms, 1.0, soltar);
        envI.keyOn(); envD.keyOn();
    }
    fun void off(dur soltar) { envI.keyOff(); envD.keyOff(); spork ~ parar(gen, soltar); }
    fun void parar(int g, dur soltar) { soltar + 10::ms => now; if (g == gen) { 0 => buf.rate; 0 => gI.gain => gD.gain; } }
}

public class Guitarra5150 extends Instrumento
{
    0.07 => float SOLTAR;
    8 => int VOCES;
    VozGuitarra voz[VOCES];
    Gain mezI; Gain mezD;
    for (0 => int i; i < VOCES; i++) { voz[i].outI => mezI; voz[i].outD => mezD; }
    int notasVoz[VOCES][128];       // qué notas sostienen cada voz
    int cuentaVoz[VOCES];
    int vozDeNota[128];
    int vecesNota[128];             // encendidas sin apagar de cada nota (en el trémolo se pisan: cada una dura más que el espacio hasta la siguiente)
    for (0 => int n; n < 128; n++) -1 => vozDeNota[n];
    time inicioVoz[VOCES];

    int base[0]; string forma[0]; string ruta[0];
    0 => int cargado;
    // notas que llegaron en este instante (se juntan en un acorde)
    int pendientes[0]; float velPend[0];
    0 => int esperando;
    volumen(1.0);

    fun int cargar(string carpeta)
    {
        FileIO f;
        if (!f.open(carpeta + "indice.txt", FileIO.READ)) { <<< "Guitarra5150: no encuentro", carpeta + "indice.txt" >>>; return 0; }
        while (f.more())
        {
            f.readLine() => string l;
            if (l.length() == 0 || l.charAt(0) == '#') continue;
            StringTokenizer t; t.set(l);
            base << Std.atoi(t.next()); forma << t.next(); ruta << carpeta + t.next();
        }
        f.close();
        SndBuf2 previa; for (0 => int i; i < ruta.size(); i++) ruta[i] => previa.read;   // precarga en memoria
        ruta.size() > 0 => cargado;
        return ruta.size();
    }
    fun void conectar(UGen destino)
    {
        if (destino.channels() >= 2) { mezI => destino.chan(0); mezD => destino.chan(1); }
        else { mezI => destino; mezD => destino; }
    }
    fun void volumen(float v) { v => mezI.gain => mezD.gain; }

    fun void notaOn(int nota, float vel)
    {
        if (!cargado || nota < 0 || nota > 127) return;
        vecesNota[nota]++;
        pendientes << nota; velPend << vel;
        if (!esperando) { 1 => esperando; spork ~ disparar(); }
    }
    // corre cuando quien toca termina de mandar las notas de este instante
    fun void disparar()
    {
        me.yield();
        0 => esperando;
        if (pendientes.size() == 0) return;
        // acorde: nota grave + intervalos
        pendientes[0] => int grave; 0.0 => float vel;
        for (0 => int i; i < pendientes.size(); i++) { Math.min(grave, pendientes[i]) $ int => grave; Math.max(vel, velPend[i]) => vel; }
        int ints[0];
        for (0 => int i; i < pendientes.size(); i++)
        {
            pendientes[i] - grave => int d; 0 => int ya;
            for (0 => int j; j < ints.size(); j++) if (ints[j] == d) 1 => ya;
            if (!ya) ints << d;
        }
        for (1 => int a; a < ints.size(); a++)          // ordenar (de menor a mayor)
            for (a => int b; b > 0 && ints[b] < ints[b - 1]; b--) { ints[b] => int tmp; ints[b - 1] => ints[b]; tmp => ints[b - 1]; }
        "" => string clave;
        for (0 => int j; j < ints.size(); j++) { if (j > 0) "-" +=> clave; ints[j] + "" +=> clave; }
        elegir(grave, clave) => int m;
        // si alguna de estas notas ya sonaba en otra voz, esa nota se suelta
        for (0 => int i; i < pendientes.size(); i++) soltarNota(pendientes[i]);
        buscarVoz() => int v;
        voz[v].on(ruta[m], Math.pow(2, (grave - base[m]) / 12.0), 0.25 + 0.75 * Math.min(1.0, vel * 1.4), SOLTAR::second);
        0 => cuentaVoz[v]; now => inicioVoz[v];
        for (0 => int i; i < pendientes.size(); i++) { v => vozDeNota[pendientes[i]]; 1 => notasVoz[v][pendientes[i]]; cuentaVoz[v]++; }
        pendientes.clear(); velPend.clear();
    }
    // la muestra de la misma forma; si no, la misma forma transportada; si no, la nota suelta más cercana
    fun int elegir(int grave, string clave)
    {
        -1 => int mejor; 999 => int dist;
        for (0 => int i; i < base.size(); i++)
            if (forma[i] == clave && Std.abs(base[i] - grave) < dist) { i => mejor; Std.abs(base[i] - grave) => dist; }
        if (mejor >= 0 && dist <= 4) return mejor;
        for (0 => int i; i < base.size(); i++)
            if (forma[i] == "0" && Std.abs(base[i] - grave) < dist) { i => mejor; Std.abs(base[i] - grave) => dist; }
        if (mejor < 0) 0 => mejor;
        return mejor;
    }
    fun int buscarVoz()
    {
        for (0 => int i; i < VOCES; i++) if (cuentaVoz[i] == 0 && voz[i].buf.rate() == 0) return i;
        0 => int vieja;
        for (1 => int i; i < VOCES; i++) if (inicioVoz[i] < inicioVoz[vieja]) i => vieja;
        voz[vieja].off(5::ms);
        for (0 => int n; n < 128; n++) if (vozDeNota[n] == vieja) { -1 => vozDeNota[n]; 0 => notasVoz[vieja][n]; }
        0 => cuentaVoz[vieja];
        return vieja;
    }
    fun void soltarNota(int nota)
    {
        vozDeNota[nota] => int v;
        if (v < 0) return;
        -1 => vozDeNota[nota]; 0 => notasVoz[v][nota]; cuentaVoz[v]--;
        if (cuentaVoz[v] <= 0) { 0 => cuentaVoz[v]; voz[v].off(SOLTAR::second); }
    }
    // solo se suelta cuando se apagaron todas las veces que se encendió (antes, el apagado de una nota vieja
    // cortaba la nueva de la misma altura: el trémolo de 1:30 sonaba roto, 2026-12-09)
    fun void notaOff(int nota)
    {
        if (nota < 0 || nota > 127 || vecesNota[nota] <= 0) return;
        vecesNota[nota]--;
        if (vecesNota[nota] == 0) soltarNota(nota);
    }
    fun void todoOff() { for (0 => int n; n < 128; n++) { 0 => vecesNota[n]; soltarNota(n); } pendientes.clear(); velPend.clear(); }
}
