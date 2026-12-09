// Prueba del reloj común de la sala (lib/red.ck) sin ventana: un anfitrión y un invitado en este mismo computador.
// Uso (dos terminales, en tiempo real, NO con --silent):
//   chuck pruebas/prueba_sincro.ck:host
//   chuck pruebas/prueba_sincro.ck:invitado
// El invitado: parte con "empezar"; a los 8 s se le corre el reloj 0,4 s (debe corregirse de una vez); a los 16 s
// se le corre 0,1 s (debe corregirse de a poco, sin saltos); a los 24 s "se le pierde" la canción (deja de tocar) y debe
// volver a unirse sola donde va el anfitrión; a los 34 s el anfitrión detiene y el invitado debe detenerse.
@import "../lib/red.ck"
me.arg(0) => string modo;
Red red;
"127.0.0.1" => string IP;
fun void alEmpezar() { while (true) { red.empezar => now; now => red.ancla; 1 => red.corriendo; <<< "INV: empezó (latencia medida", red.latencia, ")" >>>; } }
fun void alAjustar() { while (true) { red.ajustar => now; red.ancla - red.correccion::second => red.ancla; } }
fun void alUnirse() { while (true) { red.unirseEnCurso => now; now - red.obraAnfitrion::second => red.ancla; 1 => red.corriendo; <<< "INV: me uní en curso en", red.obraAnfitrion >>>; } }
fun void alDetener() { while (true) { red.detener => now; 0 => red.corriendo; <<< "INV: detuve" >>>; } }

if (modo == "host")
{
    red.crearSala("Anfitrión", IP);
    while (red.ips.size() < 2) 100::ms => now;
    <<< "HOST: se unió", red.nombres[1] >>>;
    1::second => now;
    red.darEmpezar();
    red.empezar => now; now => red.ancla; 1 => red.corriendo;
    <<< "HOST: empezó" >>>;
    34::second => now;
    red.darDetener(); 0 => red.corriendo;
    <<< "HOST: detuvo" >>>;
    3::second => now;
}
else
{
    spork ~ alEmpezar(); spork ~ alAjustar(); spork ~ alUnirse(); spork ~ alDetener();
    red.unirse("Laptop 2", IP, IP);
    while (!red.corriendo) 10::ms => now;
    now => time t0;
    0 => int paso;
    while ((now - t0) / second < 38)
    {
        (now - t0) / second => float s;
        if (paso == 0 && s > 8)  { 1 => paso; red.ancla + 0.4::second => red.ancla; <<< "INV: reloj corrido -0,4 s a propósito" >>>; }
        if (paso == 1 && s > 16) { 2 => paso; red.ancla - 0.1::second => red.ancla; <<< "INV: reloj corrido +0,1 s a propósito" >>>; }
        if (paso == 2 && s > 24) { 3 => paso; 0 => red.corriendo; <<< "INV: se me perdió la canción a propósito" >>>; }
        <<< "INV t", s, "obra", red.corriendo ? red.obra() : -1.0, "error ms", red.errorReloj * 1000, "ida+vuelta ms", red.latencia * 1000 >>>;
        500::ms => now;
    }
}
