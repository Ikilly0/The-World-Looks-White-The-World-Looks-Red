@import "../lib/red.ck"
Red r;
if (me.arg(0) == "host") {
    r.crearSala("Anfitrion", "127.0.0.1");
    r.elegirInstrumento("Organo");
    4::second => now;
    <<< "HOST ve:", r.resumen() >>>;
    r.darEmpezar();
    r.empezar => now;
    <<< "HOST empezo" >>>;
    1::second => now;
} else {
    1::second => now;
    r.unirse("Invitado", "127.0.0.1", "127.0.0.1");
    1::second => now;
    r.elegirInstrumento("Zumbido");
    <<< "INVITADO estado:", r.estado >>>;
    r.empezar => now;
    <<< "INVITADO empezo" >>>;
}
