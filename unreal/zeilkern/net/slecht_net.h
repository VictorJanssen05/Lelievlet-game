// Alleen voor de tests: een net tussen een speler en de server dat pakketjes kwijtraakt, vertraagt of helemaal wegvalt.
#pragma once
#include <algorithm>
#include <string>
#include <vector>

#include "verbinding.h"

namespace net {

/// Geeft UDP-pakketjes te laat, door elkaar of niet door: speler <-> server.
class SlechtNet {
public:
	SlechtNet(int naar, int hier, double kwijt, double traag) : server(naar), kans(kwijt), wacht(traag) {
		buiten.open(0);
		binnen.open(hier);
	}
	void stap();
	int door = 0;
	bool weg = false;      // de wifi is weg: er komt niets meer door
private:
	Roeper buiten, binnen;
	int server, klant = 0;
	double kans, wacht;
	unsigned rij = 7;
	struct P { double t; bool heen; std::string d; };
	std::vector<P> onderweg;
	double worp() { return ((rij = rij * 1103515245u + 12345u) >> 16 & 0x7fff) / 32768.0; }
};
inline void SlechtNet::stap() {
	Roeper::Post p;
	const double nu = seconden();
	const auto erin = [&](bool heen) {
		door++;
		if (!weg && worp() > kans) onderweg.push_back({nu + wacht * (0.7 + 0.6 * worp()), heen, p.tekst});
	};
	while (binnen.haal(p)) {
		klant = p.poort;
		erin(true);
	}
	while (buiten.haal(p)) erin(false);
	std::erase_if(onderweg, [&](const P& q) {
		if (q.t > nu) return false;
		if (q.heen) buiten.stuur("127.0.0.1", server, q.d);
		else binnen.stuur("127.0.0.1", klant, q.d);
		return true;
	});
}

}  // namespace net
