// Sloepen bij samen zeilen: de eerste speler in de lijst rekent ze uit en stuurt ze rond, de anderen varen met hem mee. Valt hij weg, dan neemt
// de volgende ze over waar ze waren. Zie sloepen.h en net/sloep_staat.h.
#include "samen.h"
#include "sloepen.h"

namespace vletspel {

namespace {
constexpr double STUUR_ELKE = 0.1;           // s
constexpr double ZWIJGT = 1.0, WEG = 15.0;     // s zonder nieuws: dan blijven ze liggen, en dan zijn ze weg
constexpr double BIJ = 0.4;                  // s om een verschil met wie ze uitrekent weg te werken
constexpr double SPRONG = 12.0;              // m: dan ligt hij er meteen
}

bool VletSpel::Binnen::Sloepen::reken_ik() const {
	return !b.samen->aan() || b.samen->klant.spelers.empty() || b.samen->klant.spelers.front().id == b.samen->klant.welkom.id;
}

void VletSpel::Binnen::Sloepen::meld() {
	net::Klant& klant = b.samen->klant;
	const double nu = b.samen->nu();
	if (!b.samen->aan() || b.samen->race() || !klant.klok_klaar() || !b.plas.route || !reken_ik() || (nu < stuur_t && nu > stuur_t - 1.0)) return;
	stuur_t = nu + STUUR_ELKE;
	net::SloepenStaat uit;
	uit.t = klant.klok(nu);
	for (const Sloep& s : lijst) uit.lijst.push_back({s.nr, s.rondje, static_cast<int>(s.fase), s.sluis, s.m, s.lig, getal(s.nu.plek.x), getal(s.nu.plek.y), s.nu.yaw, s.vaart, s.draait, s.praat.nummer(), s.praat.wie()});
	klant.sloepen_uit(uit);
}

/// Wat wie ze uitrekent het laatst stuurde.
void VletSpel::Binnen::Sloepen::neem() {
	net::Klant& klant = b.samen->klant;
	const double t = klant.klok(b.samen->nu());
	if (klant.sloepen_versie == gezien) {
		if (t - bericht.t > WEG) lijst.clear();
		return;
	}
	gezien = klant.sloepen_versie;
	bericht = klant.sloepen;
	std::erase_if(lijst, [&](const Sloep& s) { return std::none_of(bericht.lijst.begin(), bericht.lijst.end(), [&](const net::SloepStaat& q) { return q.nr == s.nr && q.rondje == s.rondje; }); });
	for (const net::SloepStaat& q : bericht.lijst) {
		auto s = std::find_if(lijst.begin(), lijst.end(), [&](const Sloep& a) { return a.nr == q.nr; });
		if (s == lijst.end()) {
			zet(q.rondje, q.m).nr = q.nr;
			s = lijst.end() - 1;
			s->nu.plek = Vector2(q.x, q.z);
			s->nu.yaw = q.yaw;
			s->vorig = s->nu;
		}
		geweest = q.nr;
		s->m = q.m;
		if (s->fase != q.fase) s->wacht_t = s->open_t = s->stil_t = 0.0;
		s->fase = static_cast<Fase>(q.fase);
		s->sluis = q.sluis;
		s->lig = q.lig;
		s->vaart = q.vaart;
		s->draait = q.draait;
		s->duw = Vector2();
		s->praat.zet(q.zin, q.wie);
	}
}

/// Een rekenstap van een sloep die een ander uitrekent: doorvaren zoals hij voer, en ondertussen naar de plek waar hij nu hoort te zijn.
void VletSpel::Binnen::Sloepen::volg(Sloep& s) {
	const double oud = clampf(b.samen->klant.klok(b.samen->nu()) - bericht.t, 0.0, ZWIJGT);
	const auto q = std::find_if(bericht.lijst.begin(), bericht.lijst.end(), [&](const net::SloepStaat& a) { return a.nr == s.nr; });
	if (q == bericht.lijst.end()) return;
	const double yaw = q->yaw + q->draait * oud, half = q->yaw + q->draait * oud * 0.5;
	const Vector2 hoort = Vector2(q->x, q->z) + Vector2(std::cos(half), -std::sin(half)) * (q->vaart * oud);
	const bool vaart = oud < ZWIJGT;
	if (vaart) {
		s.nu.yaw += s.draait * STAP;
		s.nu.plek = s.nu.plek + s.boeg() * (s.vaart * STAP);
	} else s.vaart = s.draait = 0.0;
	const Vector2 mis = hoort - s.nu.plek;
	const double deel = mis.length() > SPRONG ? 1.0 : 1.0 - std::exp(-STAP / BIJ);
	s.nu.plek = s.nu.plek + mis * deel;
	s.nu.yaw = wrapf(s.nu.yaw + wrapf(yaw - s.nu.yaw, -GD_PI, GD_PI) * deel, -GD_PI, GD_PI);
	if (deel == 1.0) s.vorig = s.nu;
	stuurwiel(s);
	deint(s);
}

}  // namespace vletspel
