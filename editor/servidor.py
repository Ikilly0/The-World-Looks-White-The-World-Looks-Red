"""Servidor local del editor de notas (solo en este computador: 127.0.0.1).
Uso: python editor/servidor.py [puerto]     -> http://localhost:8765
Sirve la página (editor/index.html), la grabación de White, las muestras de la caja y los datos;
y guarda las notas que se editan en editor/datos/<pista>.json (con una copia de respaldo en
editor/datos/historial/ cada vez que se guarda).
"""
import json, sys, time, re, shutil
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from pathlib import Path
from urllib.parse import unquote, urlparse

RAIZ = Path(__file__).resolve().parent.parent
EDITOR = RAIZ / "editor"
DATOS = EDITOR / "datos"
HIST = DATOS / "historial"
HIST.mkdir(parents=True, exist_ok=True)
# rutas que se pueden pedir (además de /editor/...)
PERMITIDAS = {
    "/audio/white.wav": RAIZ / "referencia" / "fl_white_sol" / "White completa (tiempo de la app).wav",
    "/audio/red.wav": RAIZ / "referencia" / "fondo_red.wav",
}
CARPETAS = {"/muestras/musicbox/": RAIZ / "muestras" / "musicbox", "/datos/": DATOS, "/": EDITOR}
NOMBRE_PISTA = re.compile(r"^[a-z0-9_]{1,40}$")


class Manejador(SimpleHTTPRequestHandler):
    def log_message(self, fmt, *args):
        pass

    def _json(self, obj, code=200):
        b = json.dumps(obj, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(b)))
        self.end_headers()
        self.wfile.write(b)

    def translate_path(self, path):
        p = unquote(urlparse(path).path)
        if p in PERMITIDAS:
            return str(PERMITIDAS[p])
        if p == "/":
            return str(EDITOR / "index.html")
        for pref, carpeta in CARPETAS.items():
            if p.startswith(pref):
                destino = (carpeta / p[len(pref):]).resolve()
                if carpeta.resolve() in destino.parents or destino == carpeta.resolve():
                    return str(destino)
        return str(EDITOR / "__no_existe__")

    def end_headers(self):
        if not self.path.startswith("/audio/") and not self.path.startswith("/muestras/"):
            self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def do_GET(self):
        p = urlparse(self.path).path
        if p == "/api/pistas":
            lista = []
            for f in sorted(DATOS.glob("*.json")):
                if f.stem == "espectro":
                    continue
                d = json.loads(f.read_text(encoding="utf-8"))
                lista.append({"pista": f.stem, "nombre": d.get("nombre", f.stem), "notas": len(d.get("notas", []))})
            return self._json(lista)
        if p == "/api/estado":
            # cuándo cambió cada pista (la página recarga sola si yo cambio el archivo)
            return self._json({f.stem: f.stat().st_mtime for f in DATOS.glob("*.json") if f.stem != "espectro"})
        m = re.match(r"^/api/pista/([^/]+)$", p)
        if m:
            nombre = m.group(1)
            f = DATOS / f"{nombre}.json"
            if not NOMBRE_PISTA.match(nombre) or not f.exists():
                return self._json({"error": "no existe"}, 404)
            d = json.loads(f.read_text(encoding="utf-8"))
            d["mtime"] = f.stat().st_mtime
            return self._json(d)
        return super().do_GET()

    def do_POST(self):
        p = urlparse(self.path).path
        m = re.match(r"^/api/pista/([^/]+)$", p)
        if not m or not NOMBRE_PISTA.match(m.group(1)):
            return self._json({"error": "ruta"}, 404)
        largo = int(self.headers.get("Content-Length", "0"))
        if largo > 5_000_000:
            return self._json({"error": "muy grande"}, 413)
        try:
            d = json.loads(self.rfile.read(largo).decode("utf-8"))
            notas = [{"t": round(float(n["t"]), 4), "d": round(float(n["d"]), 4), "n": int(n["n"]),
                      "v": max(1, min(127, int(n["v"]))), "g": int(n.get("g", 0))} for n in d["notas"]]
        except Exception as e:
            return self._json({"error": f"datos: {e}"}, 400)
        notas.sort(key=lambda n: (n["t"], -n["n"]))
        f = DATOS / f"{m.group(1)}.json"
        viejo = json.loads(f.read_text(encoding="utf-8")) if f.exists() else {}
        nuevo = {"pista": m.group(1), "nombre": d.get("nombre", viejo.get("nombre", m.group(1))),
                 "notas": notas, "mensaje": str(d.get("mensaje", ""))[:5000]}
        if "config" in viejo:
            nuevo["config"] = viejo["config"]       # canción, tempo y sonido de la pista: los pongo yo
        if f.exists():
            shutil.copy2(f, HIST / f"{m.group(1)}_{time.strftime('%Y%m%d_%H%M%S')}.json")
            viejos = sorted(HIST.glob(f"{m.group(1)}_*.json"))
            for v in viejos[:-200]:
                v.unlink()
        f.write_text(json.dumps(nuevo, ensure_ascii=False, indent=1), encoding="utf-8")
        return self._json({"ok": True, "mtime": f.stat().st_mtime, "notas": len(notas)})


if __name__ == "__main__":
    puerto = int(sys.argv[1]) if len(sys.argv) > 1 else 8765
    print(f"Editor de notas: http://localhost:{puerto}")
    ThreadingHTTPServer(("127.0.0.1", puerto), Manejador).serve_forever()
