// De lijnen in de sluis: zelf vieren en doorhalen, of het aan de bemanning overlaten; en de seinen terwijl de deuren opengaan.
#include <array>
#include <cmath>
#include <cstdio>

#include "../route/sluizen.h"
#include "lees_los.h"
#include "meterbeeld.h"
#include "vlet_spel.h"

using namespace vletspel;

int test_sluislijnen(const std::string& spel) {
	int mis = 0;
	const auto meld = [&](bool goed, const std::string& wat, double a, double b) {
		if (!goed) mis++;
		std::printf("%s sluislijnen, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
	};
	route::Sluizen kaart;
	kaart.lees(zeil::Variant::lees_json(lees_los(spel, "route.json"))["sluizen"]);
	const Invoer niets;
	Invoer strijk, knop, vast;
	strijk.hijs_groot = strijk.hijs_fok = true;
	knop.sluis = vast.vastmaken = true;
	for (const bool zelf : {true, false})
		for (int nr = 0; nr < 2; nr++) {
			VletSpel s;
			s.laad([&](const char* n) { return lees_los(spel, n); });
			s.zet_windkracht(3.0);
			const route::Sluis& sl = kaart.lijst[nr];
			const std::string naam = sl.naam + (zelf ? ", zelf" : ", niets doen");
			const zeil::Vector2 dicht = nr == 0 ? sl.r * -1.0 : sl.r, p = (sl.a + sl.b) * 0.5 - dicht * 6.0 + sl.q * (sl.half - 1.15);
			s.zet_start(p.x, p.y, std::atan2(dicht.x, -zeil::getal(dicht.y)) * 180.0 / 3.14159265);
			s.verder(1.0 / 60.0, strijk);
			for (int i = 0; i < 60 * 20 && s.meters().kan_vast != 1; i++) s.verder(1.0 / 60.0, niets);
			s.verder(1.0 / 60.0, vast);
			for (int i = 0; i < 60 * 12; i++) s.verder(1.0 / 60.0, niets);
			for (int keer = 0; keer < 2; keer++) {
				int vraag = 0, goed = 0, hulp = 0, samen = 0, fout = 0;
				double slag[2][2] = {{9.0, -9.0}, {9.0, -9.0}}, schok = 0.0, los = 0.0;      // hoe ver hun linkerhand heen en weer gaat, de grootste stap, en hoe ver de lijn van hun handen af is
				std::array<double, 3> was[2]{};
				double helling = 0.0, weg = 0.0, ver = 0.0, recht = 0.0;
				const Punt van = s.boot().plek;
				s.verder(1.0 / 60.0, knop);
				const double schoot = s.meters().grootschoot;
				int kant = 0, denkt = 0;      // wat er gevraagd wordt: na 4 s lezen houdt een kind de toets vast tot het water stilstaat
				for (int i = 0; i < 60 * 44; i++) {
					const Meters& m = s.meters();
					if (m.lijn_toets != 0 && ++denkt > 60 * 4) kant = m.lijn_toets;
					if (m.lijnen.empty()) kant = 0;
					Invoer in;
					if (zelf) in.grootschoot = kant;
					s.verder(1.0 / 60.0, in);
					vraag += s.meters().lijn_toets != 0;
					goed += s.meters().lijnen.find("Goed zo") == 0;
					hulp += s.meters().lijnen.find("Je bemanning") == 0;
					if (s.meters().vast != 1) fout++;
					helling = std::fmax(helling, std::fabs(s.meters().helling));
					weg = std::fmax(weg, std::hypot(s.boot().plek.x - van.x, s.boot().plek.z - van.z));
					const zeil::Vector2 q(s.boot().plek.x, s.boot().plek.z);
					ver = std::fmax(ver, sl.half - std::fabs(zeil::getal((q - sl.a).dot(sl.q))));
					if (s.meters().lijnen.find("slap") != std::string::npos) {      // dan zie je hem ook doorhangen: de bocht is langer dan de rechte lijn
						const size_t eerste = s.lijnen().size() - 10 - 14;      // zes stukjes en een naar de bolder, twee keer; daarna de sleeplijn
						zeil::Vector3 som;
						double lang = 0.0;
						for (size_t k = eerste; k < eerste + 6; k++) {
							const Punt& y = s.lijnen()[k].y;
							som = som + zeil::Vector3(y.x, y.y, y.z);
							lang += zeil::Vector3(y.x, y.y, y.z).length();
						}
						recht = std::fmax(recht, lang - som.length());
					}
					for (int w = 0; w < 2 && i > 60 * 2; w++) {
						const Lijf& l = *s.opvarenden()[static_cast<size_t>(w + 1)].lijf;
						const auto p = l.palm_in(l.stand_nu(), 0), q = l.palm_in(l.stand_nu(), 1);
						if (i > 60 * 2 + 1) schok = std::fmax(schok, std::hypot(p[0] - was[w][0], p[1] - was[w][1], p[2] - was[w][2]));
						was[w] = p;
						slag[w][0] = std::fmin(slag[w][0], p[0]);
						slag[w][1] = std::fmax(slag[w][1], p[0]);
						const Houding& tussen = s.lijnen()[s.lijnen().size() - 24 - 6 + static_cast<size_t>(w) * 3 + 1];      // het stuk van hand tot hand
						los = std::fmax(los, std::hypot(tussen.plek.x - (p[0] + q[0]) * 0.5, tussen.plek.y - (p[1] + q[1]) * 0.5, tussen.plek.z - (p[2] + q[2]) * 0.5));
					}
					const std::vector<SluisKant>& d = s.sluisdeuren();
					samen += d[nr * 2].klaar || d[nr * 2 + 1].klaar;
				}
				{      // de lijn gaat over de deksteen, niet erdoorheen
					const zeil::Vector2 b(s.boot().plek.x, s.boot().plek.z);
					const zeil::Vector3 bol = kaart.bolder(b), over = kaart.over_rand(bol);
					const double binnen = sl.half - std::fabs(zeil::getal((zeil::Vector2(over.x, over.z) - sl.a).dot(sl.q))), scheef = std::fabs(zeil::getal((zeil::Vector2(over.x - bol.x, over.z - bol.z)).dot(sl.r)));
					meld(binnen > 0.03 && binnen < 0.06 && scheef < 0.01 && over.y > route::Sluizen::KADE[nr] + 0.034 + 0.008, naam + ", de landvast gaat over de deksteen (m ervoor, m hoog)", binnen, over.y - route::Sluizen::KADE[nr]);
				}
				const std::string wat = naam + (s.boot().plek.y > van.y ? " omhoog" : " omlaag");
				meld(fout == 0, wat + ", blijft vast", fout, 0.0);
				meld(vraag > 60 * 4 && (zelf ? goed > 60 * 10 && hulp == 0 : hulp > 60 * 10 && goed == 0), wat + ", wie het doet (s vragen, s zelf of bemanning)", vraag / 60.0, (goed + hulp) / 60.0);
				meld(los < 0.01 && schok < 0.05 && slag[0][1] - slag[0][0] > 0.1 && slag[1][1] - slag[1][0] > 0.1, wat + ", twee maten halen hand over hand (m heen en weer, stap)", std::fmin(slag[0][1] - slag[0][0], slag[1][1] - slag[1][0]), schok);
				meld(helling < 8.0 && weg < 1.5 && ver < 2.0, wat + ", ligt rustig (graden helling, m verschoven)", helling, weg);
				meld(std::fabs(s.meters().grootschoot - schoot) < 1e-9, wat + ", de grootschoot blijft zoals hij was", schoot, s.meters().grootschoot);
				meld(samen > 60 * 6 && samen < 60 * 10, wat + ", rood en groen samen terwijl de deuren opengaan (s)", samen / 60.0, 8.0);
				if (!zelf && s.boot().plek.y > van.y) meld(recht > 0.03 && recht < 0.6, wat + ", de slappe lijn hangt door (m langer dan recht)", recht, 0.0);
				meld(s.meters().lijnen.empty(), wat + ", daarna niets meer te doen", 0.0, 0.0);
			}
		}
	return mis;
}
