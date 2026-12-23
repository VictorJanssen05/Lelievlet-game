"""Haalt de boten en hun physics uit het vletspel (branch main) naar de map vletspel/ op deze branch.

    git fetch --depth 1 origin main
    python3 tools/haal_vletspel.py              # neemt over van origin/main
    python3 tools/haal_vletspel.py --kijk       # laat alleen zien wat er zou veranderen

vletspel/ is een klein Godot-project dat los kan draaien: het voorbeeld waar de Unreal-versie van de boten op gelijk moet
varen. Waar het begint en wat er nooit mee mag, staat in tools/onderdelen.txt; wat die bestanden zelf nodig hebben (andere
scripts, shaders, modellen) zoekt dit script er vanzelf bij. In tools/overgenomen.txt staat wat er nu is overgenomen en
van welke commit. Verander die bestanden hier niet: de volgende keer worden ze overschreven.
"""
import os, re, subprocess, sys

WORTEL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DOEL = os.path.join(WORTEL, 'vletspel')
LIJST = os.path.join(WORTEL, 'tools', 'onderdelen.txt')
STAAT = os.path.join(WORTEL, 'tools', 'overgenomen.txt')
TEKST = ('.gd', '.gdshader', '.gdshaderinc', '.tres', '.tscn', '.gltf')


def git(*a):
    return subprocess.run(['git', '-C', WORTEL, *a], check=True, stdout=subprocess.PIPE).stdout


def lees(ref, paden):
    """De inhoud van veel bestanden in één keer (één git-programma in plaats van honderden)."""
    vraag = ''.join('%s:%s\n' % (ref, p) for p in paden).encode()
    b = subprocess.run(['git', '-C', WORTEL, 'cat-file', '--batch'], input=vraag, check=True, stdout=subprocess.PIPE).stdout
    uit, i = {}, 0
    for p in paden:
        j = b.index(b'\n', i)
        n = int(b[i:j].split()[2])
        uit[p] = b[j + 1:j + 1 + n]
        i = j + n + 2
    return uit


def zonder_commentaar(s):
    """GDScript zonder commentaar; een # in een tekst telt niet als commentaar."""
    return re.sub(r'("(?:\\.|[^"\\\n])*")|#[^\n]*', lambda m: m[1] or '', s)


def lees_lijst():
    begin, nooit = [], []
    for r in open(LIJST, encoding='utf8'):
        r = r.split('#')[0].strip()
        if r:
            (nooit if r[0] == '-' else begin).append(r.lstrip('- '))
    return begin, nooit


def zoek(ref):
    """Alle paden die mee moeten: het begin plus alles waar dat naar verwijst."""
    alle = [p for p in git('ls-tree', '-r', '-z', '--name-only', ref).decode().split('\0') if p]
    bestaat = set(alle)
    begin, nooit = lees_lijst()
    mag_niet = lambda p: any(p == n or (n.endswith('/') and p.startswith(n)) for n in nooit)
    scripts = [p for p in alle if p.startswith('scripts/') and p.endswith('.gd')]
    tekst = {p: b.decode() for p, b in lees(ref, [p for p in alle if p.endswith(TEKST)]).items()}
    klassen = {m[1]: p for p in scripts if (m := re.search(r'^class_name\s+(\w+)', tekst[p], re.M))}
    mee, wacht = set(), []
    for b in begin:
        hier = [p for p in alle if p == b or (b.endswith('/') and p.startswith(b))]
        if not hier:
            sys.exit('Staat niet meer in %s: %s. Pas tools/onderdelen.txt aan.' % (ref, b))
        wacht += hier
    while wacht:
        p = wacht.pop()
        if p in mee or mag_niet(p):
            continue
        mee.add(p)
        wacht += [p + e for e in ('.uid', '.import') if p + e in bestaat]
        if not p.endswith(TEKST):
            continue
        s = tekst[p]
        if p.endswith('.gd'):
            s = zonder_commentaar(s)
            kaal = re.sub(r'"[^"\n]*"', '', s)
            wacht += [klassen[w] for w in set(re.findall(r'\b[A-Z]\w+\b', kaal)) if w in klassen]
        wacht += [q for q in re.findall(r'res://([\w/.-]+)', s) if q in bestaat]
        wacht += [q for q in (os.path.normpath(os.path.join(os.path.dirname(p), u)) for u in re.findall(r'"uri"\s*:\s*"([^":]+)"', s)) if q in bestaat]
    return mee


def oud():
    if not os.path.exists(STAAT):
        return set()
    return {r.strip() for r in open(STAAT, encoding='utf8') if r.strip() and r[0] != '#'}


def main():
    kijk = '--kijk' in sys.argv
    ref = next((a for a in sys.argv[1:] if a[0] != '-'), 'origin/main')
    commit = git('log', '-1', '--format=%h %cs %s', ref).decode().strip()
    mee, vorige = zoek(ref), oud()
    anders = []
    for p, inhoud in lees(ref, sorted(mee)).items():
        pad = os.path.join(DOEL, p)
        if os.path.exists(pad):
            if open(pad, 'rb').read() == inhoud:
                continue
            anders.append('veranderd  ' + p)
        else:
            anders.append('nieuw      ' + p)
        if not kijk:
            os.makedirs(os.path.dirname(pad), exist_ok=True)
            open(pad, 'wb').write(inhoud)
    for p in sorted(vorige - mee):
        anders.append('weg        ' + p)
        if not kijk and os.path.exists(os.path.join(DOEL, p)):
            os.remove(os.path.join(DOEL, p))
    if anders and not kijk:
        with open(STAAT, 'w', encoding='utf8', newline='\n') as f:
            f.write('# Gemaakt door tools/haal_vletspel.py, niet met de hand aanpassen.\n# Van het vletspel (main): %s\n' % commit)
            f.write('\n'.join(sorted(mee)) + '\n')
    print('\n'.join(anders))
    print('%d van %d bestanden %s (%s)' % (len(anders), len(mee), 'zouden veranderen' if kijk else 'bijgewerkt', commit))


main()
