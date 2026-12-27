// De houdingen van iedereen in de boten inlezen.
#include "aan_boord.h"

#include <cstring>

#include "../bron/gd.h"

namespace vletspel {

std::string AanBoord::lees(const std::string& json, const std::string& bin) {
	bool goed = false;
	const zeil::Variant d = zeil::Variant::lees_json(json, &goed);
	if (!goed || d["boten"].size() != 2) return "aan_boord.json";
	const size_t per = static_cast<size_t>(zeil::geheel(d["botten"])) * 12;
	size_t op = 0;
	bool heel = true;
	const auto pak = [&](size_t n) {
		Stand s(n, 0.0f);
		if (op + n * 4 > bin.size()) heel = false;
		else std::memcpy(s.data(), bin.data() + op, n * 4);
		op += n * 4;
		return s;
	};
	for (int b = 0; b < 2; b++) {
		const zeil::Variant& q = d["boten"][b];
		if (q["kanten"].size() != 2 || zeil::geheel(q["maten"]) != 3) return "aan_boord.json";
		for (int k = 0; k < 2; k++) {
			Kant& kant = boot[b].kant[k] = {};
			for (const zeil::Variant& r : q["kanten"][k]["roer"]) kant.roer.push_back(zeil::getal(r));
			for (const zeil::Variant& r : q["kanten"][k]["hand"]) kant.hand.push_back(static_cast<int>(zeil::geheel(r)));
			if (kant.roer.size() < 2 || kant.roer.size() != kant.hand.size()) return "aan_boord.json";
			for (size_t i = 0; i < kant.roer.size(); i++) {
				kant.stand.push_back(pak(per));
				const Stand v = pak(3);
				kant.vrij.push_back({v[0], v[1], v[2]});
			}
		}
		for (auto& maat : boot[b].maat) for (Stand& s : maat) s = pak(per);
	}
	motor.clear();
	for (const zeil::Variant& naam : d["motor"]) motor[naam.tekst()] = pak(per);
	return heel && op == bin.size() ? "" : "aan_boord.bin";
}

}  // namespace vletspel
