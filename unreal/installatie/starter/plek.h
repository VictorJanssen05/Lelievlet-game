#pragma once
// Wat Windows van het spel moet weten: snelkoppelingen, "Apps verwijderen", en waar het spel staat.
#include <filesystem>
#include <string>
#include <vector>

std::filesystem::path spelmap();      // %LOCALAPPDATA%\Programs\Lelievlet: geen beheerder nodig
std::filesystem::path zelf();      // dit programma
void meld_aan(const std::filesystem::path& map, const std::string& nummer, uint64_t bytes);
void meld_af();
bool begin(const std::filesystem::path& programma, const std::vector<std::wstring>& erbij, const std::filesystem::path& map);
bool draait(const std::filesystem::path& programma);
