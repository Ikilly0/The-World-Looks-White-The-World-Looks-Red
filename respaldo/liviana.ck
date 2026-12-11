// =====================================================================
//  ORQUESTA TWLR - VERSIÓN 2 "LIVIANA" (respaldo; 2026-12-10, pedido de Álvaro: "3 versiones con approaches distintos,
//  si una no funciona, funciona la otra; todas con sala por red, crear sala y unirse automático").
//
//  Distinta de la versión 1 (app.ck) en todo lo que puede fallar:
//   - SONIDO: no calcula instrumentos. Cada parte ya está grabada "perfecta" (respaldo/partes/*.wav, hechas con los
//     mismos instrumentos de la app: respaldo/armar/). Apretar un bloque solo ABRE la grabación de ese tramo.
//     Sin voces, sin notas que se corten, sin saturar (cada parte tiene pico <= 0,82).
//   - PANTALLA: sin escena 3D. Todo se dibuja en 2D con ImGui (UI_DrawList).
//   - RED: otro protocolo. Todo es ESTADO, no eventos: el anfitrión dice "la obra empezó a la hora H del reloj del Mac"
//     y cada invitado calcula dónde va con su reloj + la diferencia con el reloj del anfitrión (medida con cada mensaje).
//     Si se pierden mensajes, salió y volvió a entrar o abrió tarde, el siguiente estado lo deja en su lugar.
//     Puertos propios (48900 anfitrión, 48901-48999 invitados): se puede abrir junto a la versión 1 sin chocar.
//
//  Abrir:  chuck --bufsize:512 respaldo/liviana.ck:MI_IP     (en Mac: "Orquesta TWLR v2.app")
//  Pruebas sin tocar: liviana.ck:IP:prueba_host / prueba_inv / prueba_solo
// =====================================================================

"" => string miIp;
if (me.args() > 0) me.arg(0) => miIp;
"" => string PRUEBA;
if (me.args() > 1) me.arg(1) => PRUEBA;
me.dir() => string DIR;                    // .../respaldo/

155.0 => float LARGO_WHITE;                // Red entra en 2:35,0: White se corta en 2:34,0 y hay 1 s de silencio (igual que la app)
386.0 => float LARGO_RED;
3.0 => float CUENTA;                       // cuenta regresiva al empezar (s)
0.35 => float ANTES;  0.50 => float DESPUES;  2.5 => float TARDE_MAX;  0.35 => float JUNTAS;   // igual que la app
0.30 => float COLA;                        // la grabación queda abierta esto después de que termina el bloque
8.0 => float PREVIA_RED;                   // si el de White ya terminó, la pantalla muestra Red esto antes (igual que la app)
15.0 => float AVISO_RED;                   // "Prepárate" aparece esto antes de Red (igual que la app)
["Do", "Do#", "Re", "Re#", "Mi", "Fa", "Fa#", "Sol", "Sol#", "La", "La#", "Si"] @=> string NOMBRES_NOTA[];
fun string nombreNota(int n) { return NOMBRES_NOTA[n % 12] + (n / 12 - 1); }

// ------------------------- INSTRUMENTOS ------------------------------
["Caja musical", "Zumbido", "Synth 1", "Ninguno"] @=> string NOMBRE_W[];
["caja", "zumbido", "sol", ""] @=> string ARCH_W[];
["Órgano", "Violín", "Piano", "Cello", "Guitarra", "Batería", "Synth (vibrato)", "Bajo", "Ninguno"] @=> string NOMBRE_R[];
["organo", "violin", "piano", "cello", "guitarra", "bateria", "synth", "bajo", ""] @=> string ARCH_R[];
// cómo se toca: 0 = bloques con teclas; 1 = libre (suena la grabación, con ↑/↓ subes o bajas el volumen); -1 = no toca
[0, 1, 1, -1] @=> int MODO_W[];
[0, 0, 0, 0, 0, 0, 0, 0, -1] @=> int MODO_R[];

// teclas (códigos GLFW por posición física, como la app; la de la izquierda del 1 también llega como 161 en Mac ISO)
[96, 49, 50, 51, 52, 53, 54, 55, 56, 57, 48, 45, 61] @=> int TECLA[];

// ------------------------- UNA PARTE (grabación + bloques) ------------
class Parte
{
    SndBuf buf => Envelope puerta => Gain vol => Gain salida;
    0.01 => puerta.time;
    0 => buf.rate;
    0 => int cargada;
    32000.0 => float frec;                 // muestras por segundo del archivo
    0.0 => float desde;                    // segundo de la obra donde empieza esta parte
    0.0 => float largo;
    0 => int modo;                         // 0 bloques, 1 libre, -1 nada
    // bloques
    float bIni[0]; float bFin[0]; int bCarril[0]; int bAncho[0]; int bEstado[0];   // 0 por tocar, 1 tocado, 2 perdido
    int bNota[0];                          // nota que representa cada bloque (para el aviso "Prepárate")
    string etiqueta[0];
    0 => int nCarriles;
    // tramos abiertos (segundos de la parte)
    float aIni[0]; float aFin[0];

    fun void conectar(UGen d) { salida => d; }

