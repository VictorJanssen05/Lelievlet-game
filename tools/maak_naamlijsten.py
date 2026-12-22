#!/usr/bin/env python3
"""Maakt data/naamfilter/bron_*.txt uit twee open woordenlijsten (los van het spel, alleen nodig als de bron verandert).

  python3 -I tools/maak_naamlijsten.py <map met uitgepakte npm-pakketten> data/naamfilter

Verwacht in die map: naughty-words/package (LDNOOBW, CC-BY 4.0), profanities/package en cuss/package (Titus Wormer, MIT)
en an-array-of-dutch-words/package (MIT; wordt niet meegeleverd, dient om gewone Nederlandse woorden te herkennen).
Alleen talen met gewone (Latijnse) letters: andere letters zijn in een bootnaam sowieso niet toegestaan.
"""
import json, os, re, sys, unicodedata

bron, uit = sys.argv[1], sys.argv[2]
TALEN = ["en", "nl", "de", "fr", "es", "it", "pt", "da", "no", "sv", "fi", "pl", "cs", "tr", "hu", "fil"]

# Gewone woorden en namen die in de bronlijsten staan, maar in een bootnaam prima zijn.
NIET = set("""anita matje muts paal pot schatje gat toeter balen griet knor hol poot watje mof kanen palen bekken beurt asbak
engerd dombo draaikont lummel mafketel sufferd johny drooggeiler nicht del flikken wippen wijf stootje reutelen raaskallen
slempen vergallen potverdorie klooien opzouten aftrekken buffelen boemelen belazeren bedonderen naakt spuiten zuigen
schoft hufter kwakkie wuftje standje gras penoze gedoogzone huisdealer brugpieper afrossen afzuigen afwerkplaats
boerenpummel krentekakker greppeldel vergeven welzijnsmafia tapijtnek zuiplap toeters matennaaier remsporen
barf beanbag beanbags bogan bohunk boody boonie boonies bung chug chugs chunky chunkies clansman clansmen cooly coolie
cheesehead cocky commie cumquat dink dong dope dumb floo bosch bosche carruth clogwog cracka cooties crapper dammit damnit
dago dix dot eight ero flange gin gun hobo hook horn kink kinky lies limy lube mad molest nook nuke quim rump sandm snowball
snowballing splooge suck sucks swinger topless vibrator wrapping xx yellow twinkie twinkies throating strapon strappado sadism
bastinado bdsm deep domination dommes bondage erotic erotism fecal genitals grope hardcore intercourse juggs lolita octopussy
panties panty playboy sexy servitude teen threesome tits twink vulva wank voyeur lapper gyp hump humping piss pissing
bum bums dipstick doodoo diddle buggery booty boner spunk spook spooks spooky slope slopehead sissy squaw roach redneck pansy
pikey pohm pom porch peck munter mick micks mooncricket limey lugan lunatic kraut kum kunt jigger jiggy jap honky honkey honk
hillbillies hillbilly heeb gringo greaser gook goddam goddamn fatso fart farted farting farts fairies fairy dyke crap
""".split())
NIET -= set("kunt jap sexy panties panty playboy tits vulva wank bdsm kum piss pissing heeb gook boner threesome topless booty erotic genitals hardcore intercourse sadism vibrator crap spunk slopehead mooncricket cracka clogwog dago dyke molest".split())
NIET |= set("teen twink strapon".split()) & {"teen"}


def plat(w):
    w = w.lower()
    for a, b in [("ß", "ss"), ("ø", "o"), ("æ", "ae"), ("œ", "oe"), ("ł", "l"), ("ı", "i"), ("đ", "d")]:
        w = w.replace(a, b)
    w = unicodedata.normalize("NFKD", w)
    w = "".join(c for c in w if not unicodedata.combining(c))
    return re.sub(r"[^a-z0-9]+", " ", w).strip()


def js_woorden(p):
    t = open(p, encoding="utf-8").read()
    return {a or b or c: int(d) for a, b, c, d in re.findall(r"^\s*(?:'([^']+)'|\"([^\"]+)\"|(\w+)):\s*(\d)", t, re.M)}


gewoon = {plat(w) for w in json.load(open(f"{bron}/an-array-of-dutch-words/package/words.json", encoding="utf-8"))}
over = 0


def schrijf(naam, kop, woorden, taal_eigen):
    global over
    lijst = set()
    for w in woorden:
        p = plat(w)
        kaal = p.replace(" ", "")
        if len(kaal) < 3 or p in NIET or p.isdigit() or len(p) > 24:
            over += 1
            continue
        if not taal_eigen and (len(kaal) < 4 or p in gewoon):      # een buitenlands woord dat in het Nederlands iets gewoons is
            over += 1
            continue
        lijst.add(p)
    with open(f"{uit}/{naam}.txt", "w", encoding="utf-8", newline="\n") as f:
        f.write("".join(f"# {r}\n" for r in kop) + "\n".join(sorted(lijst)) + "\n")
    print(naam, len(lijst))


KOP = ["Gemaakt met tools/maak_naamlijsten.py. Niet met de hand aanpassen: eigen woorden horen in eigen_*.txt.",
       "Alleen als heel woord (of hele naam) verboden."]
for t in TALEN:
    schrijf(f"bron_ldnoobw_{t}", KOP + ["Bron: LDNOOBW, List of Dirty, Naughty, Obscene, and Otherwise Bad Words (npm naughty-words 1.2.0), CC-BY 4.0.",
            "Aangepast: gewone woorden eruit, accenten en leestekens weg."],
            json.load(open(f"{bron}/naughty-words/package/{t}.json", encoding="utf-8")), t in ("en", "nl"))
zeker = js_woorden(f"{bron}/cuss/package/index.js")
prof = re.findall(r"^\s*(?:'([^']+)'|\"([^\"]+)\"),?$", open(f"{bron}/profanities/package/index.js", encoding="utf-8").read(), re.M)
schrijf("bron_profanities_en", KOP + ["Bron: words/profanities 3.0.1 (alleen wat words/cuss 2.2.0 zeker een scheldwoord noemt), MIT, (c) Titus Wormer."],
        [a or b for a, b in prof if zeker.get(a or b, 0) == 2], True)
print("overgeslagen", over)
