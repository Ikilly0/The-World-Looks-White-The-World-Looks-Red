// =====================================================================
//  ÓRGANO DE IGLESIA (síntesis aditiva, como los registros de un órgano)
//  Timbre medido de la referencia elegida en FL Studio (órgano 2):
//   - solo octavas y quintas de la nota (armónicos 1 2 3 4 6 8 10 12 16 ...),
//     con "mixturas" brillantes hasta el armónico 40;
//   - afinación muy estable (sin chorus que desafine);
//   - el ancho estéreo sale de tubos propios en cada lado, apenas desafinados;
//   - segunda capa de tubos que "laten": la nota se mueve por dentro;
//   - refuerzo de graves, una sala y un compresor.
//  Todo generado aquí: no usa audio de FL.
// =====================================================================

@import "instrumento.ck"

class TuboOrgano
{
    // armónico (multiplicador de frecuencia) de cada tubo
    [1.0, 2.0, 3.0, 4.0, 6.0, 8.0, 10.0, 12.0, 13.0, 14.0, 16.0, 20.0, 24.0, 32.0, 40.0] @=> float armonicos[];

    // volumen en dB de cada armónico según el registro (medido nota por nota en la
    // referencia). Para notas entremedio se interpola entre las filas vecinas.
    [48, 55, 60, 63, 67, 72, 79] @=> int notasTabla[];
    [[0.0, -9.0, -10.0, -4.0, -12.0,  -8.0, -22.0, -20.0, -44.0, -39.0, -22.0, -40.0, -29.0, -22.0, -38.0],
     [0.0,  0.0, -18.0, -5.0, -14.0, -11.0, -26.0, -22.0, -45.0, -39.0, -21.0, -36.0, -23.0, -25.0, -44.0],
     [0.0,  1.0,  -6.0,  0.0,  -5.0,  -7.0, -22.0, -21.0, -39.0, -36.0, -12.0, -35.0, -20.0, -25.0, -38.0],
     [0.0, -2.0,  -9.0, -1.0, -11.0,  -6.0, -24.0, -20.0, -44.0, -39.0, -20.0, -39.0, -29.0, -28.0, -42.0],
     [0.0, -4.0, -14.0, -5.0, -13.0, -14.0, -22.0, -23.0, -46.0, -45.0, -19.0, -44.0, -28.0, -30.0, -41.0],
     [0.0,  4.0,  -6.0, -2.0, -10.0,  -4.0, -20.0, -18.0, -39.0, -37.0, -14.0, -37.0, -25.0, -22.0, -40.0],
     [0.0,  4.0,  -6.0, -1.0,  -6.0,  -2.0, -22.0, -15.0, -39.0, -37.0, -14.0, -36.0, -22.0, -22.0, -40.0]] @=> float tabla[][];

    fun float decibeles(int nota, int i)
    {
        if (nota <= notasTabla[0]) return tabla[0][i];
        notasTabla.size() - 1 => int u;
        if (nota >= notasTabla[u]) return tabla[u][i];
        0 => int j;
        while (notasTabla[j + 1] < nota) j++;
        (nota - notasTabla[j]) $ float / (notasTabla[j + 1] - notasTabla[j]) => float k;
        return tabla[j][i] + k * (tabla[j + 1][i] - tabla[j][i]);
    }

    // cada lado tiene sus propios tubos, apenas desafinados entre sí (1-3 cents):
    // así izquierda y derecha suenan como dos fuentes. Además cada lado tiene una
    // segunda capa más suave y desafinada 2-6 cents: los tubos "laten" entre sí y
    // la nota se mueve por dentro, como en la referencia.
    SinOsc izq[15];  SinOsc izq2[15];
    SinOsc der[15];  SinOsc der2[15];
    Gain sumaIzq => ADSR envIzq => Gain outIzq;
    Gain sumaDer => ADSR envDer => Gain outDer;
    0.6 => float CAPA2;

