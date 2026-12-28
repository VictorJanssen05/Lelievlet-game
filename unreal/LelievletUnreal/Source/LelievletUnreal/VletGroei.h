// Riet, gras, bloemen, varens en gazon rond de camera. Wat er staat rekent zeilkern/wal/groei.cpp uit.
#pragma once

#include "CoreMinimal.h"
#include "Async/Future.h"
#include "GameFramework/Actor.h"
#include "../../../zeilkern/wal/groei.h"

#include "VletGroei.generated.h"

class UInstancedStaticMeshComponent;
class UMaterialInstanceDynamic;
class UStaticMesh;

/// Een soort plant: zijn model en materiaal, en groepen die even niets te doen hebben.
USTRUCT()
struct FGroeiSoort
{
	GENERATED_BODY()
	UPROPERTY() TObjectPtr<UStaticMesh> Model;
	UPROPERTY() TArray<TObjectPtr<UMaterialInstanceDynamic>> Verf;
	UPROPERTY() TArray<TObjectPtr<UInstancedStaticMeshComponent>> Vrij;
};

/// Een vak met zijn groepen, per soort die er groeit een.
USTRUCT()
struct FGroeiVak
{
	GENERATED_BODY()
	UPROPERTY() TArray<TObjectPtr<UInstancedStaticMeshComponent>> Groepen;
	TArray<int32> Soorten;
	int32 Laag = 0;
	FIntPoint Plek = FIntPoint::ZeroValue;
};

UCLASS()
class AVletGroei : public AActor
{
	GENERATED_BODY()

public:
	AVletGroei();
	void Begin(const vletspel::Groei& InKern, int32 Gebied);      // Gebied: welke van vletspel::GEBIEDEN
	/// Elk beeld: haalt weg wat te ver is en zet er een vak bij. Kwaliteit 0 laag, 1 midden, 2 hoog.
	void Volg(const FVector& Oog, int32 Kwaliteit);
	/// Geeft de verf van alle soorten, voor de wind (VletWaaien.cpp).
	void GeefVerf(TArray<TObjectPtr<UMaterialInstanceDynamic>>& Uit) const { for (const FGroeiSoort& S : Soorten) Uit.Append(S.Verf); }
	/// Wacht op het vak dat nog uitgerekend wordt: daarna mag de kern weg.
	void Klaar();
	virtual void EndPlay(const EEndPlayReason::Type Reden) override;

private:
	/// Wat een andere draad voor een vak klaarzet.
	struct FOogst { TArray<FTransform> Planten[vletspel::GROEI_SOORTEN]; };

	void ZetVer(int32 Kwaliteit);
	void Hang(const FOogst& Oogst);
	void Ruim(int32 Nr);
	UInstancedStaticMeshComponent* Groep(int32 Soort);

	UPROPERTY() TArray<FGroeiSoort> Soorten;
	UPROPERTY() TArray<FGroeiVak> Vakken;
	const vletspel::Groei* Kern = nullptr;
	TFuture<TSharedPtr<FOogst>> Bezig;
	int32 BezigLaag = 0;
	FIntPoint BezigPlek = FIntPoint::ZeroValue;
	int32 Stand = -1;
};
