"""Onthoudt hoe ver het bouwen is. Loopt het geheugen vol, dan start Unreal opnieuw en gaat het bouwen verder waar het was (Levels bouwen.bat)."""
import ctypes
import json
import os

import unreal

from .basis import PROJECT, eal, zeg
from .inlezen import KLAAR

BESTAND = os.path.join(PROJECT, "Saved", "bouw_stand.json")
VERDER = os.path.join(PROJECT, "Saved", "bouw_verder.txt")      # staat er zolang het bouwen niet af is
GB = 1024 ** 3
GROEI, VRIJ = 4 * GB, 6 * GB      # opnieuw starten als Unreal zoveel groter werd, of als de computer minder over heeft
POGINGEN = 2      # valt Unreal twee keer uit op hetzelfde onderdeel, dan gaat het verder zonder


class _Proces(ctypes.Structure):
    _fields_ = [("cb", ctypes.c_uint32), ("fouten", ctypes.c_uint32)] + [(n, ctypes.c_size_t) for n in ("piek", "werk", "a", "b", "c", "d", "wissel", "wisselpiek", "eigen")]


class _Computer(ctypes.Structure):
    _fields_ = [("lengte", ctypes.c_uint32), ("bezet", ctypes.c_uint32)] + [(n, ctypes.c_uint64) for n in ("totaal", "vrij", "a", "b", "c", "d", "e")]


def geheugen():
    """(wat Unreal in gebruik heeft, wat de computer nog vrij heeft) in bytes."""
    try:
        k = ctypes.windll.kernel32
        k.GetCurrentProcess.restype = ctypes.c_void_p
        k.K32GetProcessMemoryInfo.argtypes = (ctypes.c_void_p, ctypes.c_void_p, ctypes.c_uint32)
        p, c = _Proces(), _Computer()
        p.cb, c.lengte = ctypes.sizeof(p), ctypes.sizeof(c)
        if k.K32GetProcessMemoryInfo(k.GetCurrentProcess(), ctypes.byref(p), p.cb) and k.GlobalMemoryStatusEx(ctypes.byref(c)):
            return p.eigen, c.vrij
    except (AttributeError, OSError):
        pass
    return 0, 64 * GB      # niet te meten: dan nooit opnieuw starten


class Stand:
    """klaar: onderdelen die in het level staan. mislukt: onderdelen die niet lukten. begonnen: levels die al leeggemaakt zijn."""

    def __init__(self, versie, mag_herstarten):
        self.mag_herstarten, self.gedaan = mag_herstarten, 0
        self.s = {"versie": versie, "klaar": [], "mislukt": [], "begonnen": [], "modellen": {}, "bezig": "", "poging": 0}
        try:
            with open(BESTAND, encoding="utf-8") as f:
                oud = json.load(f)
        except (OSError, ValueError):
            oud = {}
        self.verder = oud.get("versie") == versie
        if self.verder:
            self.s = oud
            for naam, pad in self.s["modellen"].items():
                KLAAR[naam] = eal.load_asset(pad)
        self.begin = geheugen()[0]
        os.makedirs(os.path.dirname(BESTAND), exist_ok=True)
        with open(VERDER, "w") as f:
            f.write(str(versie))

    def _schrijf(self):
        with open(BESTAND + ".nieuw", "w", encoding="utf-8") as f:
            json.dump(self.s, f)
        os.replace(BESTAND + ".nieuw", BESTAND)

    def al_begonnen(self, gebied):
        return gebied in self.s["begonnen"]

    def level_leeg(self, gebied):
        self.s["begonnen"].append(gebied)
        self._bewaar()

    def moet_nog(self, naam):
        return naam not in self.s["klaar"] and naam not in self.s["mislukt"]

    def neem(self, naam):
        """Voor een onderdeel begint. Geeft False als Unreal er al te vaak op uitviel."""
        self.s["poging"] = self.s["poging"] + 1 if self.s["bezig"] == naam else 1
        self.s["bezig"] = naam
        te_vaak = self.s["poging"] > POGINGEN
        if te_vaak:
            zeg("MISLUKT: %s, Unreal viel er %d keer op uit" % (naam, POGINGEN))
            self.s["mislukt"].append(naam)
        self._schrijf()
        return not te_vaak

    def opnieuw(self):
        """Is dit onderdeel een eerdere keer halverwege gestopt? Dan kan er al iets van in het level staan."""
        return self.s["poging"] > 1

    def af(self, naam, gelukt):
        """Na een onderdeel: alles opslaan, dan pas onthouden dat het klaar is."""
        self.s["klaar" if gelukt else "mislukt"].append(naam)
        self.s["bezig"], self.s["poging"] = "", 0
        self._bewaar()
        self.gedaan += 1

    def _bewaar(self):
        if not unreal.EditorLoadingAndSavingUtils.save_dirty_packages(True, True):
            zeg("LET OP: niet alles is opgeslagen na " + (self.s["klaar"] or ["het begin"])[-1])
        self.s["modellen"] = {n: a.get_path_name() for n, a in KLAAR.items() if hasattr(a, "get_path_name")}
        self._schrijf()
        unreal.SystemLibrary.collect_garbage()

    def vol(self):
        """Is het tijd om Unreal opnieuw te starten? Er is altijd minstens een onderdeel gedaan, dus het komt altijd af."""
        eigen, vrij = geheugen()
        if not self.mag_herstarten or not self.gedaan or (eigen - self.begin < GROEI and vrij > VRIJ):
            return False
        zeg("geheugen: Unreal %.1f GB, nog %.1f GB vrij. Unreal start opnieuw en gaat dan verder" % (eigen / GB, vrij / GB))
        return True

    def einde(self):
        """Alles is geweest. De volgende keer begint het bouwen vooraan."""
        for pad in (BESTAND, VERDER):
            if os.path.exists(pad):
                os.remove(pad)
