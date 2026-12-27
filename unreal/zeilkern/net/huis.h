// Alles wat een computer openzet: het vaste spel, de eigen spellen die spelers erbij openen, en het antwoord op "wie is er?".
// Gastheer laat dat op een eigen draad lopen, zodat het doorgaat terwijl je zelf vaart.
#pragma once
#include <atomic>
#include <thread>

#include "briefjes.h"

namespace net {

/// Seconden op een klok die alleen vooruit loopt.
double seconden();

class Huis {
public:
	Server::Gedeeld gedeeld;
	std::vector<std::unique_ptr<Server>> spellen;
	std::function<int(int)> vloot;             // hoeveel boten een gebied heeft, voor eigen spellen

	/// kamers: spelers mogen er zelf spellen bij openen. Is de poort bezet, dan de eerstvolgende vrije.
	bool begin(const Instellingen& i, bool kamers, double nu);
	void verder(double nu);
	void stop();
	bool open() const { return !spellen.empty(); }
	/// Zet er een spel bij op de eerste vrije poort, of geeft niets als er geen plek is.
	Server* open_kamer(Instellingen i, double nu);
	bool vol() const { return static_cast<int>(spellen.size()) > KAMERS; }
	void zet_kamers(bool mogen) { mag_kamers = mogen; }

private:
	struct Eigenaar { std::string sleutel, ip; int poort; };
	bool mag_kamers = false;
	std::string versie, nummer;            // nummer: om deze server te herkennen
	Roeper roeper;
	std::vector<Eigenaar> eigenaars;
	double roep_t = 0.0;
	int roepen = 0;
	std::string maak_kamer(Instellingen i, const std::string& ip, double nu);      // het antwoord
	std::vector<Gevonden> lijst() const;
};

class Gastheer {
public:
	~Gastheer() { stop(); }
	/// Zet een spel open op deze computer; poort: waar het draait.
	bool start(const Instellingen& i, int& poort, std::shared_ptr<const NaamFilter> filter = nullptr);
	void stop();
	bool draait() const { return loopt; }

private:
	Huis huis;
	std::thread draad;
	std::atomic<bool> loopt{false}, klaar{false};
};

}  // namespace net
