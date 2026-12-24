# De film op het laadscherm

`assets/laadfilm.ogv` is een dronevlucht van 30 s boven de Kralingse Plas met de skyline van Rotterdam. Het is een
gewone video (Ogg Theora, 1920x1080, 30 beelden per seconde, geen geluid): het laadscherm speelt hem alleen af
(`scripts/ui/laadscherm.gd`). Is de omgeving veranderd, dan verandert de film niet vanzelf mee. Opnieuw maken:

```sh
# 1. Beelden renderen (930 stuks; zonder videokaart ruim anderhalf uur)
godot --path . --fixed-fps 30 --resolution 1920x1080 --script res://tools/laadfilm/maak_laadfilm.gd -- --kwaliteit=hoog --uit=/tmp/film
# 2. Coderen (ffmpeg met libtheora)
tools/laadfilm/codeer.sh /tmp/film
```

- De vlucht staat in `camera_op()`: de drone begint op giekhoogte achter de Draak en gaat langzaam schuin omhoog en naar
  achteren, zonder te draaien of te hellen. Links de skyline met de zon, rechts Maasgroep 18 (`KIJK`).
- De vloot staat in `VLETTEN`, `SCHOUWEN`, `THOR`, `AVONTUUR`, `RIB` en `BALDUR`. Eerst proefbeelden kijken:
  `--beelden=0,180,330,480,630,720,870`.
- De vlucht is geen rondje: seconde 31 vloeit over in seconde 1, terug naar het begin.
- Renderen met een eigen `config/name` in `project.godot`, of zet daarna je beeldinstellingen terug: het script zet
  "Vlot houden (automatisch)" uit.
- Houd het bestand klein: het zit in elke update die spelers downloaden.
