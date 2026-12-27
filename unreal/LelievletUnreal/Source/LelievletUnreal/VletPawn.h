// De vlet die je bestuurt. Elk onderwerp heeft een eigen .cpp: VletPawn (opstarten), VletInvoer (toetsen), VletPad (controller), VletModellen, VletStuurman, VletLoper (aan wal), VletWater, VletCamera, VletDag, VletGeluid, VletKeuzes (menu), VletGebied (welke kaart), VletLessen (zeillessen en parkoersen), VletAnderen (computerboten), VletUitleg (krachtpijlen en wolletjes), VletProefvaart.
#pragma once

#include "CoreMinimal.h"
#include "GenericPlatform/GenericPlatformInputDeviceMapper.h"
#include "GameFramework/Pawn.h"
#include "geluid.h"
#include "pad.h"
#include "vlet_spel.h"

#include "VletPawn.generated.h"

namespace boten { struct Vloot; }

class UAudioComponent;
class UCameraComponent;
class UMaterialInstanceDynamic;
class UProceduralMeshComponent;
class USoundWave;
class SVletMenu;
class SVletMeters;
class UStaticMesh;
class UStaticMeshComponent;
class UTexture2D;

/// Een regel in het startmenu.
struct FVletKeuze
{
	const TCHAR* Naam;
	const TCHAR* Plaatje;
	TArray<FString> Standen;
};

/// De kleuren en het zeilnummer van een boot van de club (VletVloot.cpp).
USTRUCT()
struct FBootVerf
{
	GENERATED_BODY()
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> Beslag;
	UPROPERTY() TArray<TObjectPtr<UMaterialInstanceDynamic>> Doek;      // grootzeil: bakboord- en stuurboordkant, bij een Bootje ook de fok
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> Romp;              // de rest alleen bij de Bootjes van de zeilschool
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> Roer;
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> Binnen;
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> Zwaard;
};

/// De losse delen van een computerboot (VletAnderen.cpp).
USTRUCT()
struct FAndereVlet
{
	GENERATED_BODY()
	UPROPERTY() TObjectPtr<USceneComponent> Wortel;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Delen;
	UPROPERTY() TArray<TObjectPtr<UProceduralMeshComponent>> Zeilen;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Naam;
	int32 Vloot = -1;      // welke van boten::VLOOT hij nu is
};

/// De losse delen van een motorboot (VletMotorboot.cpp).
USTRUCT()
struct FMotorboot
{
	GENERATED_BODY()
	UPROPERTY() TObjectPtr<USceneComponent> Wortel;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Delen;
};

UCLASS()
class AVletPawn : public APawn
{
	GENERATED_BODY()

public:
	AVletPawn();
	virtual void BeginPlay() override;
	virtual void Tick(float DeltaSeconds) override;
	virtual void EndPlay(const EEndPlayReason::Type Reden) override;

	const vletspel::Meters* Meters() const { return bGeladen ? &Spel->meters() : nullptr; }
	const FString& Fout() const { return FoutTekst; }
	const FString& Bericht() const { return BerichtTekst; }
	bool ToonHulp() const { return bHulp; }
	bool MetController() const { return bController; }
	double BeeldenPerSeconde() const { return Fps; }

	// voor het startmenu (VletMenu)
	bool PlekElders() const;                // de gekozen plek is op de andere kaart
	const TArray<FVletKeuze>& Keuzes() const { return KeuzeLijst; }
	static FString GegevensPad(const FString& Naam);      // leeg als het bestand er niet is
	int32 KeuzeStand(int32 Nr) const;
	void Kies(int32 Nr, int32 Stap);
	bool MenuOpen() const { return bMenu; }
	bool Onderweg() const { return bOnderweg; }           // al uitgevaren: het menu is dan een pauze
	void SluitMenu();
	void Stoppen();
	UTexture2D* MenuPlaatje(const FString& Naam);

	// de zeillessen (VletLessen.cpp)
	void OpenLessen();
	void OpenParkoersen();
	bool LesOpen() const { return bGeladen && Spel->lessen_open(); }
	bool LesSchermOpen() const { return bGeladen && Spel->scherm_open(); }
	const std::vector<vletspel::MeterDing>& LesBeeld() const { return LesLijst; }
	const std::vector<vletspel::MeterDing>& PadBeeld() const { return PadLijst; }      // VletPad.cpp
	std::vector<vletspel::MeterDing> NamenBeeld() const;      // VletAnderen.cpp
	std::vector<vletspel::MeterDing> UitlegBeeld() const;     // VletUitleg.cpp
	const vletspel::Uitleg& Uitleg() const { return Spel->uitleg(); }

private:
	enum class ECamera : uint8 { Volgen, Vrij, AanBoord, Boven, Aantal };

