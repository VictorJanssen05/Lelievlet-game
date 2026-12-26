"""GDScript in woorden en regels knippen."""
import re

TOK = re.compile(r"""\s*(?:(?P<num>0x[0-9a-fA-F]+|(?:\d[\d_]*\.\d*|\.\d+|\d[\d_]*)(?:[eE][+-]?\d+)?)|(?P<str>&?"(?:[^"\\]|\\.)*")|(?P<id>[A-Za-z_]\w*)"""
                 r"""|(?P<op>:=|->|==|!=|<=|>=|\+=|-=|\*=|/=|%=|&&|\|\||<<|>>|[-+*/%<>=!.,:;()\[\]{}&|~^@$]))""")


def tokens(s):
    uit, i = [], 0
    s = s.rstrip()
    while i < len(s):
        m = TOK.match(s, i)
        if not m:
            raise SyntaxError("teken %r in %s" % (s[i:i + 20], s[:200]))
        uit.append((m.lastgroup, m.group(m.lastgroup)))
        i = m.end()
    return uit


def zonder_commentaar(r):
    in_str = False
    for i, c in enumerate(r):
        if c == '"' and (i == 0 or r[i - 1] != "\\"):
            in_str = not in_str
        elif c == "#" and not in_str:
            return r[:i].rstrip(), r[i:]
    return r.rstrip(), ""


class Regel:
    def __init__(self, diep, code, com, nr):
        self.diep, self.code, self.com, self.nr, self.blok = diep, code, com, nr, []


def lees_regels(s):
    """Logische regels (haakjes over meer regels samen), als boom op inspringing."""
    plat, open_, buf, com, diep, start = [], 0, "", [], 0, 0
    for nr, ruw in enumerate(s.split("\n"), 1):
        code, c = zonder_commentaar(ruw)
        if not open_:
            if not code.strip():
                if c:
                    plat.append(Regel(len(ruw) - len(ruw.lstrip("\t")), "", c, nr))
                elif plat and not (plat[-1].code == "" and plat[-1].com == ""):
                    plat.append(Regel(-1, "", "", nr))
                continue
            diep, buf, com, start = len(code) - len(code.lstrip("\t")), code.strip(), [], nr
        else:
            buf += " " + code.strip()
        if c:
            com.append(c)
        zin = re.sub(r'"(?:[^"\\]|\\.)*"', '""', buf)
        open_ = sum(zin.count(x) for x in "([{") - sum(zin.count(x) for x in ")]}")
        if buf.endswith("\\"):
            buf, open_ = buf[:-1], open_ + 1
            continue
        if not open_:
            plat.append(Regel(diep, buf, " ".join(com), start))
    wortel = Regel(-1, "", "", 0)
    stapel = [wortel]
    for i, r in enumerate(plat):
        if r.code == "":      # commentaar en witregels horen bij de eerstvolgende code
            volg = next((q for q in plat[i + 1:] if q.code), None)
            r.diep = max(r.diep, volg.diep if volg else 0) if r.com and volg and volg.diep >= r.diep else (r.diep if r.com else (volg.diep if volg else 0))
        while stapel[-1].diep >= r.diep:
            stapel.pop()
        stapel[-1].blok.append(r)
        if r.code:
            stapel.append(r)
    return wortel.blok


# ---------------------------------------------------------------- types
