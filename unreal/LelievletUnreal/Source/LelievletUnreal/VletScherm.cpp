// De spelstand, en een foutmelding in beeld als er iets ontbreekt.
#include "VletScherm.h"

#include "Engine/Canvas.h"
#include "Engine/Engine.h"
#include "Engine/Font.h"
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
	float Y = 20.0f * S;
	if (!Vlet->Fout().IsEmpty()) Regel(Vlet->Fout(), 24.0f * S, Y, S, FLinearColor(1.0f, 0.35f, 0.3f));
}
