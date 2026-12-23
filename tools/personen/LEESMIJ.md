# Een mens met skelet maken voor in de boot

Nodig: Python met `pip install bpy` (Blender als pakket) en het origineel van Sketchfab (link in `assets/personen/LICENTIES.md`).

```
python 1_skelet.py  joe-origineel.glb joe.blend     # skelet met vingers erin, minder driehoeken
python 2_gezicht.py joe.blend joe2.blend            # kin en lippen vast aan het hoofd
python 3_export.py  joe2.blend assets/personen/joe/joe.gltf   # met de lichte versie voor op afstand
python 4_schoenen.py assets/personen/joe/joe.gltf  # schoenen van de lichte versie een eigen kleur
```

De plekken van de gewrichten in `1_skelet.py` zijn opgemeten aan Joe. Voor een ander model moeten die opnieuw.
