// -routefoto: foto's langs de vaarroute, en van het schutten in allebei de sluizen.
#include "VletPawn.h"

#include "Misc/CommandLine.h"
#include "Misc/Parse.h"
#include "VletHulp.h"

/// -routefoto: legt de vlet op een paar plekken langs de vaarroute en maakt daar foto's. Elke plek duurt 8 s, dan zijn de plaatjes scherp geladen.
void AVletPawn::RouteFotos(float DeltaSeconds)
{
	static const bool bAvontuur = FParse::Param(FCommandLine::Get(), TEXT("avontuursluisfoto"));
	if (bAvontuur) return AvontuurSluisFotos(DeltaSeconds);
	struct FPunt { double X, Z, Koers, Graden, Hoogte, Afstand; const TCHAR* Naam; };      // graden: van welke kant de camera kijkt, 180 is van achteren
	static const FPunt Punten[] = {
		{ -791.0, 143.8, 294.0, 180.0, 0.30, 14.0, TEXT("route_1_voor_de_sluis") }, { -828.0, 127.3, 294.0, 150.0, 0.55, 14.0, TEXT("route_2_in_de_kolk") },
		{ -820.8, 129.1, 294.3, 8.0, 0.16, 9.0, TEXT("route_2_kijkers_op_de_brug") },
		{ -870.0, 118.0, 278.0, 15.0, 0.55, 14.0, TEXT("route_3_achter_de_sluis") }, { -1200.0, -283.0, 323.0, 180.0, 0.25, 14.0, TEXT("route_4_boezem") },
		{ -2800.0, -563.0, 259.0, 170.0, 0.25, 14.0, TEXT("route_5_schiekanaal") }, { -3440.0, -408.0, 235.0, 180.0, 0.35, 16.0, TEXT("route_6_bergsluis") },
		{ -3482.4, -391.3, 239.5, 150.0, 0.40, 14.0, TEXT("route_6_bergsluis_wachtplaats_boezem") }, { -3591.4, -322.5, 59.5, 210.0, 0.40, 14.0, TEXT("route_6_bergsluis_wachtplaats_schie") },
		{ -4600.0, 121.0, 289.0, 180.0, 0.25, 14.0, TEXT("route_7_schie") }, { -5324.0, 1558.0, 135.0, 180.0, 0.25, 14.0, TEXT("route_8_delfshaven") },
		{ -3794.0, 2918.0, 110.0, 180.0, 0.30, 16.0, TEXT("route_9_coolhaven") },
	};
	constexpr double PER_PLEK = 8.0, BEGIN = 20.0, SCHUT_DUUR = 72.0;
	WalIn = vletspel::Invoer();
	const double Toen = ProefWacht;
	ProefWacht += DeltaSeconds;
	const auto Nu = [&](double Tijd) { return Toen < Tijd && ProefWacht >= Tijd; };
	const auto Kijk = [this](double Graden, double Hoogte, double Afstand)
	{
		const vletspel::Houding B = Spel->vaartuig();
		KijkRichting = FMath::Atan2(-B.x.z, B.x.x) + FMath::DegreesToRadians(Graden);
		KijkHoogte = Hoogte;
		KijkAfstand = Afstand;
		KijkRust = 0.0;
	};
	const int32 Aantal = static_cast<int32>(UE_ARRAY_COUNT(Punten));
	const double Klaar = BEGIN + PER_PLEK * Aantal;
	for (int32 I = 0; I < Aantal; I++)
	{
		const FPunt& P = Punten[I];
		const double Van = BEGIN + PER_PLEK * I;
		if (Nu(Van)) Spel->zet_start(P.X, P.Z, P.Koers);
		if (ProefWacht >= Van) Kijk(P.Graden, P.Hoogte, P.Afstand);
		if (Nu(Van + PER_PLEK - 0.5)) Foto(P.Naam);
	}
	// schutten: tegen de kade met de neus naar de dichte deur, vastmaken en dan op de knop (zoals spel/test_sluis.cpp)
	struct FSchut { double X, Z, Koers; const TCHAR* Naam; };
	static const FSchut Sluizen[] = { { -820.8, 129.1, 294.3, TEXT("sluis_kralingen") }, { -3526.2, -349.0, 239.5, TEXT("sluis_berg") } };
	struct FMoment { double Tijd, Graden, Hoogte, Afstand; const TCHAR* Naam; };      // s na het neerleggen
	static const FMoment Beeld[] = { { 11.0, 180.0, 0.35, 9.0, TEXT("a_vast") }, { 27.0, 165.0, 0.28, 8.0, TEXT("b_water_stroomt") }, { 34.0, 20.0, 0.45, 11.0, TEXT("c_halverwege") },
		{ 43.0, 90.0, 0.75, 13.0, TEXT("d_vol") }, { 62.0, 180.0, 0.35, 11.0, TEXT("e_deuren_open") } };
	for (int32 S = 0; S < 2; S++)
	{
		const double Van = Klaar + SCHUT_DUUR * S;
		if (Nu(Van)) Spel->zet_start(Sluizen[S].X, Sluizen[S].Z, Sluizen[S].Koers);
		if (Nu(Van + 0.5)) WalIn.hijs_groot = WalIn.hijs_fok = true;
		if (Nu(Van + 8.0)) WalIn.vastmaken = true;
		if (Nu(Van + 12.0)) WalIn.sluis = true;
		for (int32 I = static_cast<int32>(UE_ARRAY_COUNT(Beeld)) - 1; I >= 0; I--)
		{
			if (ProefWacht < Van + Beeld[I].Tijd - 6.0) continue;
			if (ProefWacht < Van + Beeld[I].Tijd + 0.5) Kijk(Beeld[I].Graden, Beeld[I].Hoogte, Beeld[I].Afstand);
			if (Nu(Van + Beeld[I].Tijd))
			{
				Foto(*FString::Printf(TEXT("%s_%s"), Sluizen[S].Naam, Beeld[I].Naam));
				UE_LOG(LogVlet, Display, TEXT("%s %s: water op %.2f m, vast %d"), Sluizen[S].Naam, Beeld[I].Naam, Spel->waterhoogte(Sluizen[S].X, Sluizen[S].Z), Spel->meters().vast ? 1 : 0);
			}
			break;
		}
	}
	// en in het donker: branden de lichtmasten?
	const double Donker = Klaar + SCHUT_DUUR * 2.0;
	if (Nu(Donker))
	{
		ZetDag(3);
		Spel->zet_start(Sluizen[0].X, Sluizen[0].Z, Sluizen[0].Koers);
	}
	if (ProefWacht >= Donker) Kijk(165.0, 0.30, 11.0);
	if (Nu(Donker + PER_PLEK - 0.5)) Foto(TEXT("sluis_kralingen_f_donker"));
	if (Nu(Donker + PER_PLEK + 1.0))
	{
		UE_LOG(LogVlet, Display, TEXT("Foto's van de vaarroute klaar, gemiddeld %.1f fps"), Fps);
		Stoppen();
	}
}
