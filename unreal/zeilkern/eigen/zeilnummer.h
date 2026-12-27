// Het zeilnummer van je eigen vlet op het plaatje van het grootzeil zetten, precies zoals gereedschap/zeilnummer.py dat voor de clubboten doet.
// De cijfers komen uit Bron/cijfers.bin, dat hetzelfde script maakt.
#pragma once
#include <cstdint>
#include <string>
#include <vector>

namespace eigen {

class ZeilCijfers {
public:
	bool lees(const std::string& ruw);
	bool er() const { return !maten.empty(); }
	/// beeld: per punt blauw, groen, rood en dekking, breed x hoog punten van zeil_groot_bb.png (stuurboord nee) of zeil_groot_sb.png (ja). Haalt het oude nummer
	/// weg en zet dit erop.
	void zet(std::vector<uint8_t>& beeld, int breed, int hoog, bool stuurboord, const std::string& nummer) const;

private:
	struct Cijfer { int b = 0, h = 0; std::vector<uint8_t> punten; };
	std::vector<std::vector<Cijfer>> maten;      // groot, en kleiner voor vier cijfers
};

}  // namespace eigen
