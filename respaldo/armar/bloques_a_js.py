"""Pasa respaldo/bloques/*.txt (de exportar_bloques.ck) a respaldo/navegador/bloques.js para la versión 3."""
import json, pathlib
raiz = pathlib.Path(__file__).resolve().parents[1]
datos = {}
for f in sorted((raiz / "bloques").glob("*.txt")):
    lineas = [l for l in f.read_text(encoding="utf-8").splitlines() if l and not l.startswith("#")]
    teclas = lineas[0].split()
    b = [[round(float(x), 3) for x in l.split()[:2]] + [int(x) for x in l.split()[2:5]] for l in lineas[1:]]
    datos[f.stem] = {"teclas": teclas, "b": b}
(raiz / "navegador" / "bloques.js").write_text("const BLOQUES = " + json.dumps(datos, separators=(",", ":")) + ";\n", encoding="utf-8")
print({k: len(v["b"]) for k, v in datos.items()})
