// Na het laden is het beeld nog niet af: Unreal slaat water en modellen over tot de videokaart hun shaders klaar heeft, en je ziet een kale bruine wereld.
// Tot die tijd ligt de foto van het laadscherm over het spel, dat eronder gewoon tekent.
#include "VletLaadscherm.h"

#include "Containers/Ticker.h"
#include "Engine/GameViewportClient.h"
#include "Engine/World.h"
#include "HAL/PlatformTime.h"
#include "ShaderPipelineCache.h"
#include "Widgets/SWidget.h"
#if WITH_EDITOR
#include "ShaderCompiler.h"
#endif

namespace
{
	constexpr int32 LAAG = 100;            // boven het menu en de meters
	constexpr double MINSTENS = 0.5;       // s
	constexpr double RUSTIG = 0.3;         // s achter elkaar niets meer te doen
	constexpr double STIL = 4.0;           // s zonder dat er een shader bij klaar is: dan komt hij ook niet meer
	constexpr double WEG = 0.4;            // s vervagen

	struct FWacht
	{
		TWeakObjectPtr<UWorld> Wereld;
		TSharedPtr<SWidget> Scherm;
		FTSTicker::FDelegateHandle Klok;
		double Begin = 0.0, Hooguit = 0.0, LaatstBezig = 0.0, LaatstMinder = 0.0, Vervaagt = 0.0;
		int32 Minst = MAX_int32;
	} W;

	/// Hoeveel shaders er nog klaargemaakt worden.
	int32 Bezig()
	{
		int32 N = static_cast<int32>(FShaderPipelineCache::NumPrecompilesRemaining());
#if WITH_EDITOR
		if (GShaderCompilingManager) N += GShaderCompilingManager->GetNumRemainingJobs();
#endif
		return N;
	}

	/// Elk beeld. Geeft false als het wachten voorbij is.
	bool Kijk(float)
	{
		const double Nu = FPlatformTime::Seconds();
		if (!W.Wereld.IsValid())      // alweer onderweg naar een ander level
		{
			W.Scherm.Reset();
			W.Klok.Reset();
			return false;
		}
		if (W.Vervaagt > 0.0)
		{
			const double Over = 1.0 - (Nu - W.Vervaagt) / WEG;
			if (Over > 0.0)
			{
				W.Scherm->SetRenderOpacity(static_cast<float>(Over));
				return true;
			}
			if (UGameViewportClient* Venster = W.Wereld->GetGameViewport()) Venster->RemoveViewportWidgetContent(W.Scherm.ToSharedRef());
			W.Scherm.Reset();
			W.Klok.Reset();
			return false;
		}
		const int32 Over = Bezig();
		if (Over > 0) W.LaatstBezig = Nu;
		if (Over < W.Minst)
		{
			W.Minst = Over;
			W.LaatstMinder = Nu;
		}
		const double Duur = Nu - W.Begin;
		const bool bAf = Duur > MINSTENS && Nu - W.LaatstBezig > RUSTIG;
		if (!bAf && Nu - W.LaatstMinder < STIL && Duur < W.Hooguit) return true;
		UE_LOG(LogTemp, Display, TEXT("Laadscherm: %.1f s gewacht op het beeld, nog %d shaders"), Duur, Over);
		vletlaad::Klaar();
		W.Scherm->SetVisibility(EVisibility::HitTestInvisible);      // het menu eronder doet het al
		W.Vervaagt = Nu;
		return true;
	}
}

bool vletlaad::Wacht() { return W.Scherm.IsValid(); }

void vletlaad::WachtOpBeeld(UWorld* Wereld, double Hooguit)
{
	StopWacht();
	UGameViewportClient* Venster = Wereld ? Wereld->GetGameViewport() : nullptr;
	if (!Venster || GIsEditor) return;
	W = FWacht();
	W.Wereld = Wereld;
	W.Scherm = MaakFotoScherm();
	W.Hooguit = Hooguit;
	Venster->AddViewportWidgetContent(W.Scherm.ToSharedRef(), LAAG);
	// de klok begint pas te lopen bij het eerste beeld: het laden zelf kan na BeginPlay nog even duren
	W.Klok = FTSTicker::GetCoreTicker().AddTicker(FTickerDelegate::CreateLambda([](float Dt)
	{
		if (W.Begin <= 0.0) W.Begin = W.LaatstBezig = W.LaatstMinder = FPlatformTime::Seconds();
		return Kijk(Dt);
	}));
}

void vletlaad::StopWacht()
{
	if (W.Klok.IsValid()) FTSTicker::RemoveTicker(W.Klok);
	UGameViewportClient* Venster = W.Scherm.IsValid() && W.Wereld.IsValid() ? W.Wereld->GetGameViewport() : nullptr;
	if (Venster) Venster->RemoveViewportWidgetContent(W.Scherm.ToSharedRef());      // hij tekent met de foto, en die kan zo vervangen worden
	W.Klok.Reset();
	W.Scherm.Reset();
}
