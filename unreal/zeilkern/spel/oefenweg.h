// Van les naar parkoers en terug: welke les je op een parkoers voorbereidt, en welk parkoers past bij een les die je net haalde.
#pragma once
#include <string>

namespace lessen { class Leerlijn; }

namespace vletspel {

class BaanSpel;

/// De les die je eerst kunt doen voor dit parkoers: open en nog niet gehaald. Leeg als er geen is. groep 3 is een wedstrijd.
std::string les_voor(const std::string& baan, int groep, const lessen::Leerlijn& lijn);
/// Het parkoers waarop je deze les in het echt kunt proberen, als je dat nog niet uitvoer. Leeg als er geen is.
std::string baan_na(const std::string& les, const BaanSpel& banen);
/// Wat er in het startmenu naast de knop staat: "Begin hier", of hoe ver je bent.
std::string lessen_stand(const lessen::Leerlijn& lijn);
std::string banen_stand(const BaanSpel& banen);

}  // namespace vletspel
