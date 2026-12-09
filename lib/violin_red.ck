// =====================================================================
//  VIOLÍN de Red (2026-12-09). Toca partituras/red_violin.txt (la línea en octavas de 0:42 y 3:33 que
//  Álvaro reconoció como el violín, más el resto de la pista "Violin").
//  Dos capas de muestras de VSCO (CC0), elegidas midiendo la línea del stem "other":
//    - violín solista con vibrato (muestras/violin_red_solista, agudos +7 dB): el cuerpo que se sostiene;
//    - spiccato de sección (muestras/violin_red_spic): el ataque de cada nota.
// =====================================================================
@import "muestreador.ck"

public class ViolinRed extends Instrumento
{
    // ------------------------- AJUSTES -----------------------------------
    0.45 => float NIVEL_SPIC;    // ataque, respecto al solista
    6000.0 => float CORTE;       // pasa-bajos suave (medido: 6000 Hz quedó más cerca del original que 3500 o 4500)
    // ----------------------------------------------------------------------
    Muestreador solista; Muestreador spic;
    LPF lpI; LPF lpD; Gain outI; Gain outD;
    lpI => outI; lpD => outD; CORTE => lpI.freq => lpD.freq; 0.707 => lpI.Q => lpD.Q;
    solista.limIzq => lpI; solista.limDer => lpD; spic.limIzq => lpI; spic.limDer => lpD;
    0 => int cargado;
    0.03 => solista.ataqueSeg; 0.30 => solista.releaseSeg; solista.eco(0.25, 0.16, 0.08); solista.cantidadSala(0.10);
    0.002 => spic.ataqueSeg; 0.15 => spic.releaseSeg; spic.eco(0.25, 0.16, 0.08); spic.cantidadSala(0.10);
    volumen(1.0);

    fun int cargar(string raizMuestras)
    {
        solista.cargar(raizMuestras + "violin_red_solista/") => int a;
        spic.cargar(raizMuestras + "violin_red_spic/") => int b;
        (a > 0 && b > 0) => cargado;
        return cargado;
    }
    fun void conectar(UGen destino)
    {
        if (destino.channels() >= 2) { outI => destino.chan(0); outD => destino.chan(1); }
        else { outI => destino; outD => destino; }
    }
    fun void corte(float hz) { hz => CORTE => lpI.freq => lpD.freq; }
    fun void volumen(float v) { solista.volumen(v); spic.volumen(v * NIVEL_SPIC); }
    fun void notaOn(int nota, float vel) { solista.notaOn(nota, vel); spic.notaOn(nota, vel); }
    fun void notaOff(int nota) { solista.notaOff(nota); spic.notaOff(nota); }
    fun void todoOff() { solista.todoOff(); spic.todoOff(); }
}
