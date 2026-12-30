// De proefvaart (-proefvaart, met -haven): vaart zelf, maakt foto's en meet de fps. En -menufoto: foto's van het startmenu.
#include "VletPawn.h"

#include "Engine/Engine.h"
#include "Engine/GameViewportClient.h"
#include "HAL/PlatformMisc.h"
#include "Kismet/KismetSystemLibrary.h"
#include "Misc/App.h"
#include "Misc/FileHelper.h"
#include "Misc/Paths.h"
#include "RHI.h"
#include "UnrealClient.h"
#include "VletHulp.h"
#include "VletTeller.h"
#if WITH_EDITOR
#include "ShaderCompiler.h"
#endif

namespace
{
	constexpr double METEN_VANAF = 3.0, NA_FOTO = 1.0;      // s
	TSharedPtr<vletteller::FTeller> Teller;                  // wat de rem is
	TArray<double> FotoTijden;                               // s in de proefvaart

	double TraagsteFps(TArray<float> Beelden)
	{
		if (Beelden.IsEmpty()) return 0.0;
		Beelden.Sort();
		const double Traag = Beelden[FMath::Clamp(FMath::FloorToInt32(Beelden.Num() * 0.99), 0, Beelden.Num() - 1)];
		return Traag > 0.0 ? 1.0 / Traag : 0.0;
	}

	/// Een foto bewaren en de camera verspringen kost zelf ook tijd, en dat merkt een speler nooit. Daarom ook de traagste beelden buiten de seconde na een foto,
	/// en van de tien traagste wanneer ze waren.
	FString TraagLijst(const TArray<float>& Beelden)
	{
		struct FTraag { double Tijd; float Duur; bool bFoto; };
		TArray<FTraag> Alle;
		TArray<float> Zonder;
		double Tijd = METEN_VANAF;
		for (const float D : Beelden)
		{
			Tijd += D;
			const bool bFoto = FotoTijden.ContainsByPredicate([&](double F) { return Tijd >= F && Tijd - D < F + NA_FOTO; });
			Alle.Add({ Tijd, D, bFoto });
			if (!bFoto) Zonder.Add(D);
		}
		Alle.Sort([](const FTraag& A, const FTraag& B) { return A.Duur > B.Duur; });
		FString Uit = FString::Printf(TEXT("zonder de fotomomenten: traagste 1%%: %.1f fps, %d beelden\ntraagste beelden:"), TraagsteFps(Zonder), Zonder.Num());
		for (int32 I = 0; I < FMath::Min(10, Alle.Num()); I++) Uit += FString::Printf(TEXT(" %.0f ms op %.1f s%s;"), Alle[I].Duur * 1000.0, Alle[I].Tijd, Alle[I].bFoto ? TEXT(" (foto)") : TEXT(""));
		return Uit + TEXT("\n");
	}
}

void AVletPawn::Foto(const TCHAR* Naam)
{
	const FString Pad = FPaths::ConvertRelativePathToFull(FPaths::ProjectDir()) / TEXT("Beelden") / Kwaliteit / ProefMap / (Gebied > 0 ? TEXT("harderhaven") : TEXT("")) / FString::Printf(TEXT("%s.png"), Naam);
	FScreenshotRequest::RequestScreenshot(Pad, true, false);
}

