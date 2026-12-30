// Samen zeilen: duwen tegen een boot die een ander uitrekent, met iemand aan het roer of zonder. Zijn spel ziet jou alleen als iets dat even hard
// gaat als hij, en merkt van je schroef dus niets. Daarom meet jouw botsing hoe hard je duwt, en gaat die kracht mee naar wie hem uitrekent.
#include "helling.h"
#include "langszij.h"
#include "samen.h"
#include "slepen.h"

namespace vletspel {

namespace {
constexpr double HOOGSTENS = 8.0e3;      // N: wat een klap daarboven geeft telt niet, die rekent de ander zelf al uit de vaart
constexpr double KLEINST = 20.0;         // N: minder merkt niemand
constexpr double LOSRUKT = 60.0;         // N: zoveel duw maakt een boot los die nergens aan vastligt
constexpr double GEMIDDELD = 0.07;       // deel per rekenstap, een kwart seconde: zo vaak gaat het de deur uit
}

/// Na het botsen: wat jouw boten deze rekenstap tegen de boot van een ander gaven.
void VletSpel::Binnen::Botser::meet_duw(int id, const boten::Lichaam& q) {
	const Vector2 langs(std::cos(q.koers), std::sin(q.koers)), dwars(-langs.y, langs.x);
	Vector2 f = (langs * (q.d_vaart.dot(langs) * q.massa.langs) + dwars * (q.d_vaart.dot(dwars) * q.massa.dwars)) * (1.0 / STAP);
	double n = q.d_draait * q.massa.draai / STAP;
	if (const double hard = f.length(); hard > HOOGSTENS) f = f * (HOOGSTENS / hard), n *= HOOGSTENS / hard;
	Duw& d = duwen[id];
	d.f += f * GEMIDDELD;
	d.n += n * GEMIDDELD;
}

void VletSpel::Binnen::Botser::zeg_duw(std::vector<net::Staat::Duw>& uit) const {
	for (const auto& [id, d] : duwen) {
		if (d.f.length() < KLEINST || b.samen->reken_ik(id)) continue;
		if (id >= Slepen::SPELER && b.aan_stuur < 0) continue;      // zeilboot tegen zeilboot: even zwaar, dus elk rekent zijn eigen helft
		if (const int slot = b.samen->slot_van(id); slot >= 0) uit.push_back({slot, d.f.x, d.f.y, d.n});
	}
}

/// Voor het varen: wat de anderen tegen de boten duwen die ik uitreken. Wie er langszij aan vastligt zegt dat in Langszij::neem_duw.
void VletSpel::Binnen::Botser::neem_duw() {
	for (auto i = duwen.begin(); i != duwen.end();) {
		i->second.f = i->second.f * (1.0 - GEMIDDELD);
		i->second.n *= 1.0 - GEMIDDELD;
		if (i->second.f.length() < 1.0) i = duwen.erase(i);
		else ++i;
	}
	if (!b.samen->doet_mee() || b.bezig()) return;
	for (const Samen::Ander& a : b.samen->anderen) {
		if (!a.er) continue;
		for (const net::Staat::Duw& d : a.nu.duw) {
			const int id = b.samen->id_van(d.nr);
			if (id < 0 || !b.samen->reken_ik(id) || (id == Slepen::EIGEN && (b.helling->droog() || b.vast != 0))) continue;
			bool naast = false;      // dan neemt Langszij::neem_duw alles voor dit schip
			for (const auto& [wie, p] : b.langszij->paren) naast = naast || (p.id == id && !b.samen->reken_ik(wie));
			if (naast) continue;
			const Vector2 f(d.x, d.z);
			if (id >= Slepen::MOTOR && id < Slepen::VRIJ) {
				Motorplek& m = b.motorboten[static_cast<size_t>(id - Slepen::MOTOR)];
				m.geduwd = 0.0;
				if (m.boot->vast && f.length() > LOSRUKT && !b.aan_lijnen(m)) b.slepen->maak_los(id);
				if (m.boot->vast) continue;      // zijn landvasten houden hem
			}
			b.langszij->trek_aan(id, Vector2(), f);
			b.langszij->draai_aan(id, d.draai);
		}
	}
}

}  // namespace vletspel
