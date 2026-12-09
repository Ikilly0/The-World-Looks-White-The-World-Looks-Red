// =====================================================================
//  BATERÍA DE RED "TAL CUAL" (pedido de Álvaro, 2026-12-09: el MIDI de batería está malo;
//  que se toquen las secciones de la batería original). Como la guitarra original y el
//  zumbido: cada nota de la partitura (partituras/red_bateria_tramos.txt, una por compás)
//  abre el trozo de la grabación (stem de RipX, muestras/bateria_original/bateria_red.wav)
//  que suena en ese compás, y al soltarse todas se cierra.
//  Tres modos, elegidos al escoger el instrumento:
//    0 = batería + platillos (todo), 1 = solo batería (sin agudos), 2 = solo platillos (solo agudos).
//  La separación es un filtro de cruce en CORTE Hz (Linkwitz-Riley de 4.º orden): los platillos viven
//  arriba y bombo/caja/toms abajo, pero no es perfecta (el chasquido de la caja tiene agudos).
// =====================================================================
@import "instrumento.ck"

public class BateriaOriginal extends Instrumento
{
    0.058 => float DESFASE;            // segundo de la canción = segundo de la partitura de Red + 0,058
    0.004 => float ATAQUE;
    0.08 => float SOLTAR;
    0.03 => float TOLERANCIA;
    4500.0 => float CORTE;

    SndBuf buf; 0 => buf.rate;         // mono (32 kHz): la batería casi no tiene estéreo (L/R 0,89); así pesa 25 MB y va en GitHub
    // cada canal: bajos (2 LPF en serie = LR4) y altos (2 HPF en serie = LR4)
    buf => Gain gI => LPF bI1 => LPF bI2 => Gain bajosI => ADSR envI => Gain outI;
    gI => HPF aI1 => HPF aI2 => Gain altosI => envI;
    buf => Gain gD => LPF bD1 => LPF bD2 => Gain bajosD => ADSR envD => Gain outD;
    gD => HPF aD1 => HPF aD2 => Gain altosD => envD;
    0 => gI.gain => gD.gain;           // un SndBuf detenido entrega su muestra actual (DC): mudo cuando no suena
    0 => int modo;
    0 => int cargado;
    48000.0 => float srArchivo;
    0.0 => float tNota;
    int veces[128];
    0 => int activas;
    0 => int generacion;
    filtros();
    ponerModo(0);
    volumen(1.0);

    fun void filtros()
    {
        CORTE => bI1.freq => bI2.freq => bD1.freq => bD2.freq => aI1.freq => aI2.freq => aD1.freq => aD2.freq;
        0.707 => bI1.Q => bI2.Q => bD1.Q => bD2.Q => aI1.Q => aI2.Q => aD1.Q => aD2.Q;
    }
    fun void ponerModo(int m)
    {
        m => modo;
        (m == 2 ? 0.0 : 1.0) => bajosI.gain => bajosD.gain;
        (m == 1 ? 0.0 : 1.0) => altosI.gain => altosD.gain;
    }
    fun int cargar(string ruta)
    {
        FileIO f;
        if (!f.open(ruta, FileIO.READ)) { <<< "BateriaOriginal: no encuentro", ruta, "(se usa la batería sintetizada)" >>>; return 0; }
        f.close();
        ruta => buf.read; buf.samples() > 0 => cargado; 0 => buf.rate;
        if (cargado) buf.samples() / (buf.length() / second) => srArchivo;   // la frecuencia del archivo (32 kHz)
        return cargado;
    }
    fun void conectar(UGen destino)
    {
        if (destino.channels() >= 2) { outI => destino.chan(0); outD => destino.chan(1); }
        else { outI => destino; outD => destino; }
    }
    fun void volumen(float v) { v => outI.gain => outD.gain; }
    fun void tiempo(float segundos) { segundos => tNota; }

    fun void notaOn(int nota, float vel)
    {
        if (!cargado || nota < 0 || nota > 127) return;
        ((tNota + DESFASE) * srArchivo) $ int => int pos;
        if (pos < 0) 0 => pos;
        if (pos >= buf.samples()) return;
        veces[nota]++; activas++;
        if (activas == 1 || buf.rate() == 0 || Std.fabs((buf.pos() - pos) / srArchivo) > TOLERANCIA)
        {
            generacion++;
            pos => buf.pos; 1 => buf.rate; 1 => gI.gain => gD.gain;
            envI.set(ATAQUE::second, 1::ms, 1.0, SOLTAR::second); envD.set(ATAQUE::second, 1::ms, 1.0, SOLTAR::second);
            envI.keyOn(); envD.keyOn();
        }
    }
    // cuenta las veces: si un compás termina justo cuando empieza el siguiente, el orden de los avisos no importa
    fun void notaOff(int nota)
    {
        if (nota < 0 || nota > 127 || veces[nota] <= 0) return;
        veces[nota]--; activas--;
        if (activas <= 0) { 0 => activas; envI.keyOff(); envD.keyOff(); spork ~ detener(generacion); }
    }
    fun void detener(int g)
    {
        (SOLTAR + 0.02)::second => now;
        if (g == generacion && activas == 0) { 0 => buf.rate; 0 => gI.gain => gD.gain; }
    }
    fun void todoOff()
    {
        for (0 => int n; n < 128; n++) 0 => veces[n];
        0 => activas; envI.keyOff(); envD.keyOff(); spork ~ detener(generacion);
    }
}
