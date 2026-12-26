#include "VletPawn.h"

#include "Engine/Engine.h"
#include "Engine/GameViewportClient.h"
#include "HAL/PlatformMisc.h"
#include "RHI.h"
#include "Scalability.h"
#include "Async/ParallelFor.h"
#include "Camera/CameraComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/Texture2D.h"
#include "Engine/World.h"
#include "GameFramework/PlayerController.h"
#include "InputCoreTypes.h"
#include "Kismet/KismetSystemLibrary.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "Misc/App.h"
#include "Misc/CommandLine.h"
#include "Misc/FileHelper.h"
#include "Misc/Parse.h"
#include "Misc/Paths.h"
#include "ProceduralMeshComponent.h"
#include "RHITypes.h"
#include "TextureResource.h"
#include "UnrealClient.h"
#if WITH_EDITOR
#include "ShaderCompiler.h"
#endif

DEFINE_LOG_CATEGORY_STATIC(LogVlet, Log, All);

using vletspel::Punt;

namespace
{
	// Het spel rekent in meters met y omhoog en z naar stuurboord, Unreal in centimeters met z omhoog en y naar rechts.
	FVector Richting(const Punt& P) { return FVector(P.x, P.z, P.y); }
	FVector Plek(const Punt& P) { return Richting(P) * 100.0; }

	FTransform Omzetten(const vletspel::Houding& H)
	{
		// de schaal apart: het spel zet alleen lijnen en de rijglijn op maat
		const FVector X = Richting(H.x), Y = Richting(H.z), Z = Richting(H.y);
		const FMatrix M(X.GetSafeNormal(), Y.GetSafeNormal(), Z.GetSafeNormal(), FVector::ZeroVector);
		return FTransform(FQuat(M), Plek(H.plek), FVector(X.Size(), Y.Size(), Z.Size()));
	}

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

