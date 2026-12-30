// Voor de tests en de tekeningen: de bestanden van het spel lezen zonder Unreal.
#pragma once
#include <fstream>
#include <sstream>
#include <string>

namespace vletspel {

/// naam zoals VletSpel::laad hem vraagt; spel = de map van het spel.
inline std::string lees_los(const std::string& spel, const std::string& naam) {
	const size_t streep = naam.find('/');      // harderhaven/scene.json staat in Bron/harderhaven, harderhaven/kaart.json in data
	const std::string gebied = streep == std::string::npos ? "" : naam.substr(0, streep + 1), kaal = naam.substr(gebied.size());
	if (!gebied.empty() && gebied != "naamfilter/") {
		std::ifstream g(spel + (kaal == "kaart.json" ? "/data/" : "/unreal/LelievletUnreal/Bron/") + naam, std::ios::binary);
		std::ostringstream t;
		t << g.rdbuf();
		return t.str();
	}
	const bool bron = naam == "vlet.json" || naam == "scene.json" || naam.rfind("route.", 0) == 0 || naam == "schouw.json" || naam.rfind("aan_boord", 0) == 0 || naam == "loopkaart.bin" || naam == "bami_hoogte.bin" || naam == "groeikaart.bin" || naam == "graskaart.bin" || naam == "grasstrook.bin" || naam == "motorboot_beeld.json" || naam == "motorboten.json" || naam == "aphrodite_zeilen.json" || naam.rfind("te_voet", 0) == 0 || naam.rfind("gebaren", 0) == 0, les = naam.rfind("wsa", 0) == 0 || naam == "oorzaken.json" || naam == "ponton.json", baan = naam.rfind("t1_", 0) == 0 || naam.rfind("t2_", 0) == 0;
	const bool meting = naam == "route_meting.json";
	std::ifstream f(spel + (meting ? "/unreal/zeilkern/route/" : bron ? "/unreal/LelievletUnreal/Bron/" : les ? "/data/leerlijn/" : baan ? "/data/courses/" : "/data/") + naam, std::ios::binary);
	std::ostringstream t;
	t << f.rdbuf();
	return t.str();
}

}  // namespace vletspel