	UStaticMesh* LaadModel(const FString& Naam);
	UStaticMeshComponent* MaakModel(const TCHAR* Naam, bool bSchaduw = true);
	UTexture2D* MaakPlaatje(int32 Breedte, int32 Hoogte);
	static void VulPlaatje(UTexture2D* Plaatje, const std::vector<float>& Getallen);
	vletspel::Invoer LeesInvoer(float DeltaSeconds);
	void MaakZeilen();
	UProceduralMeshComponent* MaakDoek(int32 Nr, int32 Kant, USceneComponent* Ouder);
	void VulDoek(UProceduralMeshComponent* Doek, const vletspel::Zeil& Z, int32 Nr, int32 Kant, bool bEersteKeer);
	void MaakAnder(const vletspel::AndereBoot& Boot);
	void TekenAnderen();
	FBootVerf& Verf(int32 Nr);
	void VerfBoot(int32 Nr, const TArray<TObjectPtr<UStaticMeshComponent>>& BootDelen, const TArray<TObjectPtr<UProceduralMeshComponent>>& Doeken, UStaticMeshComponent* Naam);
	void ZetBoot(int32 Nr);
	void VolgBoot();
	void VerfBootje(const FBootVerf& V, const TArray<TObjectPtr<UStaticMeshComponent>>& BootDelen);
	TArray<FString> BootNamen() const;
	const boten::Vloot& Vloot() const;      // de boten van dit gebied
	void LeesGebied();
	static TArray<FString> PlekNamen();
	void Reis(int32 Nr, const TCHAR* Doel);
	void KiesPlek(int32 Nr);
	void WerkReisBij(float DeltaSeconds);
	void KomAan();
	double PlekKoers() const;
	void MaakKeuzes();
	const TCHAR* KeuzeSleutel(int32 Nr) const;
	void TekenRompen(double X, double Z);
	void MaakStuurman();
	void KleedStuurman(const TCHAR* Model);
	void TekenStuurman(bool bEersteKeer);
	void MaakLoper();
	void TekenLoper();
	void LeesLopen(vletspel::Invoer& In) const;
	void MaakMotorboten();
	void TekenMotorboten();
	double VaartuigAfstand() const;
	void LeesMotorboot(vletspel::Invoer& In);
	void LeesKijken();
	void VolgendeCamera();
	void DrukMenu();
	void BeginPad();
	void PadAanUit(EInputDeviceConnectionState Nu, FPlatformUserId Speler, FInputDeviceId Apparaat);
	vletspel::PadStand LeesPadStand() const;
	void LeesPad(float DeltaSeconds, vletspel::Invoer& In);
	void MaakPadBeeld(bool bVaart);
	void PadFotos(float DeltaSeconds);
	void WalFotos(float DeltaSeconds);
	void MotorFotos(float DeltaSeconds);
	void MaakWater();
	void LegOever();
	void MaakSluis();
	void TekenWol();
	void KleurZeilen();
	void UitlegFotos(float DeltaSeconds);
	void TekenSluis();
	void RouteFotos(float DeltaSeconds);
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
	void MenuFotos(float DeltaSeconds);
	void LesFotos(float DeltaSeconds);
	void WerkLessenBij(float DeltaSeconds);
	vletspel::SchermInvoer LeesScherm();
	void MaakSpullen();
	void TekenSpullen();
	void HaalMenuWeg();
	void ZetMuis(bool bAan);
	void LetOpController();
	void OpenMenu();
	void MaakMeters();
	void LeesKeuzes();
	void BewaarKeuzes() const;
	void ZetKeuze(int32 Nr, int32 Waarde);
	void ZetBeeld(int32 Nr);
	void BeginPlek();
	vletspel::Invoer MenuVaart(float DeltaSeconds);

