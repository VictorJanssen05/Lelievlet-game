// De riemen van het jeugdbestuursbootje in beeld (boten/roeiboot.h): waar ze zijn, en hoe de schipper zit als hij stuurt en als hij roeit.
#pragma once
#include <vector>

#include "../boten/roeiboot.h"
#include "../wal/lijf.h"
#include "aan_boord.h"
#include "stand3.h"

namespace vletspel {

/// Zijn houding aan de helmstok van het jeugdbestuursbootje, gemaakt van die in de Whaly. Een keer, na het inlezen.
void zet_jeugd_houding(AanBoord& houdingen, Lijf& lijf);

class Riemen {
public:
	double hoek = 0.0, neer[2] = {}, weg = 1.0;      // rad naar voren en omlaag (bakboord, stuurboord); weg: 1 ze liggen op de dekken
	/// Een beeld verder. water: hoe hoog het bij elk blad staat, in de assen van de boot. echt: niets als een ander hem vaart, dan volgt de slag uit de tijd.
	/// Geeft of er een blad het water in plonst.
	bool volg(double dt, const boten::Roeiboot* echt, const double* waarden, const double (&water)[2]);
	/// Het midden van blad k, in de boot.
	Vector3 blad(int k, const Vector3& dol) const;
	/// De schipper tussen sturen en roeien in; zat: zoals hij aan de helmstok zat. riem: de twee riemen in zijn assen, dicht: vuisten.
	const std::vector<float>& zit(Lijf& lijf, const std::vector<float>& zat, const Stand3 (&riem)[2], const std::vector<float>* const (&dicht)[2]);

private:
	double x = 0.5, tijd = 0.0, diep[2] = {};
	bool was = false;
	std::vector<float> stand, vuist[2];
};

}  // namespace vletspel
