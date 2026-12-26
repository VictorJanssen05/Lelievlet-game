// De vlet die je bestuurt. Elk onderwerp heeft een eigen .cpp: VletPawn (opstarten), VletInvoer, VletModellen, VletWater, VletCamera, VletDag, VletGeluid, VletProefvaart.
#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Pawn.h"
#include "geluid.h"
#include "vlet_spel.h"

#include "VletPawn.generated.h"

class UAudioComponent;
class UCameraComponent;
class UMaterialInstanceDynamic;
class UProceduralMeshComponent;
class USoundWave;
class UStaticMesh;
class UStaticMeshComponent;
class UTexture2D;

UCLASS()
class AVletPawn : public APawn
{
	GENERATED_BODY()

public:
	AVletPawn();
	virtual void BeginPlay() override;
	virtual void Tick(float DeltaSeconds) override;

	const vletspel::Meters* Meters() const { return bGeladen ? &Spel->meters() : nullptr; }
	const FString& Fout() const { return FoutTekst; }
	const FString& Bericht() const { return BerichtTekst; }
	bool ToonHulp() const { return bHulp; }
	double BeeldenPerSeconde() const { return Fps; }

private:
	enum class ECamera : uint8 { Volgen, Vrij, AanBoord, Boven, Aantal };

	UStaticMeshComponent* MaakModel(const TCHAR* Naam, bool bSchaduw = true);
	UTexture2D* MaakPlaatje(int32 Breedte, int32 Hoogte);
	static void VulPlaatje(UTexture2D* Plaatje, const std::vector<float>& Getallen);
	vletspel::Invoer LeesInvoer(float DeltaSeconds);
	void MaakZeilen();
	void MaakWater();
	void Teken();
	void TekenZeil(int32 Nr, bool bEersteKeer);
	void TekenWater();
	void BeginDag();
	void ZetDag(int32 Nr);
	void VolgendDagdeel();
	void MaakGeluid();
	void SpeelGeluid(float DeltaSeconds);
	void ZetCamera(float DeltaSeconds);
	void Proefvaart(float DeltaSeconds, vletspel::Invoer& In);
	void Foto(const TCHAR* Naam);

	UPROPERTY() TObjectPtr<USceneComponent> Wortel;
	UPROPERTY() TObjectPtr<UCameraComponent> Camera;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Delen;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Lijnen;
	UPROPERTY() TArray<TObjectPtr<UProceduralMeshComponent>> Zeilen;      // per zeil de bakboord- en de stuurboordkant
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Water;
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> WaterMateriaal;
	UPROPERTY() TObjectPtr<UTexture2D> GolfPlaatje;
	UPROPERTY() TObjectPtr<UTexture2D> TabelPlaatje;
	UPROPERTY() TObjectPtr<UTexture2D> HekPlaatje;
	UPROPERTY() TObjectPtr<UTexture2D> VeldPlaatje;
	UPROPERTY() TObjectPtr<UAudioComponent> WindGeluid;
	UPROPERTY() TObjectPtr<UAudioComponent> WaterGeluid;
	UPROPERTY() TArray<TObjectPtr<USoundWave>> Tikken;
	UPROPERTY() TObjectPtr<USoundWave> Dreun;

	TUniquePtr<vletspel::VletSpel> Spel;
	bool bGeladen = false;
	bool bHulp = true;
	bool bGeluid = true;
	vletspel::Geluid Geluid;
	int32 WaterVersie = -1;
	int32 Dag = 1;                     // overdag, avondzon, schemering, donker
	FString FoutTekst, BerichtTekst;
	double BerichtTijd = 0.0;
	double Fps = 0.0;

	ECamera Stand = ECamera::Volgen;
	double KijkRichting = 0.0, KijkHoogte = 0.22, KijkAfstand = 12.0, KijkRust = 0.0;
	vletspel::Punt KijkDoel;
	bool bKijkKlaar = false;

	// proefvaart (-proefvaart op de opdrachtregel): vaart zelf een rondje, maakt foto's en meet de snelheid
	bool bProefvaart = false;
	bool bHaven = false;               // -haven: beginnen voor Maasgroep 18
	FString Kwaliteit;                 // -kwaliteit=, leeg = zoals Unreal het instelt
	FString ProefMap;                  // eigen map voor de beelden als -tijd= is meegegeven
	double ProefTijd = 0.0, ProefWacht = 0.0;
	int32 ProefStap = 0;
	TArray<float> ProefBeelden;
};
