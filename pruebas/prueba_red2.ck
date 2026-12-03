@import "../lib/red.ck"
class RedDebug extends Red {}
Red r;
if (me.arg(0) == "host") {
    r.crearSala("Anfitrion", "127.0.0.1");
    for (0 => int i; i < 8; i++) { 0.5::second => now; <<< "host t", i, "jugadores", r.nombres.size(), r.estado >>>; }
} else {
    0.5::second => now;
    r.unirse("Invitado", "127.0.0.1", "127.0.0.1");
    for (0 => int i; i < 6; i++) { 0.5::second => now; <<< "guest", r.estado, r.conectado >>>; }
}
