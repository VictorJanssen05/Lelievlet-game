// De wapperende vlaggen aan wal, op de pontons en op de Avontuur. Hun vorm rekent zeilkern/spel/vlaggen.cpp uit.
#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "../../../zeilkern/spel/vlaggen.h"

#include "VletVlaggen.generated.h"

class UProceduralMeshComponent;

UCLASS()
class AVletVlaggen : public AActor
{
	GENERATED_BODY()

public:
	AVletVlaggen();
	/// Elk beeld.
	void Volg(const std::vector<vletspel::VlagBeeld>& Vlaggen, const FVector& Oog);

private:
	UProceduralMeshComponent* Maak(const vletspel::VlagBeeld& Vlag);

	UPROPERTY() TArray<TObjectPtr<UProceduralMeshComponent>> Doeken;
};
