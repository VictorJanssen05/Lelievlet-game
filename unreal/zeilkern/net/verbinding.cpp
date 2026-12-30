// De verbinding over het netwerk, met ENet (net/enet). Alleen dit bestand kent ENet.
#include "verbinding.h"

#if defined(_WIN32) && !defined(NOMINMAX)
#define NOMINMAX
#endif
#include <map>
#include <random>

#include "enet/enet.h"
#include "afspraken.h"
#ifdef _WIN32
#include <iphlpapi.h>
#else
#include <ifaddrs.h>
#include <arpa/inet.h>
#include <net/if.h>
#include <netinet/in.h>
#endif

namespace net {

namespace {

constexpr enet_uint32 GESTOPT = 1;             // de reden die ENet meestuurt bij het ophangen
constexpr int AFSCHEID = 5;                     // keer dat we zeggen dat we ophangen
constexpr int KANALEN = 2;      // 0 vast, 1 snel
constexpr enet_uint32 GEDULD[3] = {32, 10000, 30000};      // ms: zo lang mag een computer stilstaan (een level laden, slechte wifi)
// ENet laat losse berichten weg zodra de wifi trager wordt dan hij net was, soms allemaal. Onze standen zijn klein: die sturen we altijd (throttle_configure).

void begin_enet() {
	static const int klaar = enet_initialize();      // een keer per programma
	(void)klaar;
}

std::string ip_van(const ENetAddress& a) {
	char t[64] = "";
	return enet_address_get_host_ip(&a, t, sizeof t) == 0 ? t : "";
}

}  // namespace

struct Verbinding::Binnen {
	ENetHost* huis = nullptr;
	std::map<int, ENetPeer*> anderen;
	int volgende = 1;
	bool server = false;

