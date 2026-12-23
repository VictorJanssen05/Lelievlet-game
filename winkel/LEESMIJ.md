# Het spel in de Microsoft Store

Windows toont "Windows heeft uw pc beschermd" bij elk programma van een onbekende maker. Bij een spel uit de Microsoft Store
gebeurt dat niet: Microsoft keurt en ondertekent het. Dat is gratis. Een los certificaat kost geld en haalt de melding pas weg
na weken en honderden installaties ([uitleg van Microsoft](https://learn.microsoft.com/windows/apps/package-and-deploy/smartscreen-reputation)).

## Eenmalig

1. Maak een **individueel** account op <https://storedeveloper.microsoft.com/home>. Je logt in met een Microsoft-account en
   bewijst wie je bent met een ID en een selfie. De naam die je bij *Publisher display name* invult ziet iedereen.
2. Kies in Partner Center *New product* → *Game* en reserveer de naam `Lelievlet op de Kralingse Plas`.
3. Open *Product identity* en zet de drie waarden precies zo in `identiteit.json`: *Package/Identity/Name* bij `naam`,
   *Package/Identity/Publisher* bij `uitgever` en *PublisherDisplayName* bij `uitgever_naam`. Geheim zijn ze niet.
   Is de gereserveerde naam anders, pas dan ook `titel` aan.

## Een versie insturen

1. Open op GitHub de laatste bouw van *Spel bouwen en downloaden* en download onderaan `Microsoft-Store`. Daarin zit `Lelievlet.msix`.
2. Maak in Partner Center een nieuwe inzending en upload dat bestand. Markt: alle landen, prijs: gratis.
3. Alleen de eerste keer:
   - privacyverklaring: `https://github.com/VictorJanssen05/Lelievlet-game/blob/main/PRIVACY.md`;
   - vragenlijst voor de leeftijd: er is samen spelen, en andere spelers zien je bijnaam en bootnaam. Er is geen chat, geen
     reclame en er valt niets te kopen;
   - geef aan dat het spel ook voor kinderen onder de 13 is;
   - waarom `runFullTrust`: *"This is a desktop (Win32) game made with the Godot engine, packaged as MSIX."*;
   - minstens één schermafbeelding en een beschrijving.
4. De keuring duurt volgens Microsoft hooguit drie werkdagen. Daarna krijgt iedereen de update vanzelf.

## Goed om te weten

- Een spel in de Store **mag zichzelf niet bijwerken** (regel 10.2.5). De opstarter slaat dat over als `winkel.txt` naast de exe
  staat. De zip werkt zichzelf nog wel bij.
- **Samen zeilen:** server en spelers moeten precies dezelfde versie hebben. De server in het clubhuis werkt zichzelf meteen bij en
  loopt dus voor op de Store. Dit moet opgelost zijn voordat het clubhuis op de Store overstapt.
- De server (`Lelievlet-Server-Setup.exe`) past niet in de Store: hij start mee met Windows zonder dat iemand inlogt.

## Bestanden

| Bestand | Taak |
|---|---|
| `identiteit.json` | Naam en uitgever. Nu nog proefwaarden |
| `AppxManifest.xml` | Beschrijving van het spel voor Windows, met de firewallregel voor samen zeilen |
| `maak.ps1` | Maakt het pakket (`release.yml`, onderdeel `winkel`) |
| `proef.ps1` | Installeert en start het op een schone Windows van GitHub |
| `plaatjes/` | Pictogrammen, gemaakt uit `icon.png` |
