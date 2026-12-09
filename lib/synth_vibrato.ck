// =====================================================================
//  SYNTH CON VIBRATO (la nota larga del comienzo de Red) = FAGOT SINTÉTICO
//  Álvaro eligió como sonido el "fagot en registro agudo con vibrato ancho"
//  (pruebas/probar_vientos.ck con DSoundFont "Iowa Bassoon") y pidió recrearlo
//  1:1 desde cero. Aquí no hay muestras: es síntesis aditiva (24 armónicos por
//  voz) con lo medido en esas grabaciones:
//   - dos timbres: notas hasta 61 = grabación de Do4 (afinada -13 cents);
//     notas desde 62 = grabación de Re#4 (-23 cents), igual que el sampler;
//   - cada armónico entra a su ritmo (35-180 ms) y además hay un ataque general
//     de 80 ms; al soltar se apaga en 0,3 s; cada nota nueva vuelve a atacar;
//   - un poquito de soplido y de temblor natural (±0,4 dB, ±3 cents);
//   - vibrato 5,5 Hz ±40 cents;
//   - mismos efectos del sampler: eco estéreo (0,25 s / 0,28 s, 30 %) + sala 0,15.
// =====================================================================
@import "instrumento.ck"

class VozFagot
{
    24 => int N;
    SinOsc h[N];
    Gain suma => ADSR env => Gain out;
    for (0 => int i; i < N; i++) { h[i] => suma; 0 => h[i].gain; }
    Noise soplo => BPF bpSoplo => Gain gSoplo => suma;
    900 => bpSoplo.freq; 0.6 => bpSoplo.Q; 0 => gSoplo.gain;
    env.set(80::ms, 1::ms, 1.0, 300::ms);

    float amp[N];        // amplitud final de cada armónico
    float tau[N];        // constante de tiempo de su ataque (s)
    float base;          // frecuencia de la nota (Hz, ya con la afinación del timbre)
    time t0;
    0 => int activa;

    fun void on(float f, float amps[], float taus[], float soplo, float vel)
    {
        f => base;
        for (0 => int i; i < N; i++)
        {
            amps[i] => amp[i]; taus[i] => tau[i];
            Math.random2f(0, 1) => h[i].phase;
        }
        soplo => gSoplo.gain;
        vel => out.gain;
        now => t0; 1 => activa;
        env.keyOn();
    }
    fun void off() { env.keyOff(); }

    // cada 2 ms: frecuencias con el vibrato y el ataque de cada armónico
    fun void actualizar(float factorPitch, float temblorVol)
    {
        (now - t0) / second => float t;
        base * factorPitch => float f;
        for (0 => int i; i < N; i++)
        {
            f * (i + 1) => float fh;
            if (fh > 19000) { 0 => h[i].gain; continue; }
            fh => h[i].freq;
            amp[i] * temblorVol * (1.0 - Math.exp(-t / tau[i])) => h[i].gain;
        }
    }
}

public class SynthVibrato extends Instrumento
{
    // ---- lo medido (dB respecto al armónico más fuerte) ----
    // grabación de Do4 (m_60): se usa para las notas hasta 61
    [-18.0, 0, -25, -33, -20, -34, -34, -34, -49, -49, -61, -48, -40, -46, -51, -49, -72, -57, -58, -57, -61, -59, -64, -64] @=> float DB_60[];
    [ 35.0, 128, 174, 75, 64, 134, 87, 128, 174, 139, 140, 140, 140, 140, 140, 140, 140, 140, 140, 140, 140, 140, 140, 140] @=> float ATQ_60[];  // ms hasta -3 dB
    -13.0 => float AFIN_60;
    // grabación de Re#4 (m_63): se usa para las notas desde 62
    [-13.0, 0, -15, -12, -27, -30, -31, -47, -40, -43, -51, -44, -39, -58, -54, -55, -58, -71, -66, -64, -65, -61, -61, -60] @=> float DB_63[];
    [ 52.0, 122, 46, 110, 104, 75, 122, 64, 139, 180, 130, 130, 130, 130, 130, 130, 130, 130, 130, 130, 130, 130, 130, 130] @=> float ATQ_63[];
    -23.0 => float AFIN_63;
    62 => int CORTE;                 // desde esta nota se usa el timbre de Re#4

    // ---- ajustes ----
    5.5 => float vibratoHz;
    40.0 => float vibratoCents;
    3.0 => float temblorCents;       // deriva lenta natural de la afinación
    0.4 => float temblorDb;          // y del volumen
    0.0018 => float nivelSoplo;      // soplido (ruido) muy suave, como en la grabación
    0.64 => float NIVEL;             // calibrado contra el render del sampler

