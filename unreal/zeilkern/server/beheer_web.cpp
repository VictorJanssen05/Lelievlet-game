// De webserver onder de beheerpagina: inloggen, de stand geven en opdrachten aannemen.
#ifdef _WIN32
#ifndef _WIN32_WINNT
#define _WIN32_WINNT 0x0A00      // Windows 10, dat wil cpp-httplib
#endif
#endif
#include <httplib/httplib.h>

#include "beheer_web.h"

#include <random>

#include "beheer_lezen.h"

namespace server {

namespace {
constexpr size_t MAX_VRAAG = 16384;                                      // bytes
constexpr int GEDULD = 5, DRADEN = 8, POGINGEN = 5;                      // s voor een vraag of antwoord
constexpr double WACHT = 60.0, DAGEN = 30.0 * 86400.0;                   // s na te veel foute codes; s dat een apparaat ingelogd blijft
constexpr size_t CODE_LANG = 12, SESSIES = 20;
constexpr char TEKENS[] = "abcdefghjkmnpqrstuvwxyz23456789";             // zonder tekens die op elkaar lijken
struct Blad { const char *pad, *bestand, *soort; };
constexpr Blad BLADEN[] = {{"/", "index.html", "text/html; charset=utf-8"}, {"/beheer.js", "beheer.js", "text/javascript; charset=utf-8"}, {"/beheer.css", "beheer.css", "text/css; charset=utf-8"}};

std::string toeval(const char* tekens, size_t soorten, size_t lang) {
	std::random_device echt;
	std::uniform_int_distribution<size_t> kies(0, soorten - 1);
	std::string s;
	for (size_t i = 0; i < lang; i++) s += tekens[kies(echt)];
	return s;
}

/// Altijd even snel, zodat de tijd niet verraadt hoeveel tekens er al goed zijn.
bool gelijk(const std::string& a, const std::string& b) {
	unsigned anders = a.size() != b.size();
	for (size_t i = 0; i < b.size(); i++) anders |= static_cast<unsigned char>(b[i]) ^ static_cast<unsigned char>(i < a.size() ? a[i] : 0);
	return anders == 0;
}

void antwoord(httplib::Response& a, int status, const Json& d) {
	a.status = status;
	a.set_content(d.dump(-1, ' ', false, Json::error_handler_t::replace), "application/json; charset=utf-8");
}

void zet_koekje(httplib::Response& a, const std::string& waarde, int sec) {
	a.set_header("Set-Cookie", "beheer=" + waarde + "; Max-Age=" + std::to_string(sec) + "; Path=/; HttpOnly; SameSite=Strict");
}
}

bool eigen_netwerk(const std::string& ip) {
	unsigned a = 0, b = 0, c = 0, d = 0;
	char rest = 0;
	const char* van = ip.rfind("::ffff:", 0) == 0 ? ip.c_str() + 7 : ip.c_str();      // ook IPv4 in een IPv6-jasje
	if (std::sscanf(van, "%3u.%3u.%3u.%3u%c", &a, &b, &c, &d, &rest) != 4 || a > 255 || b > 255 || c > 255 || d > 255) return false;
	return a == 10 || a == 127 || (a == 192 && b == 168) || (a == 172 && b >= 16 && b < 32) || (a == 169 && b == 254) || (a == 100 && b >= 64 && b < 128);      // 100.64 en verder: Tailscale
}

BeheerWeb::BeheerWeb(BeheerDaden& d, std::mutex& s, std::filesystem::path p) : daden(d), slot(s), pagina(std::move(p)) {}
BeheerWeb::~BeheerWeb() { stop(); }

std::string BeheerWeb::code() const { return tekst(daden.gegevens, "code"); }

void BeheerWeb::nieuwe_code() {
	daden.gegevens["code"] = toeval(TEKENS, sizeof TEKENS - 1, CODE_LANG);
	sessies.clear();
	daden.bewaar();
}

bool BeheerWeb::begin(int poort) {
	stop();
	if (code().size() < CODE_LANG) nieuwe_code();
	web = std::make_unique<httplib::Server>();
	web->new_task_queue = [] { return new httplib::ThreadPool(DRADEN); };
	web->set_payload_max_length(MAX_VRAAG);
	web->set_read_timeout(GEDULD);
	web->set_write_timeout(GEDULD);
	web->set_keep_alive_max_count(1);              // anders houdt elke open pagina een draad vast
	web->set_keep_alive_timeout(GEDULD);
	web->set_socket_options([](socket_t s) {      // nooit met zijn tweeën op een poort
#ifdef _WIN32
		httplib::detail::set_socket_opt(s, SOL_SOCKET, SO_EXCLUSIVEADDRUSE, 1);
#else
		httplib::detail::set_socket_opt(s, SOL_SOCKET, SO_REUSEADDR, 1);
#endif
	});
	web->set_default_headers({{"Cache-Control", "no-store"}, {"X-Content-Type-Options", "nosniff"}, {"X-Frame-Options", "DENY"}, {"Referrer-Policy", "no-referrer"},
		{"Content-Security-Policy", "default-src 'none'; script-src 'self'; style-src 'self'; connect-src 'self'; form-action 'none'; base-uri 'none'; frame-ancestors 'none'"}});
	zet_paden();
	if (!web->bind_to_port("0.0.0.0", poort)) {
		web.reset();
		return false;
	}
	draad = std::thread([this] { web->listen_after_bind(); });
	web->wait_until_ready();
	return true;
}

void BeheerWeb::stop() {
	if (web) web->stop();
	if (draad.joinable()) draad.join();
	web.reset();
}

void BeheerWeb::zet_paden() {
	web->set_pre_routing_handler([](const httplib::Request& v, httplib::Response& a) {
		if (eigen_netwerk(v.remote_addr)) return httplib::Server::HandlerResponse::Unhandled;
		antwoord(a, 403, {{"fout", "Alleen vanaf het eigen netwerk."}});
		return httplib::Server::HandlerResponse::Handled;
	});
	for (const Blad& b : BLADEN) {
		const std::string inhoud = lees_bestand(pagina / b.bestand);
		web->Get(b.pad, [inhoud, soort = b.soort](const httplib::Request&, httplib::Response& a) { a.set_content(inhoud, soort); });
	}
	const auto api = [this](const httplib::Request& v, httplib::Response& a) { opdracht(v, a); };
	web->Get("/api/stand", api);
	for (const char* pad : {"/api/in", "/api/uit", "/api/code", "/api/doe"}) web->Post(pad, api);
}

void BeheerWeb::opdracht(const httplib::Request& v, httplib::Response& a) {
	if (v.get_header_value("X-Lelievlet") != "beheer") return antwoord(a, 404, {{"fout", "Niet gevonden."}});
	const std::lock_guard vast(slot);
	const double nu = net::seconden();
	if (v.path == "/api/in") return log_in(v, a, nu);
	const std::string sleutel = sessie(v, nu);
	if (sleutel.empty()) return antwoord(a, 401, {{"fout", "Log eerst in."}});
	if (v.path == "/api/stand") return antwoord(a, 200, daden.stand(nu));
	if (v.path == "/api/uit") {
		sessies.erase(sleutel);
		zet_koekje(a, "", 0);
		return antwoord(a, 200, Json::object());
	}
	if (v.path == "/api/code") {      // elk ander apparaat is uitgelogd, dit blijft binnen
		nieuwe_code();
		zet_koekje(a, nieuwe_sessie(nu), static_cast<int>(DAGEN));
		return antwoord(a, 200, {{"code", code()}});
	}
	const std::string fout = daden.doe(Json::parse(v.body, nullptr, false), nu);
	antwoord(a, fout.empty() ? 200 : 400, {{"fout", fout}});
}

void BeheerWeb::log_in(const httplib::Request& v, httplib::Response& a, double nu) {
	std::erase_if(fouten, [&](const auto& f) { return nu - f.second.laatste > WACHT; });
	Fout& f = fouten[v.remote_addr];
	if (f.aantal >= POGINGEN) return antwoord(a, 429, {{"fout", "Te vaak een verkeerde code. Wacht een minuut en probeer het dan opnieuw."}});
	const Json d = Json::parse(v.body, nullptr, false);
	std::string gaf = d.is_object() ? tekst(d, "code") : "";
	std::erase_if(gaf, [](char c) { return c == ' ' || c == '-'; });
	for (char& c : gaf) if (c >= 'A' && c <= 'Z') c += 32;
	if (!gelijk(gaf, code())) {
		f = {f.aantal + 1, nu};
		return antwoord(a, 403, {{"fout", "Die code klopt niet."}});
	}
	fouten.erase(v.remote_addr);
	zet_koekje(a, nieuwe_sessie(nu), static_cast<int>(DAGEN));
	antwoord(a, 200, Json::object());
}

std::string BeheerWeb::nieuwe_sessie(double nu) {
	std::erase_if(sessies, [&](const auto& s) { return s.second < nu; });
	while (sessies.size() >= SESSIES) sessies.erase(std::min_element(sessies.begin(), sessies.end(), [](const auto& p, const auto& q) { return p.second < q.second; }));
	const std::string sleutel = toeval("0123456789abcdef", 16, 64);
	sessies[sleutel] = nu + DAGEN;
	return sleutel;
}

/// De sleutel van dit apparaat, of leeg als het niet is ingelogd.
std::string BeheerWeb::sessie(const httplib::Request& v, double nu) const {
	std::istringstream in(v.get_header_value("Cookie"));
	for (std::string k; std::getline(in, k, ';');) {
		const size_t a = k.find_first_not_of(' ');
		if (a == std::string::npos || k.compare(a, 7, "beheer=") != 0) continue;
		const auto s = sessies.find(k.substr(a + 7));
		if (s != sessies.end() && s->second > nu) return s->first;
	}
	return "";
}

}  // namespace server
