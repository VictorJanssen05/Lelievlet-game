# Natuurproef

Drie proefversies van de oever bij de molens, om uit te kiezen (Victor, 2026-12-23). **Zit niet in het spel**: niets in `scripts/` gebruikt deze map.

- `proef.gd`: bomen met takjes in plaats van losse bladeren, riet, gras, bloemen, waterlelies, gevels en licht. De drie stijlen staan in `STIJLEN`.
- `maak_takjes.py`: maakt `takjes.png` uit `assets/terrein/blad.png` (CC0).
- `kiek.gd`: maakt de beelden. De opdracht staat bovenin; hij zet je beeldinstellingen op Hoog, zie `tools/laadfilm/LEESMIJ.md`.

Gemeten op Hoog, 1920x1080: nu 1,0 tot 1,3 miljoen driehoeken en 470 tot 600 tekenopdrachten; zomer 4,2 tot 4,4 miljoen, goud 5,2 tot 5,9, wild 6,1, alle drie met 860 tot 1050 tekenopdrachten. Echte fps is niet gemeten.

Voor het echt in het spel kan: opdelen in vakken die met de camera meelopen (de proef bouwt één plek), koppelen aan de beeldniveaus, `tools/foto_bomen.gd` met de nieuwe bomen, en de film van het laadscherm opnieuw.
