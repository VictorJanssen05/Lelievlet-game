# Fysica-audit Lelievlet-game

Status: eerste technische audit, 20 december 2026  
Werkbranch: `physics/raw-helm-no-assist-v2`  
Reikwijdte: standaardengine `BoatPhysics` (`scripts/core/boat_physics.gd`), niet alleen het experimentele `--phys4`-model.

## 1. Welke engine vaart de speler?

De standaard spelstand gebruikt `BoatPhysics`: een gekoppeld 6-DOF-model met:

- 3D Vortex Lattice Method voor grootzeil en fok;
- een vervormbaar FSI-zeildoekmodel;
- 3D waterlijn-geclipte hydrostatica en dynamische bemanningsmassa;
- rompweerstand, zwaard, lateraal rompoppervlak, dwarsstroming en roer;
- windvang, golfbelasting, Munk-moment, gronding en steigercontact.

`BoatPhysics4` in `scripts/physics4/` is een afzonderlijke experimentele engine en wordt alleen met `--phys4` aangezet. De revisie moet dus primair op `BoatPhysics` gericht zijn.

## 2. Krachtenbalans: de juiste basis

De standaardengine bouwt de totale belastingen op uit de afzonderlijke bijdragen. De kern moet uiteindelijk expliciet en controleerbaar voldoen aan:

```
ΣF = m a_G
ΣM_G = dH_G/dt
```

Voor een star lichaam met constante traagheid is dat:

```
ΣM_G = I_G α + ω × (I_G ω)
```

Met toegevoegde massa van het water moet de effectieve massamatrix worden gebruikt; de toegevoegde-massatermen horen dan consequent in de bewegingsvergelijkingen en niet als losse correcties op willekeurige plekken.

Elke kracht moet als vector worden bijgehouden:
- grootte in N;
- richting in een benoemd coördinatenstelsel;
- aangrijpingspunt in m ten opzichte van een vastgelegde oorsprong;
- momentbijdrage `M_i = r_i × F_i` in Nm.

De som van de componenten moet exact aansluiten op de kracht- en momentsom die de bewegingsvergelijkingen integreren.

## 3. Zeilen: lift, weerstand en zeilpunt

De VLM verdeelt de zeilen in panelen. Per paneel volgt de belasting uit de berekende drukverdeling:

```
F_i = Δp_i A_i n_i
M_i = (r_i - r_G) × F_i
F_sail = Σ F_i
M_sail = Σ M_i
```

De VLM bevat ook geïnduceerde stroming, de interactie tussen fok en grootzeil en een dynamische stall-/circulatiebehandeling. Dat is een sterke basis, maar de naam van een methode of paper bewijst op zichzelf niet dat de implementatie gevalideerd is. We moeten de uitkomsten toetsen aan onafhankelijke meetdata of een gevalideerde referentie.

### Correctie in deze branch: resultant zeilpunt

Het oude `vlm.ce_local` werd berekend als een gewogen gemiddelde van paneelposities met de grootte van de paneelkracht als gewicht. Dat is een bruikbare visuele benadering, maar niet het exacte aangrijpingspunt van de resulterende zijdelingse kracht.

Voor de zeilkracht geldt in het lokale bootstelsel `+Z = stuurboord`, dus `F_port = -F_z`. Het equivalente zeilpunt in het zeilvlak `z = 0` volgt uit de resulterende kracht en het giermoment rond het zwaartepunt:

```
x_CE = x_G + (N_sail + z_G F_x,sail) / F_port,sail
```

Als de resulterende zijdelingse zeilkracht vrijwel nul is, bestaat er geen stabiel berekenbaar CE. De code markeert dat nu expliciet als ongedefinieerd en gebruikt alleen voor de bestaande visuele uitvoer de oude benadering als terugval.

## 4. Zwaard, romp en CLR

Voor het zwaard en de roer-/rompfolies is de basis:

```
q = 1/2 ρ_water V_rel²
L = q S C_L
D = q S C_D
AR = b² / S
C_D,i = C_L² / (π e AR)
```

