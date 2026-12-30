// De schipper aan wal: tekenen, en de toetsen om te lopen. Waar hij is en hoe hij beweegt rekent de zeilkern uit (vlet_wal.cpp, wal/).
#include "VletPawn.h"

#include "Components/MeshComponent.h"
#include "VletHulp.h"

void AVletPawn::MaakLoper()
{
	LeesMens();
	Schipper = MaakMens();
	KleedZeiler(Schipper, Spel->profiel().zeiler);
	Schipper->SetVisibility(false);
}

void AVletPawn::TekenLoper()
{
	const bool bNu = Spel->te_voet() && Spel->meters().mee_motor < 0;      // wie meevaart staat bij de mensen van die boot
	Schipper->SetVisibility(bNu && !Spel->meters().in_kajuit && !Spel->klus().bezig && Stand != ECamera::AanBoord);      // niet als je door zijn ogen kijkt
	if (bNu != bTeVoet)
	{
		// net uit- of ingestapt: de camera erachter, dichterbij als je loopt
		bTeVoet = bNu;
		bKijkKlaar = false;
		KijkAfstand = VaartuigAfstand();
	}
	if (!bNu) return;
	BeweegMens(Schipper, Spel->lijf());
	// koers 0 = noord en met de klok mee; zijn model kijkt langs x, het oosten
	Schipper->SetWorldLocationAndRotation(Plek(Spel->loper()), FRotator(0.0, FMath::RadiansToDegrees(Spel->loper_koers()) - 90.0, 0.0));
}

void AVletPawn::LeesLopen(vletspel::Invoer& In) const
{
	using namespace vletspel;
	In.lopen.vooruit = Houdt(LOOP_VOOR) - Houdt(LOOP_ACHTER);
	In.lopen.opzij = Houdt(LOOP_RECHTS) - Houdt(LOOP_LINKS);
	In.lopen.kijk = Stand == ECamera::Boven ? -UE_DOUBLE_HALF_PI : KijkRichting;      // van boven is vooruit het noorden
	In.lopen.rennen = Houdt(RENNEN) > 0.0;
	In.lopen.bukken = Houdt(BUKKEN) > 0.0;
	In.lopen.springen = Drukt(SPRINGEN);
	In.gebruiken = Drukt(GEBRUIKEN);
	In.gebruiken_houd = Houdt(GEBRUIKEN) > 0.0;
	In.in_uit = Drukt(IN_UIT);
	In.vastmaken = Drukt(VASTMAKEN);
	In.vast_houd = Houdt(VASTMAKEN) > 0.0;
	In.kies = (Drukt(KIES_VOLGENDE) ? 1 : 0) - (Drukt(KIES_VORIGE) ? 1 : 0);      // met een tros in de hand een andere paal
	In.strak = Houdt(LIJN_STRAK) - Houdt(LIJN_LOS);
	In.slepen = Drukt(SLEPEN);
	In.opnieuw = Drukt(OPNIEUW_TOETS);
	LeesKlus(In);
}

