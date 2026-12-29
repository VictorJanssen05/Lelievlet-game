// -fpsproef: waar gaat de tijd heen, en wat levert elke instelling op? De boot vaart steeds hetzelfde stukje, met telkens een andere instelling of een onderdeel weg.
// Met -haven erbij ligt hij stil op zijn plek aan de steiger van Maasgroep 18, tussen de andere boten: daar begint het spel.
// Het verslag komt in Beelden/<kwaliteit>/fpsproef/fpsproef.txt, met een foto per instelling. Daarna schrijft Unreal zijn eigen lijst met kosten in het logboek.
#include "VletPawn.h"

#include "ChartCreation.h"
#include "Components/PrimitiveComponent.h"
#include "Components/SkyLightComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Components/VolumetricCloudComponent.h"
#include "Engine/Engine.h"
#include "Engine/SkyLight.h"
#include "Engine/StaticMesh.h"
#include "EngineUtils.h"
#include "HAL/IConsoleManager.h"
#include "Misc/CommandLine.h"
#include "Misc/FileHelper.h"
#include "Misc/Parse.h"
#include "Misc/Paths.h"
#include "VletGroei.h"
#include "VletHulp.h"
#include "VletMeters.h"
#include "VletVlaggen.h"
#include "VletZwanen.h"

namespace
{
	constexpr double BEGIN = 25.0, PER = 6.0, WENNEN = 2.5;      // s
	constexpr int32 OM_DE = 4;                                    // na zoveel proeven weer een keer gewoon: de pc wordt warmer, en dan verschuift alles

	/// Knoppen: instellingen van Unreal, met een ; ertussen. Weg: een onderdeel, of het begin van de naam van modellen in /Game/Plas.
	struct FProef { const TCHAR* Naam; const TCHAR* Knoppen; const TCHAR* Weg; };
	const FProef Proeven[] = {
		// eerst de groepen (sg.): een losse instelling die daarna gezet is, laat zich door een groep niet meer veranderen
		{ TEXT("weerspiegeling_hoog"), TEXT("sg.ReflectionQuality 2"), nullptr },
		{ TEXT("randen_hoog"), TEXT("sg.AntiAliasingQuality 2"), nullptr },
		{ TEXT("schaduw_hoog"), TEXT("sg.ShadowQuality 2"), nullptr },
		{ TEXT("nabewerking_hoog"), TEXT("sg.PostProcessQuality 2"), nullptr },
		{ TEXT("effecten_hoog"), TEXT("sg.EffectsQuality 2"), nullptr },
		{ TEXT("scherpte_100"), TEXT("r.ScreenPercentage 100"), nullptr },
		{ TEXT("scherpte_67"), TEXT("r.ScreenPercentage 67"), nullptr },
		{ TEXT("scherpte_58"), TEXT("r.ScreenPercentage 58"), nullptr },
		{ TEXT("geheugen_randen_100"), TEXT("r.TSR.History.ScreenPercentage 100"), nullptr },
		{ TEXT("geheugen_randen_150"), TEXT("r.TSR.History.ScreenPercentage 150"), nullptr },
		{ TEXT("weerspiegeling_half"), TEXT("r.Lumen.Reflections.DownsampleFactor 2"), nullptr },
		{ TEXT("licht_ernaast"), TEXT("r.LumenScene.Lighting.AsyncCompute 1;r.Lumen.DiffuseIndirect.AsyncCompute 1;r.Lumen.Reflections.AsyncCompute 1"), nullptr },
		{ TEXT("schaduw_4_stralen"), TEXT("r.Shadow.Virtual.SMRT.RayCountDirectional 4"), nullptr },
		{ TEXT("schaduw_grof_zonder_los"), TEXT("r.Shadow.Virtual.NonNanite.IncludeInCoarsePages 0"), nullptr },
		{ TEXT("kleine_schaduw_weg"), TEXT("r.Shadow.RadiusThreshold 0.05"), nullptr },
		{ TEXT("nanite_1_5"), TEXT("r.Nanite.MaxPixelsPerEdge 1.5"), nullptr },
		{ TEXT("wolken_15_km"), TEXT("r.VolumetricCloud.DistanceToSampleMaxCount 15"), nullptr },
		// wat kost een onderdeel? Weglaten is hier alleen om te meten
		{ TEXT("zonder_wolken"), nullptr, TEXT("wolken") },
		{ TEXT("zonder_hemel_opnieuw"), nullptr, TEXT("hemellicht") },
		{ TEXT("zonder_groei"), nullptr, TEXT("groei") },
		{ TEXT("zonder_bomen"), nullptr, TEXT("boom_") },
		{ TEXT("zonder_water"), nullptr, TEXT("water") },
		{ TEXT("zonder_mensen"), nullptr, TEXT("mensen") },
		{ TEXT("zonder_vlaggen_en_vogels"), nullptr, TEXT("dieren") },
		{ TEXT("zonder_hekgolf"), nullptr, TEXT("hekgolf") },
		{ TEXT("zonder_meters"), nullptr, TEXT("meters") },
		{ TEXT("zonder_jachtboten"), nullptr, TEXT("jachtboten") },
		{ TEXT("zonder_ligplaatsen"), nullptr, TEXT("ligplaatsen") },
		{ TEXT("zonder_stad"), nullptr, TEXT("stad_") },
		{ TEXT("zonder_route"), nullptr, TEXT("route_") },
	};
	const TCHAR* const STANDEN[] = { TEXT("sg.ResolutionQuality"), TEXT("sg.ViewDistanceQuality"), TEXT("sg.AntiAliasingQuality"), TEXT("sg.ShadowQuality"), TEXT("sg.GlobalIlluminationQuality"),
		TEXT("sg.ReflectionQuality"), TEXT("sg.PostProcessQuality"), TEXT("sg.TextureQuality"), TEXT("sg.EffectsQuality"), TEXT("sg.FoliageQuality"), TEXT("sg.ShadingQuality"),
		TEXT("r.ScreenPercentage"), TEXT("r.ScreenPercentage.Default.Desktop.Mode"), TEXT("r.VSync"), TEXT("t.MaxFPS") };