De relatieve snelheid moet op het aangrijpingspunt worden berekend. Dus niet alleen de snelheid van het zwaartepunt: ook gier- en rolbeweging dragen bij via `ω × r`. Het model doet dit op meerdere plaatsen al.

### Correctie in deze branch: aspectverhouding en zwaard-neerstroming

De aspectverhouding is nu per type vlak op de juiste geometrische span gebaseerd:

- zwaard en roer: `AR = ondergedompelde span² / planform-oppervlak`;
- lateraal rompoppervlak: `AR = live waterlijnlengte² / lateraal geprojecteerd oppervlak` (de langsscheepse romp is hier de span, niet de diepgang).

De eerdere code gebruikte voor alle drie `2 × diepte² / oppervlak`. Dat behandelde de romp alsof de diepgang de span was en verdubbelde bovendien de aspectverhouding van zwaard en roer zonder geometrische grond. Dat gaf een onjuiste lifthelling en geïnduceerde weerstand. De Prandtl-neerstromingshoek achter het zwaard gebruikt nu `αᵢ = CL / (π e AR)`, met de ingestelde overdrachtsfactor als aparte schaal voor hoeveel van die zoghoek het roer bereikt. De oude factor `2` en het ontbreken van `e` zijn verwijderd.

De actuele `AR`-waarden zijn ook beschikbaar in de telemetrie (`zwaard_aspect_ratio`, `roer_aspect_ratio`, `romp_lateraal_aspect_ratio`) zodat het effect zichtbaar en controleerbaar blijft. Dit is een geometrisch beter onderbouwde benadering; het maakt de romp nog niet tot een gevalideerde 2D/3D foil-oplossing.

### Verticale beweging: toegevoegde massa en residuele demping expliciet

De heave-vergelijking gebruikt nu instelbare parameters `toegevoegde_massa_verticaal` en `heave_residuele_demping_per_s` uit `data/vlet_physics.json`. De snelheid wordt na de krachtintegratie gedempt met `exp(-c·dt)` in plaats van de lineaire benadering `1-c·dt`. Dat maakt de demping tijdstap-onafhankelijker en voorkomt dat een grote stap de dempingsfactor negatief maakt. De huidige waarden (0,45 en 0,35 s⁻¹) behouden ongeveer de bestaande afstelling; het blijven voorlopige residuele parameters naast de expliciete romp/radiation damping. Ze staan ook in de telemetrie.

### Roll-demping gekoppeld aan actuele stabiliteit

De schaal van de extra roll-demping wordt nu iedere stap opnieuw berekend met de actuele hydrostatische `GM_fluid`, totale massa en live roll-traagheid: `c = 2 ζ √(Kφ Ixx)`, met `Kφ = m g GM_fluid`. Daarmee volgt de demping de actuele belading, bemanningspositie en ondergedompelde waterlijn in plaats van een vaste aangenomen `GM = 0,72 m`. De bestaande factor `0,55` blijft behouden als residuele kalibratiefactor omdat het rompmodel al eigen hydrodynamische/radiation damping bevat. De demping is dus beter gekoppeld aan de actuele stabiliteit, maar die factor moet nog met meetdata worden gekalibreerd.

### Eerste roerkoningmoment uit de echte scharnierlijn

De scharnierlijn van het roer wordt nu uit `meta.hinge` van `data/lelievlet.json` gelezen, in plaats van alleen in de renderer te bestaan. De resulterende roerkracht en het huidige aangrijpingspunt (midden van het gemodelleerde roeroppervlak, met het live ondergedompelde midden) worden naar het bootmodelstelsel omgezet. Het moment `r × F` wordt geprojecteerd op de werkelijke, schuin staande roerkoningas. Ook de tijdelijke added-mass-kick draagt bij. De uitkomst staat als `roer_roerkoningmoment_Nm` in de telemetrie.

