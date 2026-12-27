// De zwanen op het water: het model met botten in zijn hals (plas/zwanen.py). Hoe ze zwemmen en hun hals houden rekent zeilkern/spel/zwanen.cpp uit.
#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "../../../zeilkern/spel/beeld.h"
#include "VletDelen.h"

#include "VletZwanen.generated.h"

class UPoseableMeshComponent;

UCLASS()
class AVletZwanen : public AActor
{
	GENERATED_BODY()

public:
	AVletZwanen();
	/// Elk beeld.
	void Volg(const std::vector<vletspel::ZwaanBeeld>& Zwanen, const FVector& Oog);

private:
	UPoseableMeshComponent* Maak();

	UPROPERTY() FVletMens Model;
	UPROPERTY() TArray<TObjectPtr<UPoseableMeshComponent>> Dieren;
	bool bGelezen = false;
};
