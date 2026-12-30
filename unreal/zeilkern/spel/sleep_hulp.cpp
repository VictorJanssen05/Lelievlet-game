// De sleepboot van de computer (slepen.h): vaart langzaam voor je boeg langs, neemt je lijn aan en sleept je rustig een rondje over het water.
// Jij stuurt achter hem aan. Gooi je los, dan vaart hij weg en ligt hij daarna weer op zijn plek.
#include "helling.h"
#include "langszij.h"
#include "ligplaatsen.h"
#include "samen.h"
#include "slepen.h"
#include "vrij.h"

namespace vletspel {

namespace {
constexpr double VOORLANGS = 6.5;                          // m voor je boeg langs
constexpr double LIJN = 8.5;                               // m van zijn beting tot je boeg: zo ver gooi je de lijn
constexpr double RUIMTE = 1.6;                             // m vrij water naast hem waar hij aan komt varen
constexpr double SLEEP_V = 2.2, WEG_V = 3.0, HAAL_V = 1.1;      // m/s
constexpr double VOORUIT = 11.0;                           // m, zo ver kijkt hij langs zijn weg
constexpr double GEEFT_OP = 90.0, UIT_BEELD = 120.0;       // s, en m
constexpr double TIP_S = 15.0, SCHEEF = 0.6;               // s, en rad naast de lijn: dan zegt hij hoe je moet sturen
constexpr int RONDE = 24;                                  // punten van het rondje
const char* const LIEFST[] = {"thor", "whaly", "baldur", "animal", "rib", "jeugd"};
double kompas(const Vector2& van, const Vector2& naar) { return std::atan2(naar.x - van.x, -(naar.y - van.y)); }
}

int VletSpel::Binnen::Slepen::vrije_hulp() const {
	for (const char* wie : LIEFST) for (size_t i = 0; i < b.motorboten.size(); i++) {
		const Motorplek& m = b.motorboten[i];
		if (m.sleutel == wie && !m.volgt && !m.door && !m.boot->iemand && !(m.wacht() && m.wacht()->anker.uit()) && static_cast<int>(i) != b.aan_stuur && m.sleep.links.empty() && achter_wie(MOTOR + static_cast<int>(i)) < 0 && !b.langszij->vast(MOTOR + static_cast<int>(i))) return static_cast<int>(i);
	}
	return -1;
}

std::string VletSpel::Binnen::Slepen::roep_hulp() {
	if (hulp.doet == Hulp::KOMT || hulp.doet == Hulp::SLEEPT) {
		const std::string wie = b.motorboten[static_cast<size_t>(hulp.motor)].naam;
		laat_los(EIGEN);
		hulp.doet = Hulp::GAAT;
		hulp.tijd = 0.0;
		return "Bedankt, " + wie + "!";
	}
	if (b.samen->doet_mee()) return "Bij samen zeilen sleept een ander je. Vaar vlak achter zijn motorboot";
	if (b.helling->droog()) return "Je boot staat op het droge";
	stop_hulp();
	const int nr = vrije_hulp();
	if (nr < 0) return "Er is nu geen sleepboot vrij";
	const Vector3 oog = b.vlet.get_boat_basis() * b.boeg + b.vlet.pos;
	const Vector2 boeg(oog.x, oog.z);
	const bool plas = b.vloot == &boten::DE_PLAS;
	std::vector<Vector2> rond;
	size_t start = 0;
	double ver = 1e9;
	for (size_t k = 0; k < 3; k++) {
		const std::vector<Vector2> r = rondvaart(plas, k, RONDE, b.plas);
		for (size_t i = 0; i < r.size(); i++) if (r[i].distance_to(boeg) < ver) ver = r[i].distance_to(boeg), start = i, rond = r;
	}
	std::vector<Vector2> weg = vaarweg(boeg, rond[start]);
	if (weg.size() < 2) return "Hier kan geen sleepboot komen";
	hulp.rond = weg.size() - 1;
	for (size_t i = 1; i <= rond.size(); i++) weg.push_back(rond[(start + i) % rond.size()]);
	Motorplek& m = b.motorboten[static_cast<size_t>(nr)];
	size_t k = 1;
	while (k + 1 < weg.size() && weg[k].distance_to(boeg) < 2.0 * VOORUIT) k++;
	const Vector3 f = b.vlet.get_boat_basis().kolom(0);
	const Vector2 recht = Vector2(f.x, f.z).normalized(), weg_op = (weg[k] - boeg).normalized();
	Vector2 hier;
	bool past = false;
	for (const Vector2& kant : {weg_op, (weg_op + recht).normalized(), recht}) if (!past) {      // tussen andere boten in kan het alleen recht vooruit
		hulp.langs = kant;
		past = zoek_begin(m, boeg, weg_op, hier);
	}
	if (!past) return "Hier kan geen sleepboot komen. Vaar naar open water";
	b.leg_motorboot(m);
	m.weg = false;
	b.leg_neer(m, hier.x, hier.y, kompas(hier, boeg + hulp.langs * VOORLANGS));
	m.boot->vast = false;
	m.vormen_bij = Vector2(1e9, 1e9);
	hulp.route = weg;
	hulp.nu = 1;
	hulp.motor = nr;
	hulp.doet = Hulp::KOMT;
	hulp.som = hulp.tijd = 0.0;
	hulp.koers = m.boot->koers();
	hulp.in = {};
	b.invoer["main_hoist"] = b.invoer["jib_hoist"] = 0.0;
	return "De " + m.naam + " komt je ophalen. De zeilen gaan neer";
}

/// Een plek opzij van je boeg, met vrij water tot voor je boeg; liefst zo dat hij daarna niet om hoeft te keren.
bool VletSpel::Binnen::Slepen::zoek_begin(const Motorplek& m, const Vector2& boeg, const Vector2& verder, Vector2& uit) const {
	const Vector2 voor = boeg + hulp.langs * VOORLANGS, opzij(-hulp.langs.y, hulp.langs.x);
	const auto vrij = [&](const Vector2& p) {
		if (b.plas.land_sdf(p.x, p.y) > -RUIMTE || b.vormen_rond(p, m.breed + RUIMTE).size() > 0) return false;
		Variant om = Variant::lijst({});
		b.ligplaatsen->in_de_weg(p, om);
		b.vrij->in_de_weg(p, om);
		for (const Variant& o : om) if (wedstrijd::afstand_lijnstuk(p, o["a"], o["b"]) < getal(o["r"]) + m.breed + 1.0) return false;
		for (const Motorplek& q : b.motorboten) if (&q != &m && q.tot(p.x, p.y) < m.breed + RUIMTE) return false;
		return true;
	};
	const double liefst = opzij.dot(verder) > 0.0 ? -1.0 : 1.0;
	for (const double kant : {liefst, -liefst}) for (const double ver : {32.0, 25.0, 18.0, 13.0}) for (const double hoek : {80.0, 90.0, 60.0, 100.0, 40.0}) {
		const Vector2 naar = hulp.langs * std::cos(deg_to_rad(hoek)) + opzij * (kant * std::sin(deg_to_rad(hoek)));
		bool goed = true;
		for (double d = 0.0; d <= ver && goed; d += 2.0) goed = vrij(voor + naar * d);
		if (!goed) continue;
		uit = voor + naar * ver;
		return true;
	}
	return false;
}

void VletSpel::Binnen::Slepen::stop_hulp() {
	if (hulp.doet == Hulp::WEG) return;
	hulp.doet = Hulp::WEG;
	if (hulp.motor != b.aan_stuur && !b.motorboten[static_cast<size_t>(hulp.motor)].volgt) b.leg_motorboot(b.motorboten[static_cast<size_t>(hulp.motor)]);
}

/// Gas en stuur om met deze vaart die kant op te gaan.
void VletSpel::Binnen::Slepen::vaar_hulp(double koers, double hard) {
	const Motorplek& m = b.motorboten[static_cast<size_t>(hulp.motor)];
	const Vector3 v = m.boot->snelheid(), f = m.boot->houding().kolom(0);
	const double vooruit = v.x * f.x + v.z * f.z, nu = m.boot->koers(), draait = wrapf(nu - hulp.koers, -GD_PI, GD_PI) / STAP;
	hulp.koers = nu;
	hulp.som = clampf(hulp.som + (hard - vooruit) * 0.08 * STAP, 0.0, 1.0);
	const double hendel = clampf(hulp.som + (hard - vooruit) * (hard < vooruit ? 0.35 : 0.10), -0.6, 1.0), stuur = clampf(wrapf(koers - nu, -GD_PI, GD_PI) * 1.8 - draait * 1.5, -1.0, 1.0);
	hulp.in.gas = m.sleutel == "rib" ? hendel : clampf((hendel - m.boot->gas()) * 6.0, -1.0, 1.0);
	hulp.in.stuur = hulp.in.roer_naar = vooruit < -0.15 ? -stuur : stuur;
}

void VletSpel::Binnen::Slepen::volg_route(double hard) {
	const Motorplek& m = b.motorboten[static_cast<size_t>(hulp.motor)];
	const Vector2 p(m.boot->plek().x, m.boot->plek().z);
	while (hulp.route[hulp.nu].distance_to(p) < VOORUIT) if (++hulp.nu >= hulp.route.size()) hulp.nu = hulp.rond;
	double koers = kompas(p, hulp.route[hulp.nu]);
	// ligt er iemand in de weg, dan rustig naar stuurboord eromheen
	const Vector3 f = m.boot->houding().kolom(0);
	Variant om = Variant::lijst({});
	b.vrij->in_de_weg(p, om);
	for (size_t i = 0; i < b.motorboten.size(); i++) if (static_cast<int>(i) != hulp.motor && !b.motorboten[i].weg) om.append(Variant::boek({{"a", b.motorboten[i].vorm().a}, {"b", b.motorboten[i].vorm().b}}));
	for (const Variant& o : om) {
		const Vector2 naar = (Vector2(o["a"]) + Vector2(o["b"])) * 0.5 - p;
		if (naar.length() > 22.0 || naar.x * f.x + naar.y * f.z < 0.75 * naar.length()) continue;
		koers += 0.5;
		hard = minf(hard, 1.3);
		break;
	}
	if (absf(wrapf(koers - m.boot->koers(), -GD_PI, GD_PI)) > 0.6) hard = minf(hard, 1.4);
	vaar_hulp(koers, hard);
}

void VletSpel::Binnen::Slepen::stap_hulp() {
	if (hulp.doet == Hulp::WEG) return;
	if (hulp.motor == b.aan_stuur || b.samen->doet_mee() || b.bezig()) {      // jij pakte zelf het stuur, of er begint iets anders
		stop_hulp();
		return;
	}
	Motorplek& m = b.motorboten[static_cast<size_t>(hulp.motor)];
	hulp.tijd += STAP;
	const Vector3 oog = b.vlet.get_boat_basis() * b.boeg + b.vlet.pos, p = m.boot->plek();
	const Vector2 boeg(oog.x, oog.z), hier(p.x, p.z);
	switch (hulp.doet) {
		case Hulp::KOMT: {
			const double ver = haakpunt(MOTOR + hulp.motor, 1.0).distance_to(oog);
			if (ver < LIJN) {
				const std::string zeg = haak(MOTOR + hulp.motor, EIGEN);
				if (b.sleper == MOTOR + hulp.motor) {
					hulp.doet = Hulp::SLEEPT;
					hulp.som = hulp.tijd = 0.0;
					b.meters.bericht = "De " + m.naam + " heeft je lijn. Stuur achter hem aan";
					return;
				}
			}
			if (hulp.tijd > GEEFT_OP) {
				hulp.doet = Hulp::GAAT;
				hulp.tijd = 0.0;
				b.meters.bericht = "De " + m.naam + " komt er niet bij. Probeer het op open water";
				return;
			}
			const Vector2 naar = boeg + hulp.langs * VOORLANGS;
			return vaar_hulp(kompas(hier, naar), clampf((hier.distance_to(naar) - 5.0) * 0.12, HAAL_V, SLEEP_V));
		}
		case Hulp::SLEEPT:
			if (b.sleper != MOTOR + hulp.motor) {
				hulp.doet = Hulp::GAAT;
				hulp.tijd = 0.0;
			}
			return volg_route(minf(SLEEP_V, 0.5 + 0.12 * hulp.tijd));
		case Hulp::GAAT:
			if (b.mijn_plek().distance_to(hier) > UIT_BEELD || hulp.tijd > GEEFT_OP) return stop_hulp();
			return volg_route(WEG_V);
		case Hulp::WEG: break;
	}
}

std::string VletSpel::Binnen::Slepen::hulp_tip() const {
	if (hulp.doet != Hulp::KOMT && hulp.doet != Hulp::SLEEPT) return "";
	const Motorplek& m = b.motorboten[static_cast<size_t>(hulp.motor)];
	if (hulp.doet == Hulp::KOMT) return "De " + m.naam + " komt je ophalen";
	const Vector3 p = m.boot->plek();
	const double naast = wrapf(kompas(Vector2(b.vlet.pos.x, b.vlet.pos.z), Vector2(p.x, p.z)) - b.vlet.get_compass_heading(), -GD_PI, GD_PI);
	if (absf(naast) > SCHEEF) return naast > 0.0 ? "Stuur naar rechts, achter de " + m.naam + " aan" : "Stuur naar links, achter de " + m.naam + " aan";
	return hulp.tijd < TIP_S ? "Stuur achter de " + m.naam + " aan" : "";
}

}  // namespace vletspel
