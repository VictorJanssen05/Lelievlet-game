// De zwanen, eenden, ganzen en reigers: modellen met botten in hun hals (plas/zwanen.py). Hoe ze zwemmen en hun hals houden rekent zeilkern/spel/zwanen.cpp uit.
#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "../../../zeilkern/spel/beeld.h"
#include "VletDelen.h"

#include "VletZwanen.generated.h"

class UPoseableMeshComponent;
class USkeletalMesh;

UCLASS()
class AVletZwanen : public AActor
{
	GENERATED_BODY()

public:
	AVletZwanen();
	/// Elk beeld.
	void Volg(const std::vector<vletspel::ZwaanBeeld>& Zwanen, const FVector& Oog);

private:
	UPoseableMeshComponent* Maak(USkeletalMesh* Model);

	UPROPERTY() TArray<FVletMens> Modellen;      // per soort (vletspel::WaterVogel)
	UPROPERTY() TArray<TObjectPtr<UPoseableMeshComponent>> Dieren;      // leeg als zijn model ontbreekt
	TArray<int32> Soorten;      // van elk dier
};
