// Gemaakt door gereedschap/vogels/maak_vogels.py: niet met de hand wijzigen.
#pragma once

namespace vletspel {

/// De gewrichten in hun hals in rust, van de borst naar de kop, en de punt van hun snavel: m vooruit en m boven het water (reiger: de grond).
inline constexpr double EEND_HALS[4][2] = {{0.1050, 0.1200}, {0.1000, 0.1700}, {0.1000, 0.2150}, {0.1150, 0.2550}};
inline constexpr double EEND_SNAVEL[2] = {0.2480, 0.2200};
inline constexpr double EEND_LANG = 0.501, EEND_BREED = 0.223;      // m
inline constexpr double GANS_HALS[4][2] = {{0.2500, 0.1800}, {0.2280, 0.2850}, {0.2250, 0.3900}, {0.2550, 0.4950}};
inline constexpr double GANS_SNAVEL[2] = {0.4250, 0.4820};
inline constexpr double GANS_LANG = 0.855, GANS_BREED = 0.379;      // m
inline constexpr double REIGER_HALS[6][2] = {{0.1650, 0.5600}, {0.2050, 0.6650}, {0.1800, 0.7750}, {0.1100, 0.8150}, {0.1000, 0.8650}, {0.1400, 0.9000}};
inline constexpr double REIGER_SNAVEL[2] = {0.3270, 0.8850};
inline constexpr double REIGER_LANG = 0.654, REIGER_BREED = 0.274;      // m

}  // namespace vletspel
