// De sluizen van de vaarroute: deurbladen en lampen neerzetten waar het spel zegt dat ze staan, en foto's van de route.
#include "VletPawn.h"

#include "Components/StaticMeshComponent.h"
#include "VletHulp.h"

/// Per kant van een sluis twee deurbladen, twee groene en twee rode lampen, in die volgorde.
void AVletPawn::MaakSluis()
{
	for (const vletspel::SluisKant& K : Spel->sluisdeuren())
	{
		const FString Blad = FString::Printf(TEXT("sluis_deur_%d"), K.sluis);
		for (int32 I = 0; I < 6; I++)
		{
			UStaticMeshComponent* Deel = MaakModel(I < 2 ? *Blad : I < 4 ? TEXT("sluis_lamp_groen") : TEXT("sluis_lamp_rood"), I < 2);
			Deel->SetUsingAbsoluteLocation(true);
			Deel->SetUsingAbsoluteRotation(true);
			Deel->SetUsingAbsoluteScale(true);
			if (I >= 2) Deel->SetWorldLocation(Plek(K.lamp[I % 2]));
			SluisDelen.Add(Deel);
		}
	}
}

void AVletPawn::TekenSluis()
{
	if (SluisDelen.IsEmpty()) return;
	const std::vector<vletspel::SluisKant>& Kanten = Spel->sluisdeuren();
	for (int32 Nr = 0; Nr < static_cast<int32>(Kanten.size()); Nr++)
	{
		const vletspel::SluisKant& K = Kanten[Nr];
		for (int32 I = 0; I < 2; I++)
		{
			SluisDelen[Nr * 6 + I]->SetWorldLocationAndRotation(Plek(K.scharnier[I]), FRotator(0.0, -FMath::RadiansToDegrees(K.draai[I]), 0.0));
			SluisDelen[Nr * 6 + 2 + I]->SetVisibility(K.groen);
			SluisDelen[Nr * 6 + 4 + I]->SetVisibility(!K.groen);
		}
	}
}

/// -routefoto: legt de vlet op een paar plekken langs de vaarroute en maakt daar foto's. Elke plek duurt 8 s, dan zijn de plaatjes scherp geladen.
void AVletPawn::RouteFotos(float DeltaSeconds)
{
	struct FPunt { double X, Z, Koers, Graden, Hoogte, Afstand; const TCHAR* Naam; };      // graden: van welke kant de camera kijkt, 180 is van achteren
	static const FPunt Punten[] = {
		{ -791.0, 143.8, 294.0, 180.0, 0.30, 14.0, TEXT("route_1_voor_de_sluis") }, { -828.0, 127.3, 294.0, 150.0, 0.55, 14.0, TEXT("route_2_in_de_kolk") },
		{ -870.0, 118.0, 278.0, 15.0, 0.55, 14.0, TEXT("route_3_achter_de_sluis") }, { -1200.0, -283.0, 323.0, 180.0, 0.25, 14.0, TEXT("route_4_boezem") },
		{ -2800.0, -563.0, 259.0, 170.0, 0.25, 14.0, TEXT("route_5_schiekanaal") }, { -3440.0, -408.0, 235.0, 180.0, 0.35, 16.0, TEXT("route_6_bergsluis") },
		{ -4600.0, 121.0, 289.0, 180.0, 0.25, 14.0, TEXT("route_7_schie") }, { -5324.0, 1558.0, 135.0, 180.0, 0.25, 14.0, TEXT("route_8_delfshaven") },
		{ -3794.0, 2918.0, 110.0, 180.0, 0.30, 16.0, TEXT("route_9_coolhaven") },
	};
	constexpr double PER_PLEK = 8.0, BEGIN = 20.0, SCHUTTEN = 12.0;
	WalIn = vletspel::Invoer();
	const double Toen = ProefWacht;
	ProefWacht += DeltaSeconds;
	const auto Nu = [&](double Tijd) { return Toen < Tijd && ProefWacht >= Tijd; };
	const int32 Aantal = static_cast<int32>(UE_ARRAY_COUNT(Punten));
	const double Klaar = BEGIN + PER_PLEK * Aantal;
	for (int32 I = 0; I <= Aantal; I++)      // de laatste keer weer in de kolk, om te schutten
	{
		const FPunt& P = Punten[I < Aantal ? I : 1];
		const double Van = BEGIN + PER_PLEK * I;
		if (Nu(Van)) Spel->zet_start(P.X, P.Z, P.Koers);
		if (ProefWacht >= Van)
		{
			const vletspel::Houding B = Spel->vaartuig();
			KijkRichting = FMath::Atan2(-B.x.z, B.x.x) + FMath::DegreesToRadians(P.Graden);
			KijkHoogte = P.Hoogte;
			KijkAfstand = P.Afstand;
			KijkRust = 0.0;
		}
		if (I < Aantal && Nu(Van + PER_PLEK - 0.5)) Foto(P.Naam);
	}
	if (Nu(Klaar + 0.5)) WalIn.hijs_groot = WalIn.hijs_fok = true;      // zonder zeilen blijft hij in het midden liggen
	if (Nu(Klaar + 1.0)) WalIn.sluis = true;
	if (Nu(Klaar + SCHUTTEN)) Foto(TEXT("route_10_schutten"));
	if (Nu(Klaar + SCHUTTEN + 2.0))
	{
		UE_LOG(LogVlet, Display, TEXT("Foto's van de vaarroute klaar, gemiddeld %.1f fps, water in de sluis op %.2f m"), Fps, Spel->waterhoogte(-828.0, 127.3));
		Stoppen();
	}
}
