"""Regels en blokken vertalen."""
import re

from .lezen import *
from .typen import *
from .woorden import *
from .zin import *


class Vertaler:
    def __init__(self, kl):
        self.kl, self.lagen, self.uit = kl, [], []

    def soort(self, x):
        for laag in reversed(self.lagen):
            if x in laag:
                return laag[x]
        if x in self.kl.velden:
            return self.kl.velden[x]
        if x in self.kl.consts:
            return self.kl.consts[x]
        raise SyntaxError("onbekende naam %s" % x)

    def zin(self, code):
        return Zin(self, code).alles()

    def schrijf(self, diep, s, com=""):
        self.uit.append("\t" * diep + s + ("  " if s and com else "") + com)

    def com(self, c):
        return ("//" + c.lstrip("#").rstrip().replace("\\", "/")) if c else ""

    @staticmethod
    def delen(code, scheider=";"):
        uit, buf, d, q = [], "", 0, False
        for c in code:
            if c == '"':
                q = not q
            if not q:
                d += c in "([{"
                d -= c in ")]}"
                if c == scheider and d == 0:
                    uit.append(buf.strip()); buf = ""
                    continue
            buf += c
        return [x for x in uit + [buf.strip()] if x]

    def decl(self, code):
        """var-regel -> (naam, ctype, waarde of None)"""
        m = re.match(r"(?:var|const)\s+(\w+)\s*(?::\s*([\w\[\]]+))?\s*(?::?=\s*(.+))?$", code, re.S)
        naam, t, w = m.groups()
        t = ctype(t) if t else None
        if t is None and re.search(r":=|^const", code) is None and w is not None:
            t = "Variant"
        if t == "Callable":
            return naam, t, w, None
        if w is None:
            return naam, t, None, None
        r = self.zin(w)
        if t is None:
            t = r[1]
            if t in (None, "void"):
                raise SyntaxError("geen type voor " + code)
        return naam, t, r[0], r[1]

    def opdracht(self, code, diep, com):
        c = self.com(com)
        w = re.match(r"\w+", code)
        w = w.group(0) if w else ""
        if code == "pass":
            return
        if w == "var":
            m = re.match(r"var (\w+) := func\((\w+): Vector3\) -> Vector3:$", code)
            naam, t, x, tx = self.decl(code)
            self.lagen[-1][naam] = t
            if x is None:
                x = {"double": " = 0.0", "int64_t": " = 0", "bool": " = false"}.get(t, "")
            elif x == t + "()" or (t.startswith("Lijst<") and x == "Variant::lijst({})"):
                x = ""
            elif t in PACKED and x.startswith(t + "{"):
                x = " = " + x
            elif tx == "Variant" and t in PACKED:
                raise SyntaxError("lijst uit variant: " + code)
            elif tx == "Variant" and t in ("int64_t", "bool"):
                x = " = %s(%s)" % ("geheel" if t == "int64_t" else "ja", x)
            else:
                x = " = " + x
            self.schrijf(diep, "%s %s%s;" % (t, naam, x), c)
        elif w in ("return", "break", "continue"):
            r = code[len(w):].strip()
            if r.startswith("[") and self.terug.startswith("Lijst<"):
                w, r = "return {%s}" % self.zin(r)[0][len("Variant::lijst({"):-2], ""
            self.schrijf(diep, w + (" " + self.zin(r)[0] if r else "") + ";", c)
        else:
            m = re.match(r"(.+?[^=!<>+\-*/%])\s*(\+=|-=|\*=|/=|%=|=)(?!=)\s*(.+)$", self.maskeer(code), re.S)
            if m:
                a = code[:m.end(1)]
                b = code[m.start(3):]
                la, lb = self.zin(a), self.zin(b)
                rb = lb[0]
                if la[1] in PACKED or (la[1] or "").startswith("Lijst<"):
                    rb = re.sub(r"^Variant::lijst\(\{(.*)\}\)$", r"{\1}", rb)
                if lb[1] == "Variant" and la[1] in ("double", "int64_t", "bool", "std::string"):
                    rb = "%s(%s)" % ({"double": "getal", "int64_t": "geheel", "bool": "ja", "std::string": "tekst"}[la[1]], rb)
                if la[1] == "Variant" and m.group(2) != "=":
                    raise SyntaxError("rekenen op een variant: " + code)
                if la[1] in ("int64_t",) and "[" in la[0] and element(self._lijsttype(la[0])) == "int64_t" and self._lijsttype(la[0]) != "Lijst<int64_t>":
                    rb = "static_cast<%s>(%s)" % ("uint8_t" if self._lijsttype(la[0]) == "PackedByteArray" else "int32_t", rb)
                self.schrijf(diep, "%s %s %s;" % (la[0], m.group(2), rb), c)
            else:
                self.schrijf(diep, self.zin(code)[0] + ";", c)

    def _lijsttype(self, x):
        naam = x.split("[")[0].split(".")
        try:
            return self.soort(naam[0]) if len(naam) == 1 else KENNIS[self.soort(naam[0])].velden.get(naam[1])
        except (SyntaxError, KeyError):
            return None

    @staticmethod
    def maskeer(code):
        """Alles tussen haakjes en aanhalingstekens onzichtbaar maken, met dezelfde lengte."""
        uit, d, q = "", 0, False
        for c in code:
            if c == '"':
                q = not q
            if c in ")]}" and not q:
                d -= 1
            uit += c if d == 0 and not q else "_"
            if c in "([{" and not q:
                d += 1
        return uit

    def blok(self, regels, diep):
        self.lagen.append({})
        for r in regels:
            try:
                self.regel(r, diep)
            except (SyntaxError, KeyError, AttributeError) as e:
                raise SystemExit("%s regel %d: %r\n   %s" % (self.kl.naam, r.nr, e, r.code))
        self.lagen.pop()

    def met_blok(self, kop, r, diep, na=""):
        """Kop met een blok eronder, of met de opdracht op dezelfde regel."""
        self.schrijf(diep, kop + " {", self.com(r.com))
        if na:
            self.lagen.append({})
            for d in self.delen(na):
                self.opdracht(d, diep + 1, "")
            self.lagen.pop()
        self.blok(r.blok, diep + 1)
        self.schrijf(diep, "}")

    def kop(self, code):
        """Splitst 'if x: y' in voorwaarde en rest."""
        m = self.maskeer(code)
        i = m.index(":")
        return code[:i], code[i + 1:].strip()

    def regel(self, r, diep):
        code = r.code
        if not code:
            self.schrijf(diep if r.com else 0, "", self.com(r.com))
            return
        w = re.match(r"\w*", code).group(0)
        if w in ("if", "elif", "while"):
            v, na = self.kop(code)
            z = self.zin(v[len(w):])
            c = Zin.voorwaarde(z)
            if w == "elif":
                while self.uit[-1].strip() == "":
                    self.uit.pop()
                if self.uit[-1].strip() != "}":      # commentaar tussen } en else
                    i = len(self.uit) - 1
                    while self.uit[i].strip().startswith("//"):
                        i -= 1
                    self.uit[i], w = self.uit[i][:-1] + "} else if", "if"
                    raise SyntaxError("commentaar voor elif")
                self.uit.pop()
                self.met_blok("} else if (%s)" % c, r, diep, na)
            else:
                self.met_blok("%s (%s)" % (w, c), r, diep, na)
        elif w == "else":
            _, na = self.kop(code)
            while self.uit[-1].strip() == "":
                self.uit.pop()
            if self.uit[-1].strip() != "}":
                raise SyntaxError("commentaar voor else")
            self.uit.pop()
            self.met_blok("} else", r, diep, na)
        elif w == "for":
            v, na = code, ""
            m = re.match(r"for (\w+)(?::\s*(\w+))? in (.+)$", code)
            naam, t, rest = m.groups()
            k = self.maskeer(rest).rindex(":") if ":" in self.maskeer(rest) else len(rest)
            bron, na = rest[:k], rest[k + 1:].strip()
            self.lagen.append({})
            g = re.match(r"range\((.+)\)$", bron)
            if g:
                a = [self.zin(x)[0] for x in self.delen(g.group(1), ",")]
                van, tot, stap = ("0", a[0], "1") if len(a) == 1 else (a[0], a[1], "1") if len(a) == 2 else a
                self.lagen[-1][naam] = "int64_t"
                if stap.startswith("-"):
                    kop = "for (int64_t %s = %s; %s > %s; %s)" % (naam, van, naam, tot, naam + "--" if stap == "-1" else "%s += %s" % (naam, stap))
                else:
                    kop = "for (int64_t %s = %s; %s < %s; %s)" % (naam, van, naam, tot, naam + "++" if stap == "1" else "%s += %s" % (naam, stap))
            else:
                z = self.zin(bron)
                if z[1] == "int64_t":
                    self.lagen[-1][naam] = "int64_t"
                    kop = "for (int64_t %s = 0; %s < %s; %s++)" % (naam, naam, z[0], naam)
                else:
                    e = ctype(t) if t else element(z[1])
                    self.lagen[-1][naam] = e
                    kop = "for (%s %s : %s)" % ("const " + e + "&" if e in ("Vector2", "Vector3") else e, naam, z[0])
            self.met_blok(kop, r, diep, na)
            self.lagen.pop()
        elif w == "match":
            v = self.zin(self.kop(code)[0][5:])[0]
            eerste = True
            for q in r.blok:
                if not q.code:
                    self.schrijf(diep, "", self.com(q.com)) if q.com else None
                    continue
                geval, na = self.kop(q.code)
                if geval == "_":
                    kop = "} else"
                else:
                    kop = ("" if eerste else "} else ") + "if (%s == %s)" % (v, geval)
                if not eerste:
                    self.uit.pop()
                eerste = False
                self.met_blok(kop, q, diep, na)
        elif re.match(r"var \w+ := func\(", code):
            m = re.match(r"var (\w+) := func\((\w+): Vector3\) -> Vector3:$", code)
            self.lagen[-1][m.group(1)] = "Callable"
            self.schrijf(diep, "const auto %s = [&](const Vector3& %s) -> Vector3 {" % m.groups(), self.com(r.com))
            self.lagen.append({m.group(2): "Vector3"})
            self.blok(r.blok, diep + 1)
            self.lagen.pop()
            self.schrijf(diep, "};")
        else:
            d = self.delen(code)
            for i, x in enumerate(d):
                self.opdracht(x, diep, r.com if i == len(d) - 1 else "")


# ---------------------------------------------------------------- klassen
