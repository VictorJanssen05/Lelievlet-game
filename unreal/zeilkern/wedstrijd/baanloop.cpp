// Een rit over een parkoers volgen.
#include "baanloop.h"

namespace wedstrijd {

static constexpr double SPRONG = 30.0;       // m in één stap: de boot is verplaatst, telt niet
static constexpr double WEER_RAAK = 8.0;     // m, zo ver weg voordat dezelfde boei weer telt

BaanLoop::BaanLoop(const Baan& b, Melding m) : baan(b), meld(std::move(m)) {
	for (size_t i = 0; i < baan.poorten.size(); i++) {
		const Poort& p = baan.poorten[i];
		if (p.soort == Poort::AANLEG || p.soort == Poort::DRENKELING) keuringen.emplace(i, AanlegKeuring(p));
		else if (p.soort == Poort::BOEI) boei_erbij(p.midden);
		else {
			boei_erbij(p.links);
			boei_erbij(p.rechts);
		}
	}
	if (baan.poorten.empty() || baan.poorten[0].soort != Poort::START) stand = BEZIG;
}

/// Een boei die je vaker rondt, ligt er maar één keer.
void BaanLoop::boei_erbij(const Vector2& p) {
	for (const Boei& b : boeien)
		if (b.p.distance_to(p) < 0.5) return;
	boeien.push_back({p, true});
}

double BaanLoop::gevaren() const { return stand == WACHT ? 0.0 : (af() ? eind_t : nu) - begin_t; }

const AanlegKeuring* BaanLoop::keuring() const {
	const auto k = keuringen.find(volgende);
	return stand == BEZIG && k != keuringen.end() ? &k->second : nullptr;
}

void BaanLoop::volg(const Vector2& plek, const Vector2& boeg, double t) {
	nu = t;
	if (!begonnen) {
		begonnen = true;
		vorige = plek;
		vorige_t = t;
		if (stand == BEZIG) begin_t = t;
		return;
	}
	const Vector2 van = vorige;
	const double van_t = vorige_t;
	vorige = plek;
	vorige_t = t;
	if (van.distance_to(plek) > SPRONG) {
		in_ring = false;
		return;
	}
	if (af()) return;
	double deel = 0.0;
	if (stand == WACHT) {
		const int k = kruist(baan.poorten[0], van, plek, deel);
		if (k == 1) {
			stand = BEZIG;
			begin_t = lerpf(van_t, t, deel);
			volgende = 1;
			meld("goed", "Start! Vaar naar " + naam(1) + ".");
		} else if (k < 0) {
			meld("let_op", "Andersom! Vaar van de andere kant over de startlijn.");
		}
		return;
	}
	raak(plek, boeg);
	if (gevaren() > baan.limiet) {
		stand = GESTOPT;
		eind_t = t;
		meld("einde", "De tijd is op.");
		return;
	}
	if (volgende >= baan.poorten.size()) return;
	const Poort& p = baan.poorten[volgende];
	const auto k = keuringen.find(volgende);
	if (k != keuringen.end()) {
		k->second.volg(plek, boeg, t, meld);
		if (k->second.klaar()) gehaald(k->second.klaar_t);
	} else if (p.soort == Poort::BOEI) {
		rond(p, plek);
	} else {
		const int goed = kruist(p, van, plek, deel);
		if (goed == ERNAAST) {
			if (!gemist) meld("let_op", "Net ernaast! Vaar terug en ga tussen de boeien door.");
			gemist = true;
		} else if (goed > 0) {
			gehaald(lerpf(van_t, t, deel));
		} else if (goed < 0 && !gezegd) {
			gezegd = true;
			meld("let_op", "Verkeerd om door " + p.naam + ". Rood hoort links van je.");
		}
	}
}

int BaanLoop::kruist(const Poort& p, const Vector2& a, const Vector2& b, double& deel) const {
	const double s0 = (a - p.midden).dot(p.richting), s1 = (b - p.midden).dot(p.richting);
	if (!((s0 < 0.0 && s1 >= 0.0) || (s0 > 0.0 && s1 <= 0.0))) return 0;
	deel = s0 / (s0 - s1);
	const Vector2 x = a + (b - a) * deel;
	if (absf((x - p.midden).dot(rechts_van(p.richting))) > p.breed * 0.5) return s0 < 0.0 && absf((x - p.midden).dot(rechts_van(p.richting))) < p.breed * 0.5 + 25.0 ? ERNAAST : 0;
	return s0 < 0.0 ? 1 : -1;
}

/// Telt hoe ver je om de boei heen draait zolang je dichtbij bent.
void BaanLoop::rond(const Poort& p, const Vector2& plek) {
	const double ver = plek.distance_to(p.midden);
	if (ver > p.straal * 1.15) in_ring = false;
	if (ver > p.straal * 1.15 || (ver > p.straal && !in_ring)) return;
	const double hoek = std::atan2(-(plek.y - p.midden.y), getal(plek.x - p.midden.x));      // tegen de klok in = boei links van je
	if (!in_ring) {
		in_ring = true;
		gedraaid = 0.0;
		vorige_hoek = hoek;
		return;
	}
	gedraaid += wrapf(hoek - vorige_hoek, -GD_PI, GD_PI);
	vorige_hoek = hoek;
	const double nodig = deg_to_rad(p.draai), goed = gedraaid * (p.bakboord ? 1.0 : -1.0);
	if (goed >= nodig) {
		gehaald(nu);
	} else if (goed <= -nodig) {
		gedraaid = 0.0;
		meld("let_op", std::string("Andersom! Houd de boei ") + (p.bakboord ? "links" : "rechts") + " van je.");
	}
}

void BaanLoop::raak(const Vector2& plek, const Vector2& boeg) {
	for (Boei& b : boeien) {
		const double d = afstand_lijnstuk(b.p, plek - boeg * 2.4, plek + boeg * 2.4);
		if (b.telt && d < BOEI_STRAAL + 0.95) {
			b.telt = false;
			boeien_geraakt++;
			straf += baan.boei_straf;
			meld("hard", "Boei geraakt! " + std::to_string(static_cast<int>(baan.boei_straf)) + " seconden erbij.");
		} else if (!b.telt && d > WEER_RAAK) {
			b.telt = true;
		}
	}
}

void BaanLoop::klap(double hard, const std::string& waartegen, const Vector2& punt) {
	if (stand != BEZIG) return;
	const auto k = keuringen.find(volgende);
	if (k != keuringen.end() && k->second.is_van_mij(waartegen, punt)) return k->second.klap(hard, meld);
	if (hard < AanlegKeuring::GEEL) return;
	harde_klappen++;
	meld("hard", waartegen == "steiger" ? "Harde klap tegen de steiger!" : "Harde klap tegen de wal!");
}

void BaanLoop::gehaald(double t) {
	const Poort& p = baan.poorten[volgende];
	tussentijden.push_back(t - begin_t);
	gezegd = gemist = in_ring = false;
	volgende++;
	if (volgende >= baan.poorten.size()) {
		stand = BINNEN;
		eind_t = t;
		meld("einde", "Finish!");
		return;
	}
	static const char* const wat[] = {"Start!", "Goed door het poortje!", "Boei gerond!", "", "Aangelegd!", "Drenkeling aan boord!"};
	meld("goed", std::string(wat[p.soort]) + " Nu naar " + naam(volgende) + ".");
}

int BaanLoop::sterren() const {
	if (stand != BINNEN) return 0;
	const double n = netto();
	int s = n <= baan.drie ? 3 : n <= baan.twee ? 2 : n <= baan.een ? 1 : 0;
	for (const auto& k : keuringen) s = static_cast<int>(mini(s, k.second.sterren()));
	return harde_klappen > 0 ? static_cast<int>(mini(s, 1)) : s;
}

std::string BaanLoop::tip() const {
	if (stand != BINNEN) return "Probeer het nog een keer. Vaar rustig van punt naar punt.";
	if (harde_klappen > 0) return "Je botste hard. Laat op tijd de zeilen los als je ergens op af vaart.";
	for (const auto& k : keuringen)
		if (!k.second.tip().empty()) return k.second.tip();
	if (boeien_geraakt > 0) return "Je raakte een boei. Houd een bootlengte ruimte.";
	if (netto() > baan.drie) return "Voor 3 sterren moet je " + tijd_tekst(baan.drie) + " varen.";
	return "Perfect gevaren!";
}

}  // namespace wedstrijd
