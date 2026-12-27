"""Een uitdrukking vertalen, met het type erbij."""
import re

from .lezen import *
from .typen import *
from .woorden import *

VOORRANG = {"or": 1, "and": 2, "&": 7, "==": 5, "!=": 5, "<": 6, ">": 6, "<=": 6, ">=": 6, "+": 9, "-": 9, "*": 10, "/": 10, "%": 10}


class Zin:
    def __init__(self, vert, code):
        self.v, self.t, self.i, self.code = vert, tokens(code), 0, code

    def kijk(self, k=0):
        return self.t[self.i + k][1] if self.i + k < len(self.t) else None

    def neem(self, w=None):
        if self.i >= len(self.t):
            raise SyntaxError("einde: " + self.code)
        s, x = self.t[self.i]
        if w is not None and x != w:
            raise SyntaxError("verwacht %r, kreeg %r in: %s" % (w, x, self.code))
        self.i += 1
        return s, x

    def alles(self):
        r = self.uitdr()
        if self.i != len(self.t):
            raise SyntaxError("rest %s in: %s" % (self.t[self.i:self.i + 5], self.code))
        return r

    def uitdr(self):
        a, ta = self.bin(1)
        if self.kijk() == "if":
            self.neem()
            c = self.voorwaarde(self.bin(1))
            self.neem("else")
            b, tb = self.uitdr()
            t = ta if ta == tb else "double" if {ta, tb} <= {"double", "int64_t"} else ta or tb
            if ta != tb and "Variant" in (ta, tb):
                t = tb if ta == "Variant" else ta
                a, b = "%s(%s)" % (t, a), "%s(%s)" % (t, b)
            return "%s ? %s : %s" % (c, a, b), t, "tern"
        return a, ta

    @staticmethod
    def voorwaarde(r):
        return "ja(%s)" % r[0] if r[1] in ("Variant", None) else r[0]

    def bin(self, p):
        if self.kijk() == "not" and p <= 3:
            self.neem()
            x = self.voorwaarde(self.bin(3))
            links = ("!" + x if re.match(r"^[\w.\->:]+(\([^()]*\))?$", x) else "!(%s)" % x), "bool"
        else:
            links = self.eenv()
        while True:
            o = self.kijk()
            if o == "as":
                self.neem()
                t = ctype(self.neem()[1])
                links = (links[0] if t == "Variant" else "%s(%s)" % (t, links[0])), t
                continue
            if o not in VOORRANG or VOORRANG[o] < p:
                return links
            q = VOORRANG[o]
            self.neem()
            rechts = self.bin(q + 1)
            a, ta = links[:2]
            b, tb = rechts[:2]
            if o in ("and", "or"):
                a, b = self.voorwaarde(links), self.voorwaarde(rechts)
                if o == "or":
                    a, b = ["(%s)" % x if "&&" in re.sub(r"\([^()]*(\([^()]*\)[^()]*)*\)", "", x) else x for x in (a, b)]
                links = "%s %s %s" % (a, "&&" if o == "and" else "||", b), "bool"
            elif q in (5, 6):
                if ta == "Variant" and tb != "nullptr_t":
                    a = "%s(%s)" % ("getal" if tb in ("double", "int64_t") else tb if tb != "std::string" else "tekst", a)
                if tb == "Variant":
                    b = "%s(%s)" % ("getal" if ta in ("double", "int64_t") else ta if ta != "std::string" else "tekst", b)
                links = "%s %s %s" % (a, o, b), "bool"
            else:
                t = None
                for x in (ta, tb):
                    if x in ("Vector2", "Vector3", "Basis", "std::string"):
                        t = x
                if ta == "Basis" and tb == "Vector3":
                    t = "Vector3"
                if t is None:
                    t = "int64_t" if ta == tb == "int64_t" else "double" if ta and tb else None
                if t == "std::string":      # "tekst %d" % getal
                    links = "tekst_met(%s, %s)" % (a, re.sub(r"^Variant::lijst\(\{(.*)\}\)$", r"\1", b)), t
                    continue
                if ta == "Variant":
                    a = "getal(%s)" % a
                if tb == "Variant":
                    b = "getal(%s)" % b
                links = "%s %s %s" % (a, o, b), t

    def eenv(self):
        o = self.kijk()
        if o == "-":
            self.neem()
            r = self.eenv()
            return "-" + r[0], r[1]
        if o == "+":
            self.neem()
            return self.eenv()
        return self.achter(self.kern())

    def args(self, eind=")"):
        uit = []
        while self.kijk() != eind:
            uit.append(self.uitdr())
            if self.kijk() == ",":
                self.neem()
        self.neem(eind)
        return uit

    def lijst(self):
        return "Variant::lijst({%s})" % ", ".join(self.als_variant(x) for x in self.args("]"))

    @staticmethod
    def als_variant(x):
        return x[0]

    def kern(self):
        s, x = self.neem()
        if s == "num":
            x = x.replace("_", "")
            if re.match(r"^\d+$|^0x", x):
                return x, "int64_t"
            if x.startswith("."):
                x = "0" + x
            return re.sub(r"\.(?=$|e|E)", ".0", x), "double"
        if s == "str":
            return x, "std::string"
        if x == "(":
            r = self.uitdr()
            self.neem(")")
            return "(%s)" % r[0], r[1]
        if x == "[":
            return self.lijst(), "Variant"
        if x == "{":
            paren = []
            while self.kijk() != "}":
                k = self.neem()[1]
                self.neem(":")
                paren.append("{%s, %s}" % (k, self.uitdr()[0]))
                if self.kijk() == ",":
                    self.neem()
            self.neem("}")
            return "Variant::boek({%s})" % ", ".join(paren), "Variant"
        if s != "id":
            raise SyntaxError("onverwacht %r in %s" % (x, self.code))
        if self.kijk() == "(":
            return self.aanroep(x)
        if x in CONSTANTEN:
            return CONSTANTEN[x], {"true": "bool", "false": "bool", "null": "nullptr_t"}.get(x, "double")
        if x in KENNIS or x in ("Vector2", "Vector3", "Basis", "RandomNumberGenerator") or x in PACKED:
            self.neem(".")
            y = self.neem()[1]
            if y == "new":
                self.neem("("); self.neem(")")
                return x + "()", x
            if x in KENNIS:
                k = KENNIS[x]
                if self.kijk() == "(":
                    self.neem()
                    return "%s::%s(%s)" % (x, y, self.argtekst(self.args())), k.funcs[y]
                return "%s::%s" % (x, y), k.consts[y]
            return "%s::%s" % (x, y), x
        return x, self.v.soort(x)

    @staticmethod
    def argtekst(args):
        return ", ".join(a[0] for a in args)

    def aanroep(self, x):
        self.neem("(")
        if x == "func":
            raise SyntaxError("lambda")
        args = self.args()
        t = None
        if x in ("float", "int", "bool", "str"):
            t = {"float": "double", "int": "int64_t", "bool": "bool", "str": "std::string"}[x]
            if args[0][1] == t:
                return (args[0][0] if re.match(r"^[\w.]+$|^\w[\w.]*\([^()]*\)$", args[0][0]) else "(%s)" % args[0][0]), t
        elif x == "super":
            x = "%s::%s" % (self.v.kl.ouder, self.v.functie)
            t = "void"
        elif x in FUNCTIES:
            t = FUNCTIES[x]
        elif x in ("Vector2", "Vector3", "Basis"):
            t = x
        elif x in PACKED:
            if not args:
                return x + "()", x
            m = re.match(r"Variant::lijst\((\{.*\})\)$", args[0][0])
            if m:
                inh = m.group(1)
                return x + inh, x
            return "naar_%s(%s)" % (x, args[0][0]), x
        elif x == "Callable":
            return "nullptr", "Callable"
        elif x == "punt_in_veelhoek":
            t = "bool"
        elif x in self.v.kl.funcs:
            t = self.v.kl.funcs[x]
        else:
            raise SyntaxError("onbekende functie %s in %s" % (x, self.code))
        return "%s(%s)" % (HERNOEM.get(x, x), self.argtekst(args)), t

    def achter(self, r):
        while True:
            o = self.kijk()
            a, t = r[:2]
            if o == ".":
                self.neem()
                y = self.neem()[1]
                pijl = "->" if t == "LakeData" else "."
                if self.kijk() == "(":
                    self.neem()
                    args = self.args()
                    tx = self.argtekst(args)
                    if t == "Callable" or a in CALLABLES:
                        if y == "is_valid":
                            r = "static_cast<bool>(%s)" % a, "bool"
                        else:
                            r = "%s(%s)" % (a, tx), CALLABLES[a].split("(")[0] if a in CALLABLES else "Vector3"
                    elif t in KENNIS:
                        r = "%s%s%s(%s)" % (a, pijl, y, tx), KENNIS[t].funcs[y]
                    elif y == "get":
                        r = "%s.get(%s)" % (a, tx), "Variant"
                    elif y == "duplicate":
                        r = "%s.duplicate()" % a, t
                    elif y in ("lerp", "normalized", "snapped") or y in METHODEN:
                        r = "%s.%s(%s)" % (a, y, tx), METHODEN.get(y, t)
                    else:
                        r = "%s.%s(%s)" % (a, y, tx), "void"
                elif t in KENNIS:
                    k = KENNIS[t]
                    r = "%s%s%s" % (a, pijl, y), k.velden.get(y) or k.consts[y]
                elif t == "Basis" and y in "xyz":
                    r = "%s.kolom(%d)" % (a, "xyz".index(y)), "Vector3"
                elif t in ("Vector2", "Vector3"):
                    r = "%s.%s" % (a, y), "double"
                elif t == "Variant":
                    r = '%s["%s"]' % (a, y), "Variant"
                else:
                    raise SyntaxError("veld .%s van %s (%s) in %s" % (y, a, t, self.code))
            elif o == "[":
                self.neem()
                k = self.uitdr()
                self.neem("]")
                r = "%s[%s]" % (a, k[0]), element(t)
            else:
                return r


# ---------------------------------------------------------------- opdrachten
