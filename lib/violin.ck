// =====================================================================
//  VIOLÍN (síntesis propia, sin samples)
//  Cada nota: dos sierras casi iguales (el arco frotando la cuerda), un poco
//  de ruido de arco, y un vibrato que aparece de a poco después del ataque.
//  Todo pasa por el "cuerpo" del violín (tres resonancias) y una sala.
//  Lo que se puede cambiar en vivo (panel derecho de la app):
//    vibrato: profundidad (cents), velocidad (Hz) y retardo (s)
//    brillo, ataque del arco y cantidad de sala
// =====================================================================
@import "instrumento.ck"

class CuerdaViolin
{
    SawOsc s1 => Gain mezcla;
    SawOsc s2 => mezcla;
    Noise ruido => BPF ruidoArco => Gain volRuido => mezcla;
    mezcla => LPF brillo => ADSR env => Gain out;

    // vibrato: un seno que entra de a poco (rampa) y mueve la frecuencia
    SinOsc lfo => Envelope rampa => Gain prof;
    prof => s1; prof => s2;
    2 => s1.sync => s2.sync;          // la entrada se suma a la frecuencia (FM)

    0.22 => s1.gain; 0.16 => s2.gain;
    0.035 => volRuido.gain;
    2.0 => ruidoArco.Q;
    0.0 => float frec;

    fun void on(int nota, float vel, float cents, float velVib, dur retardo, float brilloRel, dur ataque)
    {
        Std.mtof(nota) => frec;
        frec => s1.freq;
        frec * Math.pow(2, 2.0 / 1200.0) => s2.freq;     // 2 cents más arriba: más cuerpo
        Math.min(frec * 3, 9000) => ruidoArco.freq;
        velVib * Math.random2f(0.95, 1.05) => lfo.freq;
        profundidad(cents);
        0 => rampa.value;
        retardo => rampa.duration;
        rampa.keyOn();
        Math.min(16000, frec * (4 + 20 * brilloRel)) => brillo.freq;
        env.set(ataque, 120::ms, 0.9, 220::ms);
        (0.35 + 0.65 * vel) => out.gain;
        env.keyOn();
    }

    fun void profundidad(float cents) { frec * (Math.pow(2, cents / 1200.0) - 1) => prof.gain; }
    fun void off() { env.keyOff(); }
    fun dur cola() { return 300::ms; }
}

public class Violin extends Instrumento
{
    // ------------------------- AJUSTES (el panel los cambia) ---------------
    18.0 => float vibratoCents;       // profundidad del vibrato
    5.5 => float vibratoVelocidad;    // Hz
    0.25 => float vibratoRetardo;     // s hasta que el vibrato está completo
    0.55 => float brilloRel;          // 0 = opaco, 1 = brillante
    0.06 => float ataqueSeg;          // ataque del arco
    // ----------------------------------------------------------------------

    // cuerpo del violín: la señal directa + tres resonancias de la caja
    Gain entrada => Gain cuerpo;
    entrada => BPF r1 => cuerpo;
    entrada => BPF r2 => cuerpo;
    entrada => BPF r3 => cuerpo;
    290 => r1.freq; 3.0 => r1.Q; 0.9 => r1.gain;
    1100 => r2.freq; 2.0 => r2.Q; 0.7 => r2.gain;
    2800 => r3.freq; 2.5 => r3.Q; 0.6 => r3.gain;
    0.6 => entrada.gain;
    cuerpo => NRev sala => Gain salida;
    0.12 => sala.mix;
    0.9 => salida.gain;

    8 => int VOCES;
    CuerdaViolin voz[VOCES];
    int notaDeVoz[VOCES];
    int conectada[VOCES];
    time finApagado[VOCES];
    time inicio[VOCES];
    int vozDeNota[128];
    for (0 => int i; i < VOCES; i++) { -1 => notaDeVoz[i]; now => finApagado[i]; }
    for (0 => int n; n < 128; n++) -1 => vozDeNota[n];
    spork ~ limpiar();

    fun void conectar(UGen destino) { salida => destino; }
    fun void volumen(float v) { 0.9 * v => salida.gain; }
    fun void cantidadSala(float m) { m => sala.mix; }

    // cambia la profundidad del vibrato también en las notas que ya suenan
    fun void vibrato(float cents, float velocidad, float retardo)
    {
        cents => vibratoCents; velocidad => vibratoVelocidad; retardo => vibratoRetardo;
        for (0 => int i; i < VOCES; i++)
            if (notaDeVoz[i] >= 0) { voz[i].profundidad(cents); velocidad => voz[i].lfo.freq; }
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
        if (nota < 0 || nota > 127) return;
        if (vozDeNota[nota] >= 0) notaOff(nota);
        buscarVoz() => int i;
        if (notaDeVoz[i] >= 0) -1 => vozDeNota[notaDeVoz[i]];
        if (!conectada[i]) { voz[i].out => entrada; 1 => conectada[i]; }
        voz[i].on(nota, vel, vibratoCents, vibratoVelocidad, vibratoRetardo::second, brilloRel, ataqueSeg::second);
        nota => notaDeVoz[i]; i => vozDeNota[nota]; now => inicio[i];
    }

    fun void notaOff(int nota)
    {
        if (nota < 0 || nota > 127 || vozDeNota[nota] < 0) return;
        vozDeNota[nota] => int i;
        -1 => vozDeNota[nota]; -1 => notaDeVoz[i];
        voz[i].off();
        now + voz[i].cola() => finApagado[i];
    }

    fun void todoOff() { for (0 => int n; n < 128; n++) notaOff(n); }

    fun void limpiar()
    {
        while (true)
        {
            50::ms => now;
            for (0 => int i; i < VOCES; i++)
                if (conectada[i] && notaDeVoz[i] < 0 && now >= finApagado[i])
                { voz[i].out =< entrada; 0 => conectada[i]; }
        }
    }
}
