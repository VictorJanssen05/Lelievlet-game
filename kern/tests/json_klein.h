// Leest net genoeg JSON voor de referentiewaarden: objecten, lijsten, getallen, teksten, true, false en null.
#pragma once

#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <iterator>
#include <map>
#include <string>
#include <vector>

struct Json {
	double getal = 0.0;
	std::string tekst;
	std::vector<Json> lijst;
	std::map<std::string, Json> velden;

	bool heeft(const std::string& naam) const { return velden.count(naam) > 0; }
	const Json& operator[](const std::string& naam) const {
		const auto it = velden.find(naam);
		if (it == velden.end()) stop("veld ontbreekt: " + naam);
		return it->second;
	}
	double operator[](size_t i) const { return lijst.at(i).getal; }

	static Json lees_bestand(const std::string& pad) {
		std::ifstream f(pad, std::ios::binary);
		if (!f) stop("kan niet openen: " + pad);
		const std::string s((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
		size_t i = 0;
		return waarde(s, i);
	}

private:
	[[noreturn]] static void stop(const std::string& wat) {
		std::printf("FOUT in JSON: %s\n", wat.c_str());
		std::exit(2);
	}
	static char volgende(const std::string& s, size_t& i) {
		while (i < s.size() && (s[i] == ' ' || s[i] == '\n' || s[i] == '\r' || s[i] == '\t' || s[i] == ',' || s[i] == ':')) ++i;
		if (i >= s.size()) stop("onverwacht einde");
		return s[i];
	}
	static std::string lees_tekst(const std::string& s, size_t& i) {
		std::string uit;
		for (++i; i < s.size() && s[i] != '"'; ++i) uit += s[i];
		++i;
		return uit;
	}
	static Json waarde(const std::string& s, size_t& i) {
		Json j;
		const char t = volgende(s, i);
		if (t == '{') {
			for (++i; volgende(s, i) != '}';) {
				const std::string naam = lees_tekst(s, i);
				j.velden[naam] = waarde(s, i);
			}
			++i;
		} else if (t == '[') {
			for (++i; volgende(s, i) != ']';) j.lijst.push_back(waarde(s, i));
			++i;
		} else if (t == '"') {
			j.tekst = lees_tekst(s, i);
		} else if (t == 't' || t == 'n') {
			j.getal = t == 't' ? 1.0 : 0.0;
			i += 4;
		} else if (t == 'f') {
			i += 5;
		} else {
			char* eind = nullptr;
			j.getal = std::strtod(s.c_str() + i, &eind);
			if (eind == s.c_str() + i) stop("onbekend teken");
			i = static_cast<size_t>(eind - s.c_str());
		}
		return j;
	}
};