    fun int cargar(string nombre, int m, float desdeSeg)
    {
        m => modo; desdeSeg => desde; 0 => cargada;
        bIni.clear(); bFin.clear(); bCarril.clear(); bAncho.clear(); bEstado.clear(); bNota.clear(); etiqueta.clear(); 0 => nCarriles;
        aIni.clear(); aFin.clear();
        0 => buf.rate; puerta.keyOff();
        if (nombre == "" || m < 0) return 1;
        DIR + "partes/" + nombre + ".wav" => buf.read;
        if (buf.samples() <= 0) { <<< "v2: no encuentro", DIR + "partes/" + nombre + ".wav" >>>; return 0; }
        buf.samples() / (buf.length() / second) => frec;
        buf.samples() / frec => largo;
        0 => buf.rate;
        1 => cargada;
        if (m == 0) leerBloques(DIR + "bloques/" + nombre + ".txt");
        return 1;
    }

    fun void leerBloques(string ruta)
    {
        FileIO f;
        if (!f.open(ruta, FileIO.READ)) { <<< "v2: no encuentro", ruta >>>; return; }
        0 => int linea;
        while (f.more())
        {
            f.readLine() => string l;
            if (l.length() == 0 || l.charAt(0) == '#') continue;
            StringTokenizer tok; tok.set(l);
            if (linea == 0) { while (tok.more()) etiqueta << tok.next(); etiqueta.size() => nCarriles; }
            else
            {
                Std.atof(tok.next()) => float a; Std.atof(tok.next()) => float b;
                Std.atoi(tok.next()) => int c; Std.atoi(tok.next()) => int w;
                bIni << a; bFin << b; bCarril << c; bAncho << w; bEstado << 0;
                (tok.more() ? Std.atoi(tok.next()) : 60) => int n; bNota << n;
            }
            linea++;
        }
    }

    // las primeras teclas (para el aviso): "6 + 7 (Do3, en 0:00)   ·   ..."
    fun string primeras()
    {
        if (modo < 0) return "no tocas en Red";
        if (modo == 1) return "suena sola (flechas arriba/abajo para el volumen)";
        "" => string r;
        for (0 => int k; k < Math.min(3, bIni.size()) $ int; k++)
        {
            etiqueta[bCarril[k]] + (bAncho[k] == 2 ? " + " + etiqueta[bCarril[k] + 1] : "") => string tec;
            (bIni[k] $ int) => int x;
            r + (k > 0 ? "   ·   " : "") + tec + " (" + nombreNota(bNota[k]) + ", en " + (x / 60) + ":" + (x % 60 < 10 ? "0" : "") + (x % 60) + ")" => r;
        }
        return r;
    }
    // ¿todavía tiene bloques por tocar o sonando en el segundo t de la parte?
    fun int quedan(float t)
    {
        if (modo == 1) return 1;          // los libres (zumbido, Synth 1) suenan hasta el final
        for (0 => int k; k < bIni.size(); k++) if (bFin[k] + 1.0 > t) return 1;
        return 0;
    }
    fun void reiniciar() { for (0 => int k; k < bEstado.size(); k++) 0 => bEstado[k]; aIni.clear(); aFin.clear(); }
    fun float tarde(int k) { return Math.max(DESPUES, Math.min(TARDE_MAX, 0.5 * (bFin[k] - bIni[k]))); }

    // abre la grabación del bloque k desde ahora (o desde su inicio si se apretó antes) hasta su fin + COLA
    fun void abrir(int k, float tParte)
    {
        1 => bEstado[k];
        aIni << Math.max(bIni[k], tParte); aFin << bFin[k] + COLA;
    }

    // ¿suena en el segundo t de la parte?
    fun int abierta(float t)
    {
        if (modo == 1) return 1;
        if (modo != 0) return 0;
        for (0 => int i; i < aIni.size(); i++) if (t >= aIni[i] - 0.005 && t < aFin[i]) return 1;
        return 0;
    }

    // la tecla del carril c se apretó en el segundo t de la parte: el bloque más cercano que se pueda tocar
    fun int bloquePara(int c, float t)
    {
        -1 => int mejor; 999.0 => float dm;
        for (0 => int k; k < bIni.size(); k++)
        {
            if (bEstado[k] != 0) continue;
            if (bCarril[k] != c && !(bAncho[k] == 2 && bCarril[k] + 1 == c)) continue;
            if (t < bIni[k] - ANTES || t > bIni[k] + tarde(k)) continue;
            Math.fabs(t - bIni[k]) => float d;
            if (d < dm) { d => dm; k => mejor; }
        }
        return mejor;
    }

    // cada 2 ms: la puerta y la posición de la grabación siguen al reloj de la obra
    fun void seguir(float tObra, int corriendo)
    {
        if (!cargada) return;
        tObra - desde => float t;
        if (!corriendo || t < 0 || t >= largo)
        {
            puerta.keyOff();
            if (t < 0 || !corriendo) 0 => buf.rate;
            return;
        }
        // posición esperada vs la real: se corrige de a poco (velocidad ±0,3 %); si se fue lejos (salto), se reubica
        t * frec => float esperada;
        (esperada - buf.pos()) / frec => float err;
        if (buf.rate() == 0 || Math.fabs(err) > 0.15) { esperada $ int => buf.pos; 1 => buf.rate; }
        else Math.max(0.997, Math.min(1.003, 1.0 + err * 0.5)) => buf.rate;
        if (abierta(t)) puerta.keyOn(); else puerta.keyOff();
    }
}

Gain general => Dyno limite => dac;       // red de seguridad: nada pasa de 0,9
limite.limit(); 0.9 => limite.thresh; 1::ms => limite.attackTime;
Parte pw; Parte pr;
pw.conectar(general); pr.conectar(general);