	/// Sturen met de stick: rond het midden fijn, vol roer pas helemaal opzij (Pad.stuurkromme).
	double Stuurkromme(double X)
	{
		const double A = FMath::Abs(X);
		if (A <= 0.12) return 0.0;
		const double R = FMath::Min((A - 0.12) / 0.83, 1.0);
		return FMath::Sign(X) * (FMath::Exp(3.0 * R) - 1.0) / (FMath::Exp(3.0) - 1.0);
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

UStaticMeshComponent* AVletPawn::MaakModel(const TCHAR* Naam, bool bSchaduw)
{
	UStaticMesh* Model = LoadObject<UStaticMesh>(nullptr, *FString::Printf(TEXT("/Game/Plas/vlet/%s.%s"), Naam, Naam));
	if (!Model)
	{
		FoutTekst = FString::Printf(TEXT("Model '%s' ontbreekt. Open het project eerst een keer in de Unreal Editor, dan wordt de plas gebouwd."), Naam);
		UE_LOG(LogVlet, Error, TEXT("%s"), *FoutTekst);
	}
	UStaticMeshComponent* Deel = NewObject<UStaticMeshComponent>(this);
	Deel->SetMobility(EComponentMobility::Movable);
	Deel->SetStaticMesh(Model);
	Deel->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Deel->SetCastShadow(bSchaduw);
	Deel->SetupAttachment(Wortel);
	Deel->RegisterComponent();
	return Deel;
}

UTexture2D* AVletPawn::MaakPlaatje(int32 Breedte, int32 Hoogte)
{
	UTexture2D* Plaatje = UTexture2D::CreateTransient(Breedte, Hoogte, PF_A32B32G32R32F);
	Plaatje->SRGB = false;
	Plaatje->Filter = TF_Nearest;
	Plaatje->AddressX = TA_Clamp;
	Plaatje->AddressY = TA_Clamp;
	Plaatje->NeverStream = true;
	Plaatje->UpdateResource();
	return Plaatje;
}

void AVletPawn::VulPlaatje(UTexture2D* Plaatje, const std::vector<float>& Getallen)
{
	const int32 Breedte = Plaatje->GetSizeX(), Hoogte = Plaatje->GetSizeY();
	const SIZE_T Bytes = static_cast<SIZE_T>(Breedte) * Hoogte * 4 * sizeof(float);
	if (Getallen.size() * sizeof(float) != Bytes) return;
	// de tekendraad leest dit later, dus een eigen kopie die hij zelf opruimt
	uint8* Kopie = static_cast<uint8*>(FMemory::Malloc(Bytes));
	FMemory::Memcpy(Kopie, Getallen.data(), Bytes);
	FUpdateTextureRegion2D* Vak = new FUpdateTextureRegion2D(0, 0, 0, 0, Breedte, Hoogte);
	Plaatje->UpdateTextureRegions(0, 1, Vak, Breedte * 4 * sizeof(float), 4 * sizeof(float), Kopie,
		[](uint8* Data, const FUpdateTextureRegion2D* Vakken) { FMemory::Free(Data); delete Vakken; });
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

	const TCHAR* ZeilNaam[2] = { TEXT("groot"), TEXT("fok") };
	const TCHAR* KantNaam[2] = { TEXT("bb"), TEXT("sb") };
	for (int32 I = 0; I < 4; I++)
	{
		UProceduralMeshComponent* Doek = NewObject<UProceduralMeshComponent>(this);
		Doek->SetMobility(EComponentMobility::Movable);
		Doek->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		// de twee kanten liggen op elkaar; alleen de ene geeft schaduw, anders komt er geen licht door het doek
		Doek->SetCastShadow(I % 2 == 0);
		Doek->bCastShadowAsTwoSided = true;
		Doek->SetupAttachment(Wortel);
		Doek->RegisterComponent();
		const FString Naam = FString::Printf(TEXT("M_zeil_%s_%s"), ZeilNaam[I / 2], KantNaam[I % 2]);
		Doek->SetMaterial(0, LoadObject<UMaterialInterface>(nullptr, *FString::Printf(TEXT("/Game/Plas/materialen/%s.%s"), *Naam, *Naam)));
		Zeilen.Add(Doek);
	}

	Water = MaakModel(TEXT("water"), false);
	Water->SetUsingAbsoluteLocation(true);
	Water->SetUsingAbsoluteRotation(true);
	Water->SetUsingAbsoluteScale(true);
	Water->SetWorldTransform(FTransform::Identity);
	WaterMateriaal = Water->CreateDynamicMaterialInstance(0);
	GolfPlaatje = MaakPlaatje(vletspel::Golfplaatjes::GOLF_B, vletspel::Golfplaatjes::GOLF_H);
	TabelPlaatje = MaakPlaatje(vletspel::Golfplaatjes::TAB_B, vletspel::Golfplaatjes::TAB_H);
	HekPlaatje = MaakPlaatje(vletspel::Hekgolf::N, vletspel::Hekgolf::N);
	VeldPlaatje = MaakPlaatje(vletspel::Golfplaatjes::VELD, vletspel::Golfplaatjes::VELD);
	if (WaterMateriaal)
	{
		WaterMateriaal->SetTextureParameterValue(TEXT("Golven"), GolfPlaatje);
		WaterMateriaal->SetTextureParameterValue(TEXT("Tabel"), TabelPlaatje);
		WaterMateriaal->SetTextureParameterValue(TEXT("Veld"), VeldPlaatje);
		WaterMateriaal->SetTextureParameterValue(TEXT("Hekgolf"), HekPlaatje);
		float Lichter = 1.0f;
		if (FParse::Value(FCommandLine::Get(), TEXT("-waterkleur="), Lichter))
		{
			FLinearColor Kleur;
			if (WaterMateriaal->GetVectorParameterValue(FMaterialParameterInfo(TEXT("Waterkleur")), Kleur)) WaterMateriaal->SetVectorParameterValue(TEXT("Waterkleur"), Kleur * Lichter);
		}
	}

	bGeladen = true;
	for (int32 Nr = 0; Nr < 2; Nr++) TekenZeil(Nr, true);
	Teken();
	ZetCamera(0.0f);
}

vletspel::Invoer AVletPawn::LeesInvoer(float DeltaSeconds)
{
	vletspel::Invoer In;
	const APlayerController* Speler = Cast<APlayerController>(GetController());
	if (!Speler) return In;
	const auto Vast = [&](std::initializer_list<FKey> Toetsen) { for (const FKey& K : Toetsen) if (Speler->IsInputKeyDown(K)) return 1.0; return 0.0; };
	const auto Tik = [&](std::initializer_list<FKey> Toetsen) { for (const FKey& K : Toetsen) if (Speler->WasInputKeyJustPressed(K)) return true; return false; };
	const auto As = [&](const FKey& K) { return static_cast<double>(Speler->GetInputAnalogKeyState(K)); };

	In.roer = Vast({ EKeys::D, EKeys::Right }) - Vast({ EKeys::A, EKeys::Left });
	In.stick = Stuurkromme(As(EKeys::Gamepad_LeftX));
	In.roer_midden = Vast({ EKeys::Zero }) > 0.0;
	In.grootschoot = Vast({ EKeys::S, EKeys::Down, EKeys::Gamepad_RightShoulder }) - Vast({ EKeys::W, EKeys::Up });
	In.fokkenschoot = Vast({ EKeys::E, EKeys::Gamepad_LeftShoulder }) - Vast({ EKeys::Q });
	In.groot_trigger = As(EKeys::Gamepad_RightTriggerAxis);
	In.fok_trigger = As(EKeys::Gamepad_LeftTriggerAxis);
	In.bemanning_voor = Vast({ EKeys::I, EKeys::Gamepad_DPad_Up }) - Vast({ EKeys::J, EKeys::Gamepad_DPad_Down });
	In.uitzitten = Vast({ EKeys::M, EKeys::Gamepad_DPad_Right }) - Vast({ EKeys::N, EKeys::Gamepad_DPad_Left });
	In.piekeval = Vast({ EKeys::Two }) - Vast({ EKeys::One });
	In.onderlijk = Vast({ EKeys::Four }) - Vast({ EKeys::Three });
	In.leioog = Vast({ EKeys::Six }) - Vast({ EKeys::Five });
	In.fok_over = Tik({ EKeys::F, EKeys::Gamepad_FaceButton_Bottom });
	In.zwaard = Tik({ EKeys::Z, EKeys::Gamepad_FaceButton_Right });
	In.hijs_groot = Tik({ EKeys::Seven });
	In.hijs_fok = Tik({ EKeys::Eight });
	In.rif = Tik({ EKeys::Period });
	In.stormfok = Tik({ EKeys::Slash });
	In.hozen = Tik({ EKeys::L });
	In.vanzelf_uitzitten = Tik({ EKeys::U, EKeys::Gamepad_LeftThumbstick });
	In.opnieuw = Tik({ EKeys::R, EKeys::Gamepad_Special_Left });
	In.windkracht = (Tik({ EKeys::Equals, EKeys::Add }) ? 1 : 0) - (Tik({ EKeys::Hyphen, EKeys::Subtract }) ? 1 : 0);

	if (Tik({ EKeys::H, EKeys::Gamepad_Special_Right })) bHulp = !bHulp;
	if (Tik({ EKeys::C, EKeys::Gamepad_FaceButton_Top }))
	{
		Stand = static_cast<ECamera>((static_cast<uint8>(Stand) + 1) % static_cast<uint8>(ECamera::Aantal));
		bKijkKlaar = false;
		const TCHAR* Namen[] = { TEXT("Camera: volgen"), TEXT("Camera: vrij"), TEXT("Camera: aan boord"), TEXT("Camera: van boven") };
		BerichtTekst = Namen[static_cast<uint8>(Stand)];
		BerichtTijd = 2.5;
	}
	if (Tik({ EKeys::Escape }) && !GetWorld()->IsPlayInEditor())
	{
		UKismetSystemLibrary::QuitGame(this, nullptr, EQuitPreference::Quit, false);
	}

	// rondkijken: muis met een knop ingedrukt, of de rechterstick
	if (Vast({ EKeys::LeftMouseButton, EKeys::RightMouseButton }) > 0.0)
	{
		float X = 0.0f, Y = 0.0f;
		Speler->GetInputMouseDelta(X, Y);
		KijkRichting -= X * 0.03;
		KijkHoogte -= Y * 0.02;
		KijkRust = 0.0;
	}
	const double SX = As(EKeys::Gamepad_RightX), SY = As(EKeys::Gamepad_RightY);
	if (FMath::Abs(SX) > 0.18 || FMath::Abs(SY) > 0.18)
	{
		KijkRichting -= SX * 2.4 * DeltaSeconds;
		KijkHoogte -= SY * 1.4 * DeltaSeconds;
		KijkRust = 0.0;
	}
	KijkHoogte = FMath::Clamp(KijkHoogte, -0.35, 1.3);
	if (Tik({ EKeys::MouseScrollUp })) KijkAfstand *= 0.9;
	if (Tik({ EKeys::MouseScrollDown })) KijkAfstand *= 1.11;
	KijkAfstand = FMath::Clamp(KijkAfstand, 5.0, 60.0);
	return In;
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
	ZetCamera(DeltaSeconds);
}

void AVletPawn::Teken()
{
	Wortel->SetWorldTransform(Omzetten(Spel->boot()));
	for (int32 I = 0; I < Delen.Num(); I++)
	{
		const vletspel::Houding H = Spel->deel(static_cast<vletspel::Deel>(I));
		Delen[I]->SetVisibility(H.zichtbaar);
		if (H.zichtbaar) Delen[I]->SetRelativeTransform(Omzetten(H));
	}
	for (int32 I = 0; I < Lijnen.Num(); I++)
	{
		const vletspel::Houding& H = Spel->lijnen()[I];
		Lijnen[I]->SetVisibility(H.zichtbaar);
		if (!H.zichtbaar) continue;
		// een lijn blijft minstens ongeveer een beeldpunt breed, anders valt hij in de verte in streepjes uiteen
		FTransform T = Omzetten(H);
		const double Ver = FVector::Dist(Camera->GetComponentLocation(), Wortel->GetComponentLocation()) * 0.01;
		const double Dik = FMath::Max(1.0, Ver * 0.0008 / FMath::Max(T.GetScale3D().X, 0.0001));
		T.SetScale3D(T.GetScale3D() * FVector(Dik, Dik, 1.0));
		Lijnen[I]->SetRelativeTransform(T);
	}
	for (int32 Nr = 0; Nr < 2; Nr++) TekenZeil(Nr, false);
	TekenWater();
}

void AVletPawn::TekenZeil(int32 Nr, bool bEersteKeer)
{
	const vletspel::Zeil& Z = Spel->zeil(Nr);
	const vletspel::ZeilVorm& Vorm = Spel->zeilvorm(Nr);
	const int32 N = static_cast<int32>(Z.punten.size());
	for (int32 Kant = 0; Kant < 2; Kant++)
	{
		TArray<FVector> Punten, Normalen;
		TArray<FVector2D> Uv;
		Punten.Reserve(N);
		Normalen.Reserve(N);
		const std::vector<float>& U = Kant == 0 ? Vorm.uv_bb : Vorm.uv_sb;
		for (int32 I = 0; I < N; I++)
		{
			Punten.Add(Plek(Z.punten[I]));
			Normalen.Add(Richting(Z.normalen[I]) * (Kant == 0 ? 1.0 : -1.0));
		}
		UProceduralMeshComponent* Doek = Zeilen[Nr * 2 + Kant];
		if (!bEersteKeer)
		{
			Doek->UpdateMeshSection(0, Punten, Normalen, Uv, TArray<FColor>(), TArray<FProcMeshTangent>());
			continue;
		}
		for (int32 I = 0; I < N; I++) Uv.Add(FVector2D(U[I * 2], U[I * 2 + 1]));
		TArray<int32> Driehoeken;
		const std::vector<int32_t>& D = Kant == 0 ? Vorm.driehoeken_bb : Vorm.driehoeken_sb;
		for (size_t T = 0; T + 2 < D.size(); T += 3)      // Unreal telt de hoeken andersom
		{
			Driehoeken.Add(D[T]);
			Driehoeken.Add(D[T + 2]);
			Driehoeken.Add(D[T + 1]);
		}
		Doek->CreateMeshSection(0, Punten, Driehoeken, Normalen, Uv, TArray<FColor>(), TArray<FProcMeshTangent>(), false);
	}
}

void AVletPawn::TekenWater()
{
	if (!WaterMateriaal) return;
	// het net schuift met de boot mee in stappen van één vak, zodat de golven stil blijven staan ten opzichte van de oever
	constexpr double Vak = 0.25;
	const vletspel::Houding B = Spel->boot();
	const double X = FMath::RoundToDouble(B.plek.x / Vak) * Vak, Z = FMath::RoundToDouble(B.plek.z / Vak) * Vak;
	Water->SetWorldLocation(FVector(X, Z, 0.0) * 100.0);
	const vletspel::Golfplaatjes& G = Spel->golven(X, Z);
	VulPlaatje(GolfPlaatje, G.golven);
	if (G.versie != WaterVersie)
	{
		WaterVersie = G.versie;
		VulPlaatje(TabelPlaatje, G.tabel);
		VulPlaatje(VeldPlaatje, G.veld);
	}
	vletspel::Hekgolf& Hek = Spel->hekgolf();
	if (Hek.begin())
	{
		ParallelFor(vletspel::Hekgolf::BLOKKEN, [&Hek](int32 Nr) { Hek.blok(Nr); });
		VulPlaatje(HekPlaatje, Hek.veld());
	}
	// alles hieronder in meters en in de assen van het spel; het materiaal rekent ook zo
	const auto Drie = [&](const TCHAR* Naam, double A, double C, double E) { WaterMateriaal->SetVectorParameterValue(Naam, FLinearColor(A, C, E, 0.0f)); };
	Drie(TEXT("Plek"), X, Z, G.rimpel);
	Drie(TEXT("Hek"), Hek.hoek_x() - X, Hek.hoek_z() - Z, vletspel::Hekgolf::TEXEL);
	Drie(TEXT("Tp"), G.tp_laag, G.tp_hoog, 0.0);
	Drie(TEXT("Boot"), B.plek.x - X, B.plek.y, B.plek.z - Z);
	Drie(TEXT("BootX"), B.x.x, B.x.y, B.x.z);
	Drie(TEXT("BootY"), B.y.x, B.y.y, B.y.z);
	Drie(TEXT("BootZ"), B.z.x, B.z.y, B.z.z);
}

void AVletPawn::ZetCamera(float DeltaSeconds)
{
	// zelfde standen als in scripts/main.gd; hoeken in de assen van het spel
	const vletspel::Houding B = Spel->boot();
	const double Koers = FMath::Atan2(-B.x.z, B.x.x);
	Punt Oog, Doel;
	FVector Boven = FVector::UpVector;
	KijkRust += DeltaSeconds;
	if (!bKijkKlaar)
	{
		KijkRichting = Stand == ECamera::AanBoord ? 0.0 : Koers + UE_DOUBLE_PI;
		KijkHoogte = Stand == ECamera::AanBoord ? 0.05 : 0.22;
		KijkDoel = { B.plek.x, B.plek.y + 1.3, B.plek.z };
	}
	if (Stand == ECamera::AanBoord)
	{
		const double Kant = Spel->deel(vletspel::MENSEN_SB).zichtbaar ? 1.0 : -1.0;
		const Punt P{ -1.75, 1.45, 0.42 * Kant };
		Oog = { B.plek.x + B.x.x * P.x + B.y.x * P.y + B.z.x * P.z, B.plek.y + B.x.y * P.x + B.y.y * P.y + B.z.y * P.z, B.plek.z + B.x.z * P.x + B.y.z * P.y + B.z.z * P.z };
		const double H = Koers + KijkRichting, L = KijkHoogte - 0.05;
		Doel = { Oog.x + FMath::Cos(H) * FMath::Cos(L) * 10.0, Oog.y + FMath::Sin(L) * 10.0, Oog.z - FMath::Sin(H) * FMath::Cos(L) * 10.0 };
	}
	else if (Stand == ECamera::Boven)
	{
		Doel = B.plek;
		Oog = { Doel.x, Doel.y + KijkAfstand * 3.0, Doel.z };
		Boven = Richting({ 0.0, 0.0, -1.0 });
	}
	else
	{
		if (Stand == ECamera::Volgen && KijkRust > 2.5)
		{
			KijkRichting += FMath::UnwindRadians(Koers + UE_DOUBLE_PI - KijkRichting) * FMath::Min(1.0, DeltaSeconds * 0.8);
		}
		// de boot blijft vast in beeld, alleen het deinen wordt gedempt
		KijkDoel.x = B.plek.x;
		KijkDoel.z = B.plek.z;
		KijkDoel.y = FMath::Lerp(KijkDoel.y, B.plek.y + 1.3, FMath::Min(1.0, DeltaSeconds * 6.0));
		Doel = KijkDoel;
		const double C = FMath::Cos(KijkHoogte);
		Oog = { Doel.x + FMath::Cos(KijkRichting) * C * KijkAfstand, Doel.y + FMath::Sin(KijkHoogte) * KijkAfstand, Doel.z - FMath::Sin(KijkRichting) * C * KijkAfstand };
		Oog.y = FMath::Max(Oog.y, Spel->waterhoogte(Oog.x, Oog.z) + 0.5);
	}
	bKijkKlaar = true;
	const FVector Van = Plek(Oog);
	Camera->SetWorldLocationAndRotation(Van, FRotationMatrix::MakeFromXZ(Plek(Doel) - Van, Boven).ToQuat());
}

void AVletPawn::Foto(const TCHAR* Naam)
{
	const FString Pad = FPaths::ConvertRelativePathToFull(FPaths::ProjectDir()) / TEXT("Beelden") / Kwaliteit / FString::Printf(TEXT("%s.png"), Naam);
	FScreenshotRequest::RequestScreenshot(Pad, true, false);
}

void AVletPawn::Proefvaart(float DeltaSeconds, vletspel::Invoer& In)
{
	In = vletspel::Invoer();
	In.automaat = true;
	In.koers_doel = bHaven ? 270.0 : ProefTijd < 24.0 ? 73.0 : 205.0;      // halve wind, dan door de wind over de andere boeg
	ProefWacht += DeltaSeconds;
#if WITH_EDITOR
	const bool bShaders = GShaderCompilingManager && GShaderCompilingManager->IsCompiling();
#else
	const bool bShaders = false;
#endif
	// eerst alles laten laden; de boot vaart alvast, en begint daarna opnieuw
	if (ProefStap == 0)
	{
		if (ProefWacht < 20.0 || (bShaders && ProefWacht < 900.0)) return;
		ProefStap = 1;
		In.opnieuw = true;
		UE_LOG(LogVlet, Display, TEXT("Proefvaart begint na %.0f s laden"), ProefWacht);
		return;
	}
	ProefTijd += DeltaSeconds;
	if (ProefTijd > 3.0) ProefBeelden.Add(DeltaSeconds);

	struct FMoment { double Tijd; ECamera Camera; double Richting, Hoogte, Afstand; const TCHAR* Naam; };
	// Richting: graden vanaf de boeg, tegen de klok in
	static const FMoment Momenten[] = {
		{ 10.0, ECamera::Vrij, 180.0, 0.22, 12.0, TEXT("vaart_1_achter") },
		{ 15.0, ECamera::Vrij, 40.0, 0.06, 13.0, TEXT("vaart_2_lij") },
		{ 20.0, ECamera::AanBoord, 0.0, 0.05, 12.0, TEXT("vaart_3_aan_boord") },
		{ 29.0, ECamera::Vrij, 200.0, 0.30, 11.0, TEXT("vaart_4_overstag") },
		{ 42.0, ECamera::Vrij, 230.0, 0.16, 12.0, TEXT("vaart_5_andere_boeg") },
		{ 47.0, ECamera::Boven, 0.0, 0.2, 9.0, TEXT("vaart_6_boven") },
	};
	// -haven: vanaf het water op de steiger van Maasgroep 18 af, en er blijven liggen
	static const FMoment Haven[] = {
		{ 6.0, ECamera::Vrij, 150.0, 0.18, 14.0, TEXT("haven_1_aankomst") },
		{ 12.0, ECamera::AanBoord, 0.0, 0.05, 12.0, TEXT("haven_2_aan_boord") },
		{ 24.0, ECamera::Vrij, 100.0, 0.25, 12.0, TEXT("haven_3_steiger") },
		{ 30.0, ECamera::Vrij, 200.0, 0.45, 45.0, TEXT("haven_4_overzicht") },
		{ 36.0, ECamera::Vrij, 250.0, 0.10, 20.0, TEXT("haven_5_jachthaven") },
	};
	const int32 Nr = ProefStap - 1;
	if (Nr < (bHaven ? UE_ARRAY_COUNT(Haven) : UE_ARRAY_COUNT(Momenten)))
	{
		const FMoment& M = bHaven ? Haven[Nr] : Momenten[Nr];
		if (Stand != M.Camera) { Stand = M.Camera; bKijkKlaar = true; }
		const vletspel::Houding B = Spel->boot();
		KijkRichting = FMath::DegreesToRadians(M.Richting) + (Stand == ECamera::AanBoord ? 0.0 : FMath::Atan2(-B.x.z, B.x.x));
		KijkHoogte = M.Hoogte;
		KijkAfstand = M.Afstand;
		if (ProefTijd >= M.Tijd) { Foto(M.Naam); ProefStap++; }
		if (!bHaven && Nr == 3 && ProefTijd > 24.0 && Spel->meters().fok_bak && FMath::FloorToInt32(ProefTijd * 2.0) != FMath::FloorToInt32((ProefTijd - DeltaSeconds) * 2.0)) In.fok_over = true;
		return;
	}
	if (ProefTijd < 50.0) return;

	double Som = 0.0;
	for (const float D : ProefBeelden) Som += D;
	ProefBeelden.Sort();
	const int32 N = ProefBeelden.Num();
	const double Traag = N > 0 ? ProefBeelden[FMath::Clamp(FMath::FloorToInt32(N * 0.99), 0, N - 1)] : 0.0;
	const vletspel::Meters& M = Spel->meters();
	const FIntPoint Maat = GEngine && GEngine->GameViewport && GEngine->GameViewport->Viewport ? GEngine->GameViewport->Viewport->GetSizeXY() : FIntPoint::ZeroValue;
	const FString Verslag = FString::Printf(TEXT("%s, %s, %d x %d\nkwaliteit %s\ngemiddeld %.1f fps, traagste 1%%: %.1f fps, %d beelden\nvaart %.1f knopen, koers %.0f, helling %.0f, water in de boot %.0f kg\n"),
		*FPlatformMisc::GetCPUBrand().TrimStartAndEnd(), *GRHIAdapterName, Maat.X, Maat.Y, Kwaliteit.IsEmpty() ? TEXT("standaard") : *Kwaliteit,
		Som > 0.0 ? N / Som : 0.0, Traag > 0.0 ? 1.0 / Traag : 0.0, N, M.vaart_kn, M.koers, M.helling, M.water_kg);
	FFileHelper::SaveStringToFile(Verslag, *(FPaths::ProjectDir() / TEXT("Beelden") / Kwaliteit / (bHaven ? TEXT("haven.txt") : TEXT("proefvaart.txt"))));
	UE_LOG(LogVlet, Display, TEXT("Proefvaart klaar: %s"), *Verslag);
	bProefvaart = false;
	UKismetSystemLibrary::QuitGame(this, nullptr, EQuitPreference::Quit, false);
}
