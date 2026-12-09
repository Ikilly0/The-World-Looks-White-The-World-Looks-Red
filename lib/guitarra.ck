// =====================================================================
//  GUITARRA DISTORSIONADA (síntesis propia)
//  Cada nota: dos sierras apenas desafinadas + una cuadrada una octava abajo,
//  una envolvente de púa (ataque seco, cae un poco y se sostiene), todo por una
//  saturación y un "parlante" (filtro de 4 kHz con un pico de medios). Los acordes
//  del MIDI son power chords (quinta + octava).
//  (Es el respaldo si faltan las muestras de muestras/guitarra_5150/.)
//  2026-12-09: antes usaba el chugin Overdrive, pero el instalador de ChucK para Mac
//  no lo trae y la app entera no compilaba en Mac. Ahora la saturación es un SinOsc
//  usado como "waveshaper" (sync 1: salida = sin(2*pi*entrada)), que viene en ChucK.
// =====================================================================
@import "instrumento.ck"

class CuerdaGuitarra
{
    SawOsc a => Gain suma; SawOsc b => suma; SqrOsc s => suma;
    suma => ADSR env => Gain out;
    0.35 => a.gain; 0.3 => b.gain; 0.12 => s.gain;
    fun void on(float f, float vel)
    {
        f => a.freq; f * Math.pow(2, 8.0 / 1200) => b.freq; f * 0.5 => s.freq;
        vel => out.gain;
        env.set(3::ms, 300::ms, 0.6, 120::ms); env.keyOn();
    }
    fun void off() { env.keyOff(); }
}

public class Guitarra extends Instrumento
{
    Gain bus => Gain pre => SinOsc dist => LPF parlante => BPF medios => Gain mez => NRev sala => Gain fin => Dyno lim;
    1 => dist.sync;                    // la entrada es la fase: sin(2*pi*x) satura suave hasta |x| = 0,25
    parlante => mez;
    4200 => parlante.freq; 0.8 => parlante.Q;
    900 => medios.freq; 1.2 => medios.Q; 0.6 => medios.gain;
    6.0 => float drive; aplicarDrive();
    0.06 => sala.mix;
    lim.limit(); 0.85 => lim.thresh;

    12 => int VOCES;
    CuerdaGuitarra voz[VOCES];
    int notaDeVoz[VOCES]; time inicio[VOCES]; int vozDeNota[128];
    for (0 => int i; i < VOCES; i++) { -1 => notaDeVoz[i]; voz[i].out => bus; }
    for (0 => int n; n < 128; n++) -1 => vozDeNota[n];
    volumen(1.0);

    fun void conectar(UGen destino)
    {
        if (destino.channels() >= 2) { lim => destino.chan(0); lim => destino.chan(1); }
        else lim => destino;
    }
    fun void volumen(float v) { 0.25 * v => fin.gain; }
    fun void distorsion(float d) { 1.0 + 12.0 * d => drive; aplicarDrive(); }
    // con drive 6, la suma de varias cuerdas (~3 de pico) llega justo a 0,25 (saturación máxima sin doblarse)
    fun void aplicarDrive() { 0.25 * drive / 18.0 => pre.gain; }

    fun int buscarVoz()
    {
        for (0 => int i; i < VOCES; i++) if (notaDeVoz[i] < 0) return i;
        0 => int mejor;
        for (1 => int i; i < VOCES; i++) if (inicio[i] < inicio[mejor]) i => mejor;
        return mejor;
    }
    fun void notaOn(int nota, float vel)
    {
        if (nota < 0 || nota > 127) return;
        if (vozDeNota[nota] >= 0) notaOff(nota);
        buscarVoz() => int i;
        if (notaDeVoz[i] >= 0) -1 => vozDeNota[notaDeVoz[i]];
        voz[i].on(Std.mtof(nota), 0.4 + 0.6 * vel);
        nota => notaDeVoz[i]; i => vozDeNota[nota]; now => inicio[i];
    }
    fun void notaOff(int nota)
    {
        if (nota < 0 || nota > 127 || vozDeNota[nota] < 0) return;
        vozDeNota[nota] => int i;
        -1 => vozDeNota[nota]; -1 => notaDeVoz[i];
        voz[i].off();
    }
    fun void todoOff() { for (0 => int n; n < 128; n++) notaOff(n); }
}