// ------------------------- RED (sala) ---------------------------------
class Sala
{
    48900 => int PUERTO_HOST;
    Math.random2(48901, 48999) => int miPuerto;
    0 => int modo;                     // 0 solo, 1 anfitrión, 2 invitado
    "" => string miIp; "" => string ipHost; "" => string miNombre; "-" => string miInst;
    0 => int conectado;
    "" => string estado;
    // estado de la obra (lo decide el anfitrión): corriendo y la hora del reloj del ANFITRIÓN en que la obra estuvo en 0
    0 => int corriendo; 0.0 => float inicio;
    // invitado: reloj del anfitrión = mi reloj + offset
    0.0 => float offset; -1.0 => float rttMejor; float rtts[8]; float offs[8]; 0 => int nMed;
    0.0 => float ultimaRespuesta;
    1.0 => float miVolumen;
    // anfitrión: lista
    string nombres[0]; string insts[0]; string ips[0]; int puertos[0]; float visto[0]; float vols[0];
    float volGuardado[0];              // (asociativo) nombre -> volumen: si sale y vuelve, lo recupera
    // búsqueda
    string salas[0]; 0 => int buscando;
    OscIn inHost; OscIn inInv; OscMsg m1; OscMsg m2; 0 => int abiertoHost; 0 => int abiertoInv;
    0 => int gen;

    fun float reloj() { return Machine.timeOfDay(); }
    // OSC manda floats de 32 bits: la hora (~1.800.000.000 s) perdería los milisegundos. Va en segundos enteros + fracción.
    fun int seg(float t) { return Math.floor(t) $ int; }
    fun float frac(float t) { return t - Math.floor(t); }
    fun int esIp(string s) { return s.length() > 0 && s.charAt(0) >= '0' && s.charAt(0) <= '9'; }

    // tiempo de la obra según la sala (-1000 si no está corriendo)
    fun float obra()
    {
        if (!corriendo) return -1000.0;
        if (modo == 2) return reloj() + offset - inicio;
        return reloj() - inicio;
    }

    fun void abrirInvitado()
    {
        if (abiertoInv) return;
        miPuerto => inInv.port;
        inInv.addAddress("/v2/aqui, s i");
        inInv.addAddress("/v2/estado, i i f i f i f f");
        inInv.addAddress("/v2/lista, s");
        1 => abiertoInv;
        spork ~ escucharInvitado();
        <<< "[v2] invitado escucha en", miPuerto >>>;
    }

    fun void crear(string ip)
    {
        1 => modo; ip => miIp; "Anfitrión" => miNombre; 1 => conectado;
        if (nombres.size() == 0) { nombres << miNombre; insts << miInst; ips << ""; puertos << 0; visto << reloj(); vols << 1.0; }
        "Sala creada. Los demás aprietan \"Unirse a sala\" (tu IP: " + ip + ")" => estado;
        if (!abiertoHost)
        {
            PUERTO_HOST => inHost.port;
            inHost.addAddress("/v2/buscar, s i");
            inHost.addAddress("/v2/hola, s s s i i f");
            inHost.addAddress("/v2/chao, s");
            1 => abiertoHost;
            spork ~ escucharHost();
            spork ~ mantenerHost();
        }
    }

    fun void buscar(string ip)
    {
        ip => miIp; salas.clear();
        if (!esIp(ip)) { "No sé la IP de este computador." => estado; return; }
        abrirInvitado();
        "Buscando salas en la red..." => estado;
        if (!buscando) { 1 => buscando; spork ~ barrer(); }
    }

    fun void barrer()
    {
        miIp.rfind(".") => int p; miIp.substring(0, p + 1) => string pre;
        OscOut o;
        for (0 => int r; r < 3 && salas.size() == 0; r++)
        {
            o.dest("255.255.255.255", PUERTO_HOST); o.start("/v2/buscar").add(miIp).add(miPuerto).send();
            o.dest("127.0.0.1", PUERTO_HOST); o.start("/v2/buscar").add(miIp).add(miPuerto).send();
            for (1 => int i; i < 255 && salas.size() == 0; i++)
            {
                o.dest(pre + i, PUERTO_HOST); o.start("/v2/buscar").add(miIp).add(miPuerto).send();
                if (i % 16 == 0) 1::ms => now;
            }
            400::ms => now;
        }
        if (salas.size() == 0) "No encontré ninguna sala. Revisa que estén en la misma Wi-Fi (o usa el hotspot de un celular)." => estado;
        0 => buscando;
    }

    fun void unirse(string nombre, string ip, string host)
    {
        2 => modo; nombre => miNombre; ip => miIp; host => ipHost; 0 => conectado; 0 => nMed; 0 => corriendo;
        abrirInvitado();
        reloj() => ultimaRespuesta;
        "Conectando con " + host + "..." => estado;
        gen++;
        spork ~ saludar(gen);
    }

    // el invitado: 3 veces por segundo se presenta y pregunta el estado (también sirve para medir el reloj)
    fun void saludar(int g)
    {
        OscOut o;
        while (modo == 2 && g == gen)
        {
            o.dest(ipHost, PUERTO_HOST);
            reloj() => float t1;
            o.start("/v2/hola").add(miNombre).add(miInst).add(miIp).add(miPuerto).add(seg(t1)).add(frac(t1)).send();
            if (conectado && reloj() - ultimaRespuesta > 3.0) { 0 => conectado; "Se perdió la conexión: reconectando..." => estado; }
            333::ms => now;
        }
    }

    fun void salir()
    {
        if (modo == 2) { OscOut o; o.dest(ipHost, PUERTO_HOST); o.start("/v2/chao").add(miNombre).send(); }
        if (modo == 2) { 0 => modo; 0 => conectado; 0 => corriendo; gen++; 1.0 => miVolumen; }
    }