	int nummer(ENetPeer* p) const { return static_cast<int>(reinterpret_cast<intptr_t>(p->data)); }
};

Verbinding::Verbinding() : b(new Binnen) { begin_enet(); }
Verbinding::~Verbinding() { sluit(); }
bool Verbinding::open() const { return b->huis != nullptr; }

bool Verbinding::luister(int poort, int hooguit) {
	sluit();
	ENetAddress a;
	a.host = ENET_HOST_ANY;
	a.port = static_cast<enet_uint16>(poort);
	b->server = true;
	b->huis = enet_host_create(&a, static_cast<size_t>(hooguit), KANALEN, 0, 0);
	if (b->huis) b->huis->maximumPacketSize = MAX_BERICHT;
	return open();
}

bool Verbinding::verbind(const std::string& ip, int poort) {
	sluit();
	ENetAddress a;
	if (enet_address_set_host_ip(&a, ip.c_str()) != 0) return false;
	a.port = static_cast<enet_uint16>(poort);
	b->server = false;
	b->huis = enet_host_create(nullptr, 1, KANALEN, 0, 0);
	if (!b->huis) return false;
	ENetPeer* p = enet_host_connect(b->huis, &a, KANALEN, 0);
	if (!p) {
		sluit();
		return false;
	}
	p->data = reinterpret_cast<void*>(static_cast<intptr_t>(1));
	enet_peer_timeout(p, 8, 3000, 6000);      // zolang er nog niemand antwoordt
	b->anderen[1] = p;
	return true;
}

void Verbinding::stuur(int id, const Bytes& data, bool vast) {
	const auto i = b->anderen.find(id);
	if (i == b->anderen.end() || i->second->state != ENET_PEER_STATE_CONNECTED) return;
	ENetPacket* p = enet_packet_create(data.data(), data.size(), vast ? ENET_PACKET_FLAG_RELIABLE : 0);
	if (p && enet_peer_send(i->second, vast ? 0 : 1, p) != 0) enet_packet_destroy(p);
}

std::vector<Gebeurtenis> Verbinding::haal() {
	std::vector<Gebeurtenis> uit;
	if (!open()) return uit;
	ENetEvent e;
	while (uit.size() < 2000 && enet_host_service(b->huis, &e, 0) > 0) {
		if (e.type == ENET_EVENT_TYPE_CONNECT) {
			if (b->server) {
				e.peer->data = reinterpret_cast<void*>(static_cast<intptr_t>(b->volgende));
				b->anderen[b->volgende++] = e.peer;
			}
			enet_peer_timeout(e.peer, GEDULD[0], GEDULD[1], GEDULD[2]);
			enet_peer_throttle_configure(e.peer, ENET_PEER_PACKET_THROTTLE_INTERVAL, ENET_PEER_PACKET_THROTTLE_SCALE, 0);
			uit.push_back({Gebeurtenis::ERBIJ, b->nummer(e.peer), {}});
		} else if (e.type == ENET_EVENT_TYPE_DISCONNECT) {
			const int id = b->nummer(e.peer);
			if (b->anderen.erase(id) > 0) uit.push_back({Gebeurtenis::WEG, id, {}, e.data == GESTOPT});
		} else if (e.type == ENET_EVENT_TYPE_RECEIVE) {
			if (e.packet->dataLength > 0 && e.packet->dataLength <= MAX_BERICHT) uit.push_back({Gebeurtenis::BERICHT, b->nummer(e.peer), Bytes(e.packet->data, e.packet->data + e.packet->dataLength)});
			enet_packet_destroy(e.packet);
		}
	}
	enet_host_flush(b->huis);
	return uit;
}

void Verbinding::verbreek(int id) {
	const auto i = b->anderen.find(id);
	if (i != b->anderen.end()) enet_peer_disconnect_later(i->second, 0);
}

void Verbinding::sluit(bool gestopt) {
	if (!open()) return;
	// ENet stuurt ons afscheid maar een keer. Raakt dat ene pakketje zoek, dan denkt de ander tot een halve minuut dat we er nog zijn; dus vaker
	for (const auto& [id, p] : b->anderen) {
		for (int i = 1; i < AFSCHEID && p->state == ENET_PEER_STATE_CONNECTED; i++) {
			ENetProtocol weg = {};
			weg.header.command = ENET_PROTOCOL_COMMAND_DISCONNECT | ENET_PROTOCOL_COMMAND_FLAG_UNSEQUENCED;
			weg.header.channelID = 0xFF;
			weg.disconnect.data = ENET_HOST_TO_NET_32(gestopt ? GESTOPT : 0);
			enet_peer_queue_outgoing_command(p, &weg, nullptr, 0, 0);
			enet_host_flush(b->huis);
		}
		enet_peer_disconnect_now(p, gestopt ? GESTOPT : 0);
	}
	enet_host_flush(b->huis);
	enet_host_destroy(b->huis);
	b->huis = nullptr;
	b->anderen.clear();
}

std::string Verbinding::adres(int id) const {
	const auto i = b->anderen.find(id);
	return i == b->anderen.end() ? "" : ip_van(i->second->address);
}

struct Roeper::Binnen {
	ENetSocket s = ENET_SOCKET_NULL;
};

Roeper::Roeper() : b(new Binnen) { begin_enet(); }
Roeper::~Roeper() { sluit(); }

bool Roeper::open(int poort) {
	sluit();
	b->s = enet_socket_create(ENET_SOCKET_TYPE_DATAGRAM);
	if (b->s == ENET_SOCKET_NULL) return false;
	ENetAddress a;
	a.host = ENET_HOST_ANY;
	a.port = static_cast<enet_uint16>(poort);
	enet_socket_set_option(b->s, ENET_SOCKOPT_NONBLOCK, 1);
	enet_socket_set_option(b->s, ENET_SOCKOPT_BROADCAST, 1);
	if (enet_socket_bind(b->s, &a) == 0) return true;
	sluit();
	return false;
}

void Roeper::stuur(const std::string& ip, int poort, const std::string& tekst) {
	ENetAddress a;
	if (b->s == ENET_SOCKET_NULL || enet_address_set_host_ip(&a, ip.c_str()) != 0) return;
	a.port = static_cast<enet_uint16>(poort);
	ENetBuffer p;
	p.data = const_cast<char*>(tekst.data());
	p.dataLength = tekst.size();
	enet_socket_send(b->s, &a, &p, 1);
}

bool Roeper::haal(Post& uit) {
	if (b->s == ENET_SOCKET_NULL) return false;
	char ruw[MAX_BERICHT];
	ENetBuffer p;
	p.data = ruw;
	p.dataLength = sizeof ruw;
	ENetAddress van;
	const int n = enet_socket_receive(b->s, &van, &p, 1);
	if (n <= 0) return false;
	uit = {ip_van(van), std::string(ruw, static_cast<size_t>(n)), van.port};
	return true;
}

void Roeper::sluit() {
	if (b->s != ENET_SOCKET_NULL) enet_socket_destroy(b->s);
	b->s = ENET_SOCKET_NULL;
}

std::string zoek_ip(const std::string& naam) {
	begin_enet();
	ENetAddress a;
	return enet_address_set_host(&a, naam.c_str()) == 0 ? ip_van(a) : "";
}

std::vector<std::string> eigen_adressen() {
	std::vector<std::string> uit;
	const auto erbij = [&uit](const std::string& ip) { if (ip.rfind("192.168.", 0) == 0 || ip.rfind("10.", 0) == 0 || ip.rfind("172.", 0) == 0) uit.push_back(ip); };
	begin_enet();
#ifdef _WIN32
	// GetIpAddrTable geeft elke netwerkkaart met een IPv4-adres
	ULONG maat = 0;
	GetIpAddrTable(nullptr, &maat, FALSE);
	std::vector<uint8_t> ruimte(maat + sizeof(MIB_IPADDRTABLE));
	MIB_IPADDRTABLE* t = reinterpret_cast<MIB_IPADDRTABLE*>(ruimte.data());
	maat = static_cast<ULONG>(ruimte.size());
	if (GetIpAddrTable(t, &maat, FALSE) == NO_ERROR) {
		for (DWORD i = 0; i < t->dwNumEntries; i++) {
			ENetAddress a;
			a.host = t->table[i].dwAddr;
			erbij(ip_van(a));
		}
	}
#else
	ifaddrs* lijst = nullptr;
	if (getifaddrs(&lijst) == 0) {
		for (const ifaddrs* i = lijst; i; i = i->ifa_next) {
			if (!i->ifa_addr || i->ifa_addr->sa_family != AF_INET) continue;
			ENetAddress a;
			a.host = reinterpret_cast<const sockaddr_in*>(i->ifa_addr)->sin_addr.s_addr;
			erbij(ip_van(a));
		}
		freeifaddrs(lijst);
	}
#endif
	std::stable_sort(uit.begin(), uit.end(), [](const std::string& p, const std::string& q) { return p.rfind("192.168.", 0) == 0 && q.rfind("192.168.", 0) != 0; });
	return uit;
}

bool lees_adres(const std::string& tekst, std::string& adres, int& poort) {
	const size_t van = tekst.find_first_not_of(' '), tot = tekst.find_last_not_of(' ');
	if (van == std::string::npos) return false;
	adres = tekst.substr(van, tot - van + 1);
	poort = POORT;
	const size_t dp = adres.find(':');
	if (dp != std::string::npos) {
		const std::string nr = adres.substr(dp + 1);
		adres.resize(dp);
		if (nr.empty() || nr.size() > 5 || nr.find_first_not_of("0123456789") != std::string::npos) return false;
		poort = std::stoi(nr);
	}
	return !adres.empty() && adres.size() < 200 && adres.find(' ') == std::string::npos && poort > 0 && poort < 65536;
}

std::string maak_sleutel() {
	std::random_device echt;
	std::string s;
	for (int i = 0; i < 24; i++) s += "0123456789abcdef"[echt() & 15u];
	return s;
}

}  // namespace net
