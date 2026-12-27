// Gemaakt door gereedschap/zwaan/maak_zwaan.py: niet met de hand wijzigen.
#pragma once

namespace vletspel {

/// De gewrichten in de hals van de zwaan in rust, van de borst naar de kop: m vooruit en m boven het water.
inline constexpr double ZWAAN_HALS[7][2] = {{0.4000, 0.1000}, {0.3421, 0.2076}, {0.2653, 0.3019}, {0.1725, 0.3807}, {0.1028, 0.4740}, {0.1017, 0.5912}, {0.1800, 0.6700}};
inline constexpr double ZWAAN_SNAVEL[2] = {0.4100, 0.4953};
inline constexpr double ZWAAN_LANG = 0.986, ZWAAN_BREED = 0.543;      // m

}  // namespace vletspel
