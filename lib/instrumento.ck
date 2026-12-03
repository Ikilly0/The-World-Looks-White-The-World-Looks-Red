// =====================================================================
//  INSTRUMENTO: lo que tienen en común todos los instrumentos de la app.
//  Cada instrumento (Organo, Violin, ...) hereda de esta clase, así la
//  pantalla de tocar funciona igual con cualquiera.
// =====================================================================
public class Instrumento
{
    fun void notaOn(int nota, float vel) {}
    fun void notaOff(int nota) {}
    fun void todoOff() {}
    fun void volumen(float v) {}
    fun void conectar(UGen destino) {}
}
