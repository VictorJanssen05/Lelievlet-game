// Downloaden met WinHTTP. Doorverwijzen (GitHub) en de proxy van Windows gaan vanzelf goed.
#include "web.h"

#include <windows.h>
#include <winhttp.h>

namespace {
struct Greep {
	HINTERNET h;
	explicit Greep(HINTERNET x) : h(x) {}
	~Greep() { if (h) WinHttpCloseHandle(h); }
	Greep(const Greep&) = delete;
	Greep& operator=(const Greep&) = delete;
};
}  // namespace

WebBron::~WebBron() { if (sessie) WinHttpCloseHandle(sessie); }

bool WebBron::vraag(const std::string& naam, const std::wstring& kop, int verwacht, const Naar& naar) {
	code = 0;
	if (!sessie) {
		sessie = WinHttpOpen(L"Lelievlet", WINHTTP_ACCESS_TYPE_AUTOMATIC_PROXY, nullptr, nullptr, 0);
		if (!sessie) return false;
		WinHttpSetTimeouts(sessie, 6000, 6000, 15000, 30000);      // ms: naam opzoeken, verbinden, sturen, ontvangen
		DWORD tls = WINHTTP_FLAG_SECURE_PROTOCOL_TLS1_2 | WINHTTP_FLAG_SECURE_PROTOCOL_TLS1_3;
		if (!WinHttpSetOption(sessie, WINHTTP_OPTION_SECURE_PROTOCOLS, &tls, sizeof tls)) {      // Windows 10 kent 1.3 niet overal
			tls = WINHTTP_FLAG_SECURE_PROTOCOL_TLS1_2;
			WinHttpSetOption(sessie, WINHTTP_OPTION_SECURE_PROTOCOLS, &tls, sizeof tls);
		}
	}
	const std::wstring heel = als_pad(adres + naam).wstring();
	URL_COMPONENTS u = {};
	u.dwStructSize = sizeof u;
	wchar_t computer[256], pad[2048];
	u.lpszHostName = computer;
	u.dwHostNameLength = 256;
	u.lpszUrlPath = pad;
	u.dwUrlPathLength = 2048;
	if (!WinHttpCrackUrl(heel.c_str(), 0, 0, &u)) return false;
	const Greep lijn(WinHttpConnect(sessie, computer, u.nPort, 0));
	if (!lijn.h) return false;
	const Greep v(WinHttpOpenRequest(lijn.h, L"GET", pad, nullptr, nullptr, nullptr, u.nScheme == INTERNET_SCHEME_HTTPS ? WINHTTP_FLAG_SECURE : 0));
	if (!v.h || !WinHttpSendRequest(v.h, kop.c_str(), static_cast<DWORD>(-1), nullptr, 0, 0, 0) || !WinHttpReceiveResponse(v.h, nullptr)) return false;
	DWORD antwoord = 0, maat = sizeof antwoord;
	if (!WinHttpQueryHeaders(v.h, WINHTTP_QUERY_STATUS_CODE | WINHTTP_QUERY_FLAG_NUMBER, nullptr, &antwoord, &maat, nullptr)) return false;
	code = static_cast<int>(antwoord);
	if (code != verwacht) return false;
	std::string blok(256 * 1024, '\0');
	for (;;) {
		DWORD gelezen = 0;
		if (!WinHttpReadData(v.h, blok.data(), static_cast<DWORD>(blok.size()), &gelezen)) return false;
		if (gelezen == 0) return true;
		if (!naar(blok.data(), gelezen)) return false;
	}
}

bool WebBron::tekst(const std::string& naam, std::string& uit) {
	uit.clear();
	return vraag(naam, L"Cache-Control: no-cache", 200, [&](const char* p, size_t n) {
		uit.append(p, n);
		return uit.size() < 64u * 1024 * 1024;
	});
}

bool WebBron::haal(const std::string& naam, uint64_t plek, uint64_t maat, const Naar& naar) {
	return vraag(naam, L"Range: bytes=" + std::to_wstring(plek) + L"-" + std::to_wstring(plek + maat - 1), 206, naar);
}
