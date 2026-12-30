// Schrijft tijdens het spelen elke minuut op hoe snel het spel loopt en wat de rem is, in Saved/snelheid.txt. Zo is op elke laptop te zien waar het aan ligt, zonder
// apart meetprogramma. In de geinstalleerde versie staat dat bestand in %LOCALAPPDATA%\LelievletUnreal\Saved.
#include "Engine/Engine.h"
#include "Engine/GameViewportClient.h"
#include "HAL/PlatformMisc.h"
#include "Misc/FileHelper.h"
#include "Misc/Paths.h"
#include "RHI.h"
#include "Tasks/Task.h"
#include "UnrealClient.h"
#include "VletHulp.h"
#include "VletTeller.h"

namespace
{
	constexpr double PER = 60.0;          // s varen per regel
	constexpr double WENNEN = 5.0;        // s na het menu, dan wordt er nog geladen
	constexpr int32 REGELS = 30;

	TSharedPtr<vletteller::FTeller> Teller;
	TArray<FString> Regels;
	FString Was;                          // de beeldstand van deze meting
	double Rust = 0.0;
}

/// Gemiddelde fps, de traagste 1 procent, en hoeveel ms elk deel per beeld bezig is.
FString vletteller::Regel(const FStand& S)
{
	if (S.Beelden == 0 || S.Tijd <= 0.0) return TEXT("niets gemeten");
	TArray<double> Alle = S.Alle;
	Alle.Sort();
	const double Traag = Alle[FMath::Clamp(FMath::FloorToInt32(Alle.Num() * 0.99), 0, Alle.Num() - 1)], Ms = 1000.0 / S.Beelden, Deel = 100.0 / S.Beelden;
	return FString::Printf(TEXT("%.1f fps, traagste 1%%: %.1f | ms per beeld: spel %.1f, tekenen %.1f, rhi %.1f, videokaart %.1f | rem: spel %.0f%%, tekenen %.0f%%, rhi %.0f%%, videokaart %.0f%%"),
		S.Beelden / S.Tijd, 1.0 / FMath::Max(Traag, 1e-4), S.Spel * Ms, S.Teken * Ms, S.Rhi * Ms, S.Kaart * Ms, S.RemSpel * Deel, S.RemTeken * Deel, S.RemRhi * Deel, S.RemKaart * Deel);
}

FString vletteller::Computer()
{
	const FIntPoint Maat = GEngine && GEngine->GameViewport && GEngine->GameViewport->Viewport ? GEngine->GameViewport->Viewport->GetSizeXY() : FIntPoint::ZeroValue;
	return FString::Printf(TEXT("%s, %s, %d x %d, %s"), *FPlatformMisc::GetCPUBrand().TrimStartAndEnd(), *GRHIAdapterName, Maat.X, Maat.Y, FPlatformMisc::IsRunningOnBattery() ? TEXT("op de accu") : TEXT("aan de stroom"));
}

/// Elk beeld. bVaart: er wordt gespeeld, dus geen menu en geen pauze.
void vletunreal::VolgSnelheid(const FString& Beeld, bool bVaart, float DeltaSeconds)
{
	if (!GEngine) return;
	if (!Teller)
	{
		Teller = MakeShared<vletteller::FTeller>();
		GEngine->AddPerformanceDataConsumer(Teller);
	}
	Rust = bVaart ? Rust + DeltaSeconds : 0.0;
	Teller->bTelt = Rust > WENNEN;
	if (Beeld != Was)
	{
		Was = Beeld;
		Teller->Stand = vletteller::FStand();
	}
	if (Teller->Stand.Tijd < PER) return;
	Regels.Add(Beeld + TEXT(": ") + vletteller::Regel(Teller->Stand));
	Teller->Stand = vletteller::FStand();
	if (Regels.Num() > REGELS) Regels.RemoveAt(0);
	const FString Tekst = vletteller::Computer() + TEXT("\n") + FString::Join(Regels, TEXT("\n")) + TEXT("\n");
	UE::Tasks::Launch(UE_SOURCE_LOCATION, [Tekst, Pad = FPaths::ProjectSavedDir() / TEXT("snelheid.txt")]() { FFileHelper::SaveStringToFile(Tekst, *Pad); }, UE::Tasks::ETaskPriority::BackgroundNormal);
}