Dit is nadrukkelijk een eerste momentbenadering: de hydrodynamische kracht grijpt nog aan in het geometrische midden, niet in een dynamisch drukcentrum dat met invalshoek en overtrek verschuift. De lengte en aangrijpingsplek van de echte helmstok/handgreep zijn nog niet betrouwbaar uit de mesh vastgesteld. Daarom wordt hier nog geen helmstok-kracht aan de besturing teruggekoppeld en verandert het directe roercommando niet.

### Correctie in deze branch: gekoppelde rotatiedynamica

De vorige integrator behandelde rollen, gieren en stampen als drie volledig onafhankelijke rotaties: `α = M / I`. Dat klopt alleen wanneer de inertia-tensor diagonaal is én de assen hoofdtraagheidsassen zijn. Door bemanning die voor/achter en aan lij uitzit, verschuift het zwaartepunt en ontstaan producten van traagheid. Die worden nu per frame uit de actuele massa-verdeling berekend (`Ixy`, `Ixz`, `Iyz`) voor casco, tuig, bemanning en water in de kuip. De rotaties gebruiken vervolgens de volledige symmetrische tensor en Euler's vergelijking:

```
M = I · ω̇ + ω × (I · ω)
ω̇ = I⁻¹ · (M − ω × (I · ω))
```

De bestaande diagonale toegevoegde-traagheidsfactoren en ondergrenzen zijn bewust behouden om niet tegelijk de kalibratie te veranderen. De intrinsieke producten van traagheid van casco en tuig worden nog als nul benaderd; hun diagonale traagheden blijven de bestaande schattingen. Ook de slosh-inertie van water is niet gemodelleerd. Telemetrie toont nu de drie diagonale traagheden, de drie producten en de resulterende hoekversnellingen. Bij een singuliere tensor valt de berekening terug op de oude diagonale oplossing.

### Correctie in deze branch: gedeeltelijk opgehaald zwaard

De ondergedompelde span van het draaizwaard werd al gemodelleerd als `diepte × (0,25 + 0,75 × stand)`, maar het oppervlak liep terug met `max(0,03, stand)`. Daardoor kreeg het model bij een opgehaald zwaard nog maar 3% oppervlak terwijl het tegelijk 25% van de span onder water hield. Dat leverde een kunstmatig hoge aspectverhouding en een onjuiste kracht op. Het oppervlak schaalt nu met dezelfde blootstellingsfractie als de span. De telemetrie toont zowel `zwaard_ondergedompeld_oppervlak_m2` als `zwaard_blootstellingsfractie`.

De huidige CLR-diagnose is bedoeld voor de vaste laterale vlakken (zwaard + romp), zodat de natuurlijke balans van de boot niet door de stuurinput van het roer wordt weggerekend. Het roer wordt apart gerapporteerd.

### Correctie in deze branch: exacte CLR uit resulterende belasting

De oude formule gebruikte `x_G + N_water / F_port`. Dat laat de giermomentbijdrage weg van een voor-/achterwaartse kracht die op een lateraal verschoven aangrijpingspunt werkt.

Met `y_i` positief naar bakboord en `N_i = (x_i-x_G)F_port,i - y_i F_x,i` wordt:

```
x_CLR = x_G + (N_water + Σ(y_i F_x,i)) / ΣF_port,i
```

De correctie wordt nu meegenomen voor zwaard en lateraal rompoppervlak. De dwarsstromingsstroken leveren in dit model alleen een zijdelingse kracht en hebben daarom geen extra `y F_x`-term. Bij een vrijwel nul zijwaartse resultante wordt CLR als ongedefinieerd behandeld.

### Instantaan draaicentrum (ICR)

Het draaicentrum van een bewegende boot is geen vast scharnierpunt. Voor de vlakke beweging van een star lichaam geldt in het lokale horizontale stelsel (`x` vooruit, `y` bakboord):

```
u_P = u_G - r y
v_P = v_G + r x
```

Door `u_P = 0` en `v_P = 0` te stellen volgt het instantane draaicentrum ten opzichte van het zwaartepunt:

```
x_ICR = -v_G / r
y_ICR =  u_G / r
R_ICR = sqrt(u_G² + v_G²) / |r|
```

