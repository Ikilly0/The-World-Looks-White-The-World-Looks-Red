// =====================================================================
//  GUITARRA ORIGINAL DE RED (elegida por Álvaro, 2026-12-09)
//  Toca la guitarra de la grabación original "tal cual" (stem de RipX,
//  muestras/guitarra_original/guitarra_red.wav), como el zumbido de White:
//  cada nota de la partitura abre el trozo de la grabación que suena en ese
//  momento de la canción, y al soltarse todas las notas se cierra.
//  El tiempo lo avisa quien toca (app o ejemplo) con tiempo(t) antes de notaOn.
//  Sin el archivo, cargado queda en 0 y la app usa la guitarra sintetizada.
// =====================================================================
@import "instrumento.ck"

public class GuitarraOriginal extends Instrumento
{
    0.058 => float DESFASE;            // segundo de la canción = segundo de la partitura de Red + 0,058
    0.004 => float ATAQUE;             // s
    0.06 => float SOLTAR;              // s
    0.03 => float TOLERANCIA;          // si ya suena y la posición se corrió más que esto, se vuelve a ubicar

    SndBuf2 buf;
    buf.chan(0) => Gain gI => ADSR envI => Gain outI;
    buf.chan(1) => Gain gD => ADSR envD => Gain outD;
    0 => buf.rate;
    0 => gI.gain => gD.gain;           // un SndBuf detenido entrega su muestra actual (DC): mudo cuando no suena
    0 => int cargado;
    48000.0 => float srArchivo;
    0.0 => float tNota;
    int sonando[128];
    0 => int activas;
    0 => int generacion;
    volumen(1.0);

    fun int cargar(string ruta)
    {
        FileIO f;
        if (!f.open(ruta, FileIO.READ)) { <<< "GuitarraOriginal: no encuentro", ruta, "(se usa la guitarra sintetizada)" >>>; return 0; }
        f.close();
        ruta => buf.read;
        buf.samples() > 0 => cargado;
        0 => buf.rate;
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
        if (!sonando[nota]) { 1 => sonando[nota]; activas++; }
        if (activas == 1 || buf.rate() == 0 || Std.fabs((buf.pos() - pos) / srArchivo) > TOLERANCIA)
        {
            generacion++;
            pos => buf.pos; 1 => buf.rate;
            1 => gI.gain => gD.gain;
            envI.set(ATAQUE::second, 1::ms, 1.0, SOLTAR::second); envD.set(ATAQUE::second, 1::ms, 1.0, SOLTAR::second);
            envI.keyOn(); envD.keyOn();
        }
    }
    fun void notaOff(int nota)
    {
        if (nota < 0 || nota > 127 || !sonando[nota]) return;
        0 => sonando[nota]; activas--;
        if (activas <= 0) { 0 => activas; envI.keyOff(); envD.keyOff(); spork ~ detener(generacion); }
    }
    fun void detener(int g)
    {
        (SOLTAR + 0.02)::second => now;
        if (g == generacion && activas == 0) { 0 => buf.rate; 0 => gI.gain => gD.gain; }
    }
    fun void todoOff()
    {
        for (0 => int n; n < 128; n++) 0 => sonando[n];
        0 => activas; envI.keyOff(); envD.keyOff(); spork ~ detener(generacion);
    }
}
