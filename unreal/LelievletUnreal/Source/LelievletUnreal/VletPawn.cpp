// De vlet in het spel: opstarten en elk beeld de volgorde invoer, rekenen, tekenen, camera.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Components/StaticMeshComponent.h"
#include "GameFramework/PlayerController.h"
#include "Misc/CommandLine.h"
#include "Misc/FileHelper.h"
#include "Misc/Parse.h"
#include "Misc/Paths.h"
#include "ProceduralMeshComponent.h"
#include "Scalability.h"
#include "VletHulp.h"

DEFINE_LOG_CATEGORY(LogVlet);

namespace
{
	FString GegevensMap(const FString& Naam)
	{
		const FString Project = FPaths::ConvertRelativePathToFull(FPaths::ProjectDir());
		for (const FString& Map : { Project / TEXT("Bron"), Project / TEXT("../../data"), Project / TEXT("Content/Data") })      // de losse versie heeft alleen Content/Data
		{
			if (FPaths::FileExists(Map / Naam)) return Map / Naam;
		}
		return FString();
	}

	std::string LeesTekst(const char* Naam)
	{
		TArray<uint8> Ruw;
		const FString Pad = GegevensMap(UTF8_TO_TCHAR(Naam));
		if (Pad.IsEmpty() || !FFileHelper::LoadFileToArray(Ruw, *Pad)) return std::string();
		return std::string(reinterpret_cast<const char*>(Ruw.GetData()), static_cast<size_t>(Ruw.Num()));
	}
}

AVletPawn::AVletPawn()
{
	PrimaryActorTick.bCanEverTick = true;
	Wortel = CreateDefaultSubobject<USceneComponent>(TEXT("Vlet"));
	Wortel->SetMobility(EComponentMobility::Movable);
	RootComponent = Wortel;
	Camera = CreateDefaultSubobject<UCameraComponent>(TEXT("Camera"));
	Camera->SetupAttachment(Wortel);
	Camera->SetUsingAbsoluteLocation(true);
	Camera->SetUsingAbsoluteRotation(true);
	Camera->SetFieldOfView(75.0f);
	// vaste belichting, net als in het Godot-spel: anders wordt de boot spierwit zodra je op donker water kijkt
	FPostProcessSettings& Beeld = Camera->PostProcessSettings;
	Beeld.bOverride_AutoExposureMethod = true;
	Beeld.AutoExposureMethod = AEM_Manual;
	Beeld.bOverride_AutoExposureApplyPhysicalCameraExposure = true;
	Beeld.AutoExposureApplyPhysicalCameraExposure = false;
	Beeld.bOverride_AutoExposureBias = true;
	Beeld.AutoExposureBias = 1.0f;
	AutoPossessPlayer = EAutoReceiveInput::Player0;
	bUseControllerRotationYaw = false;
}

void AVletPawn::BeginPlay()
{
	Super::BeginPlay();
	bProefvaart = FParse::Param(FCommandLine::Get(), TEXT("proefvaart"));
	bHulp = !bProefvaart;
	bHaven = FParse::Param(FCommandLine::Get(), TEXT("haven"));
	// -kwaliteit=laag, midden of hoog (hoog is de stand waarin de plas gemaakt is)
	if (FParse::Value(FCommandLine::Get(), TEXT("-kwaliteit="), Kwaliteit))
	{
		Kwaliteit = Kwaliteit.ToLower();
		Scalability::FQualityLevels Niveau;
		Niveau.SetFromSingleQualityLevel(Kwaliteit == TEXT("laag") ? 0 : Kwaliteit == TEXT("midden") ? 1 : 3);
		if (Kwaliteit == TEXT("hoog")) Niveau.ResolutionQuality = 0.0f;      // 0 = de scherpte die Unreal zelf bij het scherm kiest; vol uitgerekend kost een derde van de fps
		Scalability::SetQualityLevels(Niveau);
	}
	// om uit te proberen zonder opnieuw te bouwen: -belichting=0.5 en -waterkleur=1.5 (keer zo licht)
	FParse::Value(FCommandLine::Get(), TEXT("-belichting="), Camera->PostProcessSettings.AutoExposureBias);

	Spel = MakeUnique<vletspel::VletSpel>();
	const std::string Mis = Spel->laad(LeesTekst);
	if (!Mis.empty())
	{
		FoutTekst = FString::Printf(TEXT("Kan %s niet lezen."), UTF8_TO_TCHAR(Mis.c_str()));
		UE_LOG(LogVlet, Error, TEXT("%s"), *FoutTekst);
		return;
	}
	if (bHaven) Spel->zet_start(-505.0, -48.0, 270.0);

	for (int32 I = 0; I < vletspel::DELEN; I++) Delen.Add(MaakModel(UTF8_TO_TCHAR(vletspel::DEEL_NAAM[I])));
	for (size_t I = 0; I < Spel->lijnen().size(); I++) Lijnen.Add(MaakModel(TEXT("lijn"), false));

	MaakZeilen();
	MaakWater();
	MaakGeluid();

	bGeladen = true;
	for (int32 Nr = 0; Nr < 2; Nr++) TekenZeil(Nr, true);
	Teken();
	ZetCamera(0.0f);
}

void AVletPawn::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);
	if (!bGeladen) return;
	if (DeltaSeconds > 0.0f) Fps = FMath::Lerp(Fps > 0.0 ? Fps : 1.0 / DeltaSeconds, 1.0 / DeltaSeconds, 0.05);
	vletspel::Invoer In = LeesInvoer(DeltaSeconds);
	if (bProefvaart) Proefvaart(DeltaSeconds, In);
	Spel->verder(DeltaSeconds, In);
	if (!Spel->meters().bericht.empty())
	{
		BerichtTekst = UTF8_TO_TCHAR(Spel->meters().bericht.c_str());
		BerichtTijd = 2.5;
	}
	BerichtTijd -= DeltaSeconds;
	if (BerichtTijd <= 0.0) BerichtTekst.Reset();
	Teken();
	SpeelGeluid(DeltaSeconds);
	ZetCamera(DeltaSeconds);
}