/// -walfoto: legt aan bij Maasgroep 18, stapt uit, zwemt een stukje, en loopt en rent naar het terrein. Dezelfde punten als in wal/test_wal.cpp.
/// In Harderhaven: van de Whaly aan de grote steiger over het klinkerpad naar het gras. Dezelfde punten als in spel/test_harderhaven.cpp.
void AVletPawn::WalFotos(float DeltaSeconds)
{
	struct FPunt { double X, Z; bool bRen; double FotoBij; const TCHAR* Naam; };      // FotoBij: s nadat hij naar dit punt vertrok
	static const FPunt Plas[] = {
		{ -526.0, -62.0, false, 0.9, TEXT("wal_2_zwemmen") }, { -532.8, -61.0, false, 0.0, nullptr }, { -531.5, -65.6, false, 0.0, nullptr },
		{ -545.0, -72.2, false, 3.0, TEXT("wal_3_lopen") }, { -558.0, -79.0, true, 1.2, TEXT("wal_4_rennen") }, { -566.0, -78.0, true, 0.0, nullptr },
		{ -576.0, -79.0, false, 4.0, TEXT("wal_5_terrein") },
		// de scouts aan wal: bij de vuurplaats, voor de hal en aan de picknicktafel
		{ -570.3, -77.7, false, 2.5, TEXT("wal_6_vuurplaats") }, { -567.0, -67.5, true, 0.0, nullptr }, { -567.8, -65.7, false, 0.0, nullptr },
		{ -573.5, -62.8, false, 1.5, TEXT("wal_7_kletsen") }, { -575.6, -58.2, true, 0.0, nullptr }, { -579.7, -59.0, true, 0.0, nullptr },
		{ -592.4, -64.7, true, 0.0, nullptr }, { -596.8, -67.2, false, 1.5, TEXT("wal_8_picknicktafel") },
	};
	static const FPunt Zeilschool[] = {
		{ -362.8, -431.2, false, 3.0, TEXT("wal_3_lopen") }, { -370.3, -428.0, true, 1.2, TEXT("wal_4_rennen") }, { -384.0, -420.0, true, 0.0, nullptr },
		{ -383.5, -437.0, false, 5.0, TEXT("wal_5_terrein") },
	};
	const TArrayView<const FPunt> Route = Gebied == 0 ? MakeArrayView(Plas) : MakeArrayView(Zeilschool);
	WalIn = vletspel::Invoer();
	const double Toen = ProefWacht;
	ProefWacht += DeltaSeconds;
	const auto Nu = [&](double Tijd) { return Toen < Tijd && ProefWacht >= Tijd; };
	if (Gebied == 0)      // eerst een rif erin en eruit, dan een stukje wrikken en daarna weer hijsen
	{
		if (Nu(6.0)) WalIn.rif = true;
		if (Nu(9.0)) Foto(TEXT("wal_0_reven"));
		if (Nu(9.5)) WalIn.rif_stap = -1;
		if (Nu(14.0) || Nu(21.5)) WalIn.wrikken = true;
		WalIn.groot_trigger = ProefWacht > 17.5 && ProefWacht < 21.5 ? 1.0 : 0.0;
		if (Nu(21.0)) Foto(TEXT("wal_0_wrikken"));
		if (Nu(23.3)) Foto(TEXT("wal_0_hijsen"));
	}
	if (Nu(25.0) && Gebied > 0) Spel->neem_motorboot(2);      // de Whaly
	else if (Nu(25.0))
	{
		Spel->zet_start(-541.3, -73.7, 138.4);
		bKijkKlaar = false;
		WalIn.hijs_groot = WalIn.hijs_fok = true;
	}
	if (Gebied == 0 && ProefWacht > 27.0 && ProefWacht < 33.0) WalIn.vastmaken = Spel->meters().vast == 0 && Spel->meters().kan_vast == 1;
	if (Nu(33.5)) WalIn.in_uit = true;
	if (Nu(34.9)) Foto(TEXT("wal_0_over_het_boord"));
	if (Nu(36.0)) { Foto(TEXT("wal_1_uitgestapt")); ProefTijd = 0.0; ProefStap = 0; }
	if (ProefWacht < 36.5) return;
	if (ProefStap >= Route.Num() || ProefWacht > 140.0)
	{
		UE_LOG(LogVlet, Display, TEXT("Walfoto's klaar na %.0f s, bij punt %d van %d, te voet %d"), ProefWacht, ProefStap, Route.Num(), Spel->te_voet() ? 1 : 0);
		if (ProefWacht > 40.0) Stoppen();
		return;
	}
	const FPunt& P = Route[ProefStap];
	const Punt Hier = Spel->loper();
	const double DX = P.X - Hier.x, DZ = P.Z - Hier.z, Was = ProefTijd;
	ProefTijd = Gebied == 0 && ProefStap == 0 && !Spel->meters().zwemt ? 0.0 : ProefTijd + DeltaSeconds;      // de eerste foto pas als hij zwemt
	if (P.Naam && Was < P.FotoBij && ProefTijd >= P.FotoBij) Foto(P.Naam);
	if (FMath::Square(DX) + FMath::Square(DZ) < 0.25)
	{
		ProefStap++;
		ProefTijd = 0.0;
		return;
	}
	WalIn.lopen.vooruit = 1.0;
	WalIn.lopen.rennen = P.bRen;
	WalIn.lopen.kijk = FMath::Atan2(DZ, -DX);
	KijkRichting = WalIn.lopen.kijk + 0.7;      // schuin van achteren
	KijkRust = 0.0;
}
