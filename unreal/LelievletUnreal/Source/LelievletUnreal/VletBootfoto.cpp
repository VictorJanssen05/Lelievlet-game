// -bootfoto: de zeilen, de bakke fok, lak en hout van dichtbij, een rif, en elke vlag bij weinig en bij veel wind. Ook met -harderhaven.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "VletHulp.h"

namespace
{
	constexpr double BEGIN = 20.0, VLAGGEN = 62.0, PER_VLAG = 4.0;      // s
	constexpr int32 RONDES = 2;
}

void AVletPawn::BootFotos(float DeltaSeconds)
{
	WalIn = vletspel::Invoer();
	const double Toen = ProefWacht;
	ProefWacht += DeltaSeconds;
	const auto Nu = [&](double Tijd) { return Toen < Tijd && ProefWacht >= Tijd; };
	const double T = ProefWacht;
	if (Nu(BEGIN)) { BeginPlek(); Spel->zet_windkracht(4.0); }
	if (T < BEGIN) return;
	WalIn.automaat = true;
	WalIn.koers_doel = Spel->meters().wind_uit + 75.0;
	struct FBlik { double Tot, Graden, Hoogte, Afstand; const TCHAR* Naam; };      // graden: van welke kant de camera kijkt, 180 is van achteren
	static const FBlik Blikken[] = {
		{ 28.0, 90.0, 0.10, 7.5, TEXT("boot_1_zeilen_bakboord") }, { 31.0, 270.0, 0.10, 7.5, TEXT("boot_2_zeilen_stuurboord") },
		{ 34.0, 155.0, 0.20, 5.0, TEXT("boot_3_achterlijk") }, { 40.0, 35.0, 0.25, 6.0, TEXT("boot_4_fok_bak") },
		{ 43.0, 300.0, 0.30, 6.0, TEXT("boot_5_fok_bak_andere_kant") }, { 48.0, 75.0, 0.12, 3.2, TEXT("boot_6_lak") },
		{ 51.0, 200.0, 0.75, 3.0, TEXT("boot_7_hout") }, { 60.0, 80.0, 0.12, 7.5, TEXT("boot_8_rif") },
	};
	WalIn.fok_over = Nu(34.5) || Nu(43.5);
	WalIn.rif_stap = Nu(51.5) ? 2 : 0;
	const vletspel::Houding B = Spel->vaartuig();
	Stand = ECamera::Vrij;
	KijkRust = 0.0;
	for (const FBlik& P : Blikken)
	{
		if (Toen >= P.Tot) continue;
		KijkRichting = FMath::Atan2(-B.x.z, B.x.x) + FMath::DegreesToRadians(P.Graden);
		KijkHoogte = P.Hoogte;
		KijkAfstand = P.Afstand;
		if (Nu(P.Tot)) Foto(P.Naam);
		break;
	}
	const int32 Aantal = static_cast<int32>(Spel->vlaggen().size());
	for (int32 Nr = 0; Nr < Aantal * RONDES; Nr++)
	{
		const double Van = VLAGGEN + PER_VLAG * Nr;
		if (Nu(Van)) Spel->zet_windkracht(Nr < Aantal ? 2.0 : 6.0);
		if (Nu(Van + PER_VLAG - 0.5)) Foto(*FString::Printf(TEXT("vlag_%d_%s"), Nr % Aantal + 1, Nr < Aantal ? TEXT("weinig_wind") : TEXT("veel_wind")));
	}
	if (Nu(VLAGGEN + PER_VLAG * Aantal * RONDES + 1.0))
	{
		UE_LOG(LogVlet, Display, TEXT("Foto's van de boot en de vlaggen klaar, %.1f fps"), Fps);
		Stoppen();
	}
}

/// Tijdens -bootfoto kijkt de camera van opzij naar een vlag; geeft nee als het gewoon de camera van de boot moet zijn.
bool AVletPawn::VlagCamera()
{
	const std::vector<vletspel::VlagBeeld>& Vlaggen = Spel->vlaggen();
	const int32 Nr = FMath::FloorToInt32((ProefWacht - VLAGGEN) / PER_VLAG), Aantal = static_cast<int32>(Vlaggen.size());
	if (!bBootFoto || Nr < 0 || Nr >= Aantal * RONDES) return false;
	const vletspel::VlagBeeld& Vlag = Vlaggen[Nr % Aantal];
	if (!Vlag.zichtbaar || Vlag.punten.empty()) return false;
	const double Wind = FMath::DegreesToRadians(Spel->meters().wind_uit);
	const FVector Stok = Plek(Vlag.punten[0]), Mee = Richting({ -FMath::Sin(Wind), 0.0, FMath::Cos(Wind) });
	const FVector Doel = Stok + Mee * 60.0 - FVector::UpVector * 50.0, Van = Doel + FVector::CrossProduct(Mee, FVector::UpVector) * 420.0 - FVector::UpVector * 70.0;
	Camera->SetWorldLocationAndRotation(Van, FRotationMatrix::MakeFromXZ(Doel - Van, FVector::UpVector).ToQuat());
	return true;
}
