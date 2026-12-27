"""Zitten, staan, praten en zwaaien zoals echte mensen dat doen: maakt Bron/gebaren.json en gebaren.bin uit opnames van Microsoft Rocketbox (MIT).

    git clone --depth 1 --filter=blob:none --no-checkout https://github.com/microsoft/microsoft-rocketbox <rocketbox>
    python3 gereedschap/mensen/opnames.py haal <rocketbox> <werkmap>      # leest de FBX-bestanden, een paar minuten
    python3 gereedschap/mensen/opnames.py maak <werkmap>

Per beeld en per bot de draai ten opzichte van rust, in de assen van Joe (x links, y omhoog, z voor), en waar zijn heupen zijn.
Het spel speelt ze af in zeilkern/wal/gebaren.cpp. De licentie staat in assets/personen/LICENTIES.md.
"""
import json, os, subprocess, sys

import numpy as np

from lijfmodel import gewrichten

HIER = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(HIER + "/../../..")
BRON = REPO + "/unreal/LelievletUnreal/Bron"
LEZER = REPO + "/tools/personen/bewegingen"
AVATAR = {"m": "Male_Adult_10", "f": "Female_Adult_01"}
SCHAAL = 0.97            # zo groot is iemand in het spel ten opzichte van Joe
PER_S = 10               # beelden per seconde
BANK = 0.47              # m: zo hoog is een bank aan wal
ZITVLAK = 0.13          # m van zijn heupen tot waar hij op zit

# groep -> opnames. Binnen een groep begint en eindigt alles van een reeks in dezelfde houding, dus alles past achter elkaar. Er zijn twee reeksen (m en f);
# van staan gebruiken we alleen de eerste, want die past bij Joe.
KIES = {
    "staan": {"m": "idle_neutral_02 idle_neutral_03 idle_neutral_04 idle_neutral_05 idle_neutral_06 idle_neutral_07 idle_neutral_09 idle_waiting_01 idle_waiting_02"},
    "gebaar": {"m": "idle_neutral_08 idle_look_around_01 idle_look_around_02 idle_look_around_03 idle_scratch_head_01 idle_scratch_head_02 idle_touch_face_01 idle_touch_face_02 idle_touch_hair_01 idle_stretch_arms_01 idle_yawn_01 idle_shake_leg_01 idle_shake_arms_01 idle_dust_01 idle_roll_head_01 gestic_thoughtful_01"},
    "praat": {"m": "gestic_talk_neutral_01 gestic_talk_neutral_02 gestic_talk_neutral_03 gestic_talk_neutral_04 gestic_talk_neutral_05 gestic_talk_relaxed_01 gestic_talk_relaxed_02 gestic_laugh_low gestic_listen_neutral_01 gestic_listen_neutral_02 gestic_listen_neutral_03 gestic_listen_accept_05 gestic_shrug_02"},
    "zwaai": {"m": "wave_01 wave_02"},
    "juich": {"m": "cheer_01 cheer_02 claphands_01"},
    "zit": {"m": "sit_chair_idle_neutral_01 sit_chair_idle_neutral_02 sit_chair_idle_relaxed_01 sit_chair_idle_waiting_01",
            "f": "sit_chair_idle_neutral_01 sit_chair_idle_neutral_02 sit_chair_idle_relaxed_01 sit_chair_idle_waiting_01 sit_chair_idle_waiting_02"},
    "zitgebaar": {"m": "sit_chair_idle_look_around sit_chair_idle_scratch_head sit_chair_idle_touch_face sit_chair_idle_touch_hair sit_chair_idle_yawn sit_chair_idle_roll_head sit_chair_gestic_thoughtful",
                  "f": "sit_chair_idle_look_around sit_chair_idle_scratch_head sit_chair_idle_touch_face sit_chair_idle_touch_hair sit_chair_idle_yawn sit_chair_idle_roll_head sit_chair_gestic_thoughtful"},
}
OUDER = {"Spine": "Hips", "Chest": "Spine", "Neck": "Chest", "Head": "Neck"}
for s in "LR":
    OUDER.update({s + "Shoulder": "Chest", s + "UpperArm": s + "Shoulder", s + "LowerArm": s + "UpperArm", s + "Hand": s + "LowerArm",
                  s + "UpperLeg": "Hips", s + "LowerLeg": s + "UpperLeg", s + "Foot": s + "LowerLeg"})