	struct FStand { double Tijd = 0.0, Spel = 0.0, Teken = 0.0, Rhi = 0.0, Kaart = 0.0; int32 Beelden = 0, RemSpel = 0, RemTeken = 0, RemRhi = 0, RemKaart = 0; TArray<double> Alle; };

	/// Krijgt van Unreal bij elk beeld hoe lang elke draad en de videokaart bezig waren.
	class FTeller : public IPerformanceDataConsumer
	{
	public:
		FStand Stand;
		bool bTelt = false;
		virtual void StartCharting() override {}
		virtual void StopCharting() override {}
		virtual void ProcessFrame(const FFrameData& B) override
		{
			if (!bTelt) return;
			FStand& S = Stand;
			S.Tijd += B.TrueDeltaSeconds;
			S.Spel += B.GameThreadTimeSeconds;
			S.Teken += B.RenderThreadTimeSeconds;
			S.Rhi += B.RHIThreadTimeSeconds;
			S.Kaart += B.GPUTimeSeconds;
			// de langste bepaalt het tempo; de vlaggen van Unreal zelf (bGameThreadBound en verder) gaan alleen aan bij een doel dat niet gehaald is
			const double Langst = FMath::Max(FMath::Max(B.GameThreadTimeSeconds, B.RenderThreadTimeSeconds), FMath::Max(B.RHIThreadTimeSeconds, B.GPUTimeSeconds));
			S.RemSpel += B.GameThreadTimeSeconds == Langst;
			S.RemTeken += B.RenderThreadTimeSeconds == Langst;
			S.RemRhi += B.RHIThreadTimeSeconds == Langst;
			S.RemKaart += B.GPUTimeSeconds == Langst;
			S.Alle.Add(B.TrueDeltaSeconds);
			S.Beelden++;
		}
	};

