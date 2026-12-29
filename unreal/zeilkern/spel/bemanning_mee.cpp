// Wie er in een motorboot meevaart: rondkijken, ademen en tegen de helling in hangen, net als op de banken van de vlet.
#include "bemanning.h"
#include "overboord.h"

namespace vletspel {

/// i: zijn plaats in wie. zit: zijn houding in de assen van de boot; van_man: van daar naar de assen waarin de stuurman getekend wordt.
void Bemanning::mee(double dt, size_t i, const AanBoord::Stand& zit, const Stand3& van_man, const Lijf& mal, const Gevoel& g, double loef, uint32_t nummer, const eigen::Zeiler& kleren) {
	if (wie.size() <= i) wie.resize(i + 1);
	if (gasten.size() <= i) gasten.resize(i + 1);
	Opvarende& o = wie[i];
	Gast& q = gasten[i];
	if (!o.lijf || q.nummer != nummer) {
		o.lijf = std::make_shared<Lijf>(mal);
		o.lijf->word(nummer);
		q = {nummer, Blik()};
	}
	o.kleren = kleren;
	o.zichtbaar = true;
	const float* h = &zit[18 * 12];
	Leven doet = q.blik.volg(dt, g, {h[6], h[7], h[8]}, loef, false, nummer);
	doet.houdt[0] = doet.houdt[1] = false;
	o.lijf->zit(zit, doet);
	o.lijf->zet(in_assen_van(o.lijf->stand_nu(), van_man));
}

void Bemanning::verberg(size_t i) {
	if (i < wie.size()) wie[i].zichtbaar = false;
}

}  // namespace vletspel
