// Het lijf van de schipper als hij loopt, rent, springt, bukt of zwemt. Bron/te_voet.json en te_voet.bin komen uit gereedschap/export/te_voet.gd.
#pragma once
#include <array>
#include <cstdint>
#include <memory>
#include <string>
#include <vector>

#include "gebaren.h"

namespace vletspel {

struct LijfStand {
	enum Soort { GANG, SPRONG, LANDEN, ZWEM, TREK, DUW, SCHUUR, KWAST, ZIT, ZWAAI, CRAWL_NR, JUICH, LAATSTE = JUICH } soort = GANG;      // GANG: stilstaan, lopen en rennen, dat hangt van de vaart af. TREK aan een touw, DUW tegen de kar, ZIT op een bank. CRAWL_NR kiest hij zelf
	double vaart = 0.0, buk = 0.0;      // bij TREK is buk hoe hard hij trekt, 0..1; bij SCHUUR en KWAST 1 = aan de werkbank, 0 = tegen een romp
	bool praat = false;      // hij staat bij iemand
};

/// Waar zijn handen een touw vasthouden, in zijn eigen assen.
struct Greep { std::array<double, 3> voor{}, achter{}; };

/// Aan welk bot elk bot vastzit; een ouder staat altijd eerder.
constexpr int MENS_BOTTEN = 27, OUDER[MENS_BOTTEN] = {0, 0, 1, 2, 0, 4, 5, 0, 7, 8, 9, 10, 11, 12, 13, 12, 15, 8, 17, 8, 19, 20, 21, 22, 23, 22, 25};

/// Wat iemand die zit doet naast zijn houding, in rad en in de assen van de boot (x boeg, y omhoog, z stuurboord).
struct Leven {
	double leun = 0.0;                  // met zijn romp naar stuurboord
	double buig = 0.0;                  // naar de boeg
	double adem = 0.0;                  // borst op en neer
	double kijk = 0.0, op = 0.0;        // hoofd naar links en omhoog, vanaf waar het in de houding heen wijst
	double los = 0.7;                   // hoeveel van zijn eigen bewegingen zijn romp en hoofd laten zien
	double dt = 0.0;                    // s sinds het vorige beeld, voor wat hij uit zichzelf doet
	bool houdt[2] = {true, true};       // zijn linker- en rechterhand houden iets vast; ligt een vrije hand op zijn been, dan mag die krabben of wijzen
	double rustig = 0.0;                // 1: geen gebaren, hij heeft zijn handen zo nodig
	double voet[2][3] = {};             // m, links en rechts: hoe ver zijn voet verder naar voren, naar buiten en omhoog staat
	double hand[2] = {};                // m: hoe ver een hand op zijn been verder naar zijn knie ligt
};

/// Een houding op een andere plek: hoe iemand die zit van zijn bank komt, bukt en iets anders vastpakt (lijf_verzet.cpp). In de assen van de boot.
struct Verzet {
	double schuif[3] = {};              // m, zijn heupen
	double draai = 0.0;                 // rad naar links, met zijn hele lijf
	double buk = 0.0;                   // rad voorover, met zijn hoofd mee
	double kop = 0.0;                   // rad naar links, alleen zijn hoofd en nek
	double enkel[2][3] = {};            // waar zijn enkels komen
	struct Hand {
		double f = 0.0;                                // 0: hij ligt zoals in de houding, op zijn been of bij zijn lijf; 1: op plek
		std::array<double, 3> plek{};                  // van zijn handpalm
		double knik = 0.0;                             // 0: zijn elleboog wijst heen waar hij in de houding wees, 1: opzij en omlaag; voor als die houding ver weg is
		double (*was)[3] = nullptr;                    // waar zijn elleboog het vorige beeld heen wees; daar draait hij rustig vandaan, een stuk mee per beeld
		double mee = 1.0;
		const std::vector<float>* zoals = nullptr;     // in welke houding deze hand dat vastheeft: zo staan zijn hand en vingers
		bool vingers = false;                          // alleen zijn vingers zoals daar, zijn hand blijft zoals hij was
	} hand[2];
};

class Lijf {
public:
	struct Deel {
		std::string materiaal;
		int punten = 0, hoeken = 0;
	};
	std::vector<Deel> delen;

	/// Leeg als het lukte, anders welk bestand niet klopt.
	std::string lees(const std::string& json, const std::string& bin);
	/// Hoe echte mensen staan en zitten (gebaren.h); zonder dit beweegt iedereen hetzelfde. Leeg als het lukte.
	std::string lees_gebaren(const std::string& json, const std::string& bin);
	/// Wie dit is: elk zaad beweegt anders. 0: alleen de vaste bewegingen.
	void word(uint32_t zaad) { gewoonte.word(zaad); }
	/// Een beeld verder. Van de ene naar de andere soort beweging vloeit hij in 0,22 s over.
	void volg(double dt, const LijfStand& wil);

