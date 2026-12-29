// De bamischijven van het balkon van Maasgroep 18: de modellen die nu in beeld zijn (VletFrituur.cpp).
#pragma once

#include "CoreMinimal.h"
#include "VletFrituur.generated.h"

class UStaticMeshComponent;

USTRUCT()
struct FBamiDelen
{
	GENERATED_BODY()

	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Schijven;      // in een hand en in de lucht
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Vlekken;
	bool bFoto = false;                                                  // -bamifoto
	int32 Stap = 0;
	double Tijd = 0.0, Kijk = 0.0;                                       // s in deze stap, en waar hij op de trap heen kijkt
};