    fun void escucharInvitado()
    {
        while (true)
        {
            inInv => now;
            while (inInv.recv(m2))
            {
                if (m2.address == "/v2/aqui") { m2.getString(0) => string ip; 0 => int ya; for (0 => int i; i < salas.size(); i++) if (salas[i] == ip) 1 => ya; if (!ya && esIp(ip)) salas << ip; continue; }
                if (modo != 2) continue;
                if (m2.address == "/v2/estado")
                {
                    reloj() => float t2;
                    m2.getInt(3) + m2.getFloat(4) => float t1; m2.getInt(5) + m2.getFloat(6) => float th;
                    t2 - t1 => float rtt;
                    if (rtt < 0 || rtt > 2.0) continue;
                    // reloj del anfitrión - el mío, con la mitad del viaje; se usa la medición de ida y vuelta más corta
                    th - (t1 + t2) / 2 => float off;
                    rtt => rtts[nMed % 8]; off => offs[nMed % 8]; nMed++;
                    0 => int b; for (1 => int i; i < Math.min(nMed, 8); i++) if (rtts[i] < rtts[b]) i => b;
                    offs[b] => offset; rtts[b] => rttMejor;
                    m2.getInt(0) => corriendo; m2.getInt(1) + m2.getFloat(2) => inicio; m2.getFloat(7) => miVolumen;
                    reloj() => ultimaRespuesta;
                    if (!conectado) { 1 => conectado; "Conectado a la sala de " + ipHost => estado; <<< "[v2] conectado a", ipHost >>>; }
                }
                else if (m2.address == "/v2/lista") m2.getString(0) => listaTexto;
            }
        }
    }
    "" => string listaTexto;

    fun int buscarNombre(string n) { for (0 => int i; i < nombres.size(); i++) if (nombres[i] == n) return i; return -1; }

    fun void escucharHost()
    {
        while (true)
        {
            inHost => now;
            while (inHost.recv(m1))
            {
                if (modo != 1) continue;
                if (m1.address == "/v2/buscar")
                {
                    if (!esIp(m1.getString(0))) continue;
                    OscOut o; o.dest(m1.getString(0), m1.getInt(1)); o.start("/v2/aqui").add(miIp).add(nombres.size()).send();
                }
                else if (m1.address == "/v2/hola")
                {
                    m1.getString(0) => string n; m1.getString(2) => string ip;
                    if (!esIp(ip) || n == miNombre) continue;
                    buscarNombre(n) => int i;
                    if (i < 0)
                    {
                        (volGuardado.isInMap(n) ? volGuardado[n] : 1.0) => float v;
                        nombres << n; insts << m1.getString(1); ips << ip; puertos << m1.getInt(3); visto << reloj(); vols << v;
                        nombres.size() - 1 => i; n + " se unió" => estado; <<< "[v2] entra", n >>>;
                    }
                    m1.getString(1) => insts[i]; ip => ips[i]; m1.getInt(3) => puertos[i]; reloj() => visto[i];
                    // respuesta inmediata: estado + la hora de este reloj (para que el invitado mida la diferencia)
                    OscOut o; o.dest(ip, puertos[i]);
                    reloj() => float th;
                    o.start("/v2/estado").add(corriendo).add(seg(inicio)).add(frac(inicio)).add(m1.getInt(4)).add(m1.getFloat(5)).add(seg(th)).add(frac(th)).add(vols[i]).send();
                }
                else if (m1.address == "/v2/chao")
                {
                    buscarNombre(m1.getString(0)) => int i;
                    if (i > 0) quitar(i);
                }
            }
        }
    }

    fun void quitar(int i)
    {
        nombres[i] + " salió" => estado;
        nombres.erase(i); insts.erase(i); ips.erase(i); puertos.erase(i); visto.erase(i); vols.erase(i);
    }

    // anfitrión: olvida a quien no aparece hace 8 s y reparte la lista cada segundo
    fun void mantenerHost()
    {
        while (true)
        {
            1::second => now;
            if (modo != 1) continue;
            for (nombres.size() - 1 => int i; i >= 1; i--) if (reloj() - visto[i] > 8.0) quitar(i);
            if (nombres.size() > 0) miInst => insts[0];
            resumen() => string s;
            for (1 => int i; i < nombres.size(); i++) { OscOut o; o.dest(ips[i], puertos[i]); o.start("/v2/lista").add(s).send(); }
        }
    }

    fun string resumen()
    {
        if (modo == 2) return listaTexto;
        "" => string s;
        for (0 => int i; i < nombres.size(); i++) s + nombres[i] + "  ->  " + insts[i] + "\n" => s;
        return s;
    }

    // anfitrión (o solo): empezar / detener
    fun void empezar(float desdeObra) { reloj() + CUENTA - desdeObra => inicio; 1 => corriendo; }
    fun void detener() { 0 => corriendo; }
}

Sala sala;

// ------------------------- ESTADO DE LA APP ---------------------------
0 => int pantalla;                 // 0 inicio, 1 elegir, 2 tocar
UI_Int instW(0); UI_Int instR(0);
UI_Bool guia(false);
UI_Float volumen(1.0);
UI_Float volLibre(1.0);            // instrumentos libres (zumbido, Synth 1): ↑/↓
UI_Float velocidadCaida(140.0);    // píxeles por segundo
UI_String ipManual("192.168.");
0 => int verIpManual;
0 => int confirmarSalir;
int teclaAntes[13]; time apretadaEn[13];
0 => int aciertos; 0 => int perdidos;

