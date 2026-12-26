// De maten van de vlet uit data/lelievlet.json: 58 doorsneden van de romp en de vlakken van het 3D-model.
// Met de hand geschreven naar scripts/core/model_data.gd; alleen wat de berekening nodig heeft.
#pragma once
#include "gd.h"

namespace zeil {

class ModelData {
public:
	static constexpr double JIB_TOP = 0.985;      // de bovenste rij van het doek zit net onder de top
	bool loaded = false;
	Variant meta;

	/// Leest de tekst van data/lelievlet.json.
	bool lees(const std::string& json);
	/// Doorsnede van de romp op plek x: k = 1 halve breedte, 2 boord, 3 kiel, 4 kim.
	double st_at(double x, int64_t k) const;
	/// Hoekpunten en driehoeken van een onderdeel van het 3D-model.
	bool lees_onderdeel(const char* naam, PackedVector3Array& punten, PackedInt32Array& driehoeken) const;
	/// Hals, top en schoothoek van de fok, gedraaid naar het voorste oog.
	static Lijst<Vector3> jib_geometry(const Variant& hp, bool vast = false);

private:
	std::string ruw;
	size_t begin = 0;
	uint32_t u16(size_t p) const { return static_cast<uint8_t>(ruw[p]) | static_cast<uint32_t>(static_cast<uint8_t>(ruw[p + 1])) << 8; }
	uint32_t u32(size_t p) const { return u16(p) | u16(p + 2) << 16; }
};

}  // namespace zeil
