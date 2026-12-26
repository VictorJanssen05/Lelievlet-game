#include "VletScherm.h"

#include "Engine/Canvas.h"
#include "Engine/Engine.h"
#include "Engine/Font.h"
#include "GameFramework/PlayerController.h"
#include "VletPawn.h"

AVletSpelModus::AVletSpelModus()
{
	DefaultPawnClass = AVletPawn::StaticClass();
	HUDClass = AVletScherm::StaticClass();
}

void AVletScherm::Regel(const FString& Tekst, float X, float& Y, float Schaal, const FLinearColor& Kleur)
{
	UFont* Letter = GEngine->GetMediumFont();
	DrawText(Tekst, FLinearColor(0.0f, 0.0f, 0.0f, 0.7f), X + 2.0f, Y + 2.0f, Letter, Schaal);
	DrawText(Tekst, Kleur, X, Y, Letter, Schaal);
	float B = 0.0f, H = 0.0f;
	GetTextSize(Tekst, B, H, Letter, Schaal);
	Y += H * 1.15f;
}

void AVletScherm::DrawHUD()
{
	Super::DrawHUD();
	const AVletPawn* Vlet = Cast<AVletPawn>(GetOwningPawn());
	if (!Vlet || !Canvas) return;
	const float S = FMath::Max(1.0f, Canvas->SizeY / 720.0f);
	const FLinearColor Geel(1.0f, 0.82f, 0.25f);
	float Y = 20.0f * S;
	if (!Vlet->Fout().IsEmpty()) Regel(Vlet->Fout(), 24.0f * S, Y, S, FLinearColor(1.0f, 0.35f, 0.3f));
	const vletspel::Meters* M = Vlet->Meters();
	if (!M || Vlet->MenuOpen()) return;

	const auto Kant = [](double Hoek) { return Hoek >= 0.0 ? TEXT("stuurboord") : TEXT("bakboord"); };
	const auto Schoot = [](double Los) { return FMath::RoundToInt32((1.0 - Los) * 100.0); };
	Regel(FString::Printf(TEXT("%.1f knopen"), M->vaart_kn), 24.0f * S, Y, S * 1.6f);
	Regel(FString::Printf(TEXT("Koers %03d"), FMath::RoundToInt32(M->koers) % 360), 24.0f * S, Y, S);
	Regel(FString::Printf(TEXT("Wind %d Bft, %d graden over %s"), FMath::RoundToInt32(M->windkracht), FMath::RoundToInt32(FMath::Abs(M->wind_hoek)), Kant(M->wind_hoek)), 24.0f * S, Y, S);
	Regel(FString::Printf(TEXT("Helling %d graden"), FMath::RoundToInt32(FMath::Abs(M->helling))), 24.0f * S, Y, S);
	Regel(M->grootzeil_op ? FString::Printf(TEXT("Grootschoot %d%% strak"), Schoot(M->grootschoot)) : FString(TEXT("Grootzeil gestreken")), 24.0f * S, Y, S);
	Regel(M->fok_op ? FString::Printf(TEXT("Fokkenschoot %d%% strak%s"), Schoot(M->fokkenschoot), M->fok_bak ? TEXT(" (fok staat bak, druk op F)") : TEXT("")) : FString(TEXT("Fok gestreken")),
		24.0f * S, Y, S, M->fok_bak ? Geel : FLinearColor::White);
	if (M->rif > 0) Regel(FString::Printf(TEXT("Rif %d"), M->rif), 24.0f * S, Y, S);
	if (M->water_kg > 1.0) Regel(FString::Printf(TEXT("%d kg water in de boot%s"), FMath::RoundToInt32(M->water_kg), M->hoost ? TEXT(", aan het hozen") : TEXT(" (L = hozen)")), 24.0f * S, Y, S, Geel);
	if (M->vol) Regel(TEXT("Volgelopen! R = opnieuw"), 24.0f * S, Y, S, Geel);
	if (M->aan_de_grond) Regel(TEXT("Je ligt aan de wal"), 24.0f * S, Y, S, Geel);

	const FString Fps = FString::Printf(TEXT("%d fps"), FMath::RoundToInt32(Vlet->BeeldenPerSeconde()));
	float B = 0.0f, H = 0.0f;
	GetTextSize(Fps, B, H, GEngine->GetMediumFont(), S);
	Y = 20.0f * S;
	Regel(Fps, Canvas->SizeX - B - 24.0f * S, Y, S);

	if (!Vlet->Bericht().IsEmpty())
	{
		GetTextSize(Vlet->Bericht(), B, H, GEngine->GetMediumFont(), S * 1.4f);
		Y = Canvas->SizeY * 0.2f;
		Regel(Vlet->Bericht(), (Canvas->SizeX - B) * 0.5f, Y, S * 1.4f);
	}
	if (Vlet->ToonHulp())
	{
		const TCHAR* Hulp[] = {
			TEXT("A / D  sturen (linkerstick)"),
			TEXT("W / S  grootschoot aan / los (RT / RB)"),
			TEXT("Q / E  fokkenschoot aan / los (LT / LB)"),
			TEXT("F  fok over (A)      Z  zwaard (B)"),
			TEXT("C  camera (Y)      muisknop vasthouden of rechterstick  rondkijken"),
			TEXT("7 / 8  grootzeil / fok hijsen of strijken      punt  reven"),
			TEXT("+ / -  windkracht      R  opnieuw      F7  geluid      F8  tijd van de dag      Esc  menu      H  deze uitleg weg"),
		};
		Y = Canvas->SizeY - UE_ARRAY_COUNT(Hulp) * 20.0f * S - 24.0f * S;
		for (const TCHAR* T : Hulp) Regel(T, 24.0f * S, Y, S);
	}
}
