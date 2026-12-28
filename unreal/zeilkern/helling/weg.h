// De weg zoeken over het terrein of door de botenloods, voor de scouts die komen helpen en die daar klussen.
#pragma once
#include <functional>
#include <vector>

#include "terrein.h"

namespace helling {

class Weg {
public:
	/// Vanaf vakje (a0, d0), na bij nd vakjes van maat m. rond: zoveel vakjes verderop mag het begin of eind van een route liggen.
	struct Vakken { int a0, d0, na, nd; double maat; int rond; };
	Weg(const Vakken& vakken, std::function<bool(const Plek&)> kan) : v(vakken), loopbaar(std::move(kan)) {}

	/// Kijkt opnieuw waar je kunt lopen; doe dit voor pad, als er iets veranderd kan zijn.
	void rooster();
	/// Looproute zonder onnodige knikken; het laatste punt is altijd naar.
	std::vector<Plek> pad(const Plek& van, const Plek& naar) const;
	/// Kun je deze route echt lopen? pad geeft ook iets als er geen weg is.
	bool heel(const Plek& van, const std::vector<Plek>& pad) const;

private:
	Vakken v;
	std::function<bool(const Plek&)> loopbaar;
	std::vector<bool> dicht;
	Plek midden(int a, int d) const { return {(a + v.a0) * v.maat, (d + v.d0) * v.maat}; }
	bool vrij(int a, int d) const { return a >= 0 && a < v.na && d >= 0 && d < v.nd && !dicht[static_cast<size_t>(d * v.na + a)]; }
	int vakje(const Plek& p) const;
	bool vrij_zicht(const Plek& p, const Plek& q) const;
};

}  // namespace helling
