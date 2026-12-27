// De beheerpagina van de losse server: http://<adres van de server>:48793, alleen voor wie de code heeft. Die staat in het venster van de
// server en in beheer.json. De pagina zelf staat in pagina/, wat je ermee kunt in beheer_daden.cpp.
//
// Veiligheid: alleen vanaf het eigen netwerk (of Tailscale), nooit van internet. Vijf keer een foute code is een minuut wachten. Elke opdracht
// heeft een eigen kopregel nodig, zodat een andere website er geen kan sturen. Het is gewoon http: wie op dezelfde wifi kan afluisteren, kan de
// code zien. Zet deze poort daarom niet open in de router.
#pragma once
#include <mutex>
#include <thread>

#include "beheer_daden.h"

namespace httplib {
class Server;
struct Request;
struct Response;
}

namespace server {

/// Mag dit adres de pagina openen? Alleen adressen die niet over internet gaan.
bool eigen_netwerk(const std::string& ip);

class BeheerWeb {
public:
	/// slot: wie iets met de spellen doet heeft dit vast, ook de lus van de server zelf.
	BeheerWeb(BeheerDaden& d, std::mutex& s, std::filesystem::path pagina);
	~BeheerWeb();
	/// Nee als de poort bezet is.
	bool begin(int poort);
	void stop();
	std::string code() const;

private:
	struct Fout { int aantal = 0; double laatste = 0.0; };
	BeheerDaden& daden;
	std::mutex& slot;
	std::filesystem::path pagina;
	std::unique_ptr<httplib::Server> web;
	std::thread draad;
	std::map<std::string, double> sessies;      // sleutel in het koekje -> tot wanneer (s); na een herstart log je opnieuw in
	std::map<std::string, Fout> fouten;         // per ip

	void nieuwe_code();
	std::string nieuwe_sessie(double nu);
	std::string sessie(const httplib::Request& v, double nu) const;
	void log_in(const httplib::Request& v, httplib::Response& a, double nu);
	void opdracht(const httplib::Request& v, httplib::Response& a);
	void zet_paden();
};

}  // namespace server
