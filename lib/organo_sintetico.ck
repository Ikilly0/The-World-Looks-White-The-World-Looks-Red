// =====================================================================
//  ÓRGANO SINTÉTICO: el Sol agudo y bajito que suena en White debajo de
//  la caja musical (más claro entre 1:10 y 1:37, junto al zumbido).
//  Medido en la grabación de Álvaro (74-96 s de "White grabacion.wav"):
//   - armónicos de G5 que bajan como una sierra filtrada
//     (h2 -7, h3 -13, h4 -15, h6 -17,5, h8 -20, h10 -23,5, h12 -28, h16 -38 dB)
//   - cada armónico viene en 7 copias separadas ~7 cents (de -21 a +21 cents),
//     como 7 osciladores desafinados ("supersaw")
//   - casi mono (correlación L/R 0,997), volumen muy parejo
//  Se toca G5 (MIDI 67, nombres de FL); el G6 que se oye es su 2.º armónico.
//  Síntesis aditiva: 7 copias x 16 armónicos (SinOsc) por voz; la voz se desconecta en silencio.
//  En la app se llama "Synth 1" y se toca en el plano como el violín de White (bend + intensidad).
// =====================================================================
@import "instrumento.ck"

class VozSuper
{
    7 => int C;           // copias desafinadas
    16 => int H;          // armónicos
    [-21.0, -14.0, -7.0, 0.0, 7.0, 14.0, 21.0] @=> float DESAFINE[];
    [0.0, -7.0, -13.2, -15.2, -17.6, -17.5, -20.2, -20.3,
     -22.8, -23.5, -27.3, -28.1, -34.0, -34.4, -37.6, -38.0] @=> float DB[];
    SinOsc osc[C * H];
    float base[C * H];    // frecuencia de cada oscilador sin bend
    Gain suma; ADSR env => Gain out;   // suma se conecta solo mientras suena: en silencio no gasta CPU
    -1 => int nota;
    0 => int gen; 0 => int conectado;

    for (0 => int i; i < C * H; i++)
    {
        osc[i] => suma;
        Math.random2f(0, 1) => osc[i].phase;
        0 => osc[i].gain;
    }
    1.0 / Math.sqrt(C) => suma.gain;
    env.set(60::ms, 10::ms, 1.0, 500::ms);   // la aparición lenta la hacen la intensidad o las curvas
    0 => out.gain;

    fun void on(int n, float vel, float desafine, float brillo, float factor)
    {
        n => nota;
        Std.mtof(n) => float f;
        for (0 => int c; c < C; c++)
        {
            Math.pow(2, DESAFINE[c] * desafine / 1200.0) => float d;
            for (0 => int h; h < H; h++)
            {
                osc[c * H + h] @=> SinOsc @ o;
                f * (h + 1) * d => float fh;
                fh => base[c * H + h];
                fh * factor => o.freq;
                // brillo: inclina el espectro (0 = medido; + más agudos)
                (fh < 18000) ? Math.dbtorms(100 + DB[h] + brillo * h) / 1.0 : 0.0 => float a;
                a => o.gain;
            }
        }
        vel => out.gain;
        gen++;
        if (!conectado) { suma => env; 1 => conectado; }
        env.keyOn();
    }
    fun void off() { env.keyOff(); -1 => nota; spork ~ soltar(gen); }
    // cambia el tono de lo que suena (factor = 2^(semitonos/12))
    fun void pitch(float factor)
    {
        if (!conectado) return;
        for (0 => int i; i < C * H; i++) base[i] * factor => osc[i].freq;
    }
    fun void soltar(int g)
    {
        env.releaseTime() + 100::ms => now;
        if (g == gen && conectado) { suma =< env; 0 => conectado; }
    }
}

public class OrganoSintetico extends Instrumento
{
    2 => int N;
    VozSuper voz[N];
    Gain mezcla => Gain inten => Gain salida;   // inten: la intensidad al tocarlo en el plano (1 = normal)
    0 => int siguiente;
    1.0 => float desafine;        // 1 = ±21 cents como el original
    0.0 => float brillo;          // dB por armónico (0 = medido)
    0.015 => float NIVEL;         // con velocity 100 queda ~14 dB bajo la caja, como en la grabación
    NIVEL => salida.gain;

    for (0 => int i; i < N; i++) voz[i].out => mezcla;
    1.0 => float factorPitch;
    1.0 => float intenObjetivo; 1.0 => inten.gain;
    spork ~ suavizarIntensidad();

    // bend: semitonos respecto a la nota tocada (negativo = más grave), como el violín de White
    fun void bend(float semitonos)
    {
        Math.pow(2, semitonos / 12.0) => factorPitch;
        for (0 => int i; i < N; i++) voz[i].pitch(factorPitch);
    }
    // intensidad 0..1 (se suaviza en ~25 ms); el ejemplo la deja en 1
    fun void intensidad(float v) { Math.max(0.0, Math.min(1.0, v)) => intenObjetivo; }
    fun void suavizarIntensidad()
    {
        1.0 - Math.exp(-1.0 / 5.0) => float k;          // pasos de 5 ms: ~25 ms
        inten.gain() => float actual;
        while (true)
        {
            actual + (intenObjetivo - actual) * k => actual;
            actual => inten.gain;
            5::ms => now;
        }
    }

    fun void conectar(UGen destino) { salida => destino; }
    fun void volumen(float v) { NIVEL * v => salida.gain; }
    fun void ataque(dur a) { for (0 => int i; i < N; i++) voz[i].env.attackTime(a); }
    fun void salidaLenta(dur r) { for (0 => int i; i < N; i++) voz[i].env.releaseTime(r); }

    fun void notaOn(int nota, float vel)
    {
        for (0 => int i; i < N; i++) if (voz[i].nota == nota) voz[i].off();
        voz[siguiente].on(nota, vel, desafine, brillo, factorPitch);
        (siguiente + 1) % N => siguiente;
    }
    fun void notaOff(int nota)
    {
        for (0 => int i; i < N; i++) if (voz[i].nota == nota) voz[i].off();
    }
    fun void todoOff() { for (0 => int i; i < N; i++) voz[i].off(); }
}
