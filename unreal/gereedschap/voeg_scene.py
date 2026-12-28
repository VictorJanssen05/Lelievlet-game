"""Lost een samenvoegconflict in Bron/scene.json op: per sleutel, want voor git is het bestand een enkele regel.
    python3 unreal/gereedschap/voeg_scene.py        # tijdens een git merge die op scene.json vastloopt
Zijn beide kanten van dezelfde waarde anders, dan stopt het en zegt het waar."""
import json
import subprocess
import sys

PAD = "unreal/LelievletUnreal/Bron/scene.json"
LEEG = object()


def lees(kant):
    return json.loads(subprocess.check_output(["git", "show", ":%d:%s" % (kant, PAD)]))


def voeg(oud, wij, zij, waar, fouten):
    if wij == zij or zij == oud:
        return wij
    if wij == oud:
        return zij
    if isinstance(wij, dict) and isinstance(zij, dict):
        basis = oud if isinstance(oud, dict) else {}
        uit = {}
        for k in list(wij) + [k for k in zij if k not in wij]:
            w = voeg(basis.get(k, LEEG), wij.get(k, LEEG), zij.get(k, LEEG), waar + "/" + k, fouten)
            if w is not LEEG:
                uit[k] = w
        return uit
    if all(isinstance(w, list) for w in (oud, wij, zij)) and len(oud) == len(wij) == len(zij):      # niets erbij of eraf: per plek
        return [voeg(*drie, "%s/%d" % (waar, i), fouten) for i, drie in enumerate(zip(oud, wij, zij))]
    if all(isinstance(w, list) for w in (oud, wij, zij)) and all(isinstance(e, (dict, list)) for e in wij + zij):      # een lijst dingen, zoals bomen: wat zij weghaalden gaat weg, wat zij toevoegden komt erbij
        was, nu, van_ons = ({json.dumps(e) for e in w} for w in (oud, zij, wij))
        return [e for e in wij if json.dumps(e) in nu or json.dumps(e) not in was] + [e for e in zij if json.dumps(e) not in was | van_ons]
    fouten.append(waar)
    return wij


if __name__ == "__main__":
    fouten = []
    samen = voeg(lees(1), lees(2), lees(3), "", fouten)
    if fouten:
        sys.exit("Aan beide kanten anders, kies zelf: " + ", ".join(fouten))
    json.dump(samen, open(PAD, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
    print("scene.json samengevoegd; doe nu git add.")
