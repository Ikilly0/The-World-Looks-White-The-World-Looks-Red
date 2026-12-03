// =====================================================================
//  ORQUESTA DE LAPTOPS - instrumento en vivo (teclado del computador o MIDI)
// ---------------------------------------------------------------------
//  Uso (desde la terminal, en esta carpeta):
//      chuck orquesta.ck:drone          rol "drone",   dispositivo MIDI 0
//      chuck orquesta.ck:violin:1       rol "violin",  dispositivo MIDI 1
//
//  Roles:   drone     zumbido que nace del silencio, crece y se apaga
//           violin    violín con arco, suena mientras mantienes la tecla
//           spiccato  violín de notas cortas (se corta solo)
//           pizz      violín pellizcado (pizzicato)
//
//  Para ver qué número tiene tu teclado MIDI:   chuck --probe
//  Cualquier perilla del T1 controla la INTENSIDAD (volumen + brillo).
// =====================================================================

// ------------------------- AJUSTES ----------------------------------
"drone" => string rol;
0 => int dispositivoMidi;

// drone
4.0 => float droneAtaqueSeg;    // segundos que tarda en crecer desde silencio
3.0 => float droneSalidaSeg;    // segundos que tarda en desaparecer al soltar
1.006 => float droneDesafinacion; // >1 = más "zumbido" entre osciladores

// violín
0.12 => float spiccatoSeg;      // duración de cada nota corta
5.5 => float vibratoHz;
0.02 => float vibratoProfundidad;

// mezcla
0.8 => float volumenGeneral;
// --------------------------------------------------------------------

if (me.args() > 0) me.arg(0) => rol;
0 => int usarTeclado;       // 1 = tocar con el teclado del computador
if (me.args() > 1)
{
    if (me.arg(1) == "teclado") 1 => usarTeclado;
    else Std.atoi(me.arg(1)) => dispositivoMidi;
}

if (rol != "drone" && rol != "violin" && rol != "spiccato" && rol != "pizz")
{
    <<< "Rol desconocido:", rol, " (usa drone, violin, spiccato o pizz)" >>>;
    me.exit();
}

// ------------------------- CADENA DE AUDIO --------------------------
// voces => bus => filtro => intensidad => master => reverb => salida
Gain bus => LPF filtro => Gain intensidad => Gain master => NRev rev => dac;
volumenGeneral => master.gain;
0.4 => bus.gain;
1.0 => intensidad.gain;
18000 => filtro.freq;
0.7 => filtro.Q;
if (rol == "drone") 0.18 => rev.mix; else 0.09 => rev.mix;

// ------------------------- VOCES ------------------------------------
class Voz
{
    Gain out;
    fun void on(int nota, float vel) {}
    fun void off() {}
    fun dur cola() { return 1::second; }
}

class VozDrone extends Voz
{
    SawOsc a => LPF f => Envelope env => out;
    SawOsc b => f;
    SinOsc sub => env;
    2.0 => f.Q;
    4.0 => float ataque;
    3.0 => float salida;
    1.006 => float desaf;

    fun void on(int nota, float vel)
    {
        Std.mtof(nota) => float hz;
        hz => a.freq;
        hz * desaf => b.freq;
        hz * 0.5 => sub.freq;
        0.22 * vel => a.gain;
        0.22 * vel => b.gain;
        0.30 * vel => sub.gain;
        hz * 6 => f.freq;
        ataque::second => env.duration;
        env.keyOn();
    }
    fun void off()
    {
        salida::second => env.duration;
        env.keyOff();
    }
    fun dur cola() { return (salida + 0.2)::second; }
}

class VozViolin extends Voz
{
    Bowed arco => out;
    fun void on(int nota, float vel)
    {
        Std.mtof(nota) => arco.freq;
        0.55 + 0.4 * vel => arco.bowPressure;
        0.12 => arco.bowPosition;
        arco.noteOn(0.6 + 0.4 * vel);
    }
    fun void off() { arco.noteOff(0.3); }
    fun dur cola() { return 1.5::second; }
}

class VozPizz extends Voz
{
    Mandolin cuerda => out;
    fun void on(int nota, float vel)
    {
        Std.mtof(nota) => cuerda.freq;
        0.4 => cuerda.bodySize;
        0.3 => cuerda.pluckPos;
        0.9 => cuerda.stringDamping;
        cuerda.pluck(0.5 + 0.5 * vel);
    }
    fun void off() {}
    fun dur cola() { return 2::second; }
}

fun Voz crearVoz()
{
    if (rol == "drone")
    {
        new VozDrone @=> VozDrone @ d;
        droneAtaqueSeg => d.ataque;
        droneSalidaSeg => d.salida;
        droneDesafinacion => d.desaf;
        return d;
    }
    if (rol == "pizz") return new VozPizz;
    new VozViolin @=> VozViolin @ v;
    vibratoHz => v.arco.vibratoFreq;
    vibratoProfundidad => v.arco.vibratoGain;
    return v;
}

// ------------------------- CONTROL DE NOTAS -------------------------
Voz @ activas[128];

fun void liberar(Voz voz)
{
    voz.off();
    voz.cola() => now;
    voz.out =< bus;
}

fun void notaOn(int n, float vel)
{
    if (activas[n] != null)
    {
        spork ~ liberar(activas[n]);
        null @=> activas[n];
    }
    crearVoz() @=> Voz @ voz;
    voz.out => bus;
    voz.on(n, vel);
    voz @=> activas[n];
    if (rol == "spiccato") spork ~ cortarSolo(n, voz);
}