fun string nombreLaptop()
{
    miIp.rfind(".") => int p;
    if (p < 0) return "Laptop";
    return "Laptop " + miIp.substring(p + 1);
}
fun string reloj(float s)
{
    if (s < 0) return "-" + reloj(-s);
    (s $ int) => int x;
    return (x / 60) + ":" + (x % 60 < 10 ? "0" : "") + (x % 60);
}
fun string nombreInst() { return NOMBRE_W[instW.val()] + " / " + NOMBRE_R[instR.val()]; }

fun void cargarPartes()
{
    pw.cargar(ARCH_W[instW.val()], MODO_W[instW.val()], 0.0);
    pr.cargar(ARCH_R[instR.val()], MODO_R[instR.val()], LARGO_WHITE);
    nombreInst() => sala.miInst;
    0 => aciertos; 0 => perdidos;
}

fun float tObra() { return sala.obra(); }
// la parte que se ve y se toca: Red desde LARGO_WHITE, o PREVIA_RED s antes si la de White ya terminó (se ven caer los
// bloques de Red con cuenta regresiva y el primero llega a la línea justo cuando Red entra; igual que la app)
fun Parte parteActual()
{
    tObra() => float t;
    if (t >= LARGO_WHITE) return pr;
    if (t >= LARGO_WHITE - PREVIA_RED && !pw.quedan(t)) return pr;
    return pw;
}

// cada 2 ms: las grabaciones siguen al reloj de la obra
fun void motor()
{
    while (true)
    {
        tObra() => float t;
        (pantalla == 2 && sala.corriendo) => int c;
        pw.seguir(t, c); pr.seguir(t, c);
        // volumen: el de la app x el que puso el anfitrión x el de los libres
        volumen.val() * (sala.modo == 2 ? sala.miVolumen : (sala.modo == 1 && sala.vols.size() > 0 ? sala.vols[0] : 1.0)) => float v;
        v * (pw.modo == 1 ? volLibre.val() : 1.0) => pw.vol.gain;
        v * (pr.modo == 1 ? volLibre.val() : 1.0) => pr.vol.gain;
        2::ms => now;
    }
}
spork ~ motor();

// teclas y guía (cada cuadro)
fun int teclaApretada(int c)
{
    if (TECLA[c] == 96) return GWindow.key(96) || GWindow.key(161);
    return GWindow.key(TECLA[c]);
}
fun void jugar()
{
    tObra() => float t;
    parteActual() @=> Parte @ p;
    t - p.desde => float tp;
    if (!sala.corriendo) return;
    // guía y perdidos
    for (0 => int k; k < p.bIni.size(); k++)
    {
        if (p.bEstado[k] != 0) continue;
        if (guia.val() && tp >= p.bIni[k] && tp <= p.bIni[k] + p.tarde(k)) { p.abrir(k, tp); aciertos++; }
        else if (tp > p.bIni[k] + p.tarde(k)) { 2 => p.bEstado[k]; perdidos++; }
    }
    // teclas
    for (0 => int c; c < p.nCarriles && c < 13; c++)
    {
        teclaApretada(c) => int ap;
        if (ap && !teclaAntes[c])
        {
            now => apretadaEn[c];
            p.bloquePara(c, tp) => int k;
            if (k >= 0)
            {
                if (p.bAncho[k] == 1) { p.abrir(k, tp); aciertos++; }
                else
                {
                    (c == p.bCarril[k] ? c + 1 : p.bCarril[k]) => int otra;
                    if (teclaApretada(otra) || (now - apretadaEn[otra]) / second < JUNTAS) { p.abrir(k, tp); aciertos++; }
                }
            }
        }
        ap => teclaAntes[c];
    }
    // libres: ↑/↓
    if (p.modo == 1)
    {
        if (GWindow.key(GWindow.KEY_UP)) Math.min(1.5, volLibre.val() + 0.01) => volLibre.val;
        if (GWindow.key(GWindow.KEY_DOWN)) Math.max(0.0, volLibre.val() - 0.01) => volLibre.val;
    }
}

// ------------------------- PANTALLAS ----------------------------------
fun void ventanaCentral(string titulo, float ancho, float alto)
{
    UI.setNextWindowPosEx(@(GWindow.windowSize().x / 2, GWindow.windowSize().y / 2), UI_Cond.Always, @(0.5, 0.5));
    UI.setNextWindowSize(@(ancho, alto), UI_Cond.Always);
    UI.begin(titulo, null, UI_WindowFlags.NoResize | UI_WindowFlags.NoMove | UI_WindowFlags.NoCollapse);
}

fun void accionCrear() { sala.crear(miIp); 1 => pantalla; }
fun void accionSolo() { 0 => sala.modo; 1 => pantalla; }
fun void accionUnirse(string ip) { sala.unirse(nombreLaptop(), miIp, ip); 0 => verIpManual; 1 => pantalla; }
fun void accionTocar() { cargarPartes(); for (0 => int c; c < 13; c++) 0 => teclaAntes[c]; 2 => pantalla; }
fun void accionEmpezar() { pw.reiniciar(); pr.reiniciar(); 0 => aciertos; 0 => perdidos; sala.empezar(0.0); }
fun void accionDetener() { sala.detener(); }
fun void accionInicio() { if (sala.modo == 2) sala.salir(); if (sala.modo != 1) 0 => sala.modo; 0 => pantalla; }
0 => int pidiendo;

