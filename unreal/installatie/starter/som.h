#pragma once
// SHA-256: de controle of een bestand of een stuk ervan goed is binnengekomen.
#include <cstddef>
#include <cstdint>
#include <string>

class Som {
public:
	void erbij(const void* gegevens, size_t maat);
	std::string klaar();      // 64 tekens; daarna niet meer gebruiken

private:
	void blok(const uint8_t* p);
	uint32_t h[8] = {0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19};
	uint8_t rest[64] = {};
	size_t vol = 0;
	uint64_t totaal = 0;
};

std::string som_van(const void* gegevens, size_t maat);
