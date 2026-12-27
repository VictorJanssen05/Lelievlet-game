// De diplomalijn WSA 1 tot en met 4: welke lessen er zijn, wat je al gehaald hebt en wat er open is.
// De eisen komen uit het Handboek Instructeur 2026 van de zeilschool (praktijkeisen Kielboot 1 tot en met 4).
#pragma once
#include <functional>
#include <map>

#include "les_stand.h"

namespace lessen {

class Leerlijn {
public:
	static constexpr int NIVEAUS = 4;
	/// Leest wsa1.json tot en met wsa4.json en oorzaken.json; geeft de naam van een bestand dat niet klopt, of niets.
	std::string laad(const std::function<std::string(const char*)>& lees);
	const Variant& niveau(int n) const { return niveaus[static_cast<size_t>(std::clamp(n, 1, NIVEAUS) - 1)]; }
	Variant lessen_van(int n) const { return niveau(n)["lessen"]; }
	/// Lege Variant als hij niet bestaat.
	Variant les(const std::string& id) const;
	static bool is_examen(const Variant& les) { return ja(les.get("examen", false)); }
	Variant oorzaken;

	int sterren(const std::string& id) const;       // 0 = nog niet gehaald
	bool heeft_diploma(int n) const;
	bool niveau_open(int n) const { return n <= 1 || alles_open || heeft_diploma(n - 1); }
	bool les_open(const Variant& les) const;
	/// Waar je verder kunt: de eerste les die nog niet gehaald is, of een lege als alles van dit niveau klaar is.
	Variant volgende(int n) const;
	int bezig_met() const;
	/// Uitslag bewaren. Geeft ja als dit een nieuw diploma oplevert.
	bool bewaar(const Variant& les, int aantal, bool geslaagd);
	bool alles_open = false;
	/// Voortgang als een regel tekst, om te bewaren.
	std::string voortgang() const;
	void lees_voortgang(const std::string& regel);

private:
	std::vector<Variant> niveaus;
	std::map<std::string, int> gehaald;
};

}  // namespace lessen