fun void pantallaInicio()
{
    ventanaCentral("The World Looks White / Red  -  versión 2 (liviana)", 460, pidiendo ? 420 : 330);
    UI.textWrapped("Versión 2 de respaldo: suena la grabación de cada parte (sin cálculos), pantalla simple y otra forma de sincronizar la sala.");
    UI.separatorText("Practicar");
    if (UI.button("Tocar solo", @(-1, 40))) accionSolo();
    UI.separatorText("Tocar en red (misma Wi-Fi)");
    if (UI.button("Crear sala", @(-1, 40))) accionCrear();
    if (UI.button("Unirse a sala", @(-1, 40))) { 1 => pidiendo; sala.buscar(miIp); }
    if (pidiendo)
    {
        UI.textWrapped(sala.estado);
        if (!sala.buscando && sala.salas.size() == 1 && sala.modo != 2) accionUnirse(sala.salas[0]);   // una sola: entra sola
        for (0 => int i; i < sala.salas.size(); i++) if (UI.button("Entrar a la sala de " + sala.salas[i] + "##s" + i, @(-1, 32))) accionUnirse(sala.salas[i]);
        if (!sala.buscando && UI.button("Buscar otra vez", @(-1, 30))) sala.buscar(miIp);
        if (UI.button("Escribir la IP a mano", @(-1, 28))) 1 => verIpManual;
        if (verIpManual)
        {
            UI.inputText("##ip", ipManual); UI.sameLine();
            if (UI.button("Entrar")) accionUnirse(ipManual.val());
        }
    }
    UI.text("Tu IP: " + miIp);
    UI.end();
}

fun void pantallaElegir()
{
    0 => pidiendo;
    ventanaCentral("Elige tus instrumentos (versión 2)", 520, 420);
    UI.text("Sección 1 - White"); UI.setNextItemWidth(-1); UI.combo("##w", instW, NOMBRE_W);
    UI.text("Sección 2 - Red"); UI.setNextItemWidth(-1); UI.combo("##r", instR, NOMBRE_R);
    (instW.val() == 3 && instR.val() == 8) => int nada;
    if (UI.button("Tocar", @(-1, 50)) && !nada) accionTocar();
    if (nada) UI.textWrapped("Elegiste Ninguno en las dos: elige un instrumento en al menos una.");
    UI.textWrapped("Bloques: aprietas la tecla y suena ese tramo. Zumbido y Synth 1: suenan solos; con las flechas arriba/abajo subes o bajas su volumen.");
    panelSala();
    if (UI.button("Volver al inicio", @(-1, 30))) accionInicio();
    UI.end();
}

UI_Float volUI[32];
fun void panelSala()
{
    if (sala.modo == 0) return;
    UI.separatorText(sala.modo == 1 ? "Tu sala (eres el anfitrión)" : "Sala");
    UI.textWrapped(sala.estado);
    if (sala.modo == 2 && sala.conectado) UI.textWrapped("Reloj con el anfitrión: Wi-Fi " + ((sala.rttMejor * 1000) $ int) + " ms ida y vuelta");
    if (sala.modo == 1)
    {
        for (0 => int i; i < Math.min(sala.nombres.size(), 32) $ int; i++)
        {
            sala.vols[i] => volUI[i].val;
            UI.setNextItemWidth(-200);
            if (UI.slider(sala.nombres[i] + " - " + sala.insts[i] + "##v" + i, volUI[i], 0.0, 2.0)) { volUI[i].val() => sala.vols[i]; volUI[i].val() => sala.volGuardado[sala.nombres[i]]; }
        }
    }
    else UI.text(sala.resumen());
}

fun vec4 colorCarril(int c, float k)
{
    [@(0.95, 0.45, 0.35), @(0.95, 0.70, 0.30), @(0.85, 0.85, 0.35), @(0.45, 0.85, 0.40), @(0.35, 0.80, 0.80),
     @(0.40, 0.60, 0.95), @(0.65, 0.45, 0.95), @(0.90, 0.45, 0.80)] @=> vec3 C[];
    C[c % C.size()] * k => vec3 x;
    return @(x.x, x.y, x.z, 1.0);
}

