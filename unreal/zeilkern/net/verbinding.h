// Een verbinding tussen computers: berichten over UDP die zeker aankomen (vast) of mogen wegvallen (snel). En de roeper: losse berichtjes
// waarmee je op de wifi vraagt wie er een spel heeft openstaan. Hieronder zit ENet; dat ziet verder niemand.
#pragma once
#include <memory>

#include "pakje.h"

namespace net {

struct Gebeurtenis {
	enum Soort { ERBIJ, WEG, BERICHT } soort = BERICHT;
	int id = 0;                  // van wie; voor een speler is de server altijd 1
	Bytes data;
	bool gestopt = false;        // bij WEG: de ander sloot het spel zelf, de lijn is dus niet zomaar weggevallen
};

class Verbinding {
public:
	Verbinding();
	~Verbinding();
	/// Als server: wacht op hooguit zoveel spelers. Nee als de poort bezet is.
	bool luister(int poort, int hooguit);
	/// Als speler. ERBIJ volgt als het lukt, WEG als het niet lukt.
	bool verbind(const std::string& ip, int poort);
	void stuur(int id, const Bytes& b, bool vast);
	/// Alles wat er sinds de vorige keer gebeurde.
	std::vector<Gebeurtenis> haal();
	/// Netjes ophangen; wat al verstuurd was komt nog aan.
	void verbreek(int id);
	/// gestopt: zeg de anderen dat dit de bedoeling was.
	void sluit(bool gestopt = false);
	bool open() const;
	std::string adres(int id) const;

private:
	struct Binnen;
	std::unique_ptr<Binnen> b;
};

class Roeper {
public:
	Roeper();
	~Roeper();
	/// poort 0: een willekeurige. Nee als hij bezet is.
	bool open(int poort);
	void stuur(const std::string& ip, int poort, const std::string& tekst);
	struct Post { std::string ip, tekst; int poort = 0; };
	bool haal(Post& uit);
	void sluit();

private:
	struct Binnen;
	std::unique_ptr<Binnen> b;
};

/// Het IP-adres bij een naam als server.voorbeeld.nl, of leeg. Kan even duren.
std::string zoek_ip(const std::string& naam);
/// De adressen van deze computer op zijn eigen netwerk.
std::vector<std::string> eigen_adressen();
/// "192.168.1.5" of "192.168.1.5:48801"; nee als het geen adres is.
bool lees_adres(const std::string& tekst, std::string& adres, int& poort);
/// Een lange toevallige sleutel.
std::string maak_sleutel();

}  // namespace net
