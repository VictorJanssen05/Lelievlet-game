#pragma once
// Bestanden van internet halen, met wat Windows daar zelf voor heeft (WinHTTP).
#include "bijwerken.h"

struct WebBron : Bron {
	explicit WebBron(std::string a) : adres(std::move(a)) {}
	~WebBron() override;
	bool tekst(const std::string& naam, std::string& uit) override;
	bool haal(const std::string& naam, uint64_t plek, uint64_t maat, const Naar& naar) override;
	int code = 0;      // antwoord van de laatste vraag; 0: geen verbinding

private:
	bool vraag(const std::string& naam, const std::wstring& kop, int verwacht, const Naar& naar);
	std::string adres;      // eindigt op /
	void* sessie = nullptr;
};