Deze waarden worden nu live berekend en getoond. Bij `r ≈ 0` ligt het ICR wiskundig zeer ver weg en wordt het als onbepaald getoond. Dit is een kinematisch draaicentrum op dat moment, niet automatisch het fysieke draaipunt of de draaicirkel over een volledige manoeuvre.

### Nieuwe diagnose: lift/weerstand per zeilpaneel

De VLM bewaart nu voor elk actief paneel een orthogonale ontbinding van de reeds berekende resulterende paneelkracht in lokale lift-, drag- en spanwise componenten. De lokale drag-as ligt langs de relatieve luchtstroming volgens de tekenconventie van de solver; de span-as wordt loodrecht op die stroming geprojecteerd en de lift-as staat loodrecht op beide.

De ontbinding reconstrueert de oorspronkelijke paneelkracht exact:
`F_panel = F_lift + F_drag + F_span`.
De arrays `panel_lift_force`, `panel_drag_force`, `panel_span_force` en `panel_decomposition_valid` zijn beschikbaar in `SailVLM`; de totale componentvectoren worden ook geaccumuleerd.

**Belangrijke interpretatie:** dit is een diagnose van de resulterende kracht in een lokaal orthogonaal assenstelsel. Het is nog geen onafhankelijke berekening van afzonderlijke profiel-lift- en profielweerstandscoëfficiënten. De onderliggende paneelkracht bevat de huidige Kutta–Joukowski-, stall-, geïnduceerde- en viscose bijdragen. Bij een ongedefinieerde lokale basis (bijvoorbeeld nul instroomsnelheid) wordt de ontbinding expliciet ongeldig gemarkeerd; de oorspronkelijke kracht blijft ongewijzigd.

## 5. Roer: wat er al gebeurt en wat nog ontbreekt

### Correctie in deze branch: volledige roeruitslag

De standaardengine gebruikt nu een instelbare maximale roeruitslag van **85° naar bakboord en 85° naar stuurboord** (±85° vanaf midscheeps). De waarde staat in `data/vlet_physics.json` als `aanhangsels.roer.max_hoek_graden`. De hydrodynamische invalshoek gebruikt dezelfde limiet; de 3D-roerweergave en het roerdiagram in het instructiepaneel volgen die hoek in plaats van hun oude, kleinere visuele schaalfactor. De bestaande maximale draaisnelheid blijft 150°/s, maar wordt nu ook daadwerkelijk op de bladbeweging toegepast (voorheen werd alleen de berekende afgeleide begrensd, niet de roerhoek zelf). Bij grote roerhoeken moet het model stall/loslatende stroming en vooral extra weerstand blijven tonen; een grotere geometrische uitslag betekent niet automatisch meer effectieve stuurkracht.

**Geometriecorrectie in deze branch:** de oude roerpositie `x = -0.1 m` week circa 0,53 m af van het midden van het roermesh. De mesh-bounds in `data/lelievlet.json` geven `x ≈ -2.418 m` in modelcoördinaten; met dezelfde `+2.85 m`-verschuiving die de hydrodynamica voor `x_cg_vs` gebruikt, wordt dat `x ≈ +0.43 m`. `aanhangsels.roer.x` is daarom op `+0.43 m` gezet. Dit is een geometrisch midden als eerste drukpuntbenadering, niet een dynamisch berekend drukcentrum.

Het huidige model berekent onder meer:
- lokale watersnelheid bij het roer;
- roerhoek en extra invalshoek door roerbewegingssnelheid;
- downwash achter het zwaard;
- lift en weerstand;
- ventilatie bij grote helling;
- een tijdelijke added-mass-kick bij snelle roerbeweging.

Wat nog ontbreekt voor een volledig inzichtelijke en fysisch controleerbare helm:
1. een expliciete drukverdeling / drukpunt over het roerblad;
2. het hydrodynamische moment rond de roerkoning;
3. de resulterende helmstokbelasting via de werkelijke helmstoklengte en overbrenging;
4. validatie van het snelheidsveld achter zwaard en romp, in plaats van alleen een globale downwashfactor;
5. een controle dat roerhoek, roerdrukpunt en roerbelasting consistent uit dezelfde lokale stroming komen.
6. live lokale instroomsnelheid, invalshoek en dynamische druk bij zwaard en roer zichtbaar maken (nu toegevoegd aan T-telemetrie).

