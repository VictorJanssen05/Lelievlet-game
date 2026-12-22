# De film op het laadscherm

`assets/laadfilm.ogv` is een dronevlucht van 30 s boven de Kralingse Plas met de skyline van Rotterdam. Het is een
gewone video (Ogg Theora, 1280x720, 30 beelden per seconde, geen geluid): het laadscherm speelt hem alleen af
(`scripts/ui/laadscherm.gd`). Is de omgeving veranderd, dan verandert de film niet vanzelf mee. Opnieuw maken:

```sh
# 1. Beelden renderen (930 stuks; zonder videokaart ruim een half uur)
godot --path . --fixed-fps 30 --resolution 1280x720 --script res://tools/laadfilm/maak_laadfilm.gd -- --kwaliteit=hoog --uit=/tmp/film
# 2. Coderen (ffmpeg met libtheora)
tools/laadfilm/codeer.sh /tmp/film
```

- De vlucht staat in `camera_op()`, de zeilboten in `BOTEN`. Eerst proefbeelden kijken: `--beelden=0,225,450,675`.
- De camera maakt een precies gesloten rondje. Boten, golven en wolken niet: daarom vloeit seconde 31 over in seconde 1.
- Renderen met een eigen `config/name` in `project.godot`, of zet daarna je beeldinstellingen terug: het script zet
  "Vlot houden (automatisch)" uit.
- Houd het bestand klein: het zit in elke update die spelers downloaden.
