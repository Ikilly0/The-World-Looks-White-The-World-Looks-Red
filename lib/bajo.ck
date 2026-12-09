// =====================================================================
//  BAJO de Red (2026-12-09, elegido por Álvaro: "Finger suave + sub", constante y grueso).
//  - Finger Bass de DSoundFont V4 (CC0) sin caída (muestras/bajo_finger, armar_bajo_sostenido.py),
//    con ataque de 30 ms (sin el golpe del dedo) y pasa-bajos de 350 Hz (menos agudos).
//  - Debajo, una senoidal en la fundamental que se mantiene pareja mientras suena la nota (el "sub").
//  Así suena constante, como un bajo sintético, en vez de pulsar y decaer.
// =====================================================================
@import "muestreador.ck"

public class Bajo extends Instrumento
{
    // ------------------------- AJUSTES -----------------------------------
    0.030 => float ATAQUE;      // s
    0.12 => float SOLTAR;       // s
    350.0 => float CORTE;       // Hz del pasa-bajos
    0.25 => float NIVEL_SUB;    // senoidal respecto al finger (con 0,25 sonó el candidato 04 que eligió)
    // ----------------------------------------------------------------------
    Muestreador finger;
    Gain sumaI; Gain sumaD;
    sumaI => LPF lpI => Gain outI; sumaD => LPF lpD => Gain outD;
    CORTE => lpI.freq => lpD.freq; 0.707 => lpI.Q => lpD.Q;
    finger.conectar(sumaI); finger.conectar(sumaD);
    ATAQUE => finger.ataqueSeg; SOLTAR => finger.releaseSeg; finger.eco(0.25, 0.1, 0.0); finger.cantidadSala(0.03);

    6 => int VOCES;
    SinOsc sub[VOCES]; ADSR envSub[VOCES]; int notaSub[VOCES]; int vecesSub[128];
    for (0 => int i; i < VOCES; i++) { sub[i] => envSub[i]; envSub[i] => sumaI; envSub[i] => sumaD; -1 => notaSub[i]; 0 => sub[i].gain; }
    0 => int siguiente;
    0 => int cargado;

    fun int cargar(string carpeta) { finger.cargar(carpeta) => cargado; return cargado; }
    fun void conectar(UGen destino)
    {
        if (destino.channels() >= 2) { outI => destino.chan(0); outD => destino.chan(1); }
        else { outI => destino; outD => destino; }
    }
    fun void volumen(float v) { v => outI.gain => outD.gain; }

    fun void notaOn(int nota, float vel)
    {
        if (nota < 0 || nota > 127) return;
        finger.notaOn(nota, vel);
        vecesSub[nota]++;
        // una voz de sub por nota: si ya suena esa nota, se reutiliza (no se apaga y prende)
        for (0 => int i; i < VOCES; i++) if (notaSub[i] == nota) { envSub[i].keyOn(); return; }
        siguiente => int i; (siguiente + 1) % VOCES => siguiente;
        nota => notaSub[i];
        Std.mtof(nota) => sub[i].freq; NIVEL_SUB * vel => sub[i].gain;
        envSub[i].set((ATAQUE * 1000 + 10)::ms, 50::ms, 0.9, (SOLTAR * 1000 + 30)::ms); envSub[i].keyOn();
    }
    fun void notaOff(int nota)
    {
        if (nota < 0 || nota > 127) return;
        finger.notaOff(nota);
        if (vecesSub[nota] > 0) vecesSub[nota]--;
        if (vecesSub[nota] > 0) return;
        for (0 => int i; i < VOCES; i++) if (notaSub[i] == nota) envSub[i].keyOff();
    }
    fun void todoOff()
    {
        finger.todoOff();
        for (0 => int n; n < 128; n++) 0 => vecesSub[n];
        for (0 => int i; i < VOCES; i++) envSub[i].keyOff();
    }
}
