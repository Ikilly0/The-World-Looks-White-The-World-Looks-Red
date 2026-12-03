"""Lector mínimo de SoundFont 2 (.sf2): presets, zonas de instrumento y muestras.
Lo usa herramientas/armar_muestras_sf2.py. Sin dependencias (solo numpy)."""
import struct
import numpy as np

GEN = {0: "startOff", 1: "endOff", 2: "startloopOff", 3: "endloopOff", 4: "startCoarse", 8: "filtroFc", 9: "filtroQ",
       12: "endCoarse", 17: "pan", 33: "envDelay", 34: "envAtaque", 35: "envHold", 36: "envCaida", 37: "envSostenido",
       38: "envSoltar", 41: "instrumento", 43: "rangoTeclas", 44: "rangoVel", 45: "startloopCoarse", 48: "atenuacion",
       50: "endloopCoarse", 51: "tonoGrueso", 52: "tonoFino", 53: "muestra", 54: "modoMuestra", 56: "escalaAfinacion",
       58: "raiz"}


class SF2:
    def __init__(self, ruta):
        self.f = open(ruta, "rb")
        f = self.f
        f.seek(0)
        _, tam = struct.unpack("<4sI", f.read(8)); f.read(4)
        fin = 8 + tam; o = 12
        self.pdta = {}
        while o < fin:
            f.seek(o); cid, sz = struct.unpack("<4sI", f.read(8)); tipo = f.read(4)
            if cid == b"LIST" and tipo == b"sdta":
                p = o + 12
                while p < o + 8 + sz:
                    f.seek(p); c2, s2 = struct.unpack("<4sI", f.read(8))
                    if c2 == b"smpl": self.smpl_ofs, self.smpl_tam = p + 8, s2
                    p += 8 + s2 + (s2 & 1)
            if cid == b"LIST" and tipo == b"pdta":
                p = o + 12
                while p < o + 8 + sz:
                    f.seek(p); c2, s2 = struct.unpack("<4sI", f.read(8))
                    self.pdta[c2.decode()] = f.read(s2)
                    p += 8 + s2 + (s2 & 1)
            o += 8 + sz + (sz & 1)
        d = self.pdta
        self.phdr = [struct.unpack("<20sHHHIII", d["phdr"][i:i + 38]) for i in range(0, len(d["phdr"]), 38)]
        self.pbag = [struct.unpack("<HH", d["pbag"][i:i + 4]) for i in range(0, len(d["pbag"]), 4)]
        self.pgen = [struct.unpack("<Hh", d["pgen"][i:i + 4]) for i in range(0, len(d["pgen"]), 4)]
        self.pgen_raw = [d["pgen"][i + 2:i + 4] for i in range(0, len(d["pgen"]), 4)]
        self.inst = [struct.unpack("<20sH", d["inst"][i:i + 22]) for i in range(0, len(d["inst"]), 22)]
        self.ibag = [struct.unpack("<HH", d["ibag"][i:i + 4]) for i in range(0, len(d["ibag"]), 4)]
        self.igen = [struct.unpack("<Hh", d["igen"][i:i + 4]) for i in range(0, len(d["igen"]), 4)]
        self.igen_raw = [d["igen"][i + 2:i + 4] for i in range(0, len(d["igen"]), 4)]
        self.shdr = [struct.unpack("<20sIIIIIBbHH", d["shdr"][i:i + 46]) for i in range(0, len(d["shdr"]), 46)]

    @staticmethod
    def _nombre(b): return b.split(b"\0")[0].decode("latin1")

    def _zonas(self, bags, gens, raws, b0, b1):
        zonas = []
        for b in range(b0, b1):
            g0, g1 = bags[b][0], bags[b + 1][0]
            z = {}
            for g in range(g0, g1):
                op, val = gens[g]
                if op in (43, 44): z[GEN[op]] = (raws[g][0], raws[g][1])
                elif op in (41, 53): z[GEN[op]] = struct.unpack("<H", raws[g])[0]
                else: z[GEN.get(op, op)] = val
            zonas.append(z)
        return zonas

    def preset(self, banco, programa):
        for i, (nom, prog, bank, bag, *_r) in enumerate(self.phdr[:-1]):
            if bank == banco and prog == programa:
                return self._nombre(nom), self._zonas(self.pbag, self.pgen, self.pgen_raw, bag, self.phdr[i + 1][3])
        raise KeyError((banco, programa))

    def instrumento(self, i):
        nom, bag = self.inst[i]
        return self._nombre(nom), self._zonas(self.ibag, self.igen, self.igen_raw, bag, self.inst[i + 1][1])

    def muestra(self, i):
        nom, ini, fin, li, lf, sr, raiz, corr, link, tipo = self.shdr[i]
        self.f.seek(self.smpl_ofs + 2 * ini)
        x = np.frombuffer(self.f.read(2 * (fin - ini)), dtype="<i2").astype(np.float32) / 32768
        return dict(nombre=self._nombre(nom), datos=x, loop=(li - ini, lf - ini), sr=sr, raiz=raiz, corr=corr, link=link, tipo=tipo)