    // ---- efectos: los mismos del Muestreador ----
    Gain busIzq; Gain busDer;
    busIzq => Gain secoIzq => Gain mezIzq; busDer => Gain secoDer => Gain mezDer;
    busIzq => Delay dIzq => Gain ecoIzq => mezIzq; dIzq => Gain fbIzq => dIzq;
    busDer => Delay dDer => Gain ecoDer => mezDer; dDer => Gain fbDer => dDer;
    1::second => dIzq.max => dDer.max;
    0.25::second => dIzq.delay; (0.25 * 1.13)::second => dDer.delay;
    0.16 => fbIzq.gain => fbDer.gain; 0.30 => ecoIzq.gain => ecoDer.gain;
    mezIzq => NRev salaIzq => Gain finIzq => Dyno limIzq;
    mezDer => NRev salaDer => Gain finDer => Dyno limDer;
    0.15 => salaIzq.mix => salaDer.mix;
    limIzq.limit(); limDer.limit(); 0.9 => limIzq.thresh => limDer.thresh;
    0.55 => finIzq.gain => finDer.gain;

    // voces creadas una sola vez (en ChucK, lo creado por un shred que termina se desconecta)
    3 => int VOCES;
    VozFagot voz[VOCES];
    int notaDeVoz[VOCES]; time inicioVoz[VOCES]; time finVoz[VOCES];
    for (0 => int i; i < VOCES; i++) { voz[i].out => busIzq; voz[i].out => busDer; -1 => notaDeVoz[i]; now => finVoz[i]; }

    0.0 => float fase;
    0.0 => float derivaC; 0.0 => float derivaObjC;
    0.0 => float derivaV; 0.0 => float derivaObjV;
    spork ~ control();

    fun void volumen(float v) { 0.55 * v => finIzq.gain => finDer.gain; }
    fun void cantidadSala(float m) { m => salaIzq.mix => salaDer.mix; }
    fun void conectar(UGen destino)
    {
        if (destino.channels() >= 2) { limIzq => destino.chan(0); limDer => destino.chan(1); }
        else { limIzq => destino; limDer => destino; }
    }

    fun int buscarVoz()
    {
        for (0 => int i; i < VOCES; i++) if (notaDeVoz[i] < 0 && now >= finVoz[i]) return i;
        0 => int mejor;
        for (1 => int i; i < VOCES; i++) if (inicioVoz[i] < inicioVoz[mejor]) i => mejor;
        return mejor;
    }

    fun void notaOn(int nota, float vel)
    {
        if (nota < 0 || nota > 127) return;
        notaOff(nota);
        buscarVoz() => int i;
        float amps[24]; float taus[24];
        (nota >= CORTE) => int alto;
        for (0 => int k; k < 24; k++)
        {
            NIVEL * Math.dbtorms(100 + (alto ? DB_63[k] : DB_60[k])) => amps[k];
            // tiempo hasta -3 dB -> constante de tiempo de una subida exponencial
            (alto ? ATQ_63[k] : ATQ_60[k]) / 1000.0 / 1.23 => taus[k];
        }
        Std.mtof(nota + (alto ? AFIN_63 : AFIN_60) / 100.0) => float f;
        voz[i].on(f, amps, taus, nivelSoplo, 0.2 + 0.8 * Math.min(1.0, vel));
        nota => notaDeVoz[i]; now => inicioVoz[i];
    }

    fun void notaOff(int nota)
    {
        for (0 => int i; i < VOCES; i++)
            if (notaDeVoz[i] == nota) { voz[i].off(); -1 => notaDeVoz[i]; now + 350::ms => finVoz[i]; }
    }
    fun void todoOff() { for (0 => int i; i < VOCES; i++) if (notaDeVoz[i] >= 0) notaOff(notaDeVoz[i]); }

    fun void control()
    {
        0 => int cuenta;
        while (true)
        {
            fase + 2 * Math.PI * vibratoHz * 0.002 => fase;
            if (fase > 2 * Math.PI) fase - 2 * Math.PI => fase;
            // deriva natural: un objetivo nuevo cada ~0,3 s, al que se llega de a poco
            if (cuenta % 150 == 0) { Math.random2f(-1, 1) * temblorCents => derivaObjC; Math.random2f(-1, 1) * temblorDb => derivaObjV; }
            derivaC + (derivaObjC - derivaC) * 0.01 => derivaC;
            derivaV + (derivaObjV - derivaV) * 0.01 => derivaV;
            Math.pow(2, (vibratoCents * Math.sin(fase) + derivaC) / 1200.0) => float fp;
            Math.dbtorms(100 + derivaV) => float tv;
            for (0 => int i; i < VOCES; i++) if (notaDeVoz[i] >= 0 || now < finVoz[i]) voz[i].actualizar(fp, tv);
            cuenta++;
            2::ms => now;
        }
    }
}
