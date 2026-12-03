// Ejemplos de la nota larga del comienzo (C5 -> B4 -> D5, con "vibrato fantasioso"),
// tocando las pistas del MIDI v6 (pruebas/nota_larga/*.txt) con sonidos hechos en ChucK.
// Graba los primeros 8 compases en referencia/escuchar/nota larga/.
// Uso:  chuck --silent pruebas/ejemplos_nota_larga.ck:CAPA
//   CAPA = cuerdas | tubulares | iglesia | synth | mezcla
@import "../lib/partitura.ck"

8 * 8.0 / 3.0 => float HASTA;          // 8 compases (2,67 s cada uno)
"mezcla" => string capa;
if (me.args() > 0) me.arg(0) => capa;

Gain mezcla => NRev sala => WvOut2 w => blackhole;
0.08 => sala.mix;
me.dir() + "../referencia/escuchar/nota larga/" + capa + ".wav" => w.wavFilename;

fun Partitura leer(string nombre)
{
    Partitura p; p.cargar(me.dir() + "nota_larga/" + nombre + ".txt");
    return p;
}

// ---------- cuerdas en trémolo: arco muy rápido (volumen que tiembla) + vibrato
fun void cuerda(float f, float vel, dur largo, float tremHz, float vibCents)
{
    SawOsc a => LPF lp => ADSR env => Gain trem => Gain out => mezcla;
    SawOsc b => lp;
    SinOsc vib => Gain prof; prof => a; prof => b; 2 => a.sync => b.sync;
    SinOsc lfo => blackhole;
    f => a.freq; f * Math.pow(2, 6.0 / 1200) => b.freq;
    5.5 => vib.freq; f * (Math.pow(2, vibCents / 1200.0) - 1) => prof.gain;
    tremHz => lfo.freq;
    f * 6 => lp.freq; 0.8 => lp.Q;
    0.09 * vel => out.gain;
    env.set(80::ms, 100::ms, 0.9, 300::ms); env.keyOn();
    now + largo => time fin;
    while (now < fin) { 0.55 + 0.45 * lfo.last() => trem.gain; 2::ms => now; }
    env.keyOff(); 320::ms => now;
}

// ---------- synth con trémolo: onda cuadrada suave, filtrada, con trémolo y vibrato marcados
fun void synth(float f, float vel, dur largo)
{
    SqrOsc a => LPF lp => ADSR env => Gain trem => Gain out => mezcla;
    TriOsc b => lp;
    SinOsc vib => Gain prof; prof => a; prof => b; 2 => a.sync => b.sync;
    SinOsc lfo => blackhole;
    f => a.freq; f * 0.5 => b.freq;
    5.0 => vib.freq; f * (Math.pow(2, 25.0 / 1200.0) - 1) => prof.gain;
    6.5 => lfo.freq;
    f * 4 => lp.freq; 1.5 => lp.Q;
    0.10 * vel => out.gain;
    env.set(150::ms, 100::ms, 0.85, 400::ms); env.keyOn();
    now + largo => time fin;
    while (now < fin) { 0.5 + 0.5 * lfo.last() => trem.gain; 2::ms => now; }
    env.keyOff(); 420::ms => now;
}

// ---------- campanas (STK TubeBell): un grupo de voces que se van turnando
TubeBell campana[12];
Gain busCampana => mezcla;
for (0 => int i; i < campana.size(); i++) campana[i] => busCampana;
0 => int turno;
fun void golpe(float f, float vel)
{
    campana[turno] @=> TubeBell c;
    (turno + 1) % campana.size() => turno;
    f => c.freq;
    vel => c.noteOn;
}

fun void tocarCuerdas(Partitura p, float tremHz, float vibCents)
{
    for (0 => int i; i < p.nota.size(); i++)
    {
        if (p.inicio[i] >= HASTA) break;
        (p.inicio[i])::second + t0 - now => dur espera;
        if (espera > 0::second) espera => now;
        spork ~ cuerda(Std.mtof(p.nota[i]), p.fuerza[i], p.duracion[i]::second, tremHz, vibCents);
    }
}
fun void tocarSynth(Partitura p)
{
    for (0 => int i; i < p.nota.size(); i++)
    {
        if (p.inicio[i] >= HASTA) break;
        (p.inicio[i])::second + t0 - now => dur espera;
        if (espera > 0::second) espera => now;
        // solo la nota de arriba de cada acorde (la melodía C5 -> B4 -> D5)
        if (i + 1 < p.nota.size() && Math.fabs(p.inicio[i + 1] - p.inicio[i]) < 0.01 && p.nota[i + 1] > p.nota[i]) continue;
        spork ~ synth(Std.mtof(p.nota[i]), 1.0, p.duracion[i]::second);
    }
}
fun void tocarCampanas(Partitura p, float ganancia)
{
    for (0 => int i; i < p.nota.size(); i++)
    {
        if (p.inicio[i] >= HASTA) break;
        (p.inicio[i])::second + t0 - now => dur espera;
        if (espera > 0::second) espera => now;
        golpe(Std.mtof(p.nota[i]), Math.min(1.0, p.fuerza[i] * ganancia));
    }
}

now => time t0;
if (capa == "cuerdas" || capa == "mezcla") spork ~ tocarCuerdas(leer("tremstrings"), 11.0, 12.0);
if (capa == "tubulares" || capa == "mezcla") { 0.5 => busCampana.gain; spork ~ tocarCampanas(leer("tubularbells"), 1.2); }
if (capa == "iglesia" || capa == "mezcla") spork ~ tocarCampanas(leer("churchbells"), 1.0);
if (capa == "synth") spork ~ tocarSynth(leer("tremstrings"));
(HASTA + 2.0)::second => now;
w.closeFile();
<<< "listo:", capa >>>;
