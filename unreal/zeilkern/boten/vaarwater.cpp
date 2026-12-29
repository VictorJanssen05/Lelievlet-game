// Uitleg staat in vaarwater.h. De formules zijn de gangbare uit de scheepsbouw: Lackenby (weerstand), Kijima (draaien en scheef varen),
// Ankudinov (meebewegend water), Schijf (grenssnelheid) en ICORELS (inzakken).
#include "vaarwater.h"

namespace boten {

static constexpr double G = 9.81;
static constexpr double KEERKOPPELING = 3.36;      // aanname: zo vaart hij op de plas 10 km/u bij 2100 toeren (Victor, 2026-12-23)
static constexpr double KG = 1.0;                  // m boven de kiel, aanname: zwaartepunt van een schip met ballast en een lage roef
static constexpr double DEMPING = 0.12;            // deel van kritisch, aanname voor een platte bodem met hoekige kimmen
static constexpr double MEEST = 6.0;               // harder stroomt het water nooit langs hem, in keren zijn vaart
static constexpr double WEG_VRIJ = 0.35;           // zoveel van het water blijft er minstens vrij naast en onder hem in een kolk

double Vaarwater::vaartverlies(double am, double diep, double u) {
	const double golf = 1.0 - std::sqrt(std::tanh(G * diep / maxf(u * u, 0.01)));
	return clampf(0.1242 * maxf(am / (diep * diep) - 0.05, 0.0) + golf, 0.0, 0.5);
}

double Vaarwater::grens(double vol, double diep) {
	return std::pow(2.0 * std::sin(std::asin(clampf(1.0 - vol, 0.0, 1.0)) / 3.0), 1.5) * std::sqrt(G * diep);
}

double Vaarwater::meewater(double diep_op_diepgang, double bt) {
	const double f = clampf(diep_op_diepgang - 1.0, 0.2, 20.0), f2 = f * f, f3 = f2 * f, f5 = f3 * f2, b = minf(bt, 4.0);
	const double k0 = 1.0 + 0.0775 / f2 - 0.0110 / f3 + 0.000068 / f5, k1 = -0.0643 / f + 0.0724 / f2 - 0.0113 / f3 + 0.0000767 / f5;
	return maxf(1.0, k0 + 2.0 / 3.0 * k1 * b + 8.0 / 15.0 * 0.0342 / f * b * b);
}

double Vaarwater::inzakken(double inhoud, double lang, double diep, double u) {
	const double fr2 = minf(u * u / (G * diep), 0.8);
	return 2.4 * inhoud / (lang * lang) * fr2 / std::sqrt(1.0 - fr2);
}

// Zijn romp ligt zes keer zo breed als diep, met een vlakke bodem en ronde kimmen. De formules uit Godot zijn van zeeschepen, die twee tot vier keer zo breed
// als diep zijn, en remden hem opzij te hard. Aannames, gekozen binnen wat voor zulke vormen gewoon is en gecontroleerd in test_vaargedrag.cpp:
static constexpr double GLIJ_ROMP = 0.6;            // ronde kim: het water glijdt eronderdoor (een scherpe hoek geeft ruim 1)
static constexpr double GLIJ_SCHEG = 1.2;           // vlakke plaat onder de romp
static constexpr double TRAAG = 0.29;               // overal even zwaar, zoals een doos: wortel van een twaalfde
// Uit zijn massa alleen volgt dat hij bij wegvaren 3 m voor zijn midden draait. In het echt draait hij om zijn voorkant, ongeveer bij de mast op 7 m (Victor, 2026-12-29).
static constexpr double ROER_OPZIJ = 1.85;          // daarop afgesteld: het roer zet hem meer opzij, met hetzelfde draaiende koppel
static constexpr double DRAAI = 1.7;                // zijn kiel en scheg lopen bijna over de hele lengte en remmen het draaien: roer recht, dan houdt hij snel op
static constexpr double WIND_OPZIJ = 1.1;           // hoekige roef en stuurhut (een gladde opbouw 0,9)

void Vaarwater::schip(WachtschipPhysics& b) {
	const Variant& v = b.vorm;
	if (!v.has("massa")) return;
	b.scheef_langs = true;
	b.massa = getal(v["massa"]);
	b.schroef_d = getal(v["prop_d"]);
	b.keerkoppeling = KEERKOPPELING;
	b.roer_snel = ROER_SNEL;
	b.roer_max = ROER_MAX;
	b.roer_slip = 0.0;      // het schroefwater langs het roer rekent werk() uit
	b.traag = TRAAG;
	b.roer_opzij = ROER_OPZIJ;
	b.draai_deel = DRAAI;
	b.glij_romp = GLIJ_ROMP;
	b.glij_scheg = GLIJ_SCHEG;
	b.wind_opzij = WIND_OPZIJ;
	// rollen uit de vorm: hoe hoog het metacentrum boven het zwaartepunt ligt
	const double t = getal(v["draft_body"]), br = getal(v["bwl"]), cb = getal(v["cb"]), cw = minf(0.55 + 0.45 * cb, 1.0);
	const double gm = t * (5.0 / 6.0 - cb / (3.0 * cw)) + cw * cw * br * br / (12.0 * t * cb) - KG, straal = 0.38 * br;
	b.rol_veer = G * gm / (straal * straal * 1.2);      // 1,2: er rolt water mee
	b.rol_demp = 2.0 * DEMPING * std::sqrt(b.rol_veer);
	b.rol_kracht = 1.4 / (b.massa * G * gm);            // de wind duwt ongeveer 1,4 m boven de helft van de diepgang
	b.rol_bocht = maxf(KG - 0.5 * t, 0.0) / (G * gm);
}

void Vaarwater::werk(WachtschipPhysics& b, const LakeData* plas, double t, double dt) {
	const Variant& v = b.vorm;
	if (!v.has("massa")) return;
	// de helft van het water dat de schroef wegduwt, gaat met het roer mee opzij: dat duwt het achterschip de andere kant op en trekt wat van zijn vaart af
	const double straal = LANGS_ROER * maxf(b.thrust, 0.0), om = buigt(b.rudder);
	b.straal_x = -straal * (1.0 - std::cos(om));
	b.straal_y = -straal * std::sin(om);
	const double tg = getal(v["draft_body"]), br = getal(v["bwl"]), lwl = getal(v["lwl"]), cb = getal(v["cb"]), am = getal(v["grootspant"]);
	double d = 100.0, w = 1000.0;
	if (plas != nullptr) plas->vaarwater(b.pos.x, b.pos.z, Vector2(b.starboard().x, b.starboard().z), 0.5 * br, t, d, w);
	const double diepst = getal(v["draft_max"]);      // de scheg steekt onder de vlakke bodem uit
	d = maxf(d, diepst + 0.1);
	// geleidelijk: de romp is 23 m lang, dus hij merkt een andere bodem niet ineens
	const double mee = diepte > 99.0 ? 1.0 : 1.0 - std::exp(-dt * maxf(absf(b.u), 0.5) / (0.5 * lwl));
	diepte = lerpf(diepte, d, mee);
	breed = lerpf(breed, maxf(w, br * 1.02), mee);

	const double smal = am / maxf(diepte * breed - am, WEG_VRIJ * diepte * breed);      // het water moet er in een kanaal langs terug
	const double dicht = absf(b.u) / grens(am / (diepte * breed), diepte);
	b.tegen_water = minf((1.0 + smal) / (1.0 - vaartverlies(am, diepte, b.u)) * (1.0 + 0.5 * std::pow(dicht, 8.0)), MEEST);
	const double l = tg / diepte, n = cb * br / tg;
	const auto kijima = [l](double macht) { return maxf(1.0, std::pow(1.0 - l, -macht) - l); };
	b.ondiep_y = minf(kijima(0.40 * n), 12.0);
	b.ondiep_n = minf(kijima(0.425 * n), 12.0);
	b.ondiep_r = minf(kijima(1.5 - 7.14 * 2.0 * tg / lwl), 12.0);
	b.ondiep_dwars = minf(kijima(1.0), 6.0);
	b.ondiep_mee = meewater(diepte / tg, br / tg);
	b.inzakken = minf(inzakken(getal(v["vol_uw"]), lwl, diepte, b.u * (1.0 + smal)), 0.5 * (diepte - diepst));
	onder_kiel = diepte - diepst - b.inzakken;
}

}  // namespace boten
