// Aan wal: waar je heen kunt, hoe ver dat is en welke kant op. Staat links boven in beeld, waar tijdens het varen de snelheid staat.
#pragma once
#include <string>

namespace vletspel {

struct Wegwijs {
	std::string naam;
	double ver = 0.0, hoek = 0.0;      // m, en rad met de klok mee vanaf waar je heen kijkt
};

}  // namespace vletspel
