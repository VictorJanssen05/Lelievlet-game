// Wat er in het actiewiel van de controller staat: per vaartuig een paar bladen met knoppen (scripts/input/wiel_bladen.gd).
// Elk beeld opnieuw, dus de namen kloppen met wat er nu aanstaat. Een plaatje laat zien wat er gebeurt: groot_op = grootzeil omhoog.
#include <cmath>

#include "pad.h"
#include "roepen.h"
#include "toetsen.h"
#include "voorkeuren.h"

namespace vletspel {

namespace {

using Doe = std::function<void(Invoer&, PadUit&)>;

/// Een knop die een ja/nee in de Invoer aanzet.
Doe tik(bool Invoer::*wat) {
	return [wat](Invoer& in, PadUit&) { in.*wat = true; };
}
Doe stap(int Invoer::*wat, int hoeveel) {
	return [wat, hoeveel](Invoer& in, PadUit&) { in.*wat = hoeveel; };
}

WielKnop knop(const std::string& icoon, const std::string& naam, Doe doe, const std::string& stand = "", bool aan = false) { return {icoon, naam, stand, aan, std::move(doe), nullptr, 0.0}; }

/// Een trimknop: vast te houden met de triggers. tempo: hoeveel sneller dan met de toets.
WielKnop trim(const std::string& icoon, const std::string& naam, double Invoer::*wat, double tempo, const std::string& stand, double deel) {
	return {icoon, naam, stand, false, nullptr, [wat, tempo](Invoer& in, double hoeveel) { in.*wat = hoeveel * tempo; }, deel};
}

std::string procent(double deel) { return std::to_string(static_cast<int>(std::lround(deel * 100.0))) + "%"; }
std::string kant(double w, const char* min_naam, const char* plus_naam) {
	return std::fabs(w) < 0.05 ? "midden" : procent(std::fabs(w)) + " " + (w > 0.0 ? plus_naam : min_naam);
}

/// Uit de boot: aan de kant stap je op de wal, daarbuiten spring je in het water.
WielKnop eruit(bool kant) { return knop("uitstappen", "Uitstappen", tik(&Invoer::in_uit), kant ? "op de kant" : "in het water"); }

/// Langszij een ander schip aanleggen; allebei kunnen ze losgooien.
void langszij(const Meters& m, WielBlad& b) {
	if (!m.langszij.empty()) b.knoppen.push_back(knop("los", "Langszij losgooien", stap(&Invoer::sleep, 3), "van " + m.langszij, true));
	else if (!m.kan_langs.empty()) b.knoppen.push_back(knop("vast", "Langszij vastmaken", stap(&Invoer::sleep, 3), "aan " + m.kan_langs));
}

WielBlad zeilen(const Meters& m) {
	WielBlad b{"Zeilen", {}};
	auto& k = b.knoppen;
	if (!m.in_les) {
		if (!m.sleper.empty()) k.push_back(knop("sleep_los", "Lijn losgooien", stap(&Invoer::sleep, 5), "achter de " + m.sleper));
		else if (m.vast == 3 || m.kan_vast == 3) k.push_back(knop(m.vast ? "los" : "vast", m.vast ? "Anker ophalen" : "Anker laten zakken", tik(&Invoer::vastmaken), m.vast ? "ligt voor anker" : ""));
		else if (m.vast == 2 || (m.vast == 0 && m.kan_vast == 2)) k.push_back(knop(m.vast ? "los" : "vast", m.vast ? "Los van de paal" : "Lijn om de paal", tik(&Invoer::vastmaken), m.vast ? "neus aan de paal" : "neus bij de paal"));
		else k.push_back(knop(m.vast ? "los" : "vast", m.vast ? "Losgooien" : "Vastmaken", tik(&Invoer::vastmaken), m.vast ? "ligt vast" : "vaart los"));
	}
	if (!m.in_les) k.push_back(eruit(m.kan_uit));
	if (!m.in_les) langszij(m, b);
	if (!m.in_les && !(m.sleper.size() > 0 && !m.hulp_er)) k.push_back(m.kan_haken ? knop("sleep_vast", "Laat je slepen", tik(&Invoer::slepen), "achter de " + m.haak_wie) : knop(m.hulp_er ? "sleep_los" : "sleep_vast", m.hulp_er ? "Sleepboot wegsturen" : "Sleepboot roepen", tik(&Invoer::slepen), m.hulp_er ? "" : "hij sleept je", m.hulp_er));
	if (!m.in_les && !m.sleep_wie.empty()) k.push_back(knop("sleep_los", "Sleep losgooien", stap(&Invoer::sleep, 2), m.sleep_wie, true));
	if (!m.in_les && !m.mee_wie.empty()) k.push_back(knop("sleep_vast", m.sleep_wie.empty() ? "Lijn vastmaken" : "Nog een boot erbij", stap(&Invoer::sleep, 1), m.mee_wie));
	if (!m.ponton.empty()) k.push_back(knop("oefenen", m.oefent ? "Andere oefening" : "Oefenen", tik(&Invoer::oefenen), "bij het ponton", m.oefent));
	k.push_back(knop(m.grootzeil_op ? "groot_neer" : "groot_op", m.grootzeil_op ? "Grootzeil strijken" : "Grootzeil hijsen", tik(&Invoer::hijs_groot), m.grootzeil_op ? "staat" : "gestreken", m.grootzeil_op));
	k.push_back(knop(m.fok_op ? "fok_neer" : "fok_op", m.fok_op ? "Fok strijken" : "Fok hijsen", tik(&Invoer::hijs_fok), m.fok_op ? "staat" : "gestreken", m.fok_op));
	k.push_back(knop("fok_over", "Fok over", tik(&Invoer::fok_over)));
	const std::string rif = m.rif == 0 ? "geen rif" : "rif " + std::to_string(m.rif);
	if (m.rif < m.rif_max) k.push_back(knop("reven", m.rif > 0 ? "Rif erbij" : "Reven", stap(&Invoer::rif_stap, 1), rif, m.rif > 0));
	if (m.rif > 0) k.push_back(knop("rif_eruit", "Rif eruit", stap(&Invoer::rif_stap, -1), rif));
	if (m.heeft_stormfok) k.push_back(knop("stormfok", m.stormfok ? "Gewone fok" : "Stormfok", tik(&Invoer::stormfok), m.stormfok ? "stormfok staat" : "gewone fok staat", m.stormfok));
	const bool neer = m.zwaard > 0.5;
	k.push_back(knop(neer ? "zwaard_op" : "zwaard_neer", neer ? "Zwaard op" : "Zwaard neer", tik(&Invoer::zwaard), neer ? "omlaag" : "omhoog", neer));
	if (!m.in_les) k.push_back(knop(m.wrikt ? "wrikken_stop" : "wrikken", m.wrikt ? "Stoppen met wrikken" : m.roeit ? "Meewrikken" : "Wrikken", tik(&Invoer::wrikken), m.roeit ? m.wrikt ? "jij stuurt dan weer" : "gaat iets harder" : m.wrikt ? "zeilen hijsen" : "zeilen neer en los", m.wrikt));
	if (!m.in_les && m.scouts_min > 2) k.push_back(knop(m.roeit ? "roeien_stop" : "roeien", m.roeit ? "Stoppen met roeien" : "Roeien", tik(&Invoer::roeien), m.roeit ? m.wrikt ? "verder met wrikken" : "zeilen hijsen" : "twee aan de riemen", m.roeit));      // niet in de schouw
	if (m.heeft_stootwillen) k.push_back(knop("stootwil", m.stootwillen ? "Stootwillen binnen" : "Stootwillen buiten", tik(&Invoer::stootwillen), m.stootwillen ? "hangen buiten" : "", m.stootwillen));
	k.push_back(knop("hozen", "Water hozen", tik(&Invoer::hozen), m.hoost ? "aan" : "uit", m.hoost));
	return b;
}

WielBlad trimmen(const Meters& m) {
	const std::string zit = m.vanzelf_uitzitten ? "vanzelf" : kant(m.uitzitten, "bakboord", "stuurboord");
	WielBlad b{"Trim en bemanning", {
		trim("piekeval", "Piekeval", &Invoer::piekeval, 1.25, procent(m.piekeval), m.piekeval),
		trim("onderlijk", "Onderlijk", &Invoer::onderlijk, 1.25, procent(m.onderlijk), m.onderlijk),
		trim("leioog", "Leioog fok", &Invoer::leioog, 1.25, procent(m.leioog), m.leioog),
		trim("plaats", "Plaats in de boot", &Invoer::bemanning_voor, 1.25, kant(m.plaats, "achterin", "voorin"), m.plaats * 0.5 + 0.5),
		trim("uitzitten", "Uitzitten", &Invoer::uitzitten, 0.83, zit, m.uitzitten * 0.5 + 0.5),
		knop("uitzitten_auto", "Vanzelf uitzitten", tik(&Invoer::vanzelf_uitzitten), m.vanzelf_uitzitten ? "aan" : "uit", m.vanzelf_uitzitten),
	}};
	if (!m.in_les) b.knoppen.push_back(knop("scouts", "Scouts aan boord", tik(&Invoer::scouts), std::to_string(m.scouts)));
	return b;
}

WielBlad uitleg(const Meters& m) {
	WielBlad b{"Uitleg en meten", {}};
	for (const auto& [icoon, toon] : {std::pair{"pijlen", TOON_PIJLEN}, {"druk", TOON_DRUK}, {"stroom", TOON_STROOM}, {"punten", TOON_PUNTEN}, {"meten", TOON_METEN}, {"grafiek", TOON_GRAFIEKEN}}) {
		const bool aan = (m.toon & toon) != 0;
		b.knoppen.push_back(knop(icoon, toon_naam(toon), [toon](Invoer& in, PadUit&) { in.toon = toon; }, aan ? "aan" : "uit", aan));
	}
	return b;
}

/// Een boot erbij, of jouw sleep aan een ander schip. Losgooien staat er apart bij: de laatste boot, of de hele sleep.
void slepen(const Meters& m, WielBlad& b) {
	const bool sleept = !m.sleep_wie.empty(), meer = m.sleep_wie.find(" en ") != std::string::npos;
	auto& k = b.knoppen;
	if (!m.geef_wie.empty()) k.push_back(knop("sleep_vast", "Sleep overgeven", stap(&Invoer::sleep, 1), "achter " + m.geef_wie));
	else if (!m.hang_wie.empty()) k.push_back(knop("sleep_vast", "Laat je slepen", stap(&Invoer::sleep, 1), "achter de " + m.hang_wie));
	else if (!m.haak_wie.empty() || !sleept) k.push_back(knop("sleep_vast", sleept ? "Nog een boot erbij" : "Boot slepen", stap(&Invoer::sleep, 1), m.haak_wie.empty() ? "vaar voor of achter een boot" : m.haak_wie));
	if (!m.gesleept.empty()) k.push_back(knop("sleep_los", "Lijn losgooien", stap(&Invoer::sleep, 5), "van de " + m.gesleept, true));
	if (sleept && meer) k.push_back(knop("sleep_los", "Laatste boot los", stap(&Invoer::sleep, 2), "de rest blijft hangen"));
	if (sleept) k.push_back(knop("sleep_los", meer ? "Hele sleep losgooien" : "Sleep losgooien", stap(&Invoer::sleep, 4), m.sleep_wie, true));
}

/// Wie er meevaart: elke druk een scout erbij, en na vol weer alleen jij.
void mensen(const Meters& m, WielBlad& b) {
	if (m.aan_boord_max > 1) b.knoppen.push_back(knop("scouts", "Mensen aan boord", tik(&Invoer::scouts), m.aan_boord == 1 ? "alleen jij" : std::to_string(m.aan_boord) + " van de " + std::to_string(m.aan_boord_max), m.aan_boord > 1));
}

WielBlad rib(const Meters& m) {
	WielBlad b{"RIB", {}};
	const auto stand = [&](const char* icoon, const char* naam, double w) {
		b.knoppen.push_back(knop(icoon, naam, [w](Invoer& in, PadUit&) { in.motortrim_naar = w; }, procent(w), std::fabs(m.motortrim - w) < 0.02));
	};
	stand("trim_in", "Motor intrimmen", 0.0);
	stand("trim_half", "Motor half", 0.4);
	stand("trim_uit", "Motor uittrimmen", 1.0);
	slepen(m, b);
	mensen(m, b);
	b.knoppen.push_back(eruit(m.kan_uit));
	b.knoppen.push_back(knop("rib_weg", "RIB opruimen", tik(&Invoer::roep_motorboot), "terug in de vlet"));
	return b;
}

WielBlad motorboot(const Meters& m) {
	const bool avontuur = m.motor_soort == "avontuur";
	WielBlad b{m.motorboot, {knop("neutraal", "Gas in het midden", [](Invoer& in, PadUit&) { in.motortrim = -1.0; })}};
	if (m.kan_zeilen) b.knoppen.push_back(knop(m.zeilt ? "groot_neer" : "groot_op", m.zeilt ? "Zeilen strijken" : "Zeilen hijsen", tik(&Invoer::hijs_groot), m.zeilt ? "staan" : "opgedoekt", m.zeilt));
	if (m.kan_roeien) b.knoppen.push_back(knop(m.roeit ? "roeien_stop" : "roeien", m.roeit ? "Stoppen met roeien" : "Roeien", tik(&Invoer::roeien), m.roeit ? "motor in het water" : "motor omhoog", m.roeit));
	langszij(m, b);
	slepen(m, b);
	mensen(m, b);
	if (avontuur) {
		b.knoppen.push_back(knop(m.landvasten.empty() && !m.motor_vast ? "vast" : "los", m.landvasten.empty() && !m.motor_vast ? "Vastmaken" : "Alles losgooien", tik(&Invoer::vastmaken)));
		b.knoppen.push_back(knop("stuurhut", m.stuurhut_laag ? "Stuurhut omhoog" : "Stuurhut omlaag", tik(&Invoer::stuurhut)));
		const bool ligt = m.anker == 1 || m.anker == 2;      // boten::Anker::Fase
		const std::string uit = m.anker == 0 ? "" : std::to_string(static_cast<int>(std::lround(m.ketting))) + " m ketting uit";
		b.knoppen.push_back(knop(ligt ? "anker_op" : "anker", ligt ? "Anker ophalen" : "Anker laten zakken", stap(&Invoer::anker, 1), uit, ligt));
		if (m.anker != 0) b.knoppen.push_back(knop("ketting", "Meer ketting", stap(&Invoer::anker, 2), m.ketting_op ? "alles is uit" : uit));
	}
	if (avontuur || m.motor_soort == "thor") b.knoppen.push_back(knop("hoorn", "Scheepshoorn", nullptr));      // die houdt Pad nog even vast
	b.knoppen.push_back(m.op_schip ? knop("stuurwiel_los", "Stuurwiel loslaten", tik(&Invoer::in_uit)) : eruit(m.kan_uit));
	return b;
}

/// De vier lijnen van de Avontuur los van elkaar.
WielBlad landvasten(const Meters& m) {
	WielBlad b{"Landvasten", {}};
	const char* const NAAM[] = {"Koplijn", "Voorspring", "Achterspring", "Achterlandvast"};
	for (int i = 0; i < 4; i++) {
		const bool vast = m.landvast_vast[i];
		b.knoppen.push_back(knop(vast ? "los" : "vast", std::string(NAAM[i]) + (vast ? " losgooien" : " vastmaken"), [i](Invoer& in, PadUit&) { in.landvast = i + 1; }, "", vast));
	}
	if (!m.landvasten.empty()) {
		b.knoppen.push_back(knop("vast", "Lijnen strakker", [](Invoer& in, PadUit&) { in.strak = 1.0; }, "een halve meter"));
		b.knoppen.push_back(knop("los", "Lijnen losser", [](Invoer& in, PadUit&) { in.strak = -1.0; }, "een meter"));
	}
	return b;
}

/// Te voet: wat er hier te doen is. Is er niets, dan blijft dit blad weg.
WielBlad lopen(const Meters& m) {
	WielBlad b{"Aan wal", {}};
	auto& k = b.knoppen;
	const auto erin = [&](const std::string& naam, const std::string& wat) { k.push_back(knop("instappen", naam, tik(&Invoer::in_uit), wat)); };
	if (m.mee_motor >= 0) {
		if (m.op_dek) k.push_back(knop("uitstappen", "Opstaan", tik(&Invoer::in_uit)));
		else if (m.stuur_vrij) k.push_back(knop("stuurwiel", "Stuur pakken", tik(&Invoer::in_uit)));
		else k.push_back(eruit(false));
		return b;
	}
	if (m.bij_wiel) k.push_back(knop("stuurwiel", "Stuur pakken", tik(&Invoer::in_uit)));
	else if (!m.kan_motorboot.empty()) erin("Instappen", m.mee_met.empty() ? "in de " + m.kan_motorboot : "meevaren met " + m.mee_met);
	else if (m.kan_in) erin("Instappen", "in je boot");
	else if (m.kan_zitten) erin("Gaan zitten", "op de bank");
	if (!m.tros.empty()) {
		k.push_back(knop("vast", "Tros", tik(&Invoer::vastmaken), m.tros));
		if (!m.tros_anders.empty()) k.push_back(knop("gebruiken", "Andere lijn", tik(&Invoer::gebruiken), m.tros_anders));
	} else if (!m.bolder.empty()) k.push_back(knop("vast", "Landvast", tik(&Invoer::vastmaken), m.bolder));
	else if (m.kan_in && (m.vast != 0 || m.kan_vast != 0)) k.push_back(knop(m.vast ? "los" : "vast", m.vast ? "Losgooien" : "Vastmaken", tik(&Invoer::vastmaken), m.vast ? "ligt vast" : "ligt los"));
	if (!m.lier.empty()) k.push_back(knop("anker", m.lier, tik(&Invoer::gebruiken)));
	for (const KnopTip& t : m.knoppen) if (t.actie == GEBRUIKEN) k.push_back(knop("gebruiken", t.wat, tik(&Invoer::gebruiken)));
	return b;
}

/// Overal hetzelfde: camera, wind, en terug naar het begin.
WielBlad varen(const Meters& m, const std::string& camera) {
	WielBlad b{m.in_les ? "Camera" : "Camera en wind", {knop("camera", "Andere camera", [](Invoer&, PadUit& uit) { uit.camera = true; }, camera)}};
	if (!m.in_les) {      // in een les of parkoers ligt de wind vast
		const std::string wind = "windkracht " + std::to_string(static_cast<int>(std::lround(m.windkracht)));
		b.knoppen.push_back(knop("wind_meer", "Meer wind", stap(&Invoer::windkracht, 1), wind));
		b.knoppen.push_back(knop("wind_draai", "Wind draaien", stap(&Invoer::wind_draai, 1), "uit het " + windstreek(m.wind_uit)));
		b.knoppen.push_back(knop("wind_minder", "Minder wind", stap(&Invoer::windkracht, -1), wind));
		if (m.motorboot.empty()) b.knoppen.push_back(knop("rib", "Naar de RIB", tik(&Invoer::roep_motorboot)));
		else if (m.motor_soort != "rib") b.knoppen.push_back(knop("vlet", "Terug in de vlet", tik(&Invoer::roep_motorboot)));
		static const char* const STAND[] = {"uit", "klein", "groot"};
		b.knoppen.push_back(knop("kaartje", "Kaartje", tik(&Invoer::kaart), STAND[static_cast<int>(wil(KAARTJE)) % 3]));
	}
	if (!m.in_race) b.knoppen.push_back(knop("opnieuw", "Opnieuw", tik(&Invoer::opnieuw), m.oefent ? "deze oefening" : m.motorboot.empty() ? "terug naar het begin" : "terug naar zijn plek"));
	return b;
}

WielBlad roepen() {
	WielBlad b{"Roepen", {}};
	for (int i = 0; i < ROEP_ZINNEN; i++) b.knoppen.push_back(knop(ROEPEN_LIJST[i].icoon, ROEPEN_LIJST[i].zin, stap(&Invoer::roep, i + 1)));
	return b;
}

}  // namespace

std::vector<WielBlad> wiel_bladen(const Meters& m, const std::string& camera) {
	std::vector<WielBlad> b;
	if (m.motor_soort == "rib") b = {rib(m), varen(m, camera)};
	else if (m.motor_soort == "avontuur") b = {motorboot(m), landvasten(m), varen(m, camera)};
	else if (!m.motorboot.empty()) b = {motorboot(m), varen(m, camera)};
	else if (m.te_voet) {
		if (const WielBlad wal = lopen(m); !wal.knoppen.empty()) b.push_back(wal);
		b.push_back(varen(m, camera));
	} else b = {zeilen(m), trimmen(m), varen(m, camera), uitleg(m)};
	if (m.samen) b.push_back(roepen());
	if (m.sluis_knop && !m.in_les) b[0].knoppen.insert(b[0].knoppen.begin(), knop("sluis", "Sluis", tik(&Invoer::sluis), "laten werken"));      // alleen bij de sluis, en dan bovenaan
	return b;
}

}  // namespace vletspel