	/// In zijn eigen assen: x = waar hij heen kijkt, y omhoog, voeten op 0. x, y, z per punt.
	/// De huid wordt pas gemaakt als je erom vraagt: dat is verreweg het meeste werk, en niet iedereen is in beeld.
	const std::vector<float>& punten() const { if (oud) vorm(); return plek; }
	const std::vector<float>& normalen() const { if (oud) vorm(); return normaal; }
	/// Hoe elk bot staat ten opzichte van rust: per bot twaalf getallen, drie haakse assen en het nulpunt. Voor een model met skelet.
	const std::vector<float>& stand_nu() const { return nu; }
	const std::vector<float>& uv() const { return vast->plaatje; }
	/// Waar zijn rechterhand iets vasthoudt, in dezelfde assen.
	std::array<double, 3> hand() const;
	/// Meteen na volg, bij TREK: allebei zijn handen op het touw dat aan zijn rechterkant (kant 1) of linkerkant (-1) langs hem loopt (lijf_greep.cpp).
	Greep grijp(double kant);
	/// Meteen na volg, bij SCHUUR en KWAST: zijn rechterhand komt op deze plek, en zijn linker als die erbij staat, en zo nodig leunt hij erheen (lijf_verzet.cpp). Geeft hoe ver hij er al is, 0..1; dat gaat met hoe lang hij al bezig is, of met f.
	double werk_op(const std::array<double, 3>& rechts, const std::array<double, 3>* links = nullptr, double f = -1.0);
	/// Meteen na volg, als hij stilstaat: hij gaat op zijn hurken (f 0..1), met zijn handen op deze plekken.
	void hurk(double f, const std::array<double, 3>& links, const std::array<double, 3>& rechts);
	/// Meteen na volg: hij kijkt zo ver naar links en omhoog (rad), met zijn nek mee.
	void kijk(double links, double op);
	/// In plaats van volg: hij zit in deze houding (27 x 12, uit aan_boord.bin) en leeft daar een beetje in. Zijn handen blijven waar ze zijn (lijf_zit.cpp).
	void zit(const std::vector<float>& houding, const Leven& doet);
	/// Meteen na zit: hij zwaait met zijn linker- of rechterhand (0, 1), t s nadat hij begon. sterk: 0..1, om er eerder mee op te houden. Geeft hoe lang het duurt (lijf_groet.cpp).
	double groet(int kant, double t, uint32_t wie, double sterk = 1.0);
	/// Hetzelfde voor juichen of klappen, met de handen die vrij zijn.
	double juich(const bool (&vrij)[2], double t, uint32_t wie);
	/// Meteen na zit: zijn handen gaan een stuk f (0..1) naar deze plekken en sluiten zich zoals in greep, links en rechts.
	void houd(double f, const std::array<double, 3> (&handen)[2], const std::vector<float>* const (&greep)[2]);
	/// Meteen na volg of zit: voor dit beeld deze houding, die iemand anders uitrekende.
	void zet(const std::vector<float>& houding) { onthoud(); nu = houding; oud = true; }
	/// Een houding tussen twee andere in (f van 0 tot 1), waarbij elk gewricht blijft kloppen: armen draaien, ze worden nooit korter.
	std::vector<float> tussen(const std::vector<float>& a, const std::vector<float>& b, double f) const;
	/// De houding met zijn heupen, voeten en handen ergens anders; alle gewrichten blijven kloppen.
	std::vector<float> verzet(const std::vector<float>& houding, const Verzet& v);
	/// Waar zijn handpalm (0 links, 1 rechts) en zijn enkel in een houding zijn, en het midden tussen zijn heupgewrichten.
	std::array<double, 3> palm_in(const std::vector<float>& houding, int kant) const;
	std::array<double, 3> enkel_in(const std::vector<float>& houding, int kant) const;
	std::array<double, 3> heup_in(const std::vector<float>& houding) const;
	std::array<double, 3> hoofd_in(const std::vector<float>& houding) const;      // het midden van zijn hoofd
	/// Hoe ver hij in een houding achterover zit, rad.
	double achterover(const std::vector<float>& houding) const;
	/// Waar zijn gezicht heen wijst, in de assen van de houding.
	std::array<double, 3> gezicht() const;
	/// Het midden van zijn hand in rust: 0 links, 1 rechts.
	const std::array<double, 3>& handpalm(int kant) const { return arm[kant].palm; }
	/// Zijn polsgewricht in rust.
	const std::array<double, 3>& pols(int kant) const { return arm[kant].pols; }
	/// Het bot van zijn hand; de vier van zijn vingers komen erachter.
	int handbot(int kant) const { return arm[kant].hand; }
	/// Wat hij doet: LijfStand::Soort, of 10 als hij crawlt.
	int doet() const { return soort; }
	/// Hoe ver zijn benen in hun rondje zijn, 0..1.
	double rondje() const { return fase; }
	const std::vector<int32_t>& driehoeken() const { return vast->hoeken; }      // per deel geteld vanaf 0, volgorde zoals Godot

private:
	void arm_uit(const std::vector<float>& zo, int kant, double f);
	enum Naam { STAAN, WANDEL, STAP, JOG, REN, CRAWL, TRAPPEL, IN_LUCHT, NEER, BUK, SLUIP, HANG, TREKT, STEUN, DUWT, SCHUUR_BANK, SCHUUR_BOOT, KWAST_BANK, KWAST_BOOT, ZITTEN, ZWAAIEN, KLEMMEN };
	struct Klem {
		int eerste = 0, beelden = 0;
		double duur = 1.0, meter = 0.0;      // s en m per rondje
	};
	using Botten = std::vector<float>;      // per bot twaalf getallen: drie assen en het nulpunt
	Klem klem[KLEMMEN];
	int botten = 0, palm_bot = 0;
	std::array<double, 3> palm{};
	struct Vast {      // voor iedereen gelijk
		std::vector<float> rust, rust_n, plaatje, midden;      // midden: per bot het midden van zijn huid in rust
		std::vector<uint8_t> bot, gewicht;      // vier per punt
		std::vector<int32_t> hoeken;
		std::vector<float> standen;             // alle beeldjes achter elkaar
	};
	std::shared_ptr<const Vast> vast = std::make_shared<Vast>();
	float maat = 1.0f;                      // hoe groot de standen de rusthouding maken
	mutable std::vector<float> plek, normaal;
	mutable bool oud = true;                // de botten zijn verder dan de huid
	Botten zonder;                          // nu zoals volg hem gaf, dus zonder kijk en hurk; leeg als die er niet waren
	void onthoud() { if (zonder.empty()) zonder = nu; }
	Botten nu, van, begin;                  // begin: hoe de nieuwe beweging begon
	double tijd = 0.0, fase = 0.0, over = 1.0;
	double keek = 0.0, keek_om = -9.0;      // rad en s: hoever hij opzij keek, en wanneer
	int soort = -1;
	std::shared_ptr<const Gebaren> gebaren;
	Gewoonte gewoonte;
	double loopt = 0.0;                     // m/s, wat vloeiender dan de vaart die hij krijgt
	double staat = 1.0;                     // 1: hij staat stil, 0: hij loopt
	double bezig[2] = {};                   // hoe ver elke hand zittend met een gebaar bezig is
	double mag = 1.0;                       // hoeveel zijn romp mag bewegen zonder dat zijn handen loslaten
	double op_been[2] = {-1.0, -1.0};       // 1: die hand ligt op zijn been, 0: hij houdt iets vast; -1: nog niet bekend
	bool leeft() const { return gebaren && gewoonte.leeft(); }
	void uit_zichzelf(double dt, double buiten, double rustig, const bool (&vrij)[2], double (&los)[2]);

