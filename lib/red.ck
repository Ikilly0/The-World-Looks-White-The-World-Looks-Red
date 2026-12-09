// =====================================================================
//  RED: salas por Wi-Fi con OSC (todos en la misma red).
//   - El anfitrión "crea la sala": escucha en el puerto 47900.
//   - Los invitados se "unen" escribiendo la IP del anfitrión.
//   - El anfitrión ve quién toca qué y da "Empezar": todos parten juntos.
//   - RELOJ COMÚN (2026-12-09): todos tocan contra el reloj de la obra del anfitrión (segundos desde que empieza
//     White, sigue en Red). Cada invitado le pregunta la hora 4 veces por segundo (ping/pong), mide cuánto tarda
//     el viaje por la Wi-Fi y corrige su reloj de a poco: así las notas de todos caen al mismo tiempo aunque cada
//     uno apriete un poco antes o después (la app toca cada bloque en su segundo exacto de la obra).
//     Si a un invitado no le llegó "empezar" o "detener" (la Wi-Fi pierde mensajes), lo arregla solo.
// =====================================================================
public class Red
{
    47900 => int PUERTO_ANFITRION;
    47901 => int PUERTO_INVITADO;

    0 => int modo;              // 0 = solo, 1 = anfitrión, 2 = invitado
    "" => string miIp;
    "" => string ipAnfitrion;
    "Jugador" => string miNombre;
    "-" => string miInstrumento;
    0 => int conectado;
    "" => string estado;

    // lista de la sala (la mantiene el anfitrión y la reparte)
    string nombres[0];
    string instrumentos[0];
    string ips[0];

    Event empezar;              // se dispara cuando hay que partir (después de `retardo`)
    Event detener;
    1.0 => float retardo;

    // ---- reloj común de la obra ----
    // La app marca el reloj con `ancla`: tiempo de la obra = (now - ancla) / second (solo vale si corriendo = 1).
    time ancla;
    0 => int corriendo;
    0.25 => float CADA;          // s entre preguntas de la hora
    0.25 => float SALTO;         // si el error es mayor que esto (s), se corrige de una vez; si no, de a poco
    0.015 => float PASO_MAX;     // corrección máxima por pregunta (s): no se nota al oído
    Event ajustar;               // la app debe aplicar `correccion` (s que hay que sumarle a su reloj)
    0.0 => float correccion;
    Event unirseEnCurso;         // el anfitrión ya está tocando y este invitado no: partir en `obraAnfitrion`
    0.0 => float obraAnfitrion;
    -1.0 => float latencia;      // ida y vuelta más corta reciente (s); -1 = todavía no se sabe
    0.0 => float errorReloj;     // último error medido (s)
    time tRef;                   // los tiempos que viajan por OSC son relativos a esto (los float de OSC tienen poca precisión)
    0 => int idPing;
    float rtts[8]; float errs[8]; 0 => int nMed;
    0 => int vecesCorre;           // respuestas seguidas con el anfitrión tocando y aquí no
    0 => int vecesParado;          // ... con el anfitrión detenido y aquí tocando
    // (se piden varias seguidas: una respuesta vieja que llega justo al empezar o detener no debe confundir)
    fun float obra() { return (now - ancla) / second; }

    OscIn entrada;
    OscMsg msg;

    // ---------------------------------------------------------------
    fun void crearSala(string nombre, string ip)
    {
        1 => modo; nombre => miNombre; ip => miIp;
        nombres.clear(); instrumentos.clear(); ips.clear();
        nombres << nombre; instrumentos << miInstrumento; ips << "";
        PUERTO_ANFITRION => entrada.port;
        entrada.addAddress("/sala/unirse, s s s");
        entrada.addAddress("/sala/instrumento, s s");
        entrada.addAddress("/sala/salir, s");
        entrada.addAddress("/sala/ping, s i f");
        1 => conectado;
        "Sala creada. Los demás se unen con la IP " + ip => estado;
        spork ~ escucharAnfitrion();
    }

    fun void unirse(string nombre, string ipMia, string ipHost)
    {
        2 => modo; nombre => miNombre; ipMia => miIp; ipHost => ipAnfitrion;
        PUERTO_INVITADO => entrada.port;
        entrada.addAddress("/sala/lista, s");
        entrada.addAddress("/sala/empezar, f");
        entrada.addAddress("/sala/detener, i");
        entrada.addAddress("/sala/pong, i f f i");
        now => tRef;
        "Conectando con " + ipHost + "..." => estado;
        spork ~ escucharInvitado();
        spork ~ saludar();
        spork ~ preguntarHora();
    }

