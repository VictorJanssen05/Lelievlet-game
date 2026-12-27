"""Een hele klasse vertalen en als .h en .cpp wegschrijven."""
import os
import re

from .lezen import *
from .typen import *
from .vertaler import *
from .woorden import *


def params(tekst):
    uit = []
    for p in Vertaler.delen(tekst, ","):
        m = re.match(r"(\w+)\s*(?::\s*([\w\[\]]+))?\s*(?::?=\s*(.+))?$", p)
        n, t, d = m.groups()
        if t is None:
            t = "bool" if d in ("true", "false") else "float" if d and "." in d else "int"
        uit.append((n, ctype(t), d))
    return uit


def pcpp(p, lijf, kl, v, met_std):
    n, t, d = p
    if t == "Callable":
        s = "const std::function<%s>& %s" % (CALLABLES[n], n)
    elif t in PACKED or t.startswith("Lijst<"):
        wijzigt = re.search(r"\b%s(\[[^=\n]*\]\s*[-+*/]?=[^=]|\.(append|fill|resize|clear|lees)\b)" % n, lijf) or n in ("v", "idx") and False
        s = "%s%s& %s" % ("" if wijzigt else "const ", t, n)
    elif t in ("Vector2", "Vector3", "Basis", "std::string"):
        s = ("const %s& %s" if not re.search(r"(?m)(^|;)\s*%s(\.\w)?\s*[-+*/]?=[^=]" % n, lijf) else "%s %s") % (t, n)
    elif t == "LakeData":
        s = "LakeData* " + n
    elif t in KENNIS:
        s = "%s& %s" % (t, n)
    else:
        s = "%s %s" % (t, n)
    if d and met_std:
        s += " = " + v.zin(d)[0]
    return s


FUNC = re.compile(r"(static )?func (\w+)\((.*)\)\s*(?:->\s*([\w\[\]]+))?\s*:$", re.S)


def verzamel(kl, regels):
    v = Vertaler(kl)
    for r in regels:
        if r.code.startswith("extends ") and r.code[8:].strip() in KENNIS:
            kl.erf(KENNIS[r.code[8:].strip()])
    for r in regels:
        m = FUNC.match(r.code)
        if m:
            kl.funcs[m.group(2)] = ctype(m.group(4) or "void")
    for soort, doel in (("const ", kl.consts), ("var ", kl.velden)):      # eerst de vaste getallen: een var mag er een gebruiken die lager staat
        for r in regels:
            for d in Vertaler.delen(r.code) if r.code.startswith(soort) else []:
                naam, t, _, _ = v.decl(d)
                doel[naam] = t


def vertaal(bestand, kl, headers, regels):
    v = Vertaler(kl)
    h, c = [], []
    com = []
    for r in regels:
        if not r.code:
            com.append(v.com(r.com)) if r.com else (com.append("") if com and com[-1] else None)
            continue
        m = FUNC.match(r.code)
        if r.code.startswith(("class_name", "extends")):
            com = []
            continue
        tc = v.com(r.com)
        if m:
            stat, naam, ps, terug = m.groups()
            ps = params(ps)
            terug = ctype(terug or "void")
            lijf = "\n".join(alle_code(r.blok))
            h += ["\t" + x if x else "" for x in com]
            c += com
            com = []
            if naam == "_init":
                h.append("\t%s();" % kl.naam)
                c.append("%s::%s() {" % (kl.naam, kl.naam))
            else:
                h.append("\t%s%s %s(%s);" % ("virtual " if naam in VIRTUEEL.get(kl.naam, []) else stat or "", terug, naam, ", ".join(pcpp(p, lijf, kl, v, True) for p in ps)))
                c.append("%s %s::%s(%s) {" % (terug, kl.naam, naam, ", ".join(pcpp(p, lijf, kl, v, False) for p in ps)) + ("  " + tc if tc else ""))
            v.uit, v.terug, v.functie = [], terug, naam
            v.lagen = [{n: t for n, t, _ in ps}]
            v.blok(r.blok, 1)
            while v.uit and not v.uit[-1].strip():
                v.uit.pop()
            c += v.uit + ["}", ""]
            v.lagen = []
            continue
        h += ["\t" + x if x else "" for x in com]
        com = []
        d = Vertaler.delen(r.code)
        for i, x in enumerate(d):
            naam, t, w, tw = v.decl(x)
            cc = "  " + tc if tc and i == len(d) - 1 else ""
            if x.startswith("const"):
                if t in ("double", "int64_t", "bool"):
                    h.append("\tstatic constexpr %s %s = %s;%s" % (t, naam, w, cc))
                else:
                    h.append("\tstatic const %s %s;%s" % (t, naam, cc))
                    c.append("const %s %s::%s = %s;\n" % (t, kl.naam, naam, w))
            elif t == "Callable":
                h.append("\tstd::function<%s> %s;%s" % (CALLABLES[naam], naam, cc))
            elif w is None or w == t + "()" or (t.startswith("Lijst<") and w == "Variant::lijst({})"):
                h.append("\t%s %s%s;%s" % (t, naam, " = 0" if t == "int64_t" else "", cc))
            else:
                if tw == "Variant" and t in PACKED:
                    raise SystemExit("lijst uit variant " + x)
                h.append("\t%s %s = %s;%s" % (t, naam, w, cc))
    kopje = "// Gemaakt uit %s met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.\n" % bestand
    b = HEADER[kl.naam]
    with open(os.path.join(UIT, b + ".h"), "w") as f:
        f.write(kopje + "#pragma once\n#include \"gd.h\"\n" + "".join('#include "%s.h"\n' % HEADER[x] for x in headers)
                + "\nnamespace zeil {\n\nclass %s%s {\npublic:\n" % (kl.naam, " : public " + kl.ouder if kl.ouder else "")
                + ("\tvirtual ~%s() = default;\n" % kl.naam if kl.naam in VIRTUEEL else "") + "\n".join(h) + "\n};\n\n}  // namespace zeil\n")
    with open(os.path.join(UIT, b + ".cpp"), "w") as f:
        f.write(kopje + '#include "%s.h"\n\nnamespace zeil {\n\n' % b + "\n".join(c) + "\n}  // namespace zeil\n")


def alle_code(regels):
    for r in regels:
        yield r.code
        yield from alle_code(r.blok)