    0.058 => sumaIzq.gain => sumaDer.gain;
    // 2026-12-09 (Álvaro: "el órgano se rompe, suena saturado"): no era volumen sino PROCESADOR (60 osciladores por nota;
    // en Macs más lentos el audio no alcanzaba y sonaba a estática). Se quitan los tubos que casi no se oyen:
    //  - los armónicos 13, 14, 20 y 40 (−35 a −46 dB bajo la nota);
    //  - la segunda capa (la que "late") de los armónicos débiles: queda en 1 2 3 4 6 8 16, que son los que se oyen latir.
    // A los que pierden la segunda capa se les sube la primera (×1,17 = la misma energía). 60 → 36 osciladores por nota.
    [1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 1, 0, 1, 1, 0] @=> int usar[];
    [1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0] @=> int usarCapa2[];
    for (0 => int i; i < izq.size(); i++)
    {
        if (!usar[i]) continue;
        izq[i] => sumaIzq; der[i] => sumaDer;
        if (usarCapa2[i]) { izq2[i] => sumaIzq; der2[i] => sumaDer; }
    }
    Math.sqrt(1.0 + CAPA2 * CAPA2) => float SIN_CAPA2;
    envIzq.set(20::ms, 80::ms, 0.85, 250::ms);
    envDer.set(20::ms, 80::ms, 0.85, 250::ms);

    fun float desafinar(float f, float cents) { return f * Math.pow(2, cents / 1200.0); }
    fun float azar(float a, float b) { return Math.random2f(a, b) * (Math.random2(0, 1) * 2 - 1); }

    fun void on(int nota, float vel)
    {
        Std.mtof(nota) => float f;
        for (0 => int i; i < izq.size(); i++)
        {
            if (!usar[i]) continue;
            f * armonicos[i] => float fa;
            azar(0.5, 1.5) => float c;
            desafinar(fa, -c) => izq[i].freq;
            desafinar(fa,  c) => der[i].freq;
            desafinar(fa, -c + azar(2.0, 6.0)) => izq2[i].freq;
            desafinar(fa,  c + azar(2.0, 6.0)) => der2[i].freq;
            Math.random2f(0, 1) => izq[i].phase;  Math.random2f(0, 1) => izq2[i].phase;
            Math.random2f(0, 1) => der[i].phase;  Math.random2f(0, 1) => der2[i].phase;
            // sobre ~19 kHz no hay tubos (la referencia llega hasta ahí)
            0.0 => float g;
            if (fa < 19000) Math.dbtorms(100 + decibeles(nota, i)) => g;
            if (!usarCapa2[i]) g * SIN_CAPA2 => g;
            g => izq[i].gain => der[i].gain;
            g * CAPA2 => izq2[i].gain => der2[i].gain;
        }
        // responde a la fuerza (velocity) como la referencia
        Math.pow(vel, 1.5) => outIzq.gain => outDer.gain;
        envIzq.keyOn(); envDer.keyOn();
    }

    fun void off() { envIzq.keyOff(); envDer.keyOff(); }

    fun dur cola() { return 300::ms; }
}

