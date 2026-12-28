// De controller zoeken en uitlezen met gewone Windows-functies. Er gaat niets naar de controller toe, dus Steam en andere programma's merken er niets van.
#include "pad_lezer.h"

#ifdef _WIN32
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>

#include <mutex>
#include <string>
#include <thread>

namespace vletspel {

namespace {
/// Komt er al iets binnen van een Xbox-controller? Steam en DS4Windows doen alsof een PlayStation-controller er een is: dan zou elke druk dubbel tellen.
class XboxWacht {
public:
	XboxWacht() {
		dll = LoadLibraryExW(L"xinput1_4.dll", nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32);
		if (dll) lees = reinterpret_cast<Lees>(reinterpret_cast<void*>(GetProcAddress(dll, "XInputGetState")));
	}
	~XboxWacht() { if (dll) FreeLibrary(dll); }
	bool actief() {
		if (!lees) return false;
		const ULONGLONG nu = GetTickCount64();
		const bool alles = nu >= zoek;      // zoeken op een lege plek is traag, dus niet elke keer
		if (alles) zoek = nu + 2000;
		bool uit = false;
		for (DWORD i = 0; i < 4; i++) {
			if (!alles && !er[i]) continue;
			Stand s = {};
			const bool nu_er = lees(i, &s) == ERROR_SUCCESS;
			if (!nu_er) bewoog[i] = false;
			else if (er[i] && s.nummer != nummer[i]) bewoog[i] = true;
			er[i] = nu_er;
			nummer[i] = s.nummer;
			uit = uit || bewoog[i];
		}
		return uit;
	}

private:
	struct Stand { DWORD nummer; WORD knoppen; BYTE lt, rt; SHORT lx, ly, rx, ry; };      // XINPUT_STATE
	using Lees = DWORD(WINAPI*)(DWORD, Stand*);
	HMODULE dll = nullptr;
	Lees lees = nullptr;
	ULONGLONG zoek = 0;
	bool er[4] = {}, bewoog[4] = {};
	DWORD nummer[4] = {};
};

HANDLE zoek_pad(PadMerk& merk) {
	UINT n = 0;
	if (GetRawInputDeviceList(nullptr, &n, sizeof(RAWINPUTDEVICELIST)) == static_cast<UINT>(-1) || n == 0) return INVALID_HANDLE_VALUE;
	std::vector<RAWINPUTDEVICELIST> lijst(n);
	n = GetRawInputDeviceList(lijst.data(), &n, sizeof(RAWINPUTDEVICELIST));
	if (n == static_cast<UINT>(-1)) return INVALID_HANDLE_VALUE;
	for (UINT i = 0; i < n; i++) {
		if (lijst[i].dwType != RIM_TYPEHID) continue;
		RID_DEVICE_INFO info = {};
		info.cbSize = sizeof info;
		UINT maat = sizeof info;
		if (GetRawInputDeviceInfoW(lijst[i].hDevice, RIDI_DEVICEINFO, &info, &maat) == static_cast<UINT>(-1)) continue;
		if (info.hid.usUsagePage != 1 || (info.hid.usUsage != 4 && info.hid.usUsage != 5)) continue;      // joystick of gamepad
		merk = pad_merk(info.hid.dwVendorId, info.hid.dwProductId);
		if (merk == PadMerk::GEEN) continue;
		UINT tekens = 0;
		GetRawInputDeviceInfoW(lijst[i].hDevice, RIDI_DEVICENAME, nullptr, &tekens);
		std::wstring naam(tekens + 1, L'\0');
		if (GetRawInputDeviceInfoW(lijst[i].hDevice, RIDI_DEVICENAME, naam.data(), &tekens) == static_cast<UINT>(-1)) continue;
		const HANDLE h = CreateFileW(naam.c_str(), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_EXISTING, FILE_FLAG_OVERLAPPED, nullptr);
		if (h != INVALID_HANDLE_VALUE) return h;
	}
	merk = PadMerk::GEEN;
	return INVALID_HANDLE_VALUE;
}
}  // namespace

struct PadLezer::Werk {
	mutable std::mutex slot;
	PadStand nu;
	PadMerk merk = PadMerk::GEEN;
	HANDLE stop = CreateEventW(nullptr, TRUE, FALSE, nullptr);
	std::thread draad;

	void zet(PadMerk m, const PadStand& s) {
		const std::lock_guard<std::mutex> vast(slot);
		merk = m;
		nu = s;
	}

	/// Leest tot de controller weg is of het spel stopt.
	void lees(HANDLE pad, PadMerk soort, XboxWacht& xbox) {
		PadStand s;
		uint8_t bericht[1024];
		OVERLAPPED o = {};
		o.hEvent = CreateEventW(nullptr, TRUE, FALSE, nullptr);
		while (o.hEvent) {
			ResetEvent(o.hEvent);
			if (!ReadFile(pad, bericht, sizeof bericht, nullptr, &o) && GetLastError() != ERROR_IO_PENDING) break;
			const HANDLE wacht[2] = {stop, o.hEvent};
			DWORD klaar;
			// een Switch-controller stuurt alleen iets als er iets verandert: intussen wel op Xbox blijven letten
			while ((klaar = WaitForMultipleObjects(2, wacht, FALSE, 250)) == WAIT_TIMEOUT) zet(xbox.actief() ? PadMerk::GEEN : soort, s);
			if (klaar != WAIT_OBJECT_0 + 1) {
				CancelIoEx(pad, &o);
				DWORD weg;
				GetOverlappedResult(pad, &o, &weg, TRUE);      // bericht en o moeten blijven staan tot Windows ermee klaar is
				break;
			}
			DWORD n = 0;
			if (!GetOverlappedResult(pad, &o, &n, FALSE)) break;
			lees_pad_bericht(soort, bericht, n, s);
			zet(xbox.actief() ? PadMerk::GEEN : soort, s);
		}
		if (o.hEvent) CloseHandle(o.hEvent);
		zet(PadMerk::GEEN, PadStand());
	}

	void loop() {
		XboxWacht xbox;
		do {
			PadMerk soort = PadMerk::GEEN;
			const HANDLE pad = zoek_pad(soort);
			if (pad == INVALID_HANDLE_VALUE) continue;
			lees(pad, soort, xbox);
			CloseHandle(pad);
		} while (WaitForSingleObject(stop, 2000) == WAIT_TIMEOUT);      // elke twee seconden kijken of er een bij gekomen is
	}
};

PadLezer::PadLezer() : werk(std::make_unique<Werk>()) {
	if (werk->stop) werk->draad = std::thread([w = werk.get()] { w->loop(); });
}

PadLezer::~PadLezer() {
	if (werk->stop) SetEvent(werk->stop);
	if (werk->draad.joinable()) werk->draad.join();
	if (werk->stop) CloseHandle(werk->stop);
}

PadMerk PadLezer::stand(PadStand& uit) const {
	const std::lock_guard<std::mutex> vast(werk->slot);
	uit = werk->nu;
	return werk->merk;
}

}  // namespace vletspel

#else
namespace vletspel {
struct PadLezer::Werk {};
PadLezer::PadLezer() = default;
PadLezer::~PadLezer() = default;
PadMerk PadLezer::stand(PadStand&) const { return PadMerk::GEEN; }
}  // namespace vletspel
#endif
