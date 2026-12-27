// Namen en zinnen van spelers netjes maken: geen rare tekens, en niet te lang.
#include "afspraken.h"

namespace net {

std::string nette_tekst(const std::string& naam, size_t hooguit) {
	std::string uit;
	size_t letters = 0;
	for (size_t i = 0; i < naam.size() && letters < hooguit;) {
		const uint8_t c = static_cast<uint8_t>(naam[i]);
		const size_t lang = c < 0x80 ? 1 : c >= 0xC2 && c < 0xE0 ? 2 : c >= 0xE0 && c < 0xF0 ? 3 : c >= 0xF0 && c < 0xF5 ? 4 : 0;      // UTF-8
		bool heel = lang > 0 && i + lang <= naam.size();
		for (size_t k = 1; heel && k < lang; k++) heel = (static_cast<uint8_t>(naam[i + k]) & 0xC0) == 0x80;
		if (!heel) {
			i++;
			continue;
		}
		if ((c >= 32 && c != 127) && !(uit.empty() && c == ' ')) {
			uit.append(naam, i, lang);
			letters++;
		}
		i += lang;
	}
	while (!uit.empty() && uit.back() == ' ') uit.pop_back();
	return uit;
}

std::string nette_naam(const std::string& naam, const std::string& anders) {
	const std::string uit = nette_tekst(naam, NAAM_MAX);
	return uit.empty() ? anders : uit;
}

}  // namespace net