Een speler kan op toetsenbord geen echte kracht voelen, maar de game kan de helmstokbelasting wel tonen, laten trillen via controller-feedback en in de uitleg gebruiken.

## 6. Belangrijkste technische aandachtspunten

### Prioriteit A — eerst betrouwbaarheid en eenheden

- **Rompwindvang-moment:** de windvangkracht op romp/bemanning werd op een lokaal punt toegepast, maar alleen het rolmoment werd meegenomen. De volledige vectoriële momentbijdrage `M = (r_application - r_CG) × F_wind` wordt nu in rol, gier én stamp verwerkt. Dit voorkomt dat de laterale windvang geen giermoment veroorzaakt wanneer het aangrijpingspunt voor/achter het actuele zwaartepunt ligt.

- **VLM-convergentie:** de standaardzeilen gebruiken momenteel 20 grootzeilpanelen en 12 fokpanelen. Vergelijk systematisch grovere en fijnere roosters (bijv. 32, 64, 128+ panelen) op totale kracht, giermoment, CE, stallgedrag en rekentijd. Een fijnere mesh is niet automatisch beter als de wake/AIC slecht geconditioneerd raakt.

- **VLM-singulariteit / NaN:** `UPDATES.md` meldt een instabiele VLM-matrix bij ruime wind/voor de wind rond TWA 150–160°. Dit is een blokkerende numerieke fout. Onderzoek conditionering, paneelgeometrie, LU-pivots en wake-regularisatie. Een kracht hard afkappen is geen oplossing voor een singuliere vergelijking. In deze branch wordt een ongeldige AIC/LU-matrix nu afgewezen in plaats van een kleine pivot kunstmatig door `1.0` te vervangen; de solver houdt dan de laatst geldige krachtverdeling vast en registreert foutreden/pivotratio. Dit voorkomt dat een foutieve matrix stilzwijgend enorme circulaties produceert, maar lost de onderliggende geometrische singulariteit nog niet op.
- **Vector- en momentbalans:** log elke component en controleer dat de som van componenten exact de gebruikte `fx_tot`, `fy_tot`, `k_tot`, `n_tot` en `m_pitch` oplevert.
- **Tijdintegratie:** de standaardengine integreert de 6-DOF-toestand met een expliciete stap op de vaste gametijdstap. Test stapgrootte-onafhankelijkheid (bijv. 120, 60 en 30 Hz) en energie-/momentumgedrag vóór een overstap naar midpoint/RK4 of een andere integrator.
- **Overstag:** er is een bekende regressie waarbij de boot tijdens overstag bijna stilvalt. Meet de energiebalans en de afzonderlijke bijdragen van zeil, roer, zwaard en romp tijdens de manoeuvre.

### Prioriteit B — verborgen parameters zichtbaar maken

Niet iedere constante is verkeerd: `g`, luchtdichtheid en waterdichtheid zijn fysische constanten. Maar kalibratie- en correctiefactoren horen niet verstopt in de code.

### Massatraagheid: nog niet rechtstreeks uit het casco afgeleid

In `hull_hydrostatics.gd` wordt het zwaartepunt dynamisch samengesteld uit casco, tuig, bemanning en water. Dat is nuttig, maar de traagheidsmomenten zijn nog deels empirisch opgebouwd: voor casco en tuig worden vaste basisbijdragen per kg gebruikt en de dwars-/langsscheepse momenten krijgen daarna extra factoren (`1.25` en `1.20`). De volledige massaverdeling van het 3D-casco wordt dus nog niet uit de CAD-geometrie geïntegreerd.

De fysisch consistente opbouw is de parallelle-asstelling voor ieder onderdeel:

```
I_G = Σ [ I_i,CG_i + m_i ( (d_i · d_i) 1 - d_i d_iᵀ ) ]
```