	struct FUitslag { FString Naam; FStand S; bool bGewoon = false; };
	struct FBezig
	{
		TSharedPtr<FTeller> Teller;
		TArray<int32> Volgorde;                                  // nummer in Proeven, of -1: gewoon
		TArray<FUitslag> Uitslag;
		TArray<TPair<FString, FString>> Terug;                   // instellingen zoals ze waren
		TArray<TWeakObjectPtr<UPrimitiveComponent>> Weg;         // modellen die nu even uit staan
		int32 Nr = -1;
		bool bSchuif = false;
	};
	FBezig Bezig;

	double Ms(double Som, int32 N) { return N > 0 ? Som * 1000.0 / N : 0.0; }

	FString Verslag()
	{
		FString Uit = FString::Printf(TEXT("%-26s %6s %6s %7s | %6s %6s %6s %6s ms | rem: spel teken rhi kaart %%\n"), TEXT("proef"), TEXT("fps"), TEXT("1%"), TEXT("ms erbij"), TEXT("spel"), TEXT("teken"), TEXT("rhi"), TEXT("kaart"));
		const TArray<FUitslag>& U = Bezig.Uitslag;
		for (int32 I = 0; I < U.Num(); I++)
		{
			const FStand& S = U[I].S;
			if (S.Beelden == 0) continue;
			// naast het gemiddelde van de gewone rondjes ervoor en erna
			double Som = 0.0;
			int32 N = 0;
			for (const int32 Kant : { -1, 1 })
				for (int32 K = I + Kant; U.IsValidIndex(K); K += Kant) if (U[K].bGewoon && U[K].S.Beelden > 0) { Som += Ms(U[K].S.Tijd, U[K].S.Beelden); N++; break; }
			TArray<double> Alle = S.Alle;
			Alle.Sort();
			const double Traag = Alle[FMath::Clamp(FMath::FloorToInt32(Alle.Num() * 0.99), 0, Alle.Num() - 1)];
			Uit += FString::Printf(TEXT("%-26s %6.1f %6.1f %+8.2f | %6.2f %6.2f %6.2f %6.2f    | %4d %4d %4d %4d\n"), *U[I].Naam, S.Beelden / S.Tijd, 1.0 / Traag, N > 0 ? Ms(S.Tijd, S.Beelden) - Som / N : 0.0,
				Ms(S.Spel, S.Beelden), Ms(S.Teken, S.Beelden), Ms(S.Rhi, S.Beelden), Ms(S.Kaart, S.Beelden),
				S.RemSpel * 100 / S.Beelden, S.RemTeken * 100 / S.Beelden, S.RemRhi * 100 / S.Beelden, S.RemKaart * 100 / S.Beelden);
		}
		return Uit;
	}
}

/// Zet een onderdeel uit (bWeg) of weer aan.
void AVletPawn::FpsWeg(const FString& Wat, bool bWeg)
{
	const bool bZien = !bWeg;
	if (Wat == TEXT("wolken")) { if (Wolken.Laag) Wolken.Laag->SetVisibility(bZien); }
	else if (Wat == TEXT("hemellicht")) { for (TActorIterator<ASkyLight> H(GetWorld()); H; ++H) H->GetLightComponent()->SetRealTimeCapture(bZien); }
	else if (Wat == TEXT("groei")) Effecten.Groei->SetActorHiddenInGame(bWeg);
	else if (Wat == TEXT("ligplaatsen")) Spel->vul_haven(bZien);      // de clubboten aan de steiger
	else if (Wat == TEXT("water")) Water->SetVisibility(bZien);
	else if (Wat == TEXT("meters")) { if (MeterVlak) MeterVlak->SetVisibility(bZien ? EVisibility::HitTestInvisible : EVisibility::Collapsed); }
	else if (Wat == TEXT("mensen") || Wat == TEXT("hekgolf")) ZonderNu(bWeg ? *Wat : TEXT(""));
	else if (Wat == TEXT("dieren"))
	{
		ZonderNu(bWeg ? TEXT("vlaggen,zwanen") : TEXT(""));
		Effecten.Vlaggen->SetActorHiddenInGame(bWeg);
		Effecten.Zwanen->SetActorHiddenInGame(bWeg);
	}
	else if (!bWeg)
	{
		for (const TWeakObjectPtr<UPrimitiveComponent>& D : Bezig.Weg) if (D.IsValid()) D->SetVisibility(true);
		Bezig.Weg.Reset();
	}
	else
	{
		for (TActorIterator<AActor> A(GetWorld()); A; ++A)
		{
			TInlineComponentArray<UStaticMeshComponent*> Delen_(*A);
			for (UStaticMeshComponent* D : Delen_)
			{
				if (!D->GetVisibleFlag() || !D->GetStaticMesh() || !D->GetStaticMesh()->GetPathName().Contains(TEXT("/") + Wat)) continue;
				D->SetVisibility(false);
				Bezig.Weg.Add(D);
			}
		}
		UE_LOG(LogVlet, Display, TEXT("Fpsproef: %d onderdelen van %s even weg"), Bezig.Weg.Num(), *Wat);
	}
}