fun void pantallaTocar()
{
    GWindow.windowSize() => vec2 W;
    W.x * 0.70 => float anchoJuego;
    // zona de juego (izquierda): un ImGui sin bordes, dibujado en 2D
    UI.setNextWindowPos(@(0, 0), UI_Cond.Always);
    UI.setNextWindowSize(@(anchoJuego, W.y), UI_Cond.Always);
    UI.begin("##juego", null, UI_WindowFlags.NoTitleBar | UI_WindowFlags.NoResize | UI_WindowFlags.NoMove | UI_WindowFlags.NoScrollbar | UI_WindowFlags.NoBringToFrontOnFocus);
    tObra() => float t;
    parteActual() @=> Parte @ p;
    t - p.desde => float tp;
    W.y - 90 => float yLinea;
    UI_DrawList.addRectFilled(@(0, 0), @(anchoJuego, W.y), @(0.08, 0.08, 0.10, 1.0), 0.0, 0);
    if (p.modo == 0 && p.nCarriles > 0)
    {
        (anchoJuego - 20) / p.nCarriles => float ac;
        for (0 => int c; c < p.nCarriles; c++)
        {
            10 + c * ac => float x;
            UI_DrawList.addRectFilled(@(x + 2, 0), @(x + ac - 2, yLinea), colorCarril(c, 0.12), 0.0, 0);
            UI_DrawList.addRectFilled(@(x + 2, yLinea + 8), @(x + ac - 2, yLinea + 60), colorCarril(c, teclaApretada(c) ? 1.2 : 0.45), 6.0, 0);
            UI_DrawList.addText(@(x + ac / 2 - 5, yLinea + 24), @(0, 0, 0, 1), p.etiqueta[c]);
        }
        UI_DrawList.addLine(@(0, yLinea), @(anchoJuego, yLinea), @(1, 1, 1, 0.8), 2.0);
        velocidadCaida.val() => float v;
        for (0 => int k; k < p.bIni.size(); k++)
        {
            yLinea - (p.bIni[k] - tp) * v => float yCab;
            yLinea - (p.bFin[k] - tp) * v => float yCola;
            if (yCab < -20 || yCola > W.y) continue;
            10 + p.bCarril[k] * ac => float x;
            ac * p.bAncho[k] => float ancho;
            (p.bEstado[k] == 2 ? @(0.3, 0.3, 0.32, 1.0) : (p.bEstado[k] == 1 ? colorCarril(p.bCarril[k], 0.5) : colorCarril(p.bCarril[k], 1.0))) => vec4 col;
            // cola (lo que suena) y cabeza (cuándo apretar)
            UI_DrawList.addRectFilled(@(x + ancho * 0.35, Math.max(0, yCola)), @(x + ancho * 0.65, Math.min(yCab, yLinea)), @(col.x, col.y, col.z, 0.45), 0.0, 0);
            if (p.bEstado[k] != 1 && yCab <= yLinea + 12)
            {
                UI_DrawList.addRectFilled(@(x + 4, yCab - 16), @(x + ancho - 4, yCab), col, 4.0, 0);
                if (p.bAncho[k] == 2) UI_DrawList.addText(@(x + ancho / 2 - 18, yCab - 15), @(0, 0, 0, 1), p.etiqueta[p.bCarril[k]] + "+" + p.etiqueta[p.bCarril[k] + 1]);
            }
        }
    }
    // aviso "Prepárate" (igual que la app): franja naranja arriba
    "" => string aviso; "" => string aviso2;
    if (sala.corriendo && t < LARGO_WHITE && LARGO_WHITE - t <= AVISO_RED)
    {
        (p == pr ? "¡RED EN " + (Math.ceil(LARGO_WHITE - t) $ int) + "!" : "PREPÁRATE  ·  Red entra en " + (Math.ceil(LARGO_WHITE - t) $ int) + " s") => aviso;
        NOMBRE_R[instR.val()] + ":  " + pr.primeras() => aviso2;
    }
    else if (sala.corriendo && t >= LARGO_WHITE && t < LARGO_WHITE + 2.5) "¡RED!" => aviso;
    if (aviso != "")
    {
        UI_DrawList.addRectFilled(@(20, 70), @(anchoJuego - 20, aviso2 != "" ? 128 : 104), @(1.0, 0.62, 0.22, 0.95), 8.0, 0);
        UI_DrawList.addText(@(36, 78), @(0, 0, 0, 1), aviso);
        UI_DrawList.addText(@(37, 78), @(0, 0, 0, 1), aviso);          // (dos veces: más gruesa)
        if (aviso2 != "") UI_DrawList.addText(@(36, 102), @(0.1, 0.05, 0, 1), aviso2);
    }
    // texto central
    "" => string msj;
    if (!sala.corriendo) (sala.modo == 2 ? "Esperando al anfitrión" : "Presiona Empezar") => msj;
    else if (t < 0) "" + (Math.ceil(-t) $ int) => msj;
    else if (p == pr && t < LARGO_WHITE) "" + (Math.ceil(LARGO_WHITE - t) $ int) => msj;
    else if (p.modo == -1) (t < LARGO_WHITE ? "No tocas en White - Red entra en " + reloj(LARGO_WHITE - t) : "No tocas en Red") => msj;
    else if (p.modo == 1) "Suena " + (t < LARGO_WHITE ? NOMBRE_W[instW.val()] : "") + "  -  volumen " + ((volLibre.val() * 100) $ int) + " % (flechas arriba/abajo)" => msj;
    else
    {
        for (0 => int k; k < p.bIni.size(); k++) if (p.bIni[k] > tp) { if (p.bIni[k] - tp > 6) "Entra en " + ((p.bIni[k] - tp) $ int) + " s" => msj; break; }
    }
    if (msj != "") UI_DrawList.addText(@(30, 40), @(1, 1, 1, 1), msj);
    UI.end();

    // panel (derecha)
    UI.setNextWindowPos(@(anchoJuego, 0), UI_Cond.Always);
    UI.setNextWindowSize(@(W.x - anchoJuego, W.y), UI_Cond.Always);
    UI.begin("Versión 2 - " + (t < LARGO_WHITE ? "White" : "Red"), null, UI_WindowFlags.NoResize | UI_WindowFlags.NoMove | UI_WindowFlags.NoCollapse);
    UI.textWrapped(nombreInst());
    if (sala.modo != 2)
    {
        if (!sala.corriendo) { if (UI.button("Empezar", @(-1, 44))) accionEmpezar(); }
        else { if (UI.button("Detener", @(-1, 44))) accionDetener(); }
    }
    else UI.textWrapped(sala.corriendo ? "Tocando (manda el anfitrión)" : "Esperando que el anfitrión dé Empezar...");
    UI.progressBar(Math.max(0.0, Math.min(1.0, t / (LARGO_WHITE + LARGO_RED))), @(-1, 0), (sala.corriendo ? reloj(t) : "0:00") + " / " + reloj(LARGO_WHITE + LARGO_RED));
    UI.checkbox("Guía: la app aprieta por ti", guia);
    UI.text("Aciertos: " + aciertos + "   Perdidos: " + perdidos);
    UI.setNextItemWidth(-90); UI.slider("Volumen", volumen, 0.0, 1.5);
    UI.setNextItemWidth(-90); UI.slider("Caída", velocidadCaida, 60.0, 300.0);
    panelSala();
    if (UI.button("Volver a elegir", @(-1, 30))) { if (sala.modo != 2) sala.detener(); 1 => pantalla; }
    if (UI.button("Volver al inicio", @(-1, 30))) { if (sala.modo != 2) sala.detener(); accionInicio(); }
    UI.end();
}

