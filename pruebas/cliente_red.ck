// =====================================================================
//  CLIENTE SOLO DE RED (prueba de carga de la sala, 2026-12-10): la parte de la sala de la app (lib/red.ck) sin
//  ventana ni instrumentos. Busca la sala, entra solo con su nombre y puerto, y cada 5 s anota si sigue conectado,
//  la diferencia con el reloj del anfitrión y el viaje por el Wi-Fi. Sirve para conectar muchos "laptops" a la vez
//  desde un solo computador (la app completa usa ~680 MB tocando; esto casi nada).
//  Uso: chuck --bufsize:512 pruebas/cliente_red.ck:MI_IP:NUMERO
// =====================================================================
@import "../lib/red.ck"
me.arg(0) => string miIp; Std.atoi(me.arg(1)) => int k;
Red red; 48000 + k => red.PUERTO_INVITADO;
"Red-" + k => string nombre;
// reloj de la obra de este cliente (como la app): sigue al anfitrión cuando él está tocando
0 => int tocando; time ancla;
fun void seguirAnfitrion()
{
    while (true)
    {
        red.ajustar => now;
        if (tocando) ancla - red.correccion::second => ancla;
        ancla => red.ancla;
    }
}
fun void empezar() { while (true) { red.empezar => now; 1 => tocando; now => ancla; ancla => red.ancla; 1 => red.corriendo; } }
fun void unirseTarde() { while (true) { red.unirseEnCurso => now; 1 => tocando; now - red.obraAnfitrion::second => ancla; ancla => red.ancla; 1 => red.corriendo; } }
fun void detener() { while (true) { red.detener => now; 0 => tocando; 0 => red.corriendo; } }
spork ~ seguirAnfitrion(); spork ~ empezar(); spork ~ unirseTarde(); spork ~ detener();
now => time t0;
red.buscarSalas(miIp);
while (red.buscando) 20::ms => now;
if (red.salasIp.size() == 0) { <<< "CLI", nombre, "no encontró la sala" >>>; me.exit(); }
red.unirse(nombre, miIp, red.salasIp[0]);
red.elegirInstrumento("(solo red)");
while (!red.conectado && now - t0 < 30::second) 20::ms => now;
<<< "CLI", nombre, "entró en", (now - t0) / second, "s a", red.ipAnfitrion >>>;
while (true)
{
    5::second => now;
    <<< "CLI", nombre, red.conectado ? "conectado" : "SIN CONEXIÓN", "| tocando", tocando, "| obra", tocando ? red.obra() : -1.0,
        "| viaje", (red.latencia * 1000) $ int, "ms | dif", (Math.fabs(red.errorReloj) * 1000) $ int, "ms | hora", Machine.timeOfDay() >>>;
}
