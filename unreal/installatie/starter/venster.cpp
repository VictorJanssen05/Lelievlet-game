// Het venster van de starter, met de gewone onderdelen van Windows.
#include "venster.h"

#include <commctrl.h>

#include <thread>

namespace {
constexpr UINT KLAAR = WM_APP + 1;
const wchar_t* const TITEL = L"Lelievlet";
}  // namespace

LRESULT CALLBACK Venster::bericht(HWND h, UINT m, WPARAM w, LPARAM l) {
	Venster* v = reinterpret_cast<Venster*>(GetWindowLongPtrW(h, GWLP_USERDATA));
	switch (m) {
		case WM_COMMAND:
			if (v && reinterpret_cast<HWND>(l) == v->duw) v->stop = true;
			return 0;
		case WM_CLOSE:
			if (v) v->weg = true, v->stop = true;      // het werk stopt zelf, daarna komt KLAAR
			return 0;
		case WM_CTLCOLORSTATIC:
			SetBkMode(reinterpret_cast<HDC>(w), TRANSPARENT);
			return reinterpret_cast<LRESULT>(GetSysColorBrush(COLOR_WINDOW));
		case KLAAR:
			DestroyWindow(h);
			PostQuitMessage(0);
			return 0;
		default:
			return DefWindowProcW(h, m, w, l);
	}
}

void Venster::draai(HINSTANCE programma, const std::function<void()>& werk) {
	if (stil) {
		werk();
		return;
	}
	const INITCOMMONCONTROLSEX delen = {sizeof delen, ICC_PROGRESS_CLASS | ICC_STANDARD_CLASSES};
	InitCommonControlsEx(&delen);
	WNDCLASSW k = {};
	k.lpfnWndProc = bericht;
	k.hInstance = programma;
	k.hIcon = LoadIconW(programma, MAKEINTRESOURCEW(1));
	k.hCursor = LoadCursorW(nullptr, reinterpret_cast<LPCWSTR>(IDC_ARROW));
	k.hbrBackground = GetSysColorBrush(COLOR_WINDOW);
	k.lpszClassName = L"LelievletStarter";
	RegisterClassW(&k);
	const HDC beeld = GetDC(nullptr);
	const int dpi = GetDeviceCaps(beeld, LOGPIXELSX);
	ReleaseDC(nullptr, beeld);
	const auto s = [dpi](int x) { return MulDiv(x, dpi, 96); };
	const DWORD stijl = WS_OVERLAPPED | WS_CAPTION | WS_SYSMENU | WS_MINIMIZEBOX;
	RECT r = {0, 0, s(460), s(150)};
	AdjustWindowRect(&r, stijl, FALSE);
	const int breed = r.right - r.left, hoog = r.bottom - r.top;
	venster = CreateWindowW(k.lpszClassName, TITEL, stijl, (GetSystemMetrics(SM_CXSCREEN) - breed) / 2, (GetSystemMetrics(SM_CYSCREEN) - hoog) / 2, breed, hoog, nullptr, nullptr, programma, nullptr);
	tekst = CreateWindowW(L"STATIC", L"", WS_CHILD | WS_VISIBLE, s(20), s(18), s(420), s(44), venster, nullptr, programma, nullptr);
	streep = CreateWindowW(PROGRESS_CLASSW, L"", WS_CHILD | WS_VISIBLE | PBS_SMOOTH, s(20), s(68), s(420), s(18), venster, nullptr, programma, nullptr);
	duw = CreateWindowW(L"BUTTON", L"", WS_CHILD | WS_TABSTOP, s(240), s(104), s(200), s(30), venster, nullptr, programma, nullptr);
	SendMessageW(streep, PBM_SETRANGE32, 0, 1000);
	const HFONT letter = CreateFontW(-s(15), 0, 0, 0, FW_NORMAL, 0, 0, 0, DEFAULT_CHARSET, 0, 0, CLEARTYPE_QUALITY, 0, L"Segoe UI");
	for (const HWND h : {tekst, duw}) SendMessageW(h, WM_SETFONT, reinterpret_cast<WPARAM>(letter), TRUE);
	SetWindowLongPtrW(venster, GWLP_USERDATA, reinterpret_cast<LONG_PTR>(this));
	ShowWindow(venster, SW_SHOW);
	std::thread draad([&] {
		CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);      // voor de snelkoppelingen
		werk();
		CoUninitialize();
		PostMessageW(venster, KLAAR, 0, 0);
	});
	MSG m;
	while (GetMessageW(&m, nullptr, 0, 0) > 0) {
		if (IsDialogMessageW(venster, &m)) continue;
		TranslateMessage(&m);
		DispatchMessageW(&m);
	}
	draad.join();
	DeleteObject(letter);
}

void Venster::zeg(const std::wstring& zin) {
	if (stil) for (const wchar_t c : zin + L"\n") logboek += c < 128 ? static_cast<char>(c) : '?';
	else SetWindowTextW(tekst, zin.c_str());
}

void Venster::balk(uint64_t klaar, uint64_t totaal) {
	const int nu = totaal > 0 ? static_cast<int>(klaar * 1000 / totaal) : 0;
	if (nu == promille || stil) return;
	promille = nu;
	PostMessageW(streep, PBM_SETPOS, static_cast<WPARAM>(nu), 0);
}

void Venster::knop(const std::wstring& t) {
	if (stil) return;
	SetWindowTextW(duw, t.c_str());
	ShowWindow(duw, t.empty() ? SW_HIDE : SW_SHOW);
}

void Venster::fout(const std::wstring& zin) {
	zeg(zin);
	if (!stil) MessageBoxW(venster, zin.c_str(), TITEL, MB_OK | MB_ICONINFORMATION);
}

bool Venster::vraag(const std::wstring& zin) { return stil || MessageBoxW(venster, zin.c_str(), TITEL, MB_YESNO | MB_ICONQUESTION) == IDYES; }
