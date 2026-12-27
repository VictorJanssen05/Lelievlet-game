// De computer helpt met varen, zodat een kind zich op één ding kan richten. De natuurkunde verandert niet: de hulp trekt aan
// dezelfde schoten en dezelfde helmstok als de speler. Hoe hoger het WSA-niveau, hoe minder hulp.
//   zeilen     "auto" de computer zet beide zeilen, "samen" één schoot voor beide, "fok" de computer de fok, "los" alles zelf
//   koers      laat je het roer los, dan houdt de computer de koers vast
//   stuur_vast de computer stuurt een vaste koers ten opzichte van de wind (graden)
//   wending    de computer maakt een ingezette overstag af en helpt de schoot bij het gijpen
//   loskomen   lig je stil in de wind, dan draait de computer de boot er weer uit
//   remmen     vlak bij de steiger laat de computer de zeilen los als je te hard gaat
//   roer       hoeveel roer je hooguit geeft (te veel roer remt)
#pragma once
#include "les_stand.h"

namespace lessen {

class ZeilHulp {
public:
	std::string zeilen = "los";
	bool koers = false, wending = false, loskomen = false, remmen = false;
	double stuur_vast = NAN, roer = 1.0;
	bool fok_zelf = false;         // de speler zet zelf de fok bak en weer goed
	bool gijp_af = false;          // deze opdracht is gijpen: laat je los, dan draait de computer door
	std::string bezig;             // wat de computer nu doet, voor in beeld (leeg = niets)

	void stel_in(const Variant& h);
	void begin(const Variant& inp);
	/// Voordat de toetsen gelezen worden: de schoten van de speler terugzetten.
	void voor(Variant& inp) const;
	/// Na de toetsen. kr = wat de speler zelf stuurt (-1..1, 0 = handen los), af = meters tot de steiger (INF = geen).
	void na(Variant& inp, double kr, const LesStand& s, BoatPhysics& phys, double dt, double af, bool stil_mag);
	void laat_koers_los() { vast = NAN; }

private:
	double schoot = 0.5, fok = 0.5;        // de schoten van de speler zelf; de hulp mag er tijdelijk overheen
	double uit_groot = 0.5, uit_fok = 0.5; // wat er echt naar de boot gaat
	double vast = NAN;                     // kompas (rad) die wordt vastgehouden
	double kant = 0.0, kant_t = 0.0;       // overstag: kant waar we heen draaien (+1 = rel > 0)
	double stil_t = 0.0, los = 0.0;        // loskomen: kant waar de punt heen moet
	bool gijpt = false;
	double wend(Variant& inp, double kr, double stuur, const LesStand& s, BoatPhysics& phys, double dt);
	double kom_los(Variant& inp, double stuur, const LesStand& s, double dt);
	static double naar(double rel, const LesStand& s, const BoatPhysics& phys);
};

}  // namespace lessen
