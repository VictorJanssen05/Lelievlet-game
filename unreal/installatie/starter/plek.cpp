// Snelkoppelingen en het register, alleen voor de gebruiker die nu is ingelogd.
#include "plek.h"

#include <windows.h>
#include <shlobj.h>

namespace fs = std::filesystem;

namespace {
const wchar_t* const SLEUTEL = L"Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\Lelievlet";

fs::path map_van(const KNOWNFOLDERID& soort) {
	PWSTR p = nullptr;
	fs::path uit;
	if (SUCCEEDED(SHGetKnownFolderPath(soort, 0, nullptr, &p))) uit = p;
	CoTaskMemFree(p);
	return uit;
}

std::vector<fs::path> snelkoppelingen() { return {map_van(FOLDERID_Desktop) / L"Lelievlet.lnk", map_van(FOLDERID_Programs) / L"Lelievlet.lnk"}; }

void koppel(const fs::path& waar, const fs::path& programma) {
	IShellLinkW* s = nullptr;
	if (FAILED(CoCreateInstance(CLSID_ShellLink, nullptr, CLSCTX_INPROC_SERVER, IID_IShellLinkW, reinterpret_cast<void**>(&s)))) return;
	s->SetPath(programma.c_str());
	s->SetWorkingDirectory(programma.parent_path().c_str());
	s->SetDescription(L"Zeilen op de Kralingse Plas");
	IPersistFile* f = nullptr;
	if (SUCCEEDED(s->QueryInterface(IID_IPersistFile, reinterpret_cast<void**>(&f)))) {
		f->Save(waar.c_str(), TRUE);
		f->Release();
	}
	s->Release();
}

std::wstring tussen_haken(const std::wstring& s) {      // zoals CommandLineToArgvW het weer uit elkaar haalt
	std::wstring uit = L"\"";
	size_t strepen = 0;
	for (const wchar_t c : s) {
		if (c == L'"') uit.append(strepen + 1, L'\\');
		strepen = c == L'\\' ? strepen + 1 : 0;
		uit += c;
	}
	return uit.append(strepen, L'\\') + L"\"";
}
}  // namespace

fs::path spelmap() { return map_van(FOLDERID_LocalAppData) / L"Programs" / L"Lelievlet"; }

fs::path zelf() {
	std::wstring p(32768, L'\0');
	p.resize(GetModuleFileNameW(nullptr, p.data(), static_cast<DWORD>(p.size())));
	return p;
}

void meld_aan(const fs::path& map, const std::string& nummer, uint64_t bytes) {
	const fs::path programma = map / L"Lelievlet.exe";
	HKEY k;
	bool eerste = true;
	if (RegOpenKeyExW(HKEY_CURRENT_USER, SLEUTEL, 0, KEY_READ, &k) == ERROR_SUCCESS) {
		eerste = false;
		RegCloseKey(k);
	}
	if (eerste) for (const fs::path& s : snelkoppelingen()) koppel(s, programma);      // later niet meer: wie hem weggooit, wil hem niet
	if (RegCreateKeyExW(HKEY_CURRENT_USER, SLEUTEL, 0, nullptr, 0, KEY_WRITE, nullptr, &k, nullptr) != ERROR_SUCCESS) return;
	const auto zet = [k](const wchar_t* naam, const std::wstring& w) { RegSetValueExW(k, naam, 0, REG_SZ, reinterpret_cast<const BYTE*>(w.c_str()), static_cast<DWORD>((w.size() + 1) * sizeof(wchar_t))); };
	const auto getal = [k](const wchar_t* naam, DWORD w) { RegSetValueExW(k, naam, 0, REG_DWORD, reinterpret_cast<const BYTE*>(&w), sizeof w); };
	zet(L"DisplayName", L"Lelievlet");
	zet(L"DisplayVersion", std::wstring(nummer.begin(), nummer.end()));
	zet(L"DisplayIcon", programma.wstring());
	zet(L"Publisher", L"Scouting Maasgroep 18");
	zet(L"InstallLocation", map.wstring());
	zet(L"UninstallString", L"\"" + programma.wstring() + L"\" /verwijderen");
	zet(L"QuietUninstallString", L"\"" + programma.wstring() + L"\" /verwijderen /stil");
	getal(L"EstimatedSize", static_cast<DWORD>(bytes / 1024));
	getal(L"NoModify", 1);
	getal(L"NoRepair", 1);
	RegCloseKey(k);
}

void meld_af() {
	std::error_code fout;
	for (const fs::path& s : snelkoppelingen()) fs::remove(s, fout);
	RegDeleteTreeW(HKEY_CURRENT_USER, SLEUTEL);
}

bool begin(const fs::path& programma, const std::vector<std::wstring>& erbij, const fs::path& map) {
	std::wstring regel = tussen_haken(programma.wstring());
	for (const std::wstring& a : erbij) regel += L" " + tussen_haken(a);
	STARTUPINFOW s = {};
	s.cb = sizeof s;
	PROCESS_INFORMATION p = {};
	if (!CreateProcessW(programma.c_str(), regel.data(), nullptr, nullptr, FALSE, 0, nullptr, map.c_str(), &s, &p)) return false;
	AllowSetForegroundWindow(p.dwProcessId);
	CloseHandle(p.hThread);
	CloseHandle(p.hProcess);
	return true;
}

bool draait(const fs::path& programma) {
	const HANDLE h = CreateFileW(programma.c_str(), GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, nullptr, OPEN_EXISTING, 0, nullptr);
	if (h == INVALID_HANDLE_VALUE) return GetLastError() == ERROR_SHARING_VIOLATION;
	CloseHandle(h);
	return false;
}
