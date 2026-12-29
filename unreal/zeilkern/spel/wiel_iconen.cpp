// De getekende plaatjes van het actiewiel (scripts/input/wiel_iconen.gd): witte vorm, groen = omhoog, aan of vast, rood = omlaag,
// uit of los, geel = waar het om gaat. Een vorm loopt van -1 tot 1; een vlak is een waaier vanaf zijn eerste punt.
#include <array>
#include <cmath>
#include <map>

#include "pad.h"

namespace vletspel {

namespace {

constexpr uint32_t W = 0xF5F7FAFF, GROEN = 0x5CDB6BFF, ROOD = 0xFF5C4DFF, GEEL = 0xFFCC52FF, DONKER = 0x1A2438FF, HALF = 0xF5F7FA80;
constexpr double DIK = 0.13, PI = 3.14159265358979323846;

struct P { double x, y; };
P operator+(P a, P b) { return {a.x + b.x, a.y + b.y}; }
P operator-(P a, P b) { return {a.x - b.x, a.y - b.y}; }
P operator*(P a, double m) { return {a.x * m, a.y * m}; }
P draai(P p, double h) { return {p.x * std::cos(h) - p.y * std::sin(h), p.x * std::sin(h) + p.y * std::cos(h)}; }
P richting(P a, P b) { const P d = b - a; return d * (1.0 / std::hypot(d.x, d.y)); }

using Vorm = std::vector<P>;
const Vorm GROOT{{-0.55, 0.62}, {-0.55, -0.42}, {0.12, -0.95}, {0.38, 0.62}}, FOK{{-0.55, 0.62}, {0.28, 0.45}, {0.28, -0.95}},
		ROMP{{-0.9, 0.0}, {0.95, -0.08}, {0.6, 0.42}, {-0.78, 0.42}}, DEK{{-0.8, -0.24}, {0.3, -0.3}, {0.92, 0.0}, {0.3, 0.3}, {-0.8, 0.24}},
		GIEK{{-0.75, 0.5}, {0.75, 0.5}, {0.75, 0.72}, {-0.75, 0.72}};

/// Tekent op de plek en maat van het icoon.
struct Stift {
	Doek& d;
	double x, y, r;

