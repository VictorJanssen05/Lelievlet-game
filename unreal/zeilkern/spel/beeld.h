// Wat Unreal van de zeilkern krijgt om te tekenen: boten met hun losse delen, zeilen, voorwerpen, sluisdeuren en de plaatjes voor het water.
// Net als vlet_spel.h zonder iets uit de zeilkern. Alles in meters en in de assen van het spel: x = oost of boeg, y = omhoog, z = zuid of stuurboord.
#pragma once
#include <cstdint>
#include <memory>
#include <string>
#include <vector>

#include "../eigen/eigen_staat.h"
#include "../wal/lijf.h"
#include "bemanning.h"
#include "uitleg.h"

namespace vletspel {

class Wrikker;
class Roeier;

/// Plek en stand van een onderdeel: de drie assen (met schaal erin) en het nulpunt.
struct Houding {
	Punt x{1.0, 0.0, 0.0}, y{0.0, 1.0, 0.0}, z{0.0, 0.0, 1.0}, plek;
	bool zichtbaar = true;
};
Houding puts_rust(bool schouw);       // waar de puts staat als niemand hoost

/// Een touw door deze punten, r m dik van het midden af. Er zijn er altijd evenveel.
struct Touw {
	std::vector<Punt> punten;
	double r = 0.005;
	bool zichtbaar = false;
};

struct Zeil {
	std::vector<Punt> punten, normalen;      // (nu + 1) x (nv + 1), in de assen van de boot; normaal van de bakboordkant
	std::vector<uint32_t> kleuren;           // 0xRRGGBBAA per punt: de druk op het zeil; leeg als die uit staat
	bool zichtbaar = true;
	double gereefd = 0.0;                    // welk deel van de hoogte om de giek gerold zit
};

/// Iets dat in een les of parkoers op het water ligt. Een steiger ligt langs x en is lengte m lang; de rest is een model op ware grootte.
struct Voorwerp {
	enum Soort { BOEI_GEEL, BOEI_ROOD, BOEI_GROEN, BOEI_ORANJE, BOEI_WIT, DRENKELING, MIKPUNT, STEIGER, SOORTEN } soort = BOEI_GEEL;
	Punt plek;
	double draai = 0.0;          // rad om de y-as
	double lengte = 1.0;
	bool nu = false;             // het doel van nu
};

struct Uiterlijk;                              // uiterlijk.h
struct RifRol;

/// Een computerboot in een wedstrijd of de boot van een andere speler, met dezelfde modellen als de eigen vlet. De delen staan in de assen van die boot.
struct AndereBoot {
	int vloot = 0;                             // welke van vloot()
	std::string naam;
	std::string roept;                         // wat hij net riep bij samen zeilen (roepen.h)
	Houding boot, giek, gaffel, rijglijn, roer, mast;
	bool schouw = false, bemand = true;        // bemand: er zit iemand aan het roer; de rest van de bemanning blijft altijd aan boord
	std::shared_ptr<Bemanning> mensen;         // wie erin zitten; leeg: niemand
	double giek_lang = 0.0;                    // m, 0 als het grootzeil niet op is; daar bukken ze voor
	double hijs[2] = {1.0, 1.0};               // hoe ver het grootzeil en de fok op zijn
	double rif = 0.0;                          // m doek om zijn giek
	bool stagen = true;                        // weg zolang de mast plat ligt
	bool aan_stuurboord = false;               // daar zit de bemanning
	int scouts = 3;                            // aan boord, met de stuurman erbij
	int motor = -1;                            // welke van motorboten() hij nu vaart, of -1
	Zeil zeil[2];                              // zelfde net als zeilvorm()
	std::vector<Houding> sleeplijn;            // naar de motorboot die hem sleept, of zijn landvasten; anders leeg
	std::shared_ptr<Uiterlijk> uiterlijk;      // van een speler: zijn eigen vlet, zijn kleren en stootwillen; leeg: zoals de club hem heeft
	Houding fokpak;                            // het pakketje van zijn gestreken fok, zie FokPak
	std::shared_ptr<RifRol> rol;               // het doek om zijn giek; leeg: hij heeft nog niet gereefd
	bool kaal = false;                         // op bokken in de loods: alleen de romp met zijn naam
	bool wrikt = false;                        // de zeilen zijn neer en de stuurman wrikt; hoe hard: wrik, -1..1
	double wrik = 0.0, plat = 0.0;             // plat: 1 als de mast ligt, dan bukt hij
	Houding riem;                              // de wrikriem
	std::shared_ptr<Wrikker> wrikker;
	bool roeit = false;                        // er roeien er twee; wrik zegt welke kant op
	double roei_tijd = 0.0;
	Houding roeiriem[2], dol[2];               // bakboord en stuurboord
	std::shared_ptr<Roeier> roeier;
	bool stil = false;                         // hij ligt afgemeerd: de zeilen veranderen niet
};

/// Een ander mens te voet: een andere speler (samen_anderen.cpp), of een scout die helpt (helling_beeld.cpp) of klust (vlet_loods.cpp).
struct AndereLoper {
	Punt plek;                                 // zijn voeten
	double koers = 0.0;                        // rad, 0 = noord
	const Lijf* lijf = nullptr;
	std::string naam;
	int vloot = 0;                             // zijn boot, voor de kleur van zijn naam
	eigen::Zeiler kleren;                      // gekozen = nee: de kleren van het model
	std::string vast;                          // model in zijn rechterhand, leeg = niets
	Houding hand;                              // en waar dat is, op de kaart
	bool zegt = false;                         // naam is wat hij zegt: dat komt in een spraakwolk (wolken.h)
	std::string roept = {};                    // net als bij AndereBoot
	double hoorbaar = 60.0;                    // m: van verder weg zie je zijn spraakwolk niet
	bool zit = false;                          // hij vaart mee en staat al bij de mensen van die boot: hier telt alleen zijn naam
};

/// Welk stuk van de boot zijn vak in rompatlas.png laat zien: vanaf x0 en y0, w lang en h hoog (m). Wit is breedte m vanaf het midden.
struct RompVak {
	double x0 = 0.0, y0 = 0.0, w = 1.0, h = 1.0, breedte = 1.0;
};

/// Een zeil van de Aphrodite in de assen van de boot. Een driehoek (met de klok mee geteld voor Unreal: andersom) kijkt naar de kant waar de normaal heen wijst.
struct ZeilDoek {
	std::vector<Punt> punten, normalen;
	const std::vector<float>* uv = nullptr;
	const std::vector<int32_t>* driehoeken = nullptr;
	bool zichtbaar = false;
};

/// Een motorboot die je zelf kunt varen. De delen staan in de assen van de boot; het model heet zoals het bestand in Bron.
struct MotorBeeld {
	struct Deel {
		std::string model;
		Houding stand;
		bool man = false;        // hier zit de stuurman: geen model, maar iemand van de bemanning
	};
	std::string sleutel, naam;
	Houding boot;
	std::vector<Deel> delen;
	Punt oog;                    // ogen van de stuurman, in de boot
	double kijk = 8.0;           // m, zo ver erachter hangt de camera
	std::vector<Houding> touwen; // landvasten, in de boot; zelfde model als lijnen()
	std::vector<Houding> ketting; // schakels van de ankerketting, ook in de boot; het model is avontuur_schakel, op ware grootte
	bool bemand = false, zichtbaar = true;
	bool vol = false; int ik = -1;           // er zit iemand in, ook zonder stuurman; en wie in mensen jij bent
	std::shared_ptr<Bemanning> mensen;      // leeg zolang er nog niemand mee voer
	std::shared_ptr<class Riemen> riemen;    // alleen bij een motorboot die je kunt roeien (riemen.h)
	std::shared_ptr<class Zeilbeeld> zeilen;      // alleen bij de Aphrodite (zeilbeeld.h), en haar drie zeilen
	std::vector<ZeilDoek> doeken; size_t lopend = 0;      // en zoveel van touwen, achteraan, zijn haar schoten en vallen
	RompVak romp;                // waar geen water in hoort; breedte 0: overal dicht
};

/// Een zwaan op het water, het model is Bron/zwaan.glb. botten: per bot drie assen en het nulpunt, vanuit rust (wal/lijf.h).
struct ZwaanBeeld {
	static constexpr int BOTTEN = 8;           // het lijf, zes in de hals en de kop
	Houding stand;                             // op de kaart; zichtbaar = nee als hij te ver weg is
	float botten[BOTTEN * 12] = {};
	int soort = 0;                             // WaterVogel (zwanen.h); een eend, gans of reiger heeft minder botten
};

/// Een paar sluisdeuren met zijn twee lampen; draai in rad om de y-as, langs x als hij 0 is.
/// De kolk hoort bij de sluis: nat is tot hoe hoog zijn muren nog nat zijn (m boven de plas), na het zakken droogt dat langzaam op.
struct SluisKant {
	double kolk = 0.0, nat = 0.0;
	int sluis = 0;
	Punt scharnier[2], lamp[2];
	double draai[2] = {};
	bool groen = false;          // je mag varen; anders brandt rood
	bool klaar = false;          // rood en groen samen: de deuren gaan open, maak je klaar
	double schuif = 0.0;         // hoe ver de schuiven in deze deuren open staan, 0..1
	double verval = 0.0;         // m dat het water aan de ene kant van de deuren hoger staat
	double water = 0.0;          // m boven de plas: het lage water, daar spuit een lek in
	double buiten = 0.0;         // m boven de plas: het water buiten deze deuren
	double hoog = 0.0, laag = 0.0;      // het water aan de kant van de planken en aan de kant van het raamwerk
	bool spiegel[2] = {};        // dit blad is het spiegelbeeld van het model
	bool stangen = false;        // een stang duwt het blad open en dicht: bij de Bergsluis uit de witte kast op de kade, bij het Kralingseverlaat uit een witte cilinder
	Punt stang[2];               // waar hij aan het blad zit
	double stang_draai[2] = {};  // rad, van het blad naar de kast
	bool cilinders = false;      // Kralingseverlaat: de cilinder draait mee met de stang, om zijn achterste punt
	Punt cilinder[2];
};

/// Een lichtmast bij een sluis: waar het lampenkapje hangt en hoe het gedraaid is (rad om de lijn omhoog, zoals draai hierboven).
struct SluisMast {
	Punt lamp;
	double draai = 0.0;
};

/// Een verlicht raam bij een sluis. hoek: linksonder, rechtsonder, rechtsboven, linksboven.
struct SluisRaam {
	Punt hoek[4];
};

/// De oever ten westen van de plas als plaatje: 0..255 voor -32..32 m tot de oever, onder 0 is water. Leeg als er geen vaarroute is.
struct OeverPlaat {
	int breed = 0, hoog = 0;
	double x0 = 0.0, z0 = 0.0, cel = 5.0;
	std::vector<uint8_t> punten;
};

/// Vaste gegevens van een zeil.
struct ZeilVorm {
	std::vector<float> uv_bb, uv_sb;
	std::vector<int32_t> driehoeken_bb, driehoeken_sb;      // volgorde zoals Godot: met de klok mee is de voorkant
};

/// Het doek dat bij een rif om de giek zit (vlet_rif.cpp). Verandert alleen als er gerold wordt.
struct RifRol {
	bool er = false;
	double m = -1.0;                         // zoveel meter doek
	Zeil doek;                               // in de assen van de giek, met de stof van de bakboordkant van het zeil
	ZeilVorm vorm;
	std::vector<Houding> bindsels;           // om de mast, elk van een oog naar het volgende, in de assen van de rijglijn; die van een heel zeil is dan weg
};
/// De gestreken fok als pakketje tegen de voorstag (vlet_fokpak.cpp): het doek, met de stof van de bakboordkant van de fok, en de schoot eromheen.
struct FokPak {
	Zeil doek, touw;
	ZeilVorm doek_vorm, touw_vorm;           // alleen de bakboordkant is gevuld
};
namespace rif {
/// Welk stuk van het plaatje bij elk punt van een zeil hoort als er een deel om de giek zit. kant: 0 bakboord, 1 stuurboord.
std::vector<float> uv(const ZeilVorm& vorm, int kant, double deel);
}

/// Plaatjes voor het water, vier getallen per punt.
struct Golfplaatjes {
	static constexpr int GOLF_B = 48, GOLF_H = 3, TAB_B = 5, TAB_H = 32, VELD = 128;
	static constexpr double VAK = 18.75, RAND = 1190.625;      // m, een vak van het veld en waar het begint
	std::vector<float> golven;      // elk beeld nieuw: [kx, kz, fase nu, k], [uitwijking x, z, bij de eerste: hoe ver de rimpelvlekken afdreven x, z], [rimpel x, z, k, fase nu]
	std::vector<float> tabel, veld; // alleen nieuw als versie omhoog gaat: vorm per Tp; Hs, Tp, vlaag (1 = gewone wind) en luwte per vak; de vlagen schuiven elk beeld een stukje op
	double tp_laag = 0.5, tp_hoog = 1.5, rimpel = 0.0;
	double veld_x = -RAND, veld_z = -RAND;      // waar het veld begint; op de vaarroute schuift het mee
	double kop = 10.0;              // zoveel keer steiler dan gewoon moet een golftop zijn om wit te worden
	int versie = 0;                 // gaat omhoog als tabel en veld veranderd zijn
};

/// Hoe je vlet er nu uitziet: tijdens het kiezen al met wat je koos. Een afgekeurde of halve naam staat nooit op de boot.
struct EigenBeeld {
	enum Kijk { BOOT, NAAM, NUMMER, BESLAG, ZEILER };
	bool er = false;
	int plek = 0;
	std::string naam, nummer;
	uint32_t beslag = 0;                                     // RGB
	Kijk kijk = BOOT;                                        // waar de camera naar kijkt als er een van de twee schermen open is
	bool operator==(const EigenBeeld& a) const { return er == a.er && plek == a.plek && naam == a.naam && nummer == a.nummer && beslag == a.beslag; }
};

}  // namespace vletspel
