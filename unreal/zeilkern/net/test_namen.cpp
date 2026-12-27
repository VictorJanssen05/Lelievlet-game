// Legt het naamfilter naast dat van Godot: duizenden namen, gemaakt met gereedschap/meet_namen.gd.
//   test_namen <map van het spel> <map met namen_godot.txt>
#include <cstdio>
#include <fstream>
#include <sstream>

#include "naam_filter.h"

int main(int n, char** arg) {
	if (n < 3) return 2;
	const auto lees = [&](const std::string& pad) {
		std::ifstream f(pad, std::ios::binary);
		std::stringstream s;
		s << f.rdbuf();
		return s.str();
	};
	net::NaamFilter filter;
	const std::string mist = filter.laad([&](const char* naam) { return lees(std::string(arg[1]) + "/data/" + naam); });
	if (!mist.empty()) return std::printf("FAIL  %s ontbreekt\n", mist.c_str()), 1;
	std::istringstream in(lees(std::string(arg[2]) + "/namen_godot.txt"));
	int aantal = 0, fout = 0, gestopt = 0;
	for (std::string r; std::getline(in, r);) {      // naam, tab, 1 als hij ongepast is, tab, wat de speler leest
		const size_t a = r.find('\t'), z = r.find('\t', a + 1);
		if (z == std::string::npos) continue;
		const std::string naam = r.substr(0, a), zin = r.substr(z + 1);
		const bool ongepast = r[a + 1] == '1';
		aantal++;
		gestopt += ongepast;
		if (filter.ongepast(naam) == ongepast && filter.oordeel(naam) == zin) continue;
		if (++fout <= 5) std::printf("FAIL  naam %d is niet zoals in Godot\n", aantal);      // de naam zelf niet: het kan een scheldwoord zijn
	}
	std::printf("%s  naamfilter: %d van %d namen gelijk aan Godot, %d daarvan ongepast\n", fout || aantal < 1000 ? "FAIL" : "PASS", aantal - fout, aantal, gestopt);
	return fout || aantal < 1000;
}
