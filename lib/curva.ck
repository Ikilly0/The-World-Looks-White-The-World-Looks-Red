// =====================================================================
//  CURVA: un valor que cambia de a poco con el tiempo de la obra
//  (puntos tiempo/valor, unidos en línea recta; 0 fuera de los puntos).
//  El ejemplo la aplica cada 5 ms. Cada tipo de curva decide qué hace con el
//  valor (intensidad del zumbido, volumen del Sol agudo...).
// =====================================================================
public class Curva
{
    float t[0];
    float v[0];
    0.0 => float ahora;          // segundo de la obra (lo pone el ejemplo antes de aplicar)

    fun void punto(float tt, float vv) { t << tt; v << vv; }
    fun float ultimo() { return t.size() > 0 ? t[t.size() - 1] : 0.0; }

    fun float en(float x)
    {
        if (t.size() == 0 || x < t[0] || x > t[t.size() - 1]) return 0.0;
        for (1 => int i; i < t.size(); i++)
            if (x <= t[i])
            {
                if (t[i] <= t[i-1]) return v[i];
                return v[i-1] + (v[i] - v[i-1]) * (x - t[i-1]) / (t[i] - t[i-1]);
            }
        return v[v.size() - 1];
    }

    fun void aplicar(float x) {}   // lo define cada tipo de curva
    fun void apagar() {}
}
