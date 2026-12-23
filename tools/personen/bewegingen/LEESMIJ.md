# Opgenomen bewegingen voor de mensen

Zo is `data/bewegingen.json` gemaakt (stilstaan, lopen, rennen en borstcrawl). Bewerk dat bestand niet met de hand.

Nodig: Python met `pip install bpy numpy`, de FBX-bestanden van Microsoft Rocketbox en `126_12.bvh` van CMU (links in `assets/personen/LICENTIES.md`).

```
godot --headless --path . --script res://tools/personen/bewegingen/rust.gd -- werkmap
python 1_lees.py rb  werkmap Male_Adult_10.fbx m_idle_neutral_01.fbx m_walk_neutral.fbx m_walk_fast_02.fbx m_run_neutral_02.fbx m_run_fast_01.fbx
python 1_lees.py cmu werkmap 126_12.bvh
python 2_maak.py werkmap data/bewegingen.json
```

Een nieuwe beweging erbij: lees hem in met `1_lees.py` en voeg een regel toe in `2_maak.py`. `scripts/render/mens_beweging.gd` speelt ze af.