	void pak(Botten& uit, Naam k, double f) const;
	std::vector<float> vingers() const;
	double gang(Botten& uit, double v, double dt, bool praat);      // geeft hoeveel rondjes per meter
	static void meng(Botten& a, const Botten& b, double w);
	void recht();
	struct Arm {
		int hand = 0;                        // het bot; onderarm en bovenarm zitten er vlak voor, de vingers erachter
		bool er = false;
		std::array<double, 3> schouder{}, elleboog{}, pols{}, palm{};      // in rust
	} arm[2];                               // links, rechts
	std::array<double, 3> gewricht(int a, int c) const;
	std::vector<std::array<double, 3>> scharnier;      // per bot waar het aan zijn ouder vastzit, in rust
	void zoek_gewrichten();
	std::array<double, 3> buig(int bot, const std::array<double, 3>& begin, const std::array<double, 3>& knik, const std::array<double, 3>& eind, std::array<double, 3> naar, double zak, const std::array<double, 3>* knikt = nullptr);
	std::array<double, 3> buig_arm(int kant, std::array<double, 3> naar);
	void zet_voet(int kant, const double (&erbij)[3]);
	std::array<double, 3> reik(int kant, const std::array<double, 3>& doel);
	void blijf_erbij(double dt, const std::vector<float>& houding, const bool (&houdt)[2]);
	void vloei(double f);
	void vorm() const;
};

}  // namespace vletspel
