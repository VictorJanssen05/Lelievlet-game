// Een veld uit een opdracht van de pagina lezen: wat er niet in staat of niet klopt wordt de gewone waarde.
#pragma once
#include <algorithm>
#include <cmath>

#include <nlohmann/json.hpp>

namespace server {

inline std::string tekst(const nlohmann::json& d, const char* k) {
	const auto i = d.find(k);
	return i != d.end() && i->is_string() ? i->get<std::string>() : std::string();
}

inline double getal(const nlohmann::json& d, const char* k, double anders, double laag, double hoog) {
	const auto i = d.find(k);
	const double v = i != d.end() && i->is_number() ? i->get<double>() : anders;
	return std::isfinite(v) ? std::clamp(v, laag, hoog) : anders;
}

inline bool ja(const nlohmann::json& d, const char* k, bool anders) {
	const auto i = d.find(k);
	return i != d.end() && i->is_boolean() ? i->get<bool>() : anders;
}

}  // namespace server