	std::vector<float> om(const Vorm& v) const {
		std::vector<float> uit;
		for (const P& p : v) {
			uit.push_back(static_cast<float>(x + p.x * r));
			uit.push_back(static_cast<float>(y + p.y * r));
		}
		return uit;
	}
	void vlak(const Vorm& v, double maat = 1.0, P plek = {0.0, 0.0}, uint32_t k = W) const {
		Vorm p;
		for (const P& q : v) p.push_back(q * maat + plek);
		d.vlak(om(p), k);
	}
	/// Een tekstballon.
	void praat() const {
		vlak({{-0.85, -0.75}, {0.85, -0.75}, {0.85, 0.42}, {-0.85, 0.42}});
		vlak({{-0.5, 0.4}, {0.05, 0.4}, {-0.6, 0.9}});
	}
	void lijn(const Vorm& v, uint32_t k, double dik = DIK) const { d.lijn(om(v), k, dik * r); }
	void stip(P m, double straal, uint32_t k) const {
		Vorm v;
		for (int i = 0; i < 20; i++) v.push_back(m + P{std::cos(PI * i / 10.0), std::sin(PI * i / 10.0)} * straal);
		d.vlak(om(v), k);
	}
	/// Hoeken in rad, 0 = rechts, + = met de klok mee.
	void boog(P m, double straal, double van, double tot, uint32_t k, double dik = DIK) const {
		Vorm v;
		for (int i = 0; i <= 20; i++) v.push_back(m + P{std::cos(van + (tot - van) * i / 20.0), std::sin(van + (tot - van) * i / 20.0)} * straal);
		lijn(v, k, dik);
	}
	void punt(P p, P kant, uint32_t k, double maat = 0.3) const {
		const P u = richting({0.0, 0.0}, kant) * maat, dwars{u.y, -u.x};
		d.vlak(om({p + u, p + dwars, p - dwars}), k);
	}
	void pijl(P van, P naar, uint32_t k) const {
		const P u = richting(van, naar) * 0.28;
		lijn({van, naar - u}, k, 0.17);
		punt(naar - u, u, k, 0.28);
	}
	/// Groene pijl omhoog of rode pijl omlaag, rechts van de vorm.
	void op_neer(bool op) const { op ? pijl({0.78, 0.62}, {0.78, -0.62}, GROEN) : pijl({0.78, -0.62}, {0.78, 0.62}, ROOD); }
	void kruis() const {
		lijn({{-0.75, -0.75}, {0.75, 0.75}}, ROOD, 0.17);
		lijn({{-0.75, 0.75}, {0.75, -0.75}}, ROOD, 0.17);
	}
	void mens(P p) const {
		stip(p + P{0.0, -0.5}, 0.27, W);
		vlak({{-0.34, 0.75}, {-0.34, 0.05}, {-0.18, -0.13}, {0.18, -0.13}, {0.34, 0.05}, {0.34, 0.75}}, 1.0, p);
	}
	void golf(double hoogte, uint32_t k) const {
		Vorm v;
		for (int i = 0; i <= 20; i++) v.push_back({-0.9 + i * 0.09, hoogte + std::sin(i / 20.0 * 2.0 * PI) * 0.17});
		lijn(v, k);
	}
	void wind() const {
		for (const auto& [h, tot, straal] : {std::array<double, 3>{-0.35, 0.35, 0.24}, std::array<double, 3>{0.0, 0.7, 0.2}}) {
			lijn({{-0.9, h}, {tot, h}}, W);
			boog({tot, h - straal}, straal, PI * 0.5, -PI * 0.75, W);
		}
		lijn({{-0.9, 0.35}, {-0.1, 0.35}}, W);
	}
	void anker() const {
		boog({-0.15, -0.68}, 0.17, 0.0, 2.0 * PI, W, 0.12);
		lijn({{-0.15, -0.5}, {-0.15, 0.75}}, W, 0.17);
		lijn({{-0.45, -0.28}, {0.15, -0.28}}, W, 0.14);
		boog({-0.15, 0.15}, 0.62, PI * 0.08, PI * 0.92, W, 0.17);
		punt({0.42, 0.28}, {0.1, -1.0}, W, 0.24);
		punt({-0.72, 0.28}, {-0.1, -1.0}, W, 0.24);
	}
	void rubberboot() const {
		vlak({{0.55, 0.0}, {1.0, -0.28}, {0.7, 0.4}, {-0.65, 0.4}, {-0.65, 0.0}});
		lijn({{0.05, 0.0}, {0.2, -0.45}}, W);
		lijn({{-0.82, -0.3}, {-0.82, 0.65}}, GEEL, 0.22);
	}
	/// Boot van boven met de boeg naar rechts, eronder de steiger.
	void landvast(bool vast) const {
		vlak(ROMP, 0.8, {-0.25, 0.1});
		lijn({{0.85, 0.0}, {0.85, 0.5}}, W, 0.2);      // de bolder
		lijn({{0.67, 0.0}, {1.03, 0.0}}, W);
		if (vast) lijn({{0.4, 0.05}, {0.62, 0.22}, {0.85, 0.1}}, GROEN);
		else {
			lijn({{0.38, 0.05}, {0.52, 0.32}}, ROOD);
			pijl({0.45, -0.55}, {-0.6, -0.55}, ROOD);
		}
	}
	void sleep(bool vast) const {
		vlak(ROMP, 0.48, {0.55, 0.1});
		vlak(ROMP, 0.48, {-0.57, 0.1});
		if (vast) lijn({{-0.16, 0.07}, {0.16, 0.1}}, GROEN);
		else {
			lijn({{-0.14, 0.07}, {-0.06, 0.3}}, ROOD);
			lijn({{0.14, 0.1}, {0.08, 0.32}}, ROOD);
		}
		pijl({-0.4, -0.55}, {0.5, -0.55}, vast ? GROEN : ROOD);
	}
	/// Buitenboordmotor: staart naar voren, recht of naar achteren.
	void motorstaart(double hoek) const {
		lijn({{0.95, -0.35}, {0.35, -0.35}, {0.2, 0.35}, {0.95, 0.35}}, W);
		const P as{-0.05, -0.3};
		lijn({as, as + draai({0.0, 1.05}, hoek)}, GEEL, 0.2);
		stip(as + draai({0.0, -0.18}, hoek), 0.3, GEEL);
		lijn({as + draai({-0.28, 1.0}, hoek), as + draai({0.12, 1.0}, hoek)}, GEEL, 0.16);
	}
	void rif(bool erbij) const {      // het onderste stuk rolt om de giek
		vlak(GROOT, 0.7, {0.0, -0.3});
		vlak(GIEK, 1.0, {0.0, 0.0}, GEEL);
		erbij ? pijl({0.75, -0.75}, {0.75, 0.1}, GEEL) : pijl({0.75, 0.1}, {0.75, -0.75}, GEEL);
	}
	void wrikken() const {
		vlak(ROMP, 0.8, {0.22, 0.2});
		lijn({{-0.1, -0.7}, {-0.8, 0.55}}, GEEL);
		lijn({{-0.72, 0.42}, {-0.95, 0.85}}, GEEL, 0.26);
	}
	void roeien() const {      // van boven: een boot met aan elke kant een riem
		vlak({{-0.85, 0.0}, {-0.5, -0.26}, {0.35, -0.26}, {0.9, 0.0}, {0.35, 0.26}, {-0.5, 0.26}});
		for (const double kant : {-1.0, 1.0}) {
			lijn({{0.12, 0.08 * kant}, {-0.12, 0.72 * kant}}, GEEL);
			lijn({{-0.08, 0.62 * kant}, {-0.2, 0.95 * kant}}, GEEL, 0.24);
		}
	}
	void zwaard(bool op) const {
		vlak(ROMP, 0.85, {-0.15, -0.4});
		vlak({{-0.4, 0.05}, {0.15, 0.05}, {0.0, 0.85}, {-0.4, 0.85}}, 1.0, {0.0, 0.0}, GEEL);
		op_neer(op);
	}
	void uitzitten(bool vanzelf) const {      // boot van achteren, iemand hangt naar buiten
		vlak({{-0.35, 0.05}, {0.95, 0.05}, {0.65, 0.6}, {-0.05, 0.6}});
		lijn({{-0.2, 0.0}, {-0.62, -0.35}}, GEEL, 0.24);
		stip({-0.78, -0.52}, 0.19, GEEL);
		if (!vanzelf) return;
		boog({0.4, -0.5}, 0.3, -PI * 0.4, PI * 1.2, GROEN);
		punt({0.49, -0.79}, {-1.0, -0.25}, GROEN, 0.24);
	}
};

using Teken = void (*)(const Stift&);
const std::map<std::string, Teken> ICONEN = {
	{"groot_op", [](const Stift& s) { s.vlak(GROOT); s.op_neer(true); }},
	{"groot_neer", [](const Stift& s) { s.vlak(GROOT); s.op_neer(false); }},
	{"fok_op", [](const Stift& s) { s.vlak(FOK); s.op_neer(true); }},
	{"fok_neer", [](const Stift& s) { s.vlak(FOK); s.op_neer(false); }},
	{"reven", [](const Stift& s) { s.rif(true); }},
	{"rif_eruit", [](const Stift& s) { s.rif(false); }},
	{"stormfok", [](const Stift& s) { s.vlak(FOK, 0.6, {0.0, 0.15}, GEEL); }},
	{"fok_over", [](const Stift& s) { s.vlak(FOK, 0.75, {0.1, -0.22}); s.pijl({0.0, 0.75}, {-0.85, 0.75}, GEEL); s.pijl({0.0, 0.75}, {0.85, 0.75}, GEEL); }},
	{"zwaard_op", [](const Stift& s) { s.zwaard(true); }},
	{"zwaard_neer", [](const Stift& s) { s.zwaard(false); }},
	{"vast", [](const Stift& s) { s.landvast(true); }},
	{"los", [](const Stift& s) { s.landvast(false); }},
	{"oefenen", [](const Stift& s) {      // boot bij een ponton
		s.vlak(ROMP, 0.75, {0.0, -0.3});
		s.vlak({{-0.95, 0.4}, {0.95, 0.4}, {0.95, 0.75}, {-0.95, 0.75}}, 1.0, {0.0, 0.0}, GEEL); }},
	{"wrikken", [](const Stift& s) { s.wrikken(); }},
	{"wrikken_stop", [](const Stift& s) { s.wrikken(); s.kruis(); }},
	{"roeien", [](const Stift& s) { s.roeien(); }},
	{"roeien_stop", [](const Stift& s) { s.roeien(); s.kruis(); }},
	{"stootwil", [](const Stift& s) {      // een stootwil aan zijn lijntje, tegen de romp
		s.vlak({{-0.9, -0.5}, {-0.15, -0.5}, {-0.3, 0.85}, {-0.9, 0.85}}, 1.0, {0.0, 0.0}, HALF);
		s.lijn({{-0.3, -0.75}, {0.25, -0.75}, {0.25, -0.35}}, W, 0.09);
		s.vlak({{0.05, -0.3}, {0.15, -0.4}, {0.35, -0.4}, {0.45, -0.3}, {0.45, 0.6}, {0.35, 0.7}, {0.15, 0.7}, {0.05, 0.6}}, 1.0, {0.0, 0.0}, ROOD);
	}},
	{"hozen", [](const Stift& s) {      // hoosblik met druppels
		s.vlak({{-0.35, -0.35}, {0.95, -0.55}, {0.62, 0.35}, {-0.35, 0.35}});
		s.lijn({{-0.35, 0.0}, {-0.95, 0.0}}, W, 0.2);
		for (const P p : {P{0.45, 0.72}, P{0.8, 0.6}, P{0.1, 0.8}}) s.stip(p, 0.1, GEEL); }},
	{"piekeval", [](const Stift& s) { s.vlak(GROOT); s.lijn({{-0.55, -0.42}, {0.12, -0.95}}, GEEL, 0.2); }},
	{"onderlijk", [](const Stift& s) { s.vlak(GROOT); s.lijn({{-0.6, 0.66}, {0.45, 0.66}}, GEEL, 0.2); }},
	{"leioog", [](const Stift& s) { s.vlak(FOK, 0.85, {0.1, -0.15}); s.lijn({{-0.37, 0.38}, {-0.7, 0.8}}, GEEL); s.stip({-0.7, 0.8}, 0.16, GEEL); }},
	{"plaats", [](const Stift& s) { s.vlak(DEK, 1.0, {0.0, -0.3}); s.stip({0.0, -0.3}, 0.17, DONKER); s.pijl({0.0, 0.55}, {-0.85, 0.55}, GEEL); s.pijl({0.0, 0.55}, {0.85, 0.55}, GEEL); }},
	{"uitzitten", [](const Stift& s) { s.uitzitten(false); }},
	{"uitzitten_auto", [](const Stift& s) { s.uitzitten(true); }},
	{"camera", [](const Stift& s) { s.vlak({{-0.95, -0.45}, {0.4, -0.45}, {0.4, 0.5}, {-0.95, 0.5}}); s.vlak({{0.48, 0.0}, {0.95, -0.42}, {0.95, 0.47}}); s.stip({-0.27, 0.02}, 0.24, GEEL); }},
	{"wind_meer", [](const Stift& s) { s.wind(); s.lijn({{0.15, 0.55}, {0.85, 0.55}}, GROEN, 0.2); s.lijn({{0.5, 0.2}, {0.5, 0.9}}, GROEN, 0.2); }},
	{"wind_minder", [](const Stift& s) { s.wind(); s.lijn({{0.15, 0.55}, {0.85, 0.55}}, ROOD, 0.2); }},
	{"wind_draai", [](const Stift& s) { s.wind(); s.boog({0.45, 0.5}, 0.36, -PI * 0.4, PI * 1.1, GEEL); s.punt({0.56, 0.16}, {-1.0, -0.25}, GEEL, 0.26); }},
	{"opnieuw", [](const Stift& s) { s.boog({0.0, 0.0}, 0.68, -PI * 0.35, PI * 1.25, W, 0.17); s.punt({0.36, -0.6}, {-1.0, -0.45}, GEEL, 0.36); }},
	{"vlet", [](const Stift& s) { s.vlak(ROMP, 0.8, {0.0, 0.25}); s.vlak(GROOT, 0.7, {0.0, -0.25}); s.vlak(FOK, 0.7, {0.0, -0.25}); }},
	{"kaartje", [](const Stift& s) {      // een kaart met een stip waar je bent
		s.vlak({{-0.85, -0.65}, {-0.3, -0.8}, {-0.3, 0.65}, {-0.85, 0.8}});
		s.vlak({{-0.25, -0.8}, {0.25, -0.65}, {0.25, 0.8}, {-0.25, 0.65}});
		s.vlak({{0.3, -0.65}, {0.85, -0.8}, {0.85, 0.65}, {0.3, 0.8}});
		s.stip({0.3, -0.05}, 0.24, GEEL); }},
	{"rib", [](const Stift& s) { s.rubberboot(); }},
	{"rib_weg", [](const Stift& s) { s.rubberboot(); s.kruis(); }},
	{"trim_in", [](const Stift& s) { s.motorstaart(-0.3); }},
	{"trim_half", [](const Stift& s) { s.motorstaart(0.15); }},
	{"trim_uit", [](const Stift& s) { s.motorstaart(0.75); }},
	{"neutraal", [](const Stift& s) {      // hendel rechtop, tussen vooruit en achteruit
		s.boog({0.0, 0.6}, 1.2, -PI * 0.78, -PI * 0.22, HALF);
		s.vlak({{-0.45, 0.55}, {0.45, 0.55}, {0.45, 0.85}, {-0.45, 0.85}});
		s.lijn({{0.0, 0.6}, {0.0, -0.45}}, W, 0.18);
		s.stip({0.0, -0.55}, 0.24, GEEL); }},
	{"hoorn", [](const Stift& s) {
		s.vlak({{-0.35, -0.16}, {0.25, -0.6}, {0.25, 0.6}, {-0.35, 0.16}, {-0.9, 0.16}, {-0.9, -0.16}});
		s.boog({0.2, 0.0}, 0.42, -0.7, 0.7, GEEL);
		s.boog({0.2, 0.0}, 0.75, -0.7, 0.7, GEEL); }},
	{"stuurhut", [](const Stift& s) {      // het dak gaat omlaag, op de romp
		s.vlak({{-0.95, 0.35}, {0.95, 0.35}, {0.75, 0.8}, {-0.75, 0.8}});
		s.lijn({{-0.55, -0.35}, {-0.55, 0.35}}, HALF);
		s.lijn({{0.25, -0.35}, {0.25, 0.35}}, HALF);
		s.lijn({{-0.75, -0.45}, {0.45, -0.45}}, W, 0.2);
		s.pijl({0.8, -0.65}, {0.8, 0.2}, GEEL); }},
	{"anker", [](const Stift& s) { s.anker(); s.pijl({0.75, -0.55}, {0.75, 0.25}, GEEL); }},
	{"anker_op", [](const Stift& s) { s.anker(); s.pijl({0.75, 0.25}, {0.75, -0.55}, GEEL); }},
	{"ketting", [](const Stift& s) {      // drie schakels, en er komt iets bij
		for (int i = 0; i < 3; i++) s.boog({-0.45, -0.55 + i * 0.5}, 0.27, 0.0, 2.0 * PI, W, 0.12);
		s.lijn({{0.15, 0.0}, {0.85, 0.0}}, GROEN, 0.2);
		s.lijn({{0.5, -0.35}, {0.5, 0.35}}, GROEN, 0.2); }},
	{"sluis", [](const Stift& s) {      // twee deuren in een punt, met water ervoor
		s.vlak({{-0.9, -0.8}, {-0.6, -0.8}, {-0.6, 0.45}, {-0.9, 0.45}});
		s.vlak({{0.6, -0.8}, {0.9, -0.8}, {0.9, 0.45}, {0.6, 0.45}});
		s.lijn({{-0.6, 0.2}, {0.0, -0.35}, {0.6, 0.2}}, GEEL, 0.2);
		s.lijn({{-0.9, 0.8}, {-0.45, 0.65}, {0.0, 0.8}, {0.45, 0.65}, {0.9, 0.8}}, GROEN); }},
	{"sleep_vast", [](const Stift& s) { s.sleep(true); }},
	{"sleep_los", [](const Stift& s) { s.sleep(false); }},
	{"stuurwiel_los", [](const Stift& s) {
		s.boog({-0.2, 0.0}, 0.55, 0.0, 2.0 * PI, W);
		for (int i = 0; i < 4; i++) {
			const P u = P{std::cos(i * PI * 0.25), std::sin(i * PI * 0.25)} * 0.78;
			s.lijn({P{-0.2, 0.0} - u, P{-0.2, 0.0} + u}, W, 0.09);
		}
		s.pijl({0.45, 0.72}, {1.0, 0.72}, GEEL); }},
	{"scouts", [](const Stift& s) { s.mens({-0.5, 0.1}); s.mens({0.5, 0.1}); }},
	{"pijlen", [](const Stift& s) { s.vlak(ROMP, 0.8, {0.0, 0.45}); s.pijl({-0.1, 0.2}, {0.8, -0.35}, GROEN); s.pijl({-0.2, 0.2}, {-0.75, -0.75}, GEEL); }},
	{"druk", [](const Stift& s) { s.vlak(GROOT); s.vlak(GROOT, 0.62, {-0.1, 0.12}, GROEN); s.vlak(GROOT, 0.28, {-0.18, 0.2}, ROOD); }},
	{"stroom", [](const Stift& s) { s.golf(-0.5, GEEL); s.golf(0.0, W); s.golf(0.5, GEEL); }},
	{"punten", [](const Stift& s) { s.vlak(GROOT); s.stip({-0.1, 0.0}, 0.2, ROOD); s.stip({-0.1, 0.8}, 0.17, GEEL); s.lijn({{-0.1, 0.0}, {-0.1, 0.8}}, GEEL, 0.09); }},
	{"meten", [](const Stift& s) { for (int i = 0; i < 4; i++) { s.stip({-0.75, -0.66 + i * 0.44}, 0.1, GEEL); s.lijn({{-0.5, -0.66 + i * 0.44}, {i % 2 ? 0.5 : 0.85, -0.66 + i * 0.44}}, W); } }},
	{"grafiek", [](const Stift& s) { s.lijn({{-0.8, -0.8}, {-0.8, 0.75}, {0.85, 0.75}}, W); s.lijn({{-0.6, 0.45}, {-0.2, -0.1}, {0.2, 0.15}, {0.75, -0.6}}, GROEN, 0.17); }},
	{"roep_hoi", [](const Stift& s) { s.praat(); s.stip({-0.35, -0.2}, 0.11, DONKER); s.stip({0.35, -0.2}, 0.11, DONKER); s.boog({0.0, -0.12}, 0.34, PI * 0.15, PI * 0.85, DONKER); }},
	{"roep_wacht", [](const Stift& s) { s.praat(); s.lijn({{-0.2, -0.45}, {-0.2, 0.15}}, ROOD, 0.2); s.lijn({{0.2, -0.45}, {0.2, 0.15}}, ROOD, 0.2); }},
	{"roep_kom", [](const Stift& s) { s.praat(); s.pijl({-0.5, -0.15}, {0.55, -0.15}, GROEN); }},
	{"roep_pas_op", [](const Stift& s) { s.praat(); s.lijn({{0.0, -0.55}, {0.0, -0.05}}, ROOD, 0.22); s.stip({0.0, 0.2}, 0.13, ROOD); }},
	{"roep_help", [](const Stift& s) { s.praat(); s.boog({0.0, -0.15}, 0.32, 0.0, PI * 2.0, ROOD, 0.22); }},
	{"roep_goed", [](const Stift& s) { s.praat(); s.vlak({{0.0, 0.3}, {-0.45, -0.18}, {-0.36, -0.46}, {-0.12, -0.46}, {0.0, -0.28}, {0.12, -0.46}, {0.36, -0.46}, {0.45, -0.18}}, 1.0, {0.0, 0.0}, ROOD); }},
	{"roep_ja", [](const Stift& s) { s.praat(); s.lijn({{-0.4, -0.15}, {-0.1, 0.15}, {0.42, -0.45}}, GROEN, 0.2); }},
	{"roep_nee", [](const Stift& s) { s.praat(); s.lijn({{-0.3, -0.45}, {0.3, 0.15}}, ROOD, 0.2); s.lijn({{0.3, -0.45}, {-0.3, 0.15}}, ROOD, 0.2); }},
	{"instappen", [](const Stift& s) { s.mens({0.4, 0.0}); s.pijl({-0.95, 0.1}, {-0.1, 0.1}, GEEL); }},
	{"stuurwiel", [](const Stift& s) {
		s.boog({0.0, 0.0}, 0.55, 0.0, 2.0 * PI, W);
		for (int i = 0; i < 4; i++) {
			const P u = P{std::cos(i * PI * 0.25), std::sin(i * PI * 0.25)} * 0.78;
			s.lijn({P{0.0, 0.0} - u, u}, W, 0.09);
		} }},
	{"gebruiken", [](const Stift& s) {      // een deur met een klink
		s.vlak({{-0.5, -0.85}, {0.5, -0.85}, {0.5, 0.85}, {-0.5, 0.85}});
		s.stip({0.28, 0.05}, 0.15, GEEL); }},
	{"uitstappen", [](const Stift& s) { s.mens({-0.4, 0.0}); s.pijl({0.1, 0.1}, {0.95, 0.1}, GEEL); }},
};

}  // namespace

void wiel_icoon(Doek& d, const std::string& icoon, double x, double y, double straal) {
	const auto i = ICONEN.find(icoon);
	if (i != ICONEN.end()) i->second({d, x, y, straal});
}

bool heeft_icoon(const std::string& icoon) { return ICONEN.count(icoon) > 0; }

}  // namespace vletspel