fun void notaOff(int n)
{
    if (rol == "spiccato") return;      // las notas cortas se cortan solas
    if (activas[n] == null) return;
    activas[n] @=> Voz @ voz;
    null @=> activas[n];
    spork ~ liberar(voz);
}

fun void cortarSolo(int n, Voz voz)
{
    spiccatoSeg::second => now;
    if (activas[n] == voz) null @=> activas[n];
    liberar(voz);
}

// ------------------------- INTENSIDAD (perillas) --------------------
1.0 => float objetivo;

fun void control(int cc, int valor)
{
    if (cc == 64) return;               // pedal de sustain: se ignora
    valor / 127.0 => objetivo;
    <<< "perilla CC", cc, "=", valor >>>;
}

// suaviza la perilla para que no haya saltos
fun void suavizar()
{
    1.0 => float actual;
    while (true)
    {
        actual + (objetivo - actual) * 0.02 => actual;
        actual => intensidad.gain;
        if (rol == "drone") 150 + actual * actual * 9000 => filtro.freq;
        else 2000 + actual * 16000 => filtro.freq;
        5::ms => now;
    }
}
spork ~ suavizar();

// ------------------------- TECLADO DEL COMPUTADOR -------------------
// Fila de abajo (octava base):   Z S X D C V G B H N J M  = Do Do# Re ... Si
// Fila de arriba (octava +1):    Q 2 W 3 E R 5 T 6 Y 7 U  = Do Do# Re ... Si
// O / P  = bajar / subir una octava
// 9 / 0  = bajar / subir la intensidad (volumen + brillo)
int teclaNota[256];         // semitono de cada tecla (-1 = no es nota)
int sonando[256];           // nota MIDI que inició cada tecla (-1 = ninguna)
for (0 => int i; i < 256; i++) { -1 => teclaNota[i]; -1 => sonando[i]; }
"ZSXDCVGBHNJM" => string filaBaja;
"Q2W3ER5T6Y7U" => string filaAlta;
for (0 => int i; i < 12; i++)
{
    i => teclaNota[filaBaja.charAt(i)];
    12 + i => teclaNota[filaAlta.charAt(i)];
}
48 => int octavaBase;       // 48 = Do3. El drone suena bien grave.
if (rol != "drone") 60 => octavaBase;

fun void tocarConTeclado()
{
    Hid hi;
    HidMsg hmsg;
    if (!hi.openKeyboard(0))
    {
        <<< "No pude abrir el teclado del computador." >>>;
        me.exit();
    }
    <<< "Listo. Rol:", rol, "| Teclado del computador:", hi.name() >>>;
    chout <= "Notas: Z S X D C V G B H N J M  y  Q 2 W 3 E R 5 T 6 Y 7 U" <= IO.nl();
    chout <= "O/P = octava abajo/arriba   9/0 = menos/mas intensidad   Ctrl+C = salir" <= IO.nl();
    while (true)
    {
        hi => now;
        while (hi.recv(hmsg))
        {
            hmsg.ascii => int c;
            if (c >= 97 && c <= 122) c - 32 => c;     // minúscula -> mayúscula
            if (c < 0 || c > 255) continue;
            if (hmsg.isButtonDown())
            {
                if (teclaNota[c] >= 0)
                {
                    if (sonando[c] >= 0) continue;     // repetición automática: ignorar
                    octavaBase + teclaNota[c] => int n;
                    if (n > 127) continue;
                    n => sonando[c];
                    notaOn(n, 0.8);
                }
                else if (c == 'O' && octavaBase >= 24) { octavaBase - 12 => octavaBase; <<< "octava base:", octavaBase >>>; }
                else if (c == 'P' && octavaBase <= 84) { octavaBase + 12 => octavaBase; <<< "octava base:", octavaBase >>>; }
                else if (c == '9') { Math.max(0.0, objetivo - 0.1) => objetivo; <<< "intensidad:", objetivo >>>; }
                else if (c == '0') { Math.min(1.0, objetivo + 0.1) => objetivo; <<< "intensidad:", objetivo >>>; }
            }
            else if (hmsg.isButtonUp())
            {
                if (sonando[c] >= 0) { notaOff(sonando[c]); -1 => sonando[c]; }
            }
        }
    }
}

// ------------------------- ENTRADA MIDI -----------------------------
// Si no hay teclado MIDI (o se pide "teclado"), se usa el del computador.
MidiIn entrada;
MidiMsg msg;
if (usarTeclado || !entrada.open(dispositivoMidi))
{
    if (!usarTeclado) <<< "No hay teclado MIDI", dispositivoMidi, "- uso el teclado del computador." >>>;
    tocarConTeclado();
}
<<< "Listo. Rol:", rol, "| MIDI:", entrada.name() >>>;

while (true)
{
    entrada => now;
    while (entrada.recv(msg))
    {
        msg.data1 & 0xF0 => int tipo;
        if (tipo == 0x90 && msg.data3 > 0) notaOn(msg.data2, msg.data3 / 127.0);
        else if (tipo == 0x80 || (tipo == 0x90 && msg.data3 == 0)) notaOff(msg.data2);
        else if (tipo == 0xB0) control(msg.data2, msg.data3);
    }
}
