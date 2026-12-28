// De soorten vogels op en langs het water: hun maten, hoe hard ze zwemmen en hoe ze hun hals houden.
// De houdingen zijn uitgeprobeerd met gereedschap/zwaan/kijk_zwaan.py eend, gans of reiger.
#include "vogel_botten.h"
#include "zwanen.h"

namespace vletspel {

static const ZwaanHouding EEND_ZWEM{{14, 10, -12, -12}, {}};
static const ZwaanHouding EEND_RUST{{32, 26, -30, -30}, {}};
static const ZwaanHouding EEND_ONDER{{-55, -45, -22, 20}, {}};
static const ZwaanHouding EEND_BOVEN{{-14, -14, -8, 8}, {}};
static const ZwaanHouding EEND_POETS{{10, 6, -14, -30}, {25, 40, 45, 35}};
static const ZwaanHouding EEND_HOOG{{0, 0, 0, 0}, {}};

static const ZwaanHouding GANS_ZWEM{{10, 4, -8, -6}, {}};
static const ZwaanHouding GANS_RUST{{30, 26, -26, -30}, {}};
static const ZwaanHouding GANS_ONDER{{-58, -50, -22, 20}, {}};
static const ZwaanHouding GANS_BOVEN{{-18, -26, -20, 24}, {}};
static const ZwaanHouding GANS_POETS{{12, 4, -20, -36}, {30, 40, 40, 30}};
static const ZwaanHouding GANS_HOOG{{0, 0, 0, 0}, {}};

static const ZwaanHouding REIGER_ZWEM{{0, 0, 0, 0, 0, 0}, {}};
static const ZwaanHouding REIGER_RUST{{14, 14, 8, -10, -14, -12}, {}};
static const ZwaanHouding REIGER_ONDER{{-26, -14, 10, 16, -14, -10}, {}};
static const ZwaanHouding REIGER_BOVEN{{-16, -8, 6, 10, -4, -6}, {}};
static const ZwaanHouding REIGER_POETS{{6, 6, 0, -12, -20, -24}, {10, 20, 30, 30, 25, 20}};
static const ZwaanHouding REIGER_HOOG{{-6, -14, -20, 26, 14, 0}, {}};

const WaterVogel& zwaan_soort();      // zwaan_houding.cpp

const WaterVogel& WaterVogel::van(int nr) {
	static const WaterVogel REST[] = {
		{"eend", 4, EEND_HALS, EEND_SNAVEL, EEND_LANG, EEND_BREED, 6, 3, 1.0, 0.8, 0.35, 1.0, 1.6, 250.0, 15.0, EEND_ZWEM, EEND_RUST, EEND_ONDER, EEND_BOVEN, EEND_POETS, EEND_HOOG},
		{"gans", 4, GANS_HALS, GANS_SNAVEL, GANS_LANG, GANS_BREED, 3, 4, 1.5, 1.0, 0.40, 1.3, 2.0, 400.0, 7.0, GANS_ZWEM, GANS_RUST, GANS_ONDER, GANS_BOVEN, GANS_POETS, GANS_HOOG},
		{"reiger", 6, REIGER_HALS, REIGER_SNAVEL, REIGER_LANG, REIGER_BREED, 6, 1, 0.0, 0.0, 0.0, 0.0, 0.0, 400.0, 0.0, REIGER_ZWEM, REIGER_RUST, REIGER_ONDER, REIGER_BOVEN, REIGER_POETS, REIGER_HOOG},
		{"eend_vrouw", 4, EEND_HALS, EEND_SNAVEL, EEND_LANG, EEND_BREED, 0, 1, 1.0, 0.8, 0.35, 1.0, 1.6, 250.0, 15.0, EEND_ZWEM, EEND_RUST, EEND_ONDER, EEND_BOVEN, EEND_POETS, EEND_HOOG},
	};
	return nr <= ZWAAN || nr >= SOORTEN ? zwaan_soort() : REST[nr - 1];
}

}  // namespace vletspel
