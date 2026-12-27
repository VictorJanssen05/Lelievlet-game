// -natuurfoto: legt de boot op plekken waar iets groeit of huizen staan, maakt foto's en meet de beelden per seconde.
#include "VletPawn.h"

#include "VletHulp.h"

void AVletPawn::NatuurFotos(float DeltaSeconds)
{
	struct FPunt { double X, Z, Koers, Graden, Hoogte, Afstand; const TCHAR* Naam; };      // graden: van welke kant de camera kijkt, 180 is van achteren
	static const FPunt Plas[] = {
		{ -540.0, -52.0, 112.0, 180.0, 0.10, 16.0, TEXT("natuur_0_eiland") },      // zoals op de foto van Victor, vanaf de steiger van de Maasgroep
		{ 90.0, -570.0, 49.0, 180.0, 0.18, 9.0, TEXT("natuur_1_riet") }, { 540.0, -360.0, 19.0, 120.0, 0.25, 14.0, TEXT("natuur_2_riet_ver") },
		{ -270.0, 400.0, 209.0, 180.0, 0.35, 9.0, TEXT("natuur_3_waterlelies") }, { 60.0, -670.0, 319.0, 180.0, 0.18, 9.0, TEXT("natuur_4_bos") },
		{ 390.0, 820.0, 111.0, 180.0, 0.25, 10.0, TEXT("natuur_5_varens") }, { 310.0, 405.0, 98.0, 180.0, 0.12, 12.0, TEXT("natuur_6_huizen_en_molen") },
		{ 600.0, -320.0, 67.0, 180.0, 0.20, 12.0, TEXT("natuur_7_huizen") }, { -300.0, -100.0, 235.0, 180.0, 0.12, 14.0, TEXT("natuur_8_skyline") },
		{ -540.0, -20.0, 300.0, 180.0, 0.55, 70.0, TEXT("natuur_9_maasgroep_boven") }, { -488.6, -57.9, 107.7, 180.0, 0.12, 5.0, TEXT("natuur_10_landtong") },
	};
	static const FPunt Harderhaven[] = {
		{ -500.0, 440.0, 33.0, 180.0, 0.18, 9.0, TEXT("natuur_1_riet") }, { 540.0, 600.0, 0.0, 180.0, 0.25, 14.0, TEXT("natuur_2_riet_ver") },
		{ -910.0, 298.0, 205.0, 180.0, 0.18, 9.0, TEXT("natuur_3_bos") }, { -240.0, 1060.0, 10.0, 180.0, 0.20, 12.0, TEXT("natuur_4_huizen") },
		{ -372.0, -404.0, 137.0, 180.0, 0.18, 10.0, TEXT("natuur_5_zeilschool") },
	};
	constexpr double PER_PLEK = 8.0, BEGIN = 20.0;
	const FPunt* Punten = Gebied == 0 ? Plas : Harderhaven;
	const int32 Aantal = Gebied == 0 ? static_cast<int32>(UE_ARRAY_COUNT(Plas)) : static_cast<int32>(UE_ARRAY_COUNT(Harderhaven));
	WalIn = vletspel::Invoer();
	const double Toen = ProefWacht;
	ProefWacht += DeltaSeconds;
	const auto Nu = [&](double Tijd) { return Toen < Tijd && ProefWacht >= Tijd; };
	const int32 Nr = FMath::FloorToInt32((ProefWacht - BEGIN) / PER_PLEK);
	if (Nr < 0) return;
	if (Nr >= Aantal)
	{
		if (Nu(BEGIN + PER_PLEK * Aantal + 1.0)) Stoppen();
		return;
	}
	const FPunt& P = Punten[Nr];
	const double Van = BEGIN + PER_PLEK * Nr;
	if (Nu(Van)) Spel->zet_start(P.X, P.Z, P.Koers);
	if (Nu(Van + 0.3)) WalIn.hijs_groot = WalIn.hijs_fok = true;      // zonder zeilen blijft hij liggen en staan ze niet in de weg
	const vletspel::Houding B = Spel->vaartuig();
	Stand = ECamera::Vrij;
	KijkRichting = FMath::Atan2(-B.x.z, B.x.x) + FMath::DegreesToRadians(P.Graden);
	KijkHoogte = P.Hoogte;
	KijkAfstand = P.Afstand;
	KijkRust = 0.0;
	if (!Nu(Van + PER_PLEK - 0.5)) return;
	Foto(P.Naam);
	UE_LOG(LogVlet, Display, TEXT("%s: %.1f fps"), P.Naam, Fps);
}
