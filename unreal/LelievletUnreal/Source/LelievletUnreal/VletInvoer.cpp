// Toetsen en muis. Welke toets bij een actie hoort staat in zeilkern/spel/toetsen.cpp; de controller komt erbij in VletPad.cpp.
#include "VletPawn.h"

#include "Engine/World.h"
#include "GameFramework/PlayerController.h"
#include "InputCoreTypes.h"
#include "VletHulp.h"

vletspel::Invoer AVletPawn::LeesInvoer(float DeltaSeconds)
{
	using namespace vletspel;
	Invoer In;
	LeesPaneel();
	In.roep_motorboot = Drukt(NAAR_MOTORBOOT);
	In.kaart = toets_van(KAART_TOETS) == toets_van(WIEL_TOETS) ? Paneel.drukt(KAART_TOETS) : Drukt(KAART_TOETS);      // op dezelfde toets: alleen een korte tik (spel/wiel_muis.cpp)
	In.wind_draai = Drukt(WIND_DRAAIEN) ? 1 : 0;      // in elke boot en te voet; in een les of wedstrijd ligt hij vast
	In.windkracht = (Drukt(WIND_MEER) ? 1 : 0) - (Drukt(WIND_MINDER) ? 1 : 0);
	In.roepen = Drukt(ROEPEN);
	In.sluis = Spel->meters().sluis_knop && Drukt(SLUIS_TOETS);
	bHoorn = false;
	if (Spel->aan_stuur() >= 0) LeesMotorboot(In);
	else if (Spel->te_voet()) LeesLopen(In);
	else LeesZeilen(In);
	LeesKijken(DeltaSeconds);
	LeesPad(DeltaSeconds, In);
	return In;
}

void AVletPawn::LeesZeilen(vletspel::Invoer& In) const
{
	using namespace vletspel;
	In.roer = Houdt(ROER_SB) - Houdt(ROER_BB);
	In.roer_midden = Houdt(ROER_MIDDEN) > 0.0;
	In.grootschoot = Houdt(GROOT_VIER) - Houdt(GROOT_AAN);
	In.fokkenschoot = Houdt(FOK_VIER) - Houdt(FOK_AAN);
	In.bemanning_voor = Houdt(BEM_VOOR) - Houdt(BEM_ACHTER);
	In.uitzitten = Houdt(UITZIT_SB) - Houdt(UITZIT_BB);
	In.piekeval = Houdt(PIEKEVAL_PLUS) - Houdt(PIEKEVAL_MIN);
	In.onderlijk = Houdt(ONDERLIJK_PLUS) - Houdt(ONDERLIJK_MIN);
	In.leioog = Houdt(LEIOOG_PLUS) - Houdt(LEIOOG_MIN);
	In.in_uit = Drukt(IN_UIT);
	In.fok_over = Drukt(FOK_OVER);
	In.zwaard = Drukt(ZWAARD_OP_NEER);
	In.hijs_groot = Drukt(HIJS_GROOT);
	In.hijs_fok = Drukt(HIJS_FOK);
	In.rif = Drukt(REVEN);
	In.stormfok = Drukt(STORMFOK_OM);
	In.stootwillen = Drukt(STOOTWILLEN);
	In.hozen = Drukt(HOZEN);
	In.wrikken = Drukt(WRIKKEN_OM);
	In.roeien = Drukt(ROEIEN_OM);
	In.vanzelf_uitzitten = Drukt(UITZIT_AUTO);
	In.vastmaken = Drukt(VASTMAKEN);
	In.vast_houd = Houdt(VASTMAKEN) > 0.0;
	In.slepen = Drukt(SLEPEN);
	In.opnieuw = Drukt(OPNIEUW_TOETS);
	In.scouts = Drukt(SCOUTS_OM);
	In.zet = Paneel.verschoven();
	In.oefenen = Drukt(OEFENEN);
	const std::pair<Actie, unsigned> Tonen[] = { { UITLEG_PIJLEN, TOON_PIJLEN }, { UITLEG_PUNTEN, TOON_PUNTEN }, { UITLEG_DRUK, TOON_DRUK }, { UITLEG_STROOM, TOON_STROOM }, { UITLEG_METEN, TOON_METEN }, { UITLEG_GRAFIEKEN, TOON_GRAFIEKEN } };
	for (const auto& [Welke, Wat] : Tonen)
	{
		const bool bSluis = Welke == UITLEG_GRAFIEKEN && In.sluis;      // zelfde toets: bij de sluis gaat die voor
		if (!bSluis && Drukt(Welke)) In.toon |= Wat;
	}
}

