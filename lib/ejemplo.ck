// =====================================================================
//  EJEMPLO: toca la obra completa "de forma perfecta" con los instrumentos
//  de la app y sus partituras (lo que ya está hecho). Lo que todavía no tiene
//  partitura (violín de White) no suena. El zumbido y el Sol agudo siguen
//  curvas (entran y salen de a poco).
//  Cada parte = un instrumento + su partitura + desde qué segundo de la obra
//  empieza (White en 0, Red cuando White termina).
// =====================================================================
@import "instrumento.ck"
@import "partitura.ck"
@import "curva.ck"

public class Ejemplo
{
    Instrumento @ inst[0];
    Partitura @ part[0];
    float desfase[0];
    Curva @ curvas[0];           // sonidos que entran y salen de a poco (zumbido, Sol agudo)
    0.0 => float largo;          // segundos que dura todo
    0 => int gen;                // cambia al detener: corta lo que estaba sonando
    0 => int sonando;
    time t0;                     // momento que corresponde al segundo 0 de la obra
    0.0 => float tDetenido;
    // volumen general (dac.gain) por tramo: en Red suenan 6 instrumentos juntos y saturarían
    float nivelT[0]; float nivelV[0];
    // dónde se aplica el volumen general: dac (por defecto) o, en la app, la etapa "general" antes del limitador final
    dac @=> UGen @ destinoNivel;

    fun void agregar(Instrumento @ i, Partitura @ p, float desdeSeg)
    {
        inst << i; part << p; desfase << desdeSeg;
        Math.max(largo, desdeSeg + p.largo) => largo;
    }

    fun void agregarCurva(Curva @ c)
    {
        curvas << c;
        Math.max(largo, c.ultimo()) => largo;
    }

    // desde el segundo t de la obra, el volumen general es v (se aplica a dac.gain mientras suena el ejemplo)
    fun void nivel(float t, float v) { nivelT << t; nivelV << v; }
    fun float nivelEn(float t)
    {
        1.0 => float v;
        for (0 => int i; i < nivelT.size(); i++) if (t >= nivelT[i]) nivelV[i] => v;
        return v;
    }

    // segundo de la obra que está sonando
    fun float tiempo()
    {
        if (!sonando) return tDetenido;
        return (now - t0) / second;
    }

    fun void tocar(float desdeSeg)
    {
        detener();
        1 => sonando;
        now - desdeSeg::second => t0;
        for (0 => int k; k < inst.size(); k++) spork ~ tocarParte(k, gen, desdeSeg);
        spork ~ esperarFin(gen);
        spork ~ seguirNivel(gen);
        if (curvas.size() > 0) spork ~ seguirCurvas(gen);
    }

    fun void detener()
    {
        if (sonando) tiempo() => tDetenido;
        gen++;
        0 => sonando;
        for (0 => int k; k < inst.size(); k++) inst[k].todoOff();
        for (0 => int k; k < curvas.size(); k++) curvas[k].apagar();
        spork ~ volverNivel(gen);
    }

    // cambia dac.gain de a poco (sin clics) según el tramo de la obra
    fun void seguirNivel(int g)
    {
        destinoNivel.gain() => float actual;
        while (g == gen)
        {
            // un pelito antes (30 ms) y rápido (~15 ms): al pasar a Red ya está bajo (si no, el primer golpe de Red saturaba).
            // 2026-12-09: Red entra de golpe justo cuando se corta White; con 0,5 s de anticipación se apagaba el final del zumbido.
            nivelEn(tiempo() + 0.03) => float obj;
            actual + (obj - actual) * 0.3 => actual;
            actual => destinoNivel.gain;
            5::ms => now;
        }
    }
    fun void seguirCurvas(int g)
    {
        while (g == gen)
        {
            tiempo() => float x;
            for (0 => int k; k < curvas.size(); k++) { x => curvas[k].ahora; curvas[k].aplicar(curvas[k].en(x)); }
            5::ms => now;
        }
    }

    // al detener, el volumen general vuelve a 1 cuando ya se apagaron las colas
    fun void volverNivel(int g)
    {
        1.5::second => now;
        if (g == gen && !sonando) 1.0 => destinoNivel.gain;
    }

    fun void tocarParte(int k, int g, float desdeSeg)
    {
        inst[k] @=> Instrumento @ ins;
        part[k] @=> Partitura @ p;
        desfase[k] => float off;
        for (0 => int i; i < p.nota.size(); i++)
        {
            off + p.inicio[i] => float a;
            if (a < desdeSeg) continue;
            (t0 + a::second) - now => dur espera;
            if (espera > 0::samp) espera => now;
            if (g != gen) return;
            ins.tiempo(p.inicio[i]);                 // la guitarra original de Red lo usa
            ins.notaOn(p.nota[i], p.fuerza[i]);
            spork ~ apagar(ins, p.nota[i], p.duracion[i], g);
        }
    }

    fun void apagar(Instrumento @ ins, int nota, float durSeg, int g)
    {
        durSeg::second => now;
        if (g == gen) ins.notaOff(nota);
    }

    fun void esperarFin(int g)
    {
        (t0 + (largo + 3.0)::second) - now => dur espera;
        if (espera > 0::samp) espera => now;
        if (g == gen) { detener(); 0.0 => tDetenido; }
    }
}
