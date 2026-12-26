// Tekst op het scherm: vaart, wind, schoten, toetsen en fps. Het echte menu en de meters komen in stap 4 van OVERSTAP.md.
#pragma once

#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "GameFramework/HUD.h"

#include "VletScherm.generated.h"

UCLASS()
class AVletScherm : public AHUD
{
	GENERATED_BODY()

public:
	virtual void DrawHUD() override;

private:
	void Regel(const FString& Tekst, float X, float& Y, float Schaal, const FLinearColor& Kleur = FLinearColor::White);
};

UCLASS()
class AVletSpelModus : public AGameModeBase
{
	GENERATED_BODY()

public:
	AVletSpelModus();
};