void AVletPawn::FpsProef(float DeltaSeconds)
{
	WalIn = vletspel::Invoer();
	const double Toen = ProefWacht;
	ProefWacht += DeltaSeconds;
	const auto Nu = [&](double Tijd) { return Toen < Tijd && ProefWacht >= Tijd; };
	FBezig& B = Bezig;
	if (B.Volgorde.IsEmpty())
	{
		ProefMap = TEXT("fpsproef");
		FString Alleen;      // -proeven=wolken doet alleen de proeven met dat in de naam
		FParse::Value(FCommandLine::Get(), TEXT("-proeven="), Alleen);
		B.Volgorde.Add(-1);
		int32 Sinds = 0;
		for (int32 I = 0; I < UE_ARRAY_COUNT(Proeven); I++)
		{
			if (!Alleen.IsEmpty() && !FString(Proeven[I].Naam).Contains(Alleen)) continue;
			B.Volgorde.Add(I);
			if (++Sinds % OM_DE == 0) B.Volgorde.Add(-1);
		}
		if (B.Volgorde.Last() >= 0) B.Volgorde.Add(-1);
		B.Teller = MakeShared<FTeller>();
		GEngine->AddPerformanceDataConsumer(B.Teller);
		GEngine->Exec(GetWorld(), TEXT("r.VSync 0"));
	}
	const auto Knop = [](const FString& Regel, FString& Naam, FString& Waarde) { return Regel.Split(TEXT(" "), &Naam, &Waarde) ? IConsoleManager::Get().FindConsoleVariable(*Naam) : nullptr; };
	const double Klaar = BEGIN + PER * B.Volgorde.Num();
	const int32 Nr = ProefWacht < BEGIN ? -1 : ProefWacht >= Klaar ? B.Volgorde.Num() : FMath::FloorToInt32((ProefWacht - BEGIN) / PER);
	if (Nr != B.Nr)
	{
		B.Teller->bTelt = false;
		if (B.Volgorde.IsValidIndex(B.Nr))
		{
			const int32 P = B.Volgorde[B.Nr];
			B.Uitslag.Add({ P < 0 ? TEXT("gewoon") : Proeven[P].Naam, B.Teller->Stand, P < 0 });
			for (const TPair<FString, FString>& T : B.Terug) GEngine->Exec(GetWorld(), *(T.Key + TEXT(" ") + T.Value));
			B.Terug.Reset();
			if (P >= 0 && Proeven[P].Weg) FpsWeg(Proeven[P].Weg, false);
		}
		B.Teller->Stand = FStand();
		B.Nr = Nr;
		if (B.Volgorde.IsValidIndex(Nr))
		{
			const int32 P = B.Volgorde[Nr];
			TArray<FString> Regels;
			if (P >= 0 && Proeven[P].Knoppen) FString(Proeven[P].Knoppen).ParseIntoArray(Regels, TEXT(";"));
			for (const FString& Regel : Regels)
			{
				FString Naam, Waarde;
				IConsoleVariable* K = Knop(Regel, Naam, Waarde);
				if (!K) { UE_LOG(LogVlet, Warning, TEXT("Fpsproef: %s bestaat niet"), *Naam); continue; }
				const FString Was = K->GetString();
				B.Terug.Emplace(Naam, Was);
				GEngine->Exec(GetWorld(), *Regel);
				UE_LOG(LogVlet, Display, TEXT("Fpsproef: %s van %s naar %s"), *Naam, *Was, *K->GetString());
			}
			if (P >= 0 && Proeven[P].Weg) FpsWeg(Proeven[P].Weg, true);
			if (bHaven) Spel->zet_start_steiger();
			else BeginPlek();      // elke proef vanaf dezelfde plek
		}
		if (Nr == B.Volgorde.Num())
		{
			FString Uit = Verslag() + TEXT("\nzo stond het:\n");
			for (const TCHAR* Naam : STANDEN) if (const IConsoleVariable* K = IConsoleManager::Get().FindConsoleVariable(Naam)) Uit += FString::Printf(TEXT("%s %s\n"), Naam, *K->GetString());
			Uit += TEXT("\n") + SchaduwLijst(GetWorld());
			FFileHelper::SaveStringToFile(Uit, *(FPaths::ProjectDir() / TEXT("Beelden") / Kwaliteit / ProefMap / TEXT("fpsproef.txt")));
			UE_LOG(LogVlet, Display, TEXT("Fpsproef klaar:\n%s"), *Uit);
			BeginPlek();
		}
	}
	if (ProefWacht < BEGIN) return;
	WalIn.automaat = !bHaven;
	WalIn.koers_doel = 73.0;      // halve wind, zoals de proefvaart
	const vletspel::Houding Boot = Spel->vaartuig();
	Stand = ECamera::Vrij;
	KijkRust = 0.0;
	KijkRichting = FMath::Atan2(-Boot.x.z, Boot.x.x) + UE_DOUBLE_PI;
	KijkHoogte = 0.22;
	KijkAfstand = 12.0;
	if (B.Volgorde.IsValidIndex(Nr))
	{
		const double In = ProefWacht - BEGIN - Nr * PER, InToen = Toen - BEGIN - Nr * PER;
		B.Teller->bTelt = In >= WENNEN && In < PER - 0.3;
		const int32 P = B.Volgorde[Nr];
		if (InToen < PER - 0.25 && In >= PER - 0.25 && (P < 0 || Proeven[P].Knoppen)) Foto(P < 0 ? *FString::Printf(TEXT("%02d_gewoon"), Nr) : *FString::Printf(TEXT("%02d_%s"), Nr, Proeven[P].Naam));
		return;
	}
	if (Nu(Klaar + 1.0)) { SchuifLijst(GetWorld()); B.bSchuif = true; }
	else if (B.bSchuif)      // een beeld later
	{
		B.bSchuif = false;
		UE_LOG(LogVlet, Display, TEXT("Fpsproef: %s"), *SchuifLijst(GetWorld()));
	}
	// als laatste, want dit kost zelf ook tijd: wat elke stap op de videokaart en elke draad kost, in het logboek
	if (Nu(Klaar + 3.0)) { GEngine->Exec(GetWorld(), TEXT("r.ProfileGPU.ShowUI 0")); GEngine->Exec(GetWorld(), TEXT("ProfileGPU")); }
	if (Nu(Klaar + 6.0)) GEngine->Exec(GetWorld(), TEXT("ProfileGPU"));
	if (Nu(Klaar + 9.0)) GEngine->Exec(GetWorld(), TEXT("stat dumpave -num=120 -ms=0.15"));
	if (Nu(Klaar + 18.0))
	{
		GEngine->RemovePerformanceDataConsumer(B.Teller);
		Stoppen();
	}
}
