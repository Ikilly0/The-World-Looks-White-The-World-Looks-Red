// =====================================================================
//  BATERÍA (síntesis propia, mapa General MIDI)
//  35/36 bombo · 37 rim · 38/40 caja · 39 aplauso · 41-50 toms ·
//  42/44 hi-hat cerrado · 46 hi-hat abierto · 49/52/55/57 platillos ·
//  51/53/59 ride · el resto suena como un golpe corto de ruido.
//  Cada tipo de golpe tiene unas pocas voces que se turnan (se crean una vez).
// =====================================================================
@import "instrumento.ck"

class Bombo
{
    SinOsc o => ADSR env => Gain out; SinOsc lfo => blackhole;
    fun void golpe(float vel)
    {
        vel => out.gain; env.set(1::ms, 280::ms, 0.0, 10::ms); env.keyOn();
        now => time t0;
        while (now - t0 < 120::ms) { 45 + 110 * Math.exp(-((now - t0) / second) * 35) => o.freq; 1::ms => now; }
    }
}
class Caja
{
    Noise n => BPF bp => ADSR env => Gain out; SinOsc tono => ADSR env2 => out;
    2500 => bp.freq; 0.7 => bp.Q; 190 => tono.freq; 0.5 => tono.gain;
    fun void golpe(float vel)
    {
        vel => out.gain;
        env.set(1::ms, 170::ms, 0.0, 10::ms); env2.set(1::ms, 70::ms, 0.0, 10::ms);
        env.keyOn(); env2.keyOn();
    }
}
class Platillo
{
    Noise n => HPF hp => ADSR env => Gain out;
    fun void golpe(float vel, float frec, dur largo)
    {
        frec => hp.freq; vel => out.gain;
        env.set(1::ms, largo, 0.0, 10::ms); env.keyOn();
    }
}
class Tom
{
    SinOsc o => ADSR env => Gain out;
    fun void golpe(float vel, float f)
    {
        vel => out.gain; env.set(1::ms, 300::ms, 0.0, 10::ms); env.keyOn();
        now => time t0;
        while (now - t0 < 150::ms) { f * (1 + 0.6 * Math.exp(-((now - t0) / second) * 25)) => o.freq; 1::ms => now; }
    }
}

public class Bateria extends Instrumento
{
    Gain bus => NRev sala => Gain fin => Dyno lim;
    0.04 => sala.mix; lim.limit(); 0.9 => lim.thresh;
    Bombo bombo[3]; Caja caja[3]; Platillo plat[6]; Tom tom[3];
    0 => int tb; 0 => int tc; 0 => int tp; 0 => int tt;
    for (0 => int i; i < 3; i++) { bombo[i].out => bus; caja[i].out => bus; tom[i].out => bus; }
    for (0 => int i; i < 6; i++) plat[i].out => bus;
    volumen(1.0);

    fun void conectar(UGen destino)
    {
        if (destino.channels() >= 2) { lim => destino.chan(0); lim => destino.chan(1); }
        else lim => destino;
    }
    fun void volumen(float v) { 0.5 * v => fin.gain; }

    fun void platillo(float vel, float frec, dur largo)
    {
        plat[tp].golpe(vel, frec, largo); (tp + 1) % plat.size() => tp;
    }

    fun void notaOn(int nota, float vel)
    {
        0.3 + 0.7 * vel => float v;
        if (nota == 35 || nota == 36) { spork ~ bombo[tb].golpe(v); (tb + 1) % 3 => tb; }
        else if (nota == 38 || nota == 40 || nota == 37 || nota == 39) { caja[tc].golpe(v * 0.7); (tc + 1) % 3 => tc; }
        else if (nota == 42 || nota == 44) platillo(v * 0.08, 8000, 45::ms);
        else if (nota == 46) platillo(v * 0.08, 7000, 260::ms);
        else if (nota == 49 || nota == 52 || nota == 55 || nota == 57) platillo(v * 0.14, 4500, 1400::ms);
        else if (nota == 51 || nota == 53 || nota == 59) platillo(v * 0.07, 6000, 600::ms);
        else if (nota >= 41 && nota <= 50) { spork ~ tom[tt].golpe(v * 0.8, Std.mtof(nota - 5)); (tt + 1) % 3 => tt; }
        else platillo(v * 0.08, 3000, 80::ms);
    }
}
