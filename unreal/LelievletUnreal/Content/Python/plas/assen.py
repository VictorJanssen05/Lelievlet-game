"""Van de assen van het spel naar die van Unreal."""
import unreal

from .basis import zeg


class Assen:
    """Zoekt met een ijkblokje op (1, 2, 3) m uit hoe Unreal de assen van een glb omzet."""

    def __init__(self, blok):
        d = blok.get_bounding_box()
        c = [(getattr(d.min, k) + getattr(d.max, k)) * 0.5 for k in "xyz"]
        schaal = max(abs(q) for q in c) / 3.0
        self.schaal = schaal
        self.rij = []
        for q in c:
            as_ = int(round(abs(q) / schaal)) - 1
            self.rij.append((as_, 1.0 if q > 0 else -1.0))
        zeg("assen: %s, 1 m = %.2f" % (self.rij, schaal))
        if sorted(r[0] for r in self.rij) != [0, 1, 2]:
            raise RuntimeError("ijkblokje niet begrepen: %s" % c)
        if self.rij != [(0, 1.0), (2, 1.0), (1, 1.0)] or abs(schaal - 100.0) > 0.5:
            zeg("LET OP: Unreal zet de assen anders om dan VletHulp.h verwacht")

    def richting(self, p):
        return unreal.Vector(*[p[a] * s for a, s in self.rij])

    def punt(self, p):
        return unreal.Vector(*[p[a] * s * self.schaal for a, s in self.rij])

    def hlsl_naar_spel(self, v):
        """HLSL: Unreal-vector v (cm) naar meters in de assen van het spel."""
        uit = [""] * 3
        for i, (a, s) in enumerate(self.rij):
            uit[a] = "%s.%s*%.8f" % (v, "xyz"[i], s / self.schaal)
        return "float3(%s)" % ", ".join(uit)

    def hlsl_naar_unreal(self, v, schaal=True):
        k = self.schaal if schaal else 1.0
        return "float3(%s)" % ", ".join("%s.%s*%.4f" % (v, "xyz"[a], s * k) for a, s in self.rij)