fun void botonSalir()
{
    UI.setNextWindowPosEx(@(GWindow.windowSize().x - 10, GWindow.windowSize().y - 10), UI_Cond.Always, @(1, 1));
    UI.begin("##salir", null, UI_WindowFlags.NoTitleBar | UI_WindowFlags.NoResize | UI_WindowFlags.NoMove | UI_WindowFlags.AlwaysAutoResize);
    if (!confirmarSalir) { if (UI.button("Salir")) 1 => confirmarSalir; }
    else { UI.text("¿Cerrar?"); UI.sameLine(); if (UI.button("Sí")) GWindow.close(); UI.sameLine(); if (UI.button("No")) 0 => confirmarSalir; }
    UI.end();
}

// ------------------------- PRUEBAS (sin tocar el teclado) ---------------
fun void prueba(string quien)
{
    1::second => now;
    if (quien == "prueba_host")
    {
        accionCrear(); 2 => instW.val; 0 => instR.val; accionTocar(); 1 => guia.val;
        <<< "PRUEBA_V2 anfitrión: sala creada, esperando invitado" >>>;
        while (sala.nombres.size() < 2) 100::ms => now;
        <<< "PRUEBA_V2 anfitrión ve:", sala.resumen() >>>;
        0.5 => sala.vols[1]; 0.5 => sala.volGuardado[sala.nombres[1]];
        1::second => now;
        sala.empezar(LARGO_WHITE - 4.0);            // parte 4 s antes de Red (para probar el paso)
        8::second => now;
        <<< "PRUEBA_V2 anfitrión obra", tObra(), "aciertos", aciertos, "órgano suena", pr.puerta.value() >>>;
        3::second => now; accionDetener(); 2::second => now;
        <<< "PRUEBA_V2 fin anfitrión" >>>; GWindow.close();
    }
    else if (quien == "prueba_inv")
    {
        now => time t0;
        1 => pidiendo; sala.buscar(miIp);
        while (pantalla == 0 && now - t0 < 10::second) 20::ms => now;
        while (!sala.conectado && now - t0 < 10::second) 20::ms => now;
        <<< "PRUEBA_V2 invitado entró solo en", (now - t0) / ms, "ms, conectado", sala.conectado >>>;
        0 => instW.val; 2 => instR.val; accionTocar(); 1 => guia.val;
        while (!sala.corriendo) 20::ms => now;
        // salir y volver a entrar con la obra andando
        4::second => now; accionInicio(); 500::ms => now;
        now => time t1; 1 => pidiendo; sala.buscar(miIp);
        while ((pantalla == 0 || !sala.conectado) && now - t1 < 10::second) 20::ms => now;
        accionTocar();
        <<< "PRUEBA_V2 invitado VOLVIÓ en", (now - t1) / ms, "ms, corriendo", sala.corriendo >>>;
        3::second => now;
        <<< "PRUEBA_V2 invitado obra", tObra(), "(reloj del anfitrión - el mío:", sala.offset * 1000, "ms, viaje", sala.rttMejor * 1000, "ms) volumen", sala.miVolumen, "piano suena", pr.puerta.value(), "pos", pr.buf.pos() / pr.frec + pr.desde >>>;
        while (sala.corriendo) 20::ms => now;
        <<< "PRUEBA_V2 invitado se detuvo con el anfitrión" >>>;
        1::second => now; GWindow.close();
    }
    else if (quien == "prueba_solo")
    {
        accionSolo(); 0 => instW.val; 0 => instR.val; accionTocar(); 1 => guia.val;
        sala.empezar(18.0); 8::second => now;
        <<< "PRUEBA_V2 solo: obra", tObra(), "aciertos", aciertos, "caja suena", pw.puerta.value() >>>;
        // transición: la caja ya terminó, a 8 s de Red la pantalla pasa a Red
        sala.empezar(LARGO_WHITE - 10.0); 3::second => now;
        <<< "PRUEBA_V2 solo: obra", tObra(), "muestra", (parteActual() == pr ? "Red (adelantado)" : "White"), "| aviso:", NOMBRE_R[instR.val()] + ": " + pr.primeras() >>>;
        9::second => now;
        <<< "PRUEBA_V2 solo: obra", tObra(), "aciertos", aciertos, "órgano suena", pr.puerta.value() >>>;
        sala.empezar(LARGO_WHITE + 18.0); 6::second => now;
        <<< "PRUEBA_V2 solo: obra", tObra(), "aciertos", aciertos, "órgano suena", pr.puerta.value(), "pos", pr.buf.pos() / pr.frec + pr.desde >>>;
        accionDetener(); 1::second => now; GWindow.close();
    }
}
if (PRUEBA != "") spork ~ prueba(PRUEBA);

// ------------------------- BUCLE PRINCIPAL ----------------------------
GWindow.title("The World Looks White / Red - versión 2 (liviana)");
while (true)
{
    GG.nextFrame() => now;
    if (pantalla == 0) pantallaInicio();
    else if (pantalla == 1) pantallaElegir();
    else { jugar(); pantallaTocar(); }
    botonSalir();
}
