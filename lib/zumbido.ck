// =====================================================================
//  ZUMBIDO (drone): nace del silencio, crece y desaparece según la
//  intensidad (0 = silencio, 1 = máximo), que se controla con el mouse.
// =====================================================================
public class Zumbido
{
    SawOsc a => LPF filtro => Gain voz => NRev sala => Gain master;
    SawOsc b => filtro;
    SawOsc c => filtro;
    SinOsc sub => voz;
    SinOsc lfo => blackhole;

    0.0 => voz.gain;
    0.12 => sala.mix;
    0.9 => master.gain;
    2.5 => filtro.Q;
    0.08 => lfo.freq;          // respiración lenta del filtro

    36 => int nota;            // Do2
    0.0 => float objetivo;     // intensidad pedida (0..1)
    0.0 => float actual;       // intensidad suavizada

    fun void conectar(UGen destino) { master => destino; }

    fun void cambiarNota(int n)
    {
        n => nota;
        Std.mtof(n) => float f;
        f => a.freq;
        f * 1.007 => b.freq;   // desafinados: el "batido" del zumbido
        f * 0.994 => c.freq;
        f * 0.5 => sub.freq;
    }

    fun void intensidad(float v) { Math.max(0.0, Math.min(1.0, v)) => objetivo; }

    // corre en su propio shred: suaviza la intensidad para que no haya saltos
    fun void motor()
    {
        cambiarNota(nota);
        while (true)
        {
            actual + (objetivo - actual) * 0.004 => actual;   // ~1-2 s para llegar
            actual * actual => float i2;
            0.10 * actual => a.gain;
            0.10 * actual => b.gain;
            0.08 * actual => c.gain;
            0.35 * Math.sqrt(actual) => sub.gain;
            1.0 => voz.gain;
            // más intensidad = más brillo
            Std.mtof(nota) * (1.5 + 14 * i2) * (1 + 0.15 * lfo.last()) => filtro.freq;
            2::ms => now;
        }
    }
}