	UPROPERTY() TObjectPtr<USceneComponent> Wortel;
	UPROPERTY() TObjectPtr<UCameraComponent> Camera;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Delen;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Lijnen;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> NaamDeel;               // de letters op de boeg
	UPROPERTY() TArray<FBootVerf> Verven;                                // per boot van de club
	UPROPERTY() TArray<TObjectPtr<UProceduralMeshComponent>> Zeilen;      // per zeil de bakboord- en de stuurboordkant
	UPROPERTY() TObjectPtr<UProceduralMeshComponent> Wol;                // de wolletjes in de zeilen: rood en groen
	UPROPERTY() TObjectPtr<UProceduralMeshComponent> Stuurman;
	UPROPERTY() TObjectPtr<UProceduralMeshComponent> Schipper;           // de speler aan wal
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Water;
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> WaterMateriaal;
	UPROPERTY() TObjectPtr<UTexture2D> GolfPlaatje;
	UPROPERTY() TObjectPtr<UTexture2D> TabelPlaatje;
	UPROPERTY() TObjectPtr<UTexture2D> HekPlaatje;
	UPROPERTY() TObjectPtr<UTexture2D> VeldPlaatje;
	UPROPERTY() TObjectPtr<UTexture2D> OeverPlaatje;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> SluisDelen;      // per kant van een sluis zes (VletSluis.cpp)
	UPROPERTY() TObjectPtr<UAudioComponent> WindGeluid;
	UPROPERTY() TObjectPtr<UAudioComponent> WaterGeluid;
	UPROPERTY() TObjectPtr<UAudioComponent> MotorLaag;
	UPROPERTY() TObjectPtr<UAudioComponent> MotorHoog;
	UPROPERTY() TObjectPtr<UAudioComponent> Diesel;
	UPROPERTY() TObjectPtr<UAudioComponent> Hoorn;
	UPROPERTY() TArray<TObjectPtr<USoundWave>> Tikken;
	UPROPERTY() TObjectPtr<USoundWave> Dreun;
	UPROPERTY() TMap<FString, TObjectPtr<UTexture2D>> MenuPlaatjes;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Spullen;      // boeien en steigers van de les, één component per model en plek
	UPROPERTY() TObjectPtr<UStaticMeshComponent> DoelPijl;
	UPROPERTY() TArray<FMotorboot> Motorboten;                        // zelfde volgorde als Spel->motorboten()
	UPROPERTY() TArray<FAndereVlet> Anderen;                          // blijven bestaan en gaan uit als er geen wedstrijd is

	TUniquePtr<vletspel::VletSpel> Spel;
	bool bGeladen = false;
	bool bHulp = true;
	bool bGeluid = true;
	bool bController = false;          // waarmee het laatst bestuurd is
	vletspel::Pad PadStuur;                 // de controller
	std::vector<vletspel::MeterDing> PadLijst;      // actiewiel of knoppenkaart van dit beeld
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
	bool bTeVoet = false;              // het vorige beeld
	int32 MotorNr = -1;                // idem, welke motorboot
	bool bHoorn = false;

	// startmenu
	TSharedPtr<SVletMenu> Menu;
	TSharedPtr<SVletMeters> MeterVlak;
	bool bMenu = false, bOnderweg = false;
	bool bMenuFoto = false;            // -menufoto: foto's van het menu maken en weer stoppen
	int32 ToonNr = -1;                 // de boot die er nu staat (VolgBoot)
	int32 BootNr = 3, PlekNr = 0, BeeldNr = 1, BeginWind = 2;
	double MenuTijd = 0.0;
	TArray<FVletKeuze> KeuzeLijst;
	int32 Gebied = 0;                  // welke van vletspel::GEBIEDEN
	bool bPlekVast = false;            // de plek kwam mee met de reis of de opdrachtregel
	double WisselTijd = 0.0;           // s tot de andere kaart geladen wordt
	FString ReisDoel;
	FString GatVan;                    // de motorboot die nu een gat in het water heeft

	// zeillessen
	std::vector<vletspel::MeterDing> LesLijst;
	std::string Voortgang;             // zoals bewaard
	int32 SpullenVersie = -1;
	bool bLessen = false;              // het vorige beeld: in de lessen
	bool bLesMuis = false;
	FVector2D MuisWas = FVector2D::ZeroVector;
	bool bLesFoto = false;             // -lesfoto: laat lessen voordoen en maakt er foto's van

	bool bPadFoto = false;             // -padfoto: het actiewiel en de knoppenkaart
	vletspel::PadStand PadNep;         // wat hij dan indrukt
	bool bUitlegFoto = false;          // -uitlegfoto: krachtpijlen, zeilpunten, druk, stroming, meetgegevens en grafieken
	bool bZeilKleur = false;           // de druk staat op de zeilen
	bool bWalFoto = false;             // -walfoto: stapt uit, loopt een rondje en maakt foto's
	bool bRouteFoto = false;           // -routefoto: foto's langs de vaarroute
	bool bMotorFoto = false;             // -ribfoto: hetzelfde met de RIB
	vletspel::Invoer WalIn;            // wat de speler dan doet

	// proefvaart (-proefvaart op de opdrachtregel): vaart zelf een rondje, maakt foto's en meet de snelheid
	bool bProefvaart = false;
	bool bHaven = false;               // -haven: beginnen voor Maasgroep 18
	FString Kwaliteit;                 // -kwaliteit=, leeg = zoals Unreal het instelt
	FString ProefMap;                  // eigen map voor de beelden als -tijd= is meegegeven
	double ProefTijd = 0.0, ProefWacht = 0.0;
	int32 ProefStap = 0;
	TArray<float> ProefBeelden;
};