# in de volgorde van te_voet.bin; vingers en duim volgen de hand
BOTTEN = ["Hips", "LUpperLeg", "LLowerLeg", "LFoot", "RUpperLeg", "RLowerLeg", "RFoot", "Spine", "Chest", "LShoulder", "LUpperArm", "LLowerArm", "LHand",
          "Neck", "Head", "RShoulder", "RUpperArm", "RLowerArm", "RHand"]
ZOOL = [np.array([0, -0.085, -0.05]), np.array([0, -0.085, 0.15])]


def haal(rocketbox, werkmap):
    os.makedirs(werkmap, exist_ok=True)
    namen = subprocess.run(["git", "-C", rocketbox, "ls-tree", "-r", "--name-only", "HEAD"], capture_output=True, text=True, check=True).stdout.splitlines()
    for wie, avatar in AVATAR.items():
        wil = {"%s_%s.max.fbx" % (wie, n) for g in KIES.values() for n in g.get(wie, "").split()}
        paden = {os.path.basename(p): p for p in namen if os.path.basename(p) in wil}
        rust = next(p for p in namen if p.endswith("/%s.fbx" % avatar))
        assert len(paden) == len(wil), wil - set(paden)
        subprocess.run(["git", "-C", rocketbox, "checkout", "HEAD", "--", rust, *paden.values()], check=True)
        subprocess.run([sys.executable, LEZER + "/1_lees.py", "rb", werkmap, rocketbox + "/" + rust, *(rocketbox + "/" + p for p in paden.values())], check=True)


def joe():
    """Waar de botten van Joe in rust aan elkaar zitten."""
    g = json.load(open(REPO + "/assets/personen/joe/joe.gltf"))
    uit = {}
    def loop(nr, m):
        n = g["nodes"][nr]
        x, y, z, w = n.get("rotation", [0, 0, 0, 1])
        hier = np.eye(4)
        hier[:3, :3] = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
        hier[:3, 3] = n.get("translation", [0, 0, 0])
        m = m @ hier
        uit[n.get("name")] = m[:3, 3]
        for k in n.get("children", []):
            loop(k, m)
    for nr in g["scenes"][g.get("scene", 0)]["nodes"]:
        loop(nr, np.eye(4))
    return {k: v for k, v in uit.items() if k in BOTTEN or k and k[1:] in ("Fingers1", "Fingers2", "Thumb1", "Thumb2")}


def plekken(R, J, heup):
    """Waar elk gewricht komt: per beeld, met R[beeld][bot]."""
    P = {"Hips": heup}
    for b in BOTTEN[1:]:
        o = OUDER[b]
        P[b] = P[o] + np.einsum("fij,j->fi", R[o], J[b] - J[o])
    return P


def draai_naar(a, b):
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v = np.cross(a, b)
    K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + K + K @ K / (1 + a @ b)


def been(R, J, P, kant, doel):
    """Buigt een been zo dat de enkel op doel staat; de voet houdt zijn stand en de knie wijst dezelfde kant op."""
    dij, scheen, voet = kant + "UpperLeg", kant + "LowerLeg", kant + "Foot"
    boven, onder = np.linalg.norm(J[scheen] - J[dij]), np.linalg.norm(J[voet] - J[scheen])
    for f in range(len(doel)):
        h, k, e = P[dij][f], P[scheen][f], P[voet][f]
        lijn = doel[f] - h
        ver = np.clip(np.linalg.norm(lijn), abs(boven - onder) + 0.02, (boven + onder) * 0.995)
        lijn = lijn / np.linalg.norm(lijn)
        opzij = (k - h) - lijn * ((k - h) @ lijn)
        opzij /= np.linalg.norm(opzij)
        langs = (ver * ver + boven * boven - onder * onder) / (2 * ver)
        knie = h + lijn * langs + opzij * np.sqrt(max(0.0, boven * boven - langs * langs))
        R[dij][f] = draai_naar(k - h, knie - h) @ R[dij][f]
        R[scheen][f] = draai_naar(e - k, h + lijn * ver - knie) @ R[scheen][f]


