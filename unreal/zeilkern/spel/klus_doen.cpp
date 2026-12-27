// Wat je doet bij het klussen: gereedschap pakken en wisselen, mikken, schuren, wassen, verven, deuken eruit, en wat er op het scherm staat.
#include <ctime>

#include "helling.h"
#include "klus.h"
#include "toetsen.h"

namespace vletspel {

using namespace eigen;

namespace {
constexpr double BEREIK = 1.45, PAK_R = 1.9;      // m: armlengte plus een stap naar voren leunen; en om iets te pakken
constexpr double HOUT_R = 1.3;                    // m, zo dicht bij de giek of riem klus je daaraan, als je ernaar kijkt
constexpr double SCHOON = 0.12;                   // zoveel vuil per s gaat eraf

double inhoud(int s) { return spul_soort(s) == VERF ? 2.6 : spul_soort(s) == SOP || spul_soort(s) == SPONS ? 3.2 : 0.0; }      // s werken voordat je opnieuw doopt
bool nat(int s) { return inhoud(s) > 0.0; }
}

void VletSpel::Binnen::Klus::ting(bool hoger) {
	beeld.geluid.bel++;
	beeld.geluid.bel_toon = hoger ? 0.63 : 0.5;
}

void VletSpel::Binnen::Klus::toetsen() {
	if (in.pak) pak();
	if (in.kies >= 0 && in.kies < SPULLEN) kies(in.kies);
	if (in.volgende != 0) volgende(in.volgende);
	if (in.draai) draai_om();
}

void VletSpel::Binnen::Klus::pak() {
	if (spul == NIETS_VAST) return tip("Alles wat je nodig hebt ligt in de verfhoek.");
	const std::string wat = SPUL[spul].naam;
	heb[spul] = !heb[spul];
	if (heb[spul]) {
		if (nu == NIETS_VAST || spul_soort(nu) != SCHUURPAPIER) kies(spul);
		return tip(wat + " gepakt", 1.8);
	}
	if (nu == spul) {
		nu = NIETS_VAST;
		for (int i = SPULLEN; i-- > 0;) if (heb[i]) nu = i;
		vol = inhoud(nu);
	}
	tip(wat + " teruggezet", 1.5);
}

void VletSpel::Binnen::Klus::kies(int s) {
	if (!heb[s]) return tip(std::string("Dat ligt nog in de verfhoek: ") + SPUL[s].naam + ".");
	if (s == nu) return;
	nu = s;
	vol = inhoud(s);
	if (spul_soort(s) != SCHUURPAPIER) return;
	tip(is_hout() && SPUL[s].korrel < 150 ? std::string(SPUL[s].kort) + " is te grof voor hout: daar komen krassen van." : korrel_tip(s), 3.0);
}

void VletSpel::Binnen::Klus::volgende(int kant) {
	int i = nu;
	for (int k = 0; k < SPULLEN; k++) {
		i = (i + kant + 2 * SPULLEN) % SPULLEN;
		if (heb[i]) return kies(i);
	}
}

void VletSpel::Binnen::Klus::doop() {
	if (!nat(nu)) return;
	handen.doop();
	vol = inhoud(nu);
}

/// De vlet op zijn plek omdraaien: aan de kant van de muur kun je er niet bij.
void VletSpel::Binnen::Klus::draai_om() {
	if (is_hout()) return tip("De " + naam() + " ligt zo prima.");
	if (waar == GEEN) return tip("Er staat geen vlet binnen.");
	b.helling->draai_om();
	raak = {};
	gaaf = {};
	donker = 1.6;
	tip("Hup, met z'n allen: omgedraaid!");
}

// ------------------------------------------------------------------ waar je aan klust
BootSchade* VletSpel::Binnen::Klus::schade() {
	if (is_hout()) return stuk().schade.get();
	return waar == BOOT && b.eigen->vaart() ? &b.eigen->schade : nullptr;
}
Schade& VletSpel::Binnen::Klus::staat() { return is_hout() ? stuk().staat : b.eigen->p.vlet; }
Romp& VletSpel::Binnen::Klus::vorm() { return is_hout() ? stuk().vorm : b.eigen->romp; }
Stand3 VletSpel::Binnen::Klus::stand_van() { return is_hout() ? stuk().plek : stand(b.beeld.boot); }
std::string VletSpel::Binnen::Klus::naam() const {
	if (is_hout()) return HOUT_INFO[waar - EERSTE_HOUT].naam;
	return b.eigen->vaart() ? b.eigen->p.vlet.naam : "vlet";
}

std::string VletSpel::Binnen::Klus::wie() const { return is_hout() ? "De " + naam() : naam(); }

/// Het houtwerk waar je naar kijkt en vlakbij staat, anders de vlet die binnen staat. Terwijl je werkt verandert dat niet.
void VletSpel::Binnen::Klus::kies_waar() {
	if (in.werk && waar != GEEN) return;
	const helling::Plek p = mijn_plek();
	int best = b.helling->klusbaar() && b.helling->erf.plek >= 0 ? BOOT : GEEN;
	for (int i = 0; i < HOUTSTUKKEN; i++) {
		const HoutInfo& h = HOUT_INFO[i];
		double x = 0.0, z = 0.0;
		b.helling->t.naar_kaart({clampf(p.a, h.a - h.half, h.a + h.half), h.d}, x, z);
		const double dx = x - b.loper.x, dz = z - b.loper.z, l = std::hypot(dx, dz);
		if (l < HOUT_R && (-std::cos(kijk_y) * dx + std::sin(kijk_y) * dz) > 0.4 * l) best = EERSTE_HOUT + i;
	}
	if (best == waar) return;
	if (BootSchade* s = schade()) s->wijs_aan(nullptr);
	raak = {};
	waar = best;
}

void VletSpel::Binnen::Klus::zoek() {
	spul = NIETS_VAST;
	double beste = 0.13;
	for (int i = 0; i < SPULLEN && !in.werk; i++) {
		const Vector3 d = plek_van(i) - oog;
		const double langs = d.dot(kijk), naast = (d - kijk * langs).length();
		if (langs < 0.2 || langs > PAK_R || naast >= beste) continue;
		beste = naast;
		spul = i;
	}
	const KlusPlek* vast = in.werk ? raak.plek : nullptr;
	raak = {};
	gaaf = {};
	const BootSchade* s = schade();
	if (spul != NIETS_VAST || !s) return;
	const Stand3 st = stand_van();
	const Basis om = st.basis.inverse();
	const Vector3 van = om * (oog - st.plek), r = (om * kijk).normalized();
	raak = s->raak({van.x, van.y, van.z}, {r.x, r.y, r.z}, BEREIK, vast);
	if (!raak.plek) gaaf = vorm().raak({van.x, van.y, van.z}, {r.x, r.y, r.z}, BEREIK);
}

// ------------------------------------------------------------------ het werk
std::string VletSpel::Binnen::Klus::mag() const {
	if (waar == GEEN) return "Er staat geen vlet binnen. Trek er een de helling op, of klus aan de giek of de riem.";
	if (waar == BOOT && !b.eigen->vaart()) return "Deze boot is van de club en is gaaf. Klussen kan aan je eigen vlet, en aan de giek en de riem.";
	return "";
}

void VletSpel::Binnen::Klus::waarom_niet() {
	if (nu == NIETS_VAST) return tip("Je hebt niets in je hand. De spullen liggen in de verfhoek.");
	if (!mag().empty()) return tip(mag(), 4.0);
	const SpulSoort s = spul_soort(nu);
	if (!raak.plek) {
		if (!gaaf.er) tip(is_hout() ? "Kijk naar de " + naam() + " en ga er vlak bij staan." : "Kijk naar de romp van " + naam() + " en ga er vlak bij staan. Laag plekje? Buk met " + toets_naam(BUKKEN) + ".", 3.5);
		else if (s != SCHUURPAPIER && s != VLAM && s != KLOP && (s == VERF || is_hout() || b.eigen->p.vlet.vuil <= 0.0)) tip("Eerst schuren, anders pakt het niet.");
		return;
	}
	if (s == VLAM || s == KLOP) return;
	const std::string mis = raak.plek->bezwaar(nu);
	if (!mis.empty()) tip(mis);
	else if (nu == AMMONIA && !heb[WATER]) tip("Een scheut ammonia gaat in een emmer water: pak die ook.");
}

bool VletSpel::Binnen::Klus::kan_werken() const { return raak.plek && nu != NIETS_VAST && raak.plek->bezwaar(nu).empty() && !(nu == AMMONIA && !heb[WATER]); }

bool VletSpel::Binnen::Klus::werk(double dt) {
	if (nu == NIETS_VAST || handen.doop_t > 0.0 || (!raak.plek && !gaaf.er)) return false;
	if (nu == BRANDER || nu == HAMER) return doe_deuk(dt);
	if (!raak.plek) return doe_gaaf(dt);
	if (!kan_werken()) return false;
	doe_plek(dt);
	return handen.doop_t <= 0.0 && raak.plek && raak.plek->bezwaar(nu).empty();
}

void VletSpel::Binnen::Klus::doe_plek(double dt) {
	KlusPlek& k = *raak.plek;
	if (nat(nu) && (vol -= dt) <= 0.0) return doop();
	switch (k.werk(nu, raak.u, raak.v, dt)) {
	case KlusPlek::KRASSEN:
		if ((kras_t += dt) < 0.6) return;
		kras_t = 0.0;
		return tip(std::string("Au, krassen in het hout! ") + SPUL[nu].kort + " is te grof: neem 150 of fijner.", 3.0);
	case KlusPlek::STAP_KLAAR: break;
	default: return;
	}
	ting(true);
	switch (k.d.stap) {
	case WASSEN: tip(std::string("Losse verf eraf") + (k.erbij() > 0.25 ? ", en wat goede verf erbij: dat verf je straks mee" : "") + ". Nu het stof en vet eraf met ammonia.", 4.0); break;
	case SPOELEN: tip(k.hout() ? "Mooi glad! Neem het stof af met een natte spons." : "Ontvet. Spoel de ammonia eraf met schoon water.", 3.5); break;
	case DROGEN: tip(std::string("Schoon! Even laten drogen voordat je ") + (k.hout() ? "lakt." : "verft."), 3.5); break;
	case VERVEN: tip("De grondverf zit erop. Nu de kleur eroverheen.", 3.5); break;
	case KLAAR: tip(schade()->open_plekken() > 0 ? "Zo goed als nieuw!" : "Alles gerepareerd. " + wie() + " is weer als nieuw!", 5.0); break;
	default: break;
	}
	bewaar();
}

/// Een deuk eruit halen: heet stoken met de gasbrander en dan met de hamer erop, zolang het staal heet is.
bool VletSpel::Binnen::Klus::doe_deuk(double dt) {
	const bool stoken = nu == BRANDER;
	if (is_hout()) {
		tip("Dit is hout, daar zit geen deuk in.");
		return !stoken;
	}
	const Plaats q = raak.plek ? raak.punt : gaaf.punt;
	BootSchade& s = *schade();
	const Deuk* d = s.deuk_bij(q);
	const double was = d ? s.warm(*d) : 1.0;
	const int versie = s.deuk_versie();
	const BootSchade::Stook u = stoken ? s.stook(staat(), q, dt, std::time(nullptr)) : s.sla(staat(), q, dt);
	d = s.deuk_bij(q);
	if (s.deuk_versie() != versie || (was < 0.3 && d && s.warm(*d) >= 0.3)) {      // een andere vorm, of de verf is verbrand
		b.eigen->schade_veranderd();
		b.eigen->neem_over();
		zoek();
	}
	switch (u) {
	case BootSchade::HEET:
		ting(false);
		tip(std::string("Gloeiend heet! Nu snel de hamer") + (heb[HAMER] ? "." : ": die ligt nog in de verfhoek."), 4.0);
		break;
	case BootSchade::KOUD: tip("Het staal is te koud en geeft niet mee. Eerst heet stoken met de gasbrander."); break;
	case BootSchade::DEUK_ERUIT:
		ting(true);
		tip("Deuk eruit! De verf is verbrand: nu schuren, schoonmaken, gronden en verven.", 5.0);
		break;
	case BootSchade::GEEN_DEUK:
		tip(stoken ? "Hier zit geen deuk. Niet zomaar stoken, dan verbrandt je goede verf." : "Hier zit geen deuk.");
		return !stoken;
	default: break;
	}
	return true;
}

/// Op goede verf: schuren opent daar een nieuwe plek, met de spons was je het vuil eraf, met ander gereedschap wrijf je alleen.
bool VletSpel::Binnen::Klus::doe_gaaf(double dt) {
	const SpulSoort s = spul_soort(nu);
	double& vuil = b.eigen->p.vlet.vuil;
	if ((s == SOP || s == SPONS) && !is_hout() && vuil > 0.0) {
		vuil = maxf(0.0, vuil - dt * SCHOON);
		if (vuil > 0.0) return true;
		ting(true);
		tip(schade()->open_plekken() > 0 ? "Weer schoon! De krassen zitten er nog, die moet je schuren en verven." : "Weer schoon!", 4.0);
		b.eigen->schade_veranderd();
		b.eigen->neem_over();
	} else if (s == SCHUURPAPIER) {
		const std::string mis = schade()->begin_plek(gaaf);
		if (!mis.empty() && (tip_t <= 0.0 || tekst != mis)) tip(mis);
	}
	return true;
}

// ------------------------------------------------------------------ het scherm
void VletSpel::Binnen::Klus::zet_stand() {
	KlusStand& s = beeld.stand;
	s = KlusStand();
	s.nu = nu;
	s.donker = minf(1.0, donker);
	const KlusPlek* k = raak.plek;
	const Deuk* deuk = !is_hout() && schade() && (k || gaaf.er) ? schade()->deuk_bij(k ? raak.punt : gaaf.punt) : nullptr;
	const double warm = deuk ? schade()->warm(*deuk) : 0.0;
	const bool heet = warm >= BootSchade::GENOEG_HEET;
	for (int i = 0; i < SPULLEN; i++) {
		s.heb[i] = heb[i];
		s.nodig[i] = deuk ? i == (heet ? HAMER : BRANDER) : k && k->nodig(i);
	}
	s.tip = tip_t > 0.0 ? tekst : spul != NIETS_VAST ? toets_naam(GEBRUIKEN) + ": " + SPUL[spul].naam + (heb[spul] ? " terugzetten" : " pakken") : "";
	const bool goed = nu != NIETS_VAST && s.nodig[nu];
	if (deuk) {      // die gaat voor de verf
		s.titel = heet ? "Klop de deuk eruit met de hamer, zolang het staal heet is" : "Hier zit een deuk. Stook het staal eerst heet met de gasbrander";
		s.balk = s.boog = warm;
		s.balk_kleur = KlusStand::ORANJE;
		s.vizier = goed ? KlusStand::GROEN : KlusStand::GOUD;
		s.stappen = {{"Heet stoken", heet ? KlusStand::GEDAAN : KlusStand::NU}, {"Uitkloppen", heet ? KlusStand::NU : KlusStand::STRAKS}, {"Daarna schuren en verven", KlusStand::STRAKS}};
	} else if (k) {
		const Stap stap = k->d.stap;
		s.titel = k->opdracht();
		s.balk = s.boog = k->voortgang();
		s.balk_kleur = stap == KLAAR ? KlusStand::GROEN : stap == DROGEN ? KlusStand::BLAUW : KlusStand::GOUD;
		s.vizier = goed || stap == KLAAR ? KlusStand::GROEN : KlusStand::GOUD;
		const int bij = stap == GRONDEN ? VERVEN : stap;
		for (int i = 0; i < KLAAR; i++) {
			const std::string wat = k->naam(i == VERVEN && stap == GRONDEN ? GRONDEN : i);
			if (!wat.empty()) s.stappen.push_back({wat, i < bij ? KlusStand::GEDAAN : i == bij ? KlusStand::NU : KlusStand::STRAKS});
		}
	} else if (spul != NIETS_VAST) s.vizier = KlusStand::GOUD;
	if (!mag().empty()) {
		s.uitleg = mag();
		return;
	}
	const int over = schade()->open_plekken();
	const bool vuil = !is_hout() && b.eigen->p.vlet.vuil > 0.05;
	if (over == 0) s.uitleg = wie() + " is gaaf. Je kunt wel elk stuk opschuren en opnieuw " + (is_hout() ? "lakken" : "verven");
	else s.uitleg = wie() + ": nog " + std::to_string(over) + (over == 1 ? " plek" : " plekken") + " te repareren";
	if (vuil) s.uitleg += ". Hij is ook vuil: was hem met de spons";
}

}  // namespace vletspel