    // el invitado insiste hasta que el anfitrión responde con la lista
    fun void saludar()
    {
        0 => int intentos;
        while (!conectado && intentos < 20)
        {
            OscOut o;
            o.dest(ipAnfitrion, PUERTO_ANFITRION);
            o.start("/sala/unirse").add(miNombre).add(miInstrumento).add(miIp).send();
            intentos++;
            500::ms => now;
        }
        if (!conectado) "No hubo respuesta de " + ipAnfitrion + ". Revisa la IP y que estén en la misma Wi-Fi." => estado;
    }

    fun void elegirInstrumento(string instr)
    {
        instr => miInstrumento;
        if (modo == 1) { instr => instrumentos[0]; enviarLista(); }
        else if (modo == 2)
        {
            OscOut o;
            o.dest(ipAnfitrion, PUERTO_ANFITRION);
            o.start("/sala/instrumento").add(miNombre).add(instr).send();
        }
    }

    // solo el anfitrión
    fun void darEmpezar()
    {
        for (1 => int i; i < ips.size(); i++)
        {
            OscOut o;
            o.dest(ips[i], PUERTO_INVITADO);
            o.start("/sala/empezar").add(retardo).send();
        }
        spork ~ dispararEn(retardo);
    }

    fun void darDetener()
    {
        for (1 => int i; i < ips.size(); i++)
        {
            OscOut o;
            o.dest(ips[i], PUERTO_INVITADO);
            o.start("/sala/detener").add(0).send();
        }
        detener.broadcast();
    }

    fun void dispararEn(float seg)
    {
        seg::second => now;
        empezar.broadcast();
    }

    fun void salir()
    {
        if (modo == 2)
        {
            OscOut o;
            o.dest(ipAnfitrion, PUERTO_ANFITRION);
            o.start("/sala/salir").add(miNombre).send();
        }
    }

    // ---- reloj común (invitado) ----
    fun void preguntarHora()
    {
        while (modo == 2)
        {
            if (conectado)
            {
                OscOut o;
                o.dest(ipAnfitrion, PUERTO_ANFITRION);
                idPing++;
                o.start("/sala/ping").add(miNombre).add(idPing).add((now - tRef) / second).send();
            }
            CADA::second => now;
        }
    }

    fun void recibirHora(int id, float tEnvio, float obraHost, int hostCorre)
    {
        ((now - tRef) / second) - tEnvio => float rtt;
        if (rtt < 0 || rtt > 1.0) return;                     // respuesta vieja o rara
        // la hora del anfitrión AHORA = la que mandó + la mitad del viaje
        obraHost + rtt / 2 => float obraHostAhora;
        (corriendo && hostCorre ? obraHostAhora - obra() : 0.0) => float eNueva;
        // si esta medición dice algo muy distinto a las guardadas, el reloj cambió de golpe: las viejas ya no sirven
        if (nMed > 0 && Math.fabs(eNueva - errs[(nMed - 1) % 8]) > 0.05) 0 => nMed;
        rtt => rtts[nMed % 8];
        eNueva => errs[nMed % 8];
        nMed++;
        // la ida y vuelta más corta de las últimas 8 es la más confiable
        Math.min(nMed, 8) $ int => int m;
        0 => int mejor;
        for (1 => int i; i < m; i++) if (rtts[i] < rtts[mejor]) i => mejor;
        rtts[mejor] => latencia;

        if (hostCorre && !corriendo) vecesCorre++; else 0 => vecesCorre;
        if (!hostCorre && corriendo) vecesParado++; else 0 => vecesParado;
        if (vecesCorre >= 3)
        {
            // el anfitrión ya está tocando y aquí no (no llegó "empezar" o se unió tarde): partir donde va él
            obraHostAhora => obraAnfitrion;
            0 => vecesCorre; 0 => nMed;
            unirseEnCurso.broadcast();
            return;
        }
        if (vecesParado >= 4)
        {
            // el anfitrión detuvo y aquí no llegó "detener"
            0 => vecesParado;
            detener.broadcast();
            return;
        }
        if (!(hostCorre && corriendo)) return;
        errs[mejor] => float e;
        e => errorReloj;
        if (Math.fabs(e) > SALTO) { e => correccion; 0 => nMed; ajustar.broadcast(); }
        else if (Math.fabs(e) > 0.004)          // menos que esto es ruido de la medición (bloques de audio de ~6-12 ms)
        {
            Math.max(-PASO_MAX, Math.min(PASO_MAX, e * 0.5)) => correccion;
            // las mediciones guardadas ya no valen igual: se descuenta la corrección
            for (0 => int i; i < 8; i++) errs[i] - correccion => errs[i];
            ajustar.broadcast();
        }
    }

