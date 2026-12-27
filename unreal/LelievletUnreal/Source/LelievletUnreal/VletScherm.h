// De spelstand, en een foutmelding in beeld als er iets ontbreekt. De meters staan in VletMeters.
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
