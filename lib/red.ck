// =====================================================================
//  RED: salas por Wi-Fi con OSC (todos en la misma red).
//   - El anfitrión "crea la sala": escucha en el puerto 47900.
//   - Los invitados se "unen" escribiendo la IP del anfitrión.
//   - El anfitrión ve quién toca qué y da "Empezar": todos parten juntos.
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
        "Conectando con " + ipHost + "..." => estado;
        spork ~ escucharInvitado();
        spork ~ saludar();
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
                    spork ~ dispararEn(msg.getFloat(0) - 0.01);
                }
                else if (msg.address == "/sala/detener")
                {
                    detener.broadcast();
                }
            }
        }
    }
}