public class Organo extends Instrumento
{
    // notas (izq/der) -> refuerzo de graves -> sala -> compresor -> salida estéreo
    Gain salidaIzq => Gain mezclaIzq;  Gain salidaDer => Gain mezclaDer;
    // "pecho": un poco más de graves (bajo ~140 Hz), como en la referencia
    salidaIzq => LPF graveIzq => mezclaIzq;  salidaDer => LPF graveDer => mezclaDer;
    140 => graveIzq.freq => graveDer.freq;
    0.7 => graveIzq.gain => graveDer.gain;
    mezclaIzq => NRev salaIzq => Gain izq;
    mezclaDer => NRev salaDer => Gain der;
    0.09 => salaIzq.mix => salaDer.mix;
    // un poco de cada lado en el otro: ancho como el de la referencia
    salaDer => Gain cruceDer => izq;  salaIzq => Gain cruceIzq => der;
    0.15 => cruceDer.gain => cruceIzq.gain;
    0.8 => izq.gain => der.gain;
    // compresor: empareja notas sueltas, acordes y arpegio (como el de la referencia)
    izq => Dyno compIzq => Gain finIzq;
    der => Dyno compDer => Gain finDer;
    compIzq.compress(); compDer.compress();
    0.08 => compIzq.thresh => compDer.thresh;
    0.35 => compIzq.slopeAbove => compDer.slopeAbove;
    5::ms => compIzq.attackTime => compDer.attackTime;
    200::ms => compIzq.releaseTime => compDer.releaseTime;
    3.9 => finIzq.gain => finDer.gain;
    // limitador al final: evita que los ataques de acordes grandes se saturen
    finIzq => Dyno limIzq;  finDer => Dyno limDer;
    limIzq.limit(); limDer.limit();
    0.85 => limIzq.thresh => limDer.thresh;
    1::ms => limIzq.attackTime => limDer.attackTime;

    // voces creadas una sola vez y reutilizadas. Importa en ChucK: una voz creada
    // por un proceso que termina se desconecta de golpe (click). Además así no
    // se crea nada al tocar, y responde más rápido.
    24 => int VOCES;
    TuboOrgano voz[VOCES];
    int notaDeVoz[VOCES];          // nota que toca cada voz (-1 = libre)
    int conectada[VOCES];
    time finApagado[VOCES];        // cuándo termina de apagarse una voz soltada
    time inicio[VOCES];
    int vozDeNota[128];
    int vecesNota[128];            // encendidas sin apagar de cada nota (ver notaOff)
    for (0 => int i; i < VOCES; i++) { -1 => notaDeVoz[i]; now => finApagado[i]; }
    for (0 => int n; n < 128; n++) -1 => vozDeNota[n];
    spork ~ limpiar();

    // volumen general del órgano (0 a 1.5)
    fun void volumen(float v) { v => limIzq.gain => limDer.gain; }

    fun void conectar(UGen destino)
    {
        if (destino.channels() >= 2) { limIzq => destino.chan(0); limDer => destino.chan(1); }
        else { limIzq => destino; limDer => destino; }
    }

    // una voz libre que ya terminó de apagarse; si no hay, la que lleva más tiempo
    fun int buscarVoz()
    {
        -1 => int mejor;
        for (0 => int i; i < VOCES; i++)
            if (notaDeVoz[i] < 0 && now >= finApagado[i]) return i;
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
        vecesNota[nota]++;
        if (vozDeNota[nota] >= 0) soltarVoz(nota);      // la misma nota otra vez: la anterior se suelta
        buscarVoz() => int i;
        if (notaDeVoz[i] >= 0) -1 => vozDeNota[notaDeVoz[i]];
        if (!conectada[i]) { voz[i].outIzq => salidaIzq; voz[i].outDer => salidaDer; 1 => conectada[i]; }
        voz[i].on(nota, vel);
        nota => notaDeVoz[i];
        i => vozDeNota[nota];
        now => inicio[i];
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
        -1 => vozDeNota[nota];
        -1 => notaDeVoz[i];
        voz[i].off();
        now + voz[i].cola() => finApagado[i];
    }

    // desconecta las voces que ya se apagaron (así no gastan procesador)
    fun void limpiar()
    {
        while (true)
        {
            50::ms => now;
            for (0 => int i; i < VOCES; i++)
                if (conectada[i] && notaDeVoz[i] < 0 && now >= finApagado[i])
                {
                    voz[i].outIzq =< salidaIzq; voz[i].outDer =< salidaDer;
                    0 => conectada[i];
                }
        }
    }

    fun void todoOff() { for (0 => int n; n < 128; n++) { 0 => vecesNota[n]; soltarVoz(n); } }
}
