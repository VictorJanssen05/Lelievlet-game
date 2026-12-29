// Gereedschap voor test_samen.cpp: twee spelers (a en b) en een server op een gezamenlijke klok, klikken, typen en een tijd laten varen.
#pragma once
#include <cmath>
#include <cstdio>

#include "../boten/vloot.h"
#include "../net/huis.h"
#include "lees_los.h"
#include "../wedstrijd/baan.h"
#include "vlet_spel.h"

using namespace vletspel;

namespace {
int mis = 0;
double nu = 1000.0;
net::Huis huis;
VletSpel a, b;

void kijk(bool goed, const std::string& wat) {
	if (!goed) mis++;
	std::printf("%s samen: %s\n", goed ? "[GOED]" : "[FOUT]", wat.c_str());
}
std::string tekst(VletSpel& s) {
	std::string alles;
	for (const MeterDing& d : s.scherm(1920, 0.0, {}, false, 1, 0)) alles += d.tekst + " ";
	return alles;
}
[[maybe_unused]] void klik(VletSpel& s, const std::string& naam) {
	SchermInvoer in;
	for (const MeterDing& d : s.scherm(1920, 0.0, {}, false, 1, 0)) {
		if (in.klik || d.tekst.rfind(naam, 0) != 0) continue;
		in.klik = true;
		in.x = d.punten[0];
		in.y = d.punten[1] + 10.0;
	}
	if (!in.klik) kijk(false, "geen knop " + naam + " in: " + tekst(s));
	s.scherm(1920, 1.0 / 60.0, in, false, 1, 0);
}
[[maybe_unused]] void typ(VletSpel& s, const std::string& t) {
	for (const char c : t) {
		SchermInvoer in;
		in.getypt = std::string(1, c);
		s.scherm(1920, 1.0 / 60.0, in, false, 1, 0);
	}
	SchermInvoer in;
	in.ok = true;
	s.scherm(1920, 1.0 / 60.0, in, false, 1, 0);
}
template <class F> bool tot(double s, F&& klaar, const Invoer& ia = {}, const Invoer& ib = {}) {
	for (int i = 0; i < s * 60; i++) {
		nu += 1.0 / 60.0;
		huis.verder(nu);
		Invoer ja = ia, jb = ib;
		if (i > 0) for (Invoer* in : {&ja, &jb}) in->in_uit = in->sluis = in->vastmaken = in->hijs_groot = in->hijs_fok = false;      // een tik
		a.verder(1.0 / 60.0, ja);
		b.verder(1.0 / 60.0, jb);
		if (klaar()) return true;
	}
	return false;
}
void loop(double s, const Invoer& ia = {}, const Invoer& ib = {}) { tot(s, [] { return false; }, ia, ib); }
double ver(const Punt& p, const Punt& q) { return std::hypot(p.x - q.x, p.z - q.z); }
}
