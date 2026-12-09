// =====================================================================
//  ZUMBIDO (Menacing Hum): el que eligió Álvaro el 2026-11-20 en la app Python,
//  "Separado - ZUMBIDO GRAVE solo (de la cancion)": el zumbido grave de
//  The World Looks White tal cual suena en la canción, sin el metalófono.
//  Se toca igual que en la app Python (HumVoice):
//   - desde el silencio parte en el segundo 9 del archivo y sube como en la canción;
//   - al llegar al final de su parte más fuerte repite ese tramo, sin cortes;
//   - la nota la cambia como un sampler (más rápido/lento); en Do1 suena tal cual;
//   - volumen = intensidad² (50 % = -12 dB), suavizado 50 ms; al quedar en silencio
//     vuelve a empezar desde el segundo 9 la próxima vez.
//  Muestras: muestras/zumbido/ (herramientas/armar_zumbido.py). Es un trozo de la
//  grabación original: no va en GitHub (.gitignore) salvo que Álvaro lo decida.
//  Si no están, suena un zumbido sintético simple para que la app funcione igual.
// =====================================================================
public class Zumbido
{
    // cada lector con su propio volumen: un SndBuf detenido (rate 0) sigue entregando su muestra actual (DC)
    SndBuf entrada => Gain gEntrada => Gain voz => Gain master;
    SndBuf bucle => Gain gBucle => voz;
    0 => gEntrada.gain => gBucle.gain;
    // respaldo sin muestras: dos senos graves
    SinOsc r1 => Gain respaldo => voz; SinOsc r2 => respaldo;
    0 => respaldo.gain;
    0 => entrada.loop; 1 => bucle.loop;
    0 => entrada.rate => bucle.rate;
    0.0 => voz.gain;
    1.6 => master.gain;

    48000.0 => float SR_ARCHIVO; // frecuencia de muestreo de entrada.wav / bucle.wav
    24 => int notaOriginal;    // el archivo está en Do1
    1.0 => float nivelArchivo;
    24 => int nota;
    0 => int cargado;
    0 => int etapa;            // 0 en silencio, 1 sonando la entrada, 2 repitiendo el bucle
    0.0 => float objetivo;     // intensidad pedida (0..1)
    0.0 => float actual;       // intensidad suavizada

    fun void conectar(UGen destino) { master => destino; }

    fun int cargar(string carpeta)
    {
        FileIO f;
        if (!f.open(carpeta + "info.txt", FileIO.READ)) { <<< "Zumbido: no encuentro", carpeta + "info.txt", "(suena el de respaldo)" >>>; return 0; }
        StringTokenizer tok; tok.set(f.readLine()); f.close();
        Std.atoi(tok.next()) => notaOriginal;
        Std.atof(tok.next()) => nivelArchivo;
        carpeta + "entrada.wav" => entrada.read;
        carpeta + "bucle.wav" => bucle.read;
        0 => entrada.rate => bucle.rate;
        1 => cargado;
        return 1;
    }

    fun float velocidad() { return Math.pow(2, (nota - notaOriginal) / 12.0); }

    fun void cambiarNota(int n)
    {
        n => nota;
        if (etapa == 1) velocidad() => entrada.rate;
        if (etapa == 2) velocidad() => bucle.rate;
        Std.mtof(n) => r1.freq; Std.mtof(n) * 2 => r2.freq;
    }

    fun void intensidad(float v) { Math.max(0.0, Math.min(1.0, v)) => objetivo; }
    // 1 = al nacer desde el silencio parte directo en el bucle (ya fuerte), sin la entrada que crece
    // (las "ondas" del final de White). 0 = normal.
    0 => int soloBucle;

    // corre en su propio shred
    fun void motor()
    {
        cambiarNota(nota);
        1.0 - Math.exp(-1.0 / 50.0) => float k;          // 50 ms, en pasos de 1 ms
        while (true)
        {
            actual + (objetivo - actual) * k => actual;
            if (cargado)
            {
                if (etapa == 0 && objetivo > 0 && soloBucle)
                {
                    0 => bucle.pos; velocidad() => bucle.rate; 1 => gBucle.gain; 0 => gEntrada.gain; 0 => entrada.rate; 2 => etapa;
                }
                if (etapa == 0 && objetivo > 0)
                {
                    0 => entrada.pos; velocidad() => entrada.rate; 1 => gEntrada.gain; 0 => gBucle.gain; 0 => bucle.rate; 1 => etapa;
                }
                if (etapa == 1)
                {
                    // cuando se acaba la entrada, el bucle sigue justo en la muestra siguiente
                    // (en muestras de salida: los archivos están a 48 kHz y ChucK puede correr a otra frecuencia)
                    (entrada.samples() - entrada.pos()) / (velocidad() * SR_ARCHIVO / (second / samp)) => float quedan;
                    if (quedan <= 96)
                    {
                        if (quedan > 0) quedan::samp => now;
                        0 => bucle.pos; velocidad() => bucle.rate; 1 => gBucle.gain;
                        // la entrada se manda al final (ahí entrega 0): con rate 0 se quedaría pegada en su último valor
                        entrada.samples() => entrada.pos; 0 => gEntrada.gain; 0 => entrada.rate; 2 => etapa;
                    }
                }
                if (etapa > 0 && objetivo == 0 && actual < 0.0001)
                {
                    0 => entrada.rate => bucle.rate; 0 => gEntrada.gain => gBucle.gain; 0 => etapa;   // la próxima vez parte de nuevo en el segundo 9
                }
                actual * actual * nivelArchivo => voz.gain;
            }
            else
            {
                0.08 => respaldo.gain;   // mismo nivel (RMS) que el zumbido grabado (bucle.wav x 0,2857); con 0,25 era 10 dB más fuerte y White saturaba sin las muestras
                actual * actual => voz.gain;
            }
            1::ms => now;
        }
    }
}