    fun string textoReloj()
    {
        if (modo != 2) return "";
        if (latencia < 0) return "Reloj: buscando al anfitrión...";
        return "Reloj sincronizado con el anfitrión (Wi-Fi: " + ((latencia * 1000) $ int) + " ms ida y vuelta"
               + (corriendo ? ", diferencia " + ((Math.fabs(errorReloj) * 1000) $ int) + " ms)" : ")");
    }

    fun string resumen()
    {
        "" => string s;
        for (0 => int i; i < nombres.size(); i++)
            s + nombres[i] + "  ->  " + instrumentos[i] + "\n" => s;
        return s;
    }

    // ---------------------------------------------------------------
    fun void enviarLista()
    {
        "" => string s;
        for (0 => int i; i < nombres.size(); i++)
        {
            if (i > 0) s + ";" => s;
            s + nombres[i] + "|" + instrumentos[i] => s;
        }
        for (1 => int i; i < ips.size(); i++)
        {
            OscOut o;
            o.dest(ips[i], PUERTO_INVITADO);
            o.start("/sala/lista").add(s).send();
        }
    }

    fun int buscar(string nombre)
    {
        for (0 => int i; i < nombres.size(); i++) if (nombres[i] == nombre) return i;
        return -1;
    }

    fun void escucharAnfitrion()
    {
        while (true)
        {
            entrada => now;
            while (entrada.recv(msg))
            {
                if (msg.address == "/sala/unirse")
                {
                    buscar(msg.getString(0)) => int i;
                    if (i < 0)
                    {
                        nombres << msg.getString(0); instrumentos << msg.getString(1); ips << msg.getString(2);
                        msg.getString(0) + " se unió" => estado;
                    }
                    else { msg.getString(1) => instrumentos[i]; msg.getString(2) => ips[i]; }
                    enviarLista();
                }
                else if (msg.address == "/sala/instrumento")
                {
                    buscar(msg.getString(0)) => int i;
                    if (i >= 0) { msg.getString(1) => instrumentos[i]; enviarLista(); }
                }
                else if (msg.address == "/sala/ping")
                {
                    buscar(msg.getString(0)) => int i;
                    if (i > 0 && ips[i] != "")
                    {
                        OscOut o;
                        o.dest(ips[i], PUERTO_INVITADO);
                        o.start("/sala/pong").add(msg.getInt(1)).add(msg.getFloat(2)).add(corriendo ? obra() : -1.0).add(corriendo).send();
                    }
                }
                else if (msg.address == "/sala/salir")
                {
                    buscar(msg.getString(0)) => int i;
                    if (i > 0)
                    {
                        nombres.erase(i); instrumentos.erase(i); ips.erase(i);
                        msg.getString(0) + " salió" => estado;
                        enviarLista();
                    }
                }
            }
        }
    }

    fun void escucharInvitado()
    {
        while (true)
        {
            entrada => now;
            while (entrada.recv(msg))
            {
                if (msg.address == "/sala/lista")
                {
                    if (!conectado) "Conectado a la sala de " + ipAnfitrion => estado;
                    1 => conectado;
                    nombres.clear(); instrumentos.clear();
                    StringTokenizer tok;
                    tok.delims(";");
                    tok.set(msg.getString(0));
                    while (tok.more())
                    {
                        tok.next() => string par;
                        par.find("|") => int p;
                        if (p < 0) continue;
                        nombres << par.substring(0, p);
                        instrumentos << par.substring(p + 1);
                    }
                }
                else if (msg.address == "/sala/empezar")
                {
                    // el mensaje tardó ~la mitad de la ida y vuelta en llegar: se descuenta
                    (latencia > 0 ? latencia / 2 : 0.01) => float viaje;
                    spork ~ dispararEn(Math.max(0.0, msg.getFloat(0) - viaje));
                }
                else if (msg.address == "/sala/pong")
                {
                    recibirHora(msg.getInt(0), msg.getFloat(1), msg.getFloat(2), msg.getInt(3));
                }
                else if (msg.address == "/sala/detener")
                {
                    detener.broadcast();
                }
            }
        }
    }
}