/// De schuiven en knoppen in beeld (zeilkern/spel/bedien_paneel.cpp). Dan is de muis te zien; naast het paneel draait hij nog steeds de camera.
void AVletPawn::LeesPaneel()
{
	const APlayerController* Speler = Cast<APlayerController>(GetController());
	int32 Breed = 0, Hoog = 0;
	if (Speler) Speler->GetViewportSize(Breed, Hoog);
	if (Hoog < 1) return;
	vletspel::BedienPaneel::Muis Muis;
	float X = -1.0f, Y = -1.0f;
	if (Speler->GetMousePosition(X, Y))
	{
		Muis = { X * 1080.0 / Hoog, Y * 1080.0 / Hoog, Speler->WasInputKeyJustPressed(EKeys::LeftMouseButton), Speler->IsInputKeyDown(EKeys::LeftMouseButton) };
	}
	if (PadStuur.wiel_met_muis()) Muis.klik = Muis.vast = false;      // die zijn dan voor het wiel
	Paneel.werk(Breed * 1080.0 / Hoog, true, Muis, Spel->meters());
	ZetMuis(Paneel.aan());
}

/// Wat aan boord en aan wal hetzelfde is: camera, menu, uitleg, geluid en dagdeel.
void AVletPawn::LeesKijken(float DeltaSeconds)
{
	const APlayerController* Speler = Cast<APlayerController>(GetController());
	if (!Speler) return;
	const int32 Waarin = Spel->aan_stuur() >= 0 ? 2 + Spel->aan_stuur() : Spel->te_voet() ? 1 : 0;
	bHulp = Hulp.volg(DeltaSeconds, Waarin, Drukt(vletspel::HULP_TOETS)) && !bProefvaart;
	if (Drukt(vletspel::DAGDEEL)) VolgendDagdeel();
	if (Drukt(vletspel::STIL))
	{
		bGeluid = !bGeluid;
		BerichtTekst = bGeluid ? TEXT("Geluid aan") : TEXT("Geluid uit");
		BerichtTijd = 2.5;
	}
	if (Drukt(vletspel::CAMERA_TOETS)) VolgendeCamera();
	if (Speler->WasInputKeyJustPressed(EKeys::Escape)) DrukMenu();

	if (Spel->klus().bezig || PadStuur.wiel_met_muis()) return;      // dan is de muis je hoofd (VletKlus.cpp), of wijst hij in het wiel

	// rondkijken: muis met een knop ingedrukt
	if ((Speler->IsInputKeyDown(EKeys::LeftMouseButton) && !Paneel.pakt()) || Speler->IsInputKeyDown(EKeys::RightMouseButton))
	{
		float X = 0.0f, Y = 0.0f;
		Speler->GetInputMouseDelta(X, Y);
		double Opzij = X, Op = Y;
		vletspel::kijk_maat(Opzij, Op);
		KijkRichting -= Opzij * 0.03;
		KijkHoogte += (KijktOmhoog() ? 1.0 : -1.0) * Op * 0.02;
		KijkRust = 0.0;
	}
	KlemKijken();
	if (Speler->WasInputKeyJustPressed(EKeys::MouseScrollUp)) KijkAfstand *= 0.9;
	if (Speler->WasInputKeyJustPressed(EKeys::MouseScrollDown)) KijkAfstand *= 1.11;
	KijkAfstand = FMath::Clamp(KijkAfstand, Spel->te_voet() ? 2.5 : 5.0, 60.0);
}

/// Aan boord door zijn eigen ogen telt KijkHoogte omhoog; anders is het hoe hoog de camera staat, en kijk je dus omlaag als hij stijgt.
bool AVletPawn::KijktOmhoog() const
{
	return Stand == ECamera::AanBoord && !Spel->te_voet();
}

/// Door je eigen ogen kun je bijna recht omhoog en omlaag kijken; een camera om je heen gaat niet onder het water door.
void AVletPawn::KlemKijken()
{
	const bool bOgen = Stand == ECamera::AanBoord;
	KijkHoogte = FMath::Clamp(KijkHoogte, bOgen ? -1.3 : -0.35, 1.3);
}

void AVletPawn::VolgendeCamera()
{
	Stand = static_cast<ECamera>((static_cast<uint8>(Stand) + 1) % static_cast<uint8>(ECamera::Aantal));
	bKijkKlaar = false;
	const TCHAR* Namen[] = { TEXT("Camera: volgen"), TEXT("Camera: vrij"), TEXT("Camera: door je eigen ogen"), TEXT("Camera: van boven") };
	BerichtTekst = Namen[static_cast<uint8>(Stand)];
	BerichtTijd = 2.5;
}

void AVletPawn::DrukMenu()
{
	if (Spel->in_les() || Spel->oefent()) Spel->pauzeer_les();
	else OpenMenu();
}