def zool(R, P, kant):
    return np.min([P[kant + "Foot"][:, 1] + np.einsum("fij,j->fi", R[kant + "Foot"], z)[:, 1] for z in ZOOL], axis=0)


def maak(werkmap):
    J = joe()
    json.dump({k: list(map(float, v)) for k, v in J.items()}, open(werkmap + "/joe.json", "w"))
    sys.argv = [sys.argv[0], werkmap]
    sys.path.insert(0, LEZER)
    import omzetten as om
    lengte = lambda P, i: np.linalg.norm(P[i("LLowerLeg")] - P[i("LUpperLeg")]) + np.linalg.norm(P[i("LFoot")] - P[i("LLowerLeg")])
    klemmen, bin_, aantal = [], [], 0
    for groep, van in KIES.items():
        for wie, lijst in van.items():
            for naam in lijst.split():
                Q, H, P0 = om.laad("%s_%s" % (wie, naam))
                M = om.zet_om(Q, H, P0)
                n = max(2, int(round((len(M) - 1) / 30 * PER_S)))
                ix = np.clip(np.round(np.arange(n) * (len(M) - 1) / n).astype(int), 0, len(M) - 1)      # een lus: het laatste beeld is het eerste
                R = {b: M[ix, om.B.index(b)].copy() for b in BOTTEN}
                i = om.B.index
                s = lengte(J, lambda b: b) / lengte(P0, i)
                heup = H[ix, i("Hips")] * s
                heup[:, [0, 2]] -= heup[0, [0, 2]]
                P = plekken(R, J, heup)
                laagst = np.minimum(zool(R, P, "L"), zool(R, P, "R"))
                if groep.startswith("zit"):      # op de bank, met zijn voeten op de grond
                    heup[:, 1] += (BANK + ZITVLAK) / SCHAAL - heup[0, 1]
                    enkels = {k: P[k + "Foot"].copy() for k in "LR"}
                    P = plekken(R, J, heup)
                    for k in "LR":
                        enkels[k][:, 1] -= np.median(laagst)
                        been(R, J, P, k, enkels[k])
                    P = plekken(R, J, heup)
                    laagst = np.minimum(zool(R, P, "L"), zool(R, P, "R"))
                else:
                    heup[:, 1] -= laagst
                    P = plekken(R, J, heup)
                q = np.array([[om.quat(R[b][f]) for b in BOTTEN] for f in range(n)])
                for f in range(1, n):
                    q[f][np.sum(q[f] * q[f - 1], 1) < 0] *= -1
                schuif = max(np.ptp(P[k + "Foot"][:, a]) for k in "LR" for a in (0, 2))
                stil = max(np.abs(np.diff(P[k + "Foot"][:, a])).max() for k in "LR" for a in (0, 2))
                print("%-10s %s_%-32s %4d beelden  heup %.2f  zool %.3f..%.3f  voeten %.2f, per beeld %.3f, naad %.3f" % (groep, wie, naam, n, heup[:, 1].mean(), laagst.min(), laagst.max(), schuif, stil, np.abs(M[0] - M[-1]).max()))
                klemmen.append({"naam": "%s_%s" % (wie, naam), "groep": groep, "eerste": aantal, "beelden": n, "duur": round((len(M) - 1) / 30, 3)})
                bin_.append(np.concatenate([np.round(q * 32767).reshape(n, -1), np.round(heup * SCHAAL * 10000)], 1).astype("<i2"))
                aantal += n
    json.dump({"klemmen": klemmen, "botten": BOTTEN, "gewricht": [J[b].round(5).tolist() for b in BOTTEN], "scharnier": gewrichten().round(5).tolist(), "beelden": aantal}, open(BRON + "/gebaren.json", "w"), separators=(",", ":"))
    np.concatenate(bin_).tofile(BRON + "/gebaren.bin")
    print(aantal, "beelden,", os.path.getsize(BRON + "/gebaren.bin") // 1024, "kB")


if __name__ == "__main__":
    haal(sys.argv[2], sys.argv[3]) if sys.argv[1] == "haal" else maak(sys.argv[2])