Daarbij moet `I_i,CG_i` de eigen traagheidstensor van het onderdeel rond zijn eigen zwaartepunt zijn. Voor het casco kunnen we die uit de CAD-massaeigenschappen of een gediscretiseerde massaverdeling halen; tuig en bemanning kunnen afzonderlijke componenten blijven. Dit is belangrijk omdat een fout in `I_zz` direct de berekende gieracceleratie en draaicirkel beïnvloedt.

Voorbeelden die eerst een bron, meetmethode en onzekerheidsmarge nodig hebben:
- **VLM-instellingen:** paneelverdeling, vortex-core-radius (0,065 m), wake-lengte (18 m), effectieve aspectverhoudingen en viscose LE-suction-factoren. Leg vast welke uit geometrie/literatuur volgen en welke numeriek gekalibreerd zijn; test gevoeligheid en convergentie.
- `480.0` voor de asymmetrische gier-/weerhelmcorrectie;
- `0.55` als factor op roldemping;
- `850.0` voor pitchdemping;
- `1800.0` en `420.0` in hydrostatische/radiation damping;
- `0.25` als factor op het hydrostatische giermoment;
- `1.45` in de heave-massaterm;
- diverse vaste factoren voor roer-kick, stromingsdemping en golfbelasting.

Verplaats deze waarden naar `data/vlet_physics.json` of een duidelijk versiebeheerbaar parameterbestand. Geef per waarde aan: bron, eenheid, gemeten/afgeleid/geschat, onzekerheid en kalibratiedatum. Pas een waarde pas aan nadat een test of meetvergelijking laat zien waarom.

### Prioriteit C — geometrie en hydrostatica

- De hydrostatica werkt met een gegenereerde driehoeksbenadering van de romp. De huidige mesh gebruikt 9 langsscheepse stations en 102 driehoeken; dat is geen exacte integratie van de volledige 58-stations-romp. Onderzoek een fijnere mesh op basis van alle beschikbare spanten en convergentietests voor volume, drukkingspunt, waterlijnoppervlak en GZ.
- Controleer de referentiepunten van casco, tuig, bemanning, zwaard, roer en zwaartepunt in één coördinatenstelsel. Vooral de x-posities uit `vlet_physics.json` moeten rechtstreeks met het Rhino-/STL-model vergeleken worden.
- Valideer `KB`, `KG`, `BM`, `GM` en de volledige `GZ(φ))-curve tegen een onafhankelijke hydrostatische berekening of hellingproef.

### Prioriteit D — hydrodynamische kalibratie

- De ITTC-1957-wrijvingslijn is een goede basis; controleer de gebruikte natte oppervlakte en vormfactor tegen de werkelijke romp.
- De golfweerstandstabel is gebaseerd op een Delft-systematic-yacht-hull-benadering met een correctiefactor voor de vlakke vletromp. Dat is een benadering, geen directe meting aan een Lelievlet.
- De zwaard-, romp- en roercoëfficiënten moeten worden vergeleken met profiel-/plaatdata op relevante Reynoldsgetallen en invalshoeken.
- Valideer gierweerstand, Munk-moment en roerwerking met draaiproeven op verschillende snelheden en roerhoeken.

## 7. Volgende ontwikkelvolgorde

1. Regressietests en eenheden-/assencontrole.
2. VLM-singulariteit reproduceerbaar maken en oplossen.
3. Volledige kracht- en momententabel per component in live telemetrie.
4. CE/CLR/roerdrukpunt en helmstokmoment uit resulterende vectoren.
5. Hydrostatica verfijnen met meer rompstations en convergentietests.
6. Toegevoegde massa, demping en gierweerstand kalibreren.
7. Validatie met echte Lelievlet-metingen: massa, belading, helling, drift, snelheid, draaicirkel en roerhoek.

**Belangrijk:** deze audit is geen certificering dat de huidige simulatie al natuurkundig exact is. Het is een codegerichte eerste inventarisatie met concrete verbeterpunten. De volgende stap is elk model afzonderlijk valideren en pas daarna de hele boot als gekoppeld systeem vergelijken.
