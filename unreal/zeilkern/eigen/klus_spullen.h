// Alles wat in de verfhoek ligt om mee te klussen (scripts/gameplay/klus_spullen.gd). De volgorde is ook die van de toetsen: 1 tot en met 9, 0, -, = en
// Backspace.
#pragma once
#include <cstdint>

namespace eigen {

enum Spul { NIETS_VAST = -1, K80, K120, K150, K240, AMMONIA, WATER, VERF_ROOD, VERF_GEEL, VERF_BEIGE, LAKVERF, GRONDVERF, BRANDER, HAMER, SPULLEN };
enum SpulSoort { GEEN_SPUL, SCHUURPAPIER, SOP, SPONS, VERF, VLAM, KLOP };

struct SpulInfo {
	const char* sleutel;               // ook de naam van het model: klus_<sleutel>
	SpulSoort soort;
	const char *naam, *kort;
	float r, g, b;                     // kleur, sRGB 0..1; van verf dezelfde als op de romp
	int korrel;
};
extern const SpulInfo SPUL[SPULLEN];
inline SpulSoort spul_soort(int s) { return s >= 0 && s < SPULLEN ? SPUL[s].soort : GEEN_SPUL; }
/// Wat je van een korrel mag verwachten; leeg als het geen schuurpapier is.
const char* korrel_tip(int spul);

}  // namespace eigen