void AVletPawn::Proefvaart(float DeltaSeconds, vletspel::Invoer& In)
{
	In = vletspel::Invoer();
	In.automaat = true;
	In.koers_doel = bHaven ? 270.0 : ProefTijd < 24.0 ? 73.0 : 205.0;      // halve wind, dan door de wind over de andere boeg
	ProefWacht += DeltaSeconds;
#if WITH_EDITOR
	const bool bShaders = GShaderCompilingManager && GShaderCompilingManager->IsCompiling();
#else
	const bool bShaders = false;
#endif
	// eerst alles laten laden; de boot vaart alvast, en begint daarna opnieuw
	if (ProefStap == 0)
	{
		if (ProefWacht < 20.0 || (bShaders && ProefWacht < 900.0)) return;
		ProefStap = 1;
		In.opnieuw = true;
		UE_LOG(LogVlet, Display, TEXT("Proefvaart begint na %.0f s laden"), ProefWacht);
		return;
	}
	ProefTijd += DeltaSeconds;
	if (ProefTijd > METEN_VANAF) ProefBeelden.Add(DeltaSeconds);
	if (!Teller && GEngine)
	{
		Teller = MakeShared<vletteller::FTeller>();
		GEngine->AddPerformanceDataConsumer(Teller);
	}
	if (Teller) Teller->bTelt = ProefTijd > METEN_VANAF;

	struct FMoment { double Tijd; ECamera Camera; double Richting, Hoogte, Afstand; const TCHAR* Naam; };
	// Richting: graden vanaf de boeg, tegen de klok in
	static const FMoment Momenten[] = {
		{ 10.0, ECamera::Vrij, 180.0, 0.22, 12.0, TEXT("vaart_1_achter") },
		{ 15.0, ECamera::Vrij, 40.0, 0.06, 13.0, TEXT("vaart_2_lij") },
		{ 20.0, ECamera::AanBoord, 0.0, 0.05, 12.0, TEXT("vaart_3_aan_boord") },
		{ 29.0, ECamera::Vrij, 200.0, 0.30, 11.0, TEXT("vaart_4_overstag") },
		{ 42.0, ECamera::Vrij, 230.0, 0.16, 12.0, TEXT("vaart_5_andere_boeg") },
		{ 47.0, ECamera::Boven, 0.0, 0.2, 9.0, TEXT("vaart_6_boven") },
	};
	// -haven: vanaf het water op de steiger van Maasgroep 18 af, en er blijven liggen
	static const FMoment Haven[] = {
		{ 6.0, ECamera::Vrij, 150.0, 0.18, 14.0, TEXT("haven_1_aankomst") },
		{ 12.0, ECamera::AanBoord, 0.0, 0.05, 12.0, TEXT("haven_2_aan_boord") },
		{ 24.0, ECamera::Vrij, 100.0, 0.25, 12.0, TEXT("haven_3_steiger") },
		{ 30.0, ECamera::Vrij, 200.0, 0.45, 45.0, TEXT("haven_4_overzicht") },
		{ 36.0, ECamera::Vrij, 250.0, 0.10, 20.0, TEXT("haven_5_jachthaven") },
	};
	const int32 Nr = ProefStap - 1;
	if (Nr < (bHaven ? UE_ARRAY_COUNT(Haven) : UE_ARRAY_COUNT(Momenten)))
	{
		const FMoment& M = bHaven ? Haven[Nr] : Momenten[Nr];
		if (Stand != M.Camera) { Stand = M.Camera; bKijkKlaar = true; }
		const vletspel::Houding B = Spel->boot();
		KijkRichting = FMath::DegreesToRadians(M.Richting) + (Stand == ECamera::AanBoord ? 0.0 : FMath::Atan2(-B.x.z, B.x.x));
		KijkHoogte = M.Hoogte;
		KijkAfstand = M.Afstand;
		if (ProefTijd >= M.Tijd) { Foto(M.Naam); FotoTijden.Add(ProefTijd); ProefStap++; }
		if (!bHaven && Nr == 3 && ProefTijd > 24.0 && Spel->meters().fok_bak && FMath::FloorToInt32(ProefTijd * 2.0) != FMath::FloorToInt32((ProefTijd - DeltaSeconds) * 2.0)) In.fok_over = true;
		return;
	}
	if (ProefTijd < 50.0) return;

	double Som = 0.0;
	for (const float D : ProefBeelden) Som += D;
	const int32 N = ProefBeelden.Num();
	const vletspel::Meters& M = Spel->meters();
	const FString Verslag = FString::Printf(TEXT("%s\nkwaliteit %s\ngemiddeld %.1f fps, traagste 1%%: %.1f fps, %d beelden\nvaart %.1f knopen, koers %.0f, helling %.0f, water in de boot %.0f kg\n"),
		*vletteller::Computer(), Kwaliteit.IsEmpty() ? TEXT("standaard") : *Kwaliteit,
		Som > 0.0 ? N / Som : 0.0, TraagsteFps(ProefBeelden), N, M.vaart_kn, M.koers, M.helling, M.water_kg) + (Teller ? vletteller::Regel(Teller->Stand) + TEXT("\n") : FString()) + TraagLijst(ProefBeelden) + SchaduwLijst(GetWorld());
	FFileHelper::SaveStringToFile(Verslag, *(FPaths::ProjectDir() / TEXT("Beelden") / Kwaliteit / ProefMap / (Gebied > 0 ? TEXT("harderhaven") : TEXT("")) / (bHaven ? TEXT("haven.txt") : TEXT("proefvaart.txt"))));
	UE_LOG(LogVlet, Display, TEXT("Proefvaart klaar: %s"), *Verslag);
	bProefvaart = false;
	UKismetSystemLibrary::QuitGame(this, nullptr, EQuitPreference::Quit, false);
}

void AVletPawn::MenuFotos(float DeltaSeconds)
{
	const double Toen = ProefWacht;
	ProefWacht += DeltaSeconds;
	const auto Nu = [&](double Tijd) { return Toen < Tijd && ProefWacht >= Tijd; };
	if (Nu(25.0)) Foto(TEXT("menu_1_start"));
	if (Nu(27.0)) { Kies(0, 1); Kies(1, 1); Kies(2, 2); Kies(3, 1); }
	if (Nu(33.0)) Foto(TEXT("menu_2_haven"));
	if (Nu(35.0)) { Kies(1, -1); Kies(3, -1); SluitMenu(); }
	if (Nu(43.0)) Foto(TEXT("menu_3_uitgevaren"));
	if (Nu(44.0)) OpenMenu();
	if (Nu(46.0)) Foto(TEXT("menu_4_pauze"));
	if (Nu(48.0)) OpenInstellingen();
	if (Nu(50.0)) Foto(TEXT("menu_5_instellingen"));
	if (Nu(53.0)) Stoppen();
}
