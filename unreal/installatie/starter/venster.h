#pragma once
// Het kleine venster van de starter: een zin, een balk en soms een knop.
#include <atomic>
#include <cstdint>
#include <functional>
#include <string>

#include <windows.h>

struct Venster {
	bool stil = false;      // niets laten zien (proef.ps1)
	std::string logboek;      // bij stil: wat er gezegd is
	void draai(HINSTANCE programma, const std::function<void()>& werk);      // werk loopt op een eigen draad; daarna sluit het venster
	void zeg(const std::wstring& zin);
	void balk(uint64_t klaar, uint64_t totaal);
	void knop(const std::wstring& tekst);      // leeg: geen knop
	bool gestopt() const { return stop; }      // knop of kruisje
	bool dicht() const { return weg; }      // kruisje: helemaal stoppen
	void fout(const std::wstring& zin);
	bool vraag(const std::wstring& zin);

private:
	static LRESULT CALLBACK bericht(HWND, UINT, WPARAM, LPARAM);
	HWND venster = nullptr, tekst = nullptr, streep = nullptr, duw = nullptr;
	std::atomic<bool> stop{false}, weg{false};
	int promille = -1;
};
