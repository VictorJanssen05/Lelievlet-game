// De test van test_bemanning.cpp, voor test_spel.cpp.
#pragma once
#include <string>

namespace vletspel {
int toets_bemanning(const std::string& json, const std::string& bin, const std::string& voet_json, const std::string& voet_bin, const std::string& gebaren_json, const std::string& gebaren_bin);
class Lijf;
struct AanBoord;
/// De opnames van echte mensen, met een lijf dat ze kent (test_gebaren.cpp).
int toets_gebaren(const Lijf& mal);
/// Van kant wisselen, bukken en uithangen (test_overstap.cpp).
int toets_overstap(const AanBoord& houding, const Lijf& mal);
/// Zeilen hijsen en strijken (test_hijs.cpp).
int toets_hijs(const AanBoord& houding, const Lijf& mal);
/// Reven (test_reven.cpp).
int toets_reven(const AanBoord& houding, const Lijf& mal);
/// Naar een andere boot kijken en zwaaien (test_groet.cpp).
int toets_groet(const AanBoord& houding, const Lijf& mal);
/// Juichen, en een klap voelen (test_meeleven.cpp).
int toets_meeleven(const AanBoord& houding, const Lijf& mal);
/// Het gewicht zelf verplaatsen (test_zitplaatsen.cpp).
int toets_zitplaatsen(const AanBoord& houding, const Lijf& mal, int welke);

}  // namespace vletspel
