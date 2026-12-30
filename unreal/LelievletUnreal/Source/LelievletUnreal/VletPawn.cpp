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
#include "VletGegevens.h"
#include "VletHulp.h"
#include "VletLaadscherm.h"
#include "VletRedding.h"

DEFINE_LOG_CATEGORY(LogVlet);

namespace
{
	std::string LeesTekst(const char* Naam)
	{
		TArray<uint8> Ruw;
		const FString Pad = AVletPawn::GegevensPad(UTF8_TO_TCHAR(Naam));
		if (Pad.IsEmpty() || !FFileHelper::LoadFileToArray(Ruw, *Pad)) return std::string();
		return std::string(reinterpret_cast<const char*>(Ruw.GetData()), static_cast<size_t>(Ruw.Num()));
	}
}

FString AVletPawn::GegevensPad(const FString& Naam) { return VletGegevensPad(Naam); }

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
	Camera->SetFieldOfView(KIJKHOEK);
	// vaste belichting, net als in het Godot-spel: anders wordt de boot spierwit zodra je op donker water kijkt
	FPostProcessSettings& Beeld = Camera->PostProcessSettings;
	Beeld.bOverride_AutoExposureMethod = true;
	Beeld.AutoExposureMethod = AEM_Manual;
	Beeld.bOverride_AutoExposureApplyPhysicalCameraExposure = true;
	Beeld.AutoExposureApplyPhysicalCameraExposure = false;
	Beeld.bOverride_AutoExposureBias = true;
	Beeld.AutoExposureBias = 1.0f;      // per dagdeel in VletDag.cpp
	AutoPossessPlayer = EAutoReceiveInput::Player0;
	bUseControllerRotationYaw = false;
}

void AVletPawn::BeginPlay()
{
	Super::BeginPlay();
	bProefvaart = FParse::Param(FCommandLine::Get(), TEXT("proefvaart"));
	bMenuFoto = FParse::Param(FCommandLine::Get(), TEXT("menufoto"));
	Bouw.bFoto = FParse::Param(FCommandLine::Get(), TEXT("bouwfoto"));
	bLesFoto = Bouw.bFoto || vletredding::Aan() || FParse::Param(FCommandLine::Get(), TEXT("lesfoto"));
	bMotorFoto = FParse::Param(FCommandLine::Get(), TEXT("ribfoto"));
	bAvontuurFoto = FParse::Param(FCommandLine::Get(), TEXT("avontuurfoto"));
	bPadFoto = FParse::Param(FCommandLine::Get(), TEXT("padfoto"));
	bUitlegFoto = FParse::Param(FCommandLine::Get(), TEXT("uitlegfoto"));
	bRouteFoto = FParse::Param(FCommandLine::Get(), TEXT("routefoto")) || FParse::Param(FCommandLine::Get(), TEXT("avontuursluisfoto"));
	bPontonFoto = FParse::Param(FCommandLine::Get(), TEXT("pontonfoto"));
	bEffectFoto = FParse::Param(FCommandLine::Get(), TEXT("effectfoto"));
	bBootFoto = FParse::Param(FCommandLine::Get(), TEXT("bootfoto"));
	bNatuurFoto = FParse::Param(FCommandLine::Get(), TEXT("natuurfoto"));
	bFpsProef = FParse::Param(FCommandLine::Get(), TEXT("fpsproef"));
	bZwaanFoto = FParse::Param(FCommandLine::Get(), TEXT("zwaanfoto"));
	bSloepFoto = FParse::Param(FCommandLine::Get(), TEXT("sloepfoto"));
	bSteigerFoto = FParse::Param(FCommandLine::Get(), TEXT("steigerfoto"));
	Bami.bFoto = FParse::Param(FCommandLine::Get(), TEXT("bamifoto"));
	Eigen.bFoto = FParse::Param(FCommandLine::Get(), TEXT("vletfoto"));
	Helling.bFoto = FParse::Param(FCommandLine::Get(), TEXT("loodsfoto"));
	Schade.bFoto = FParse::Param(FCommandLine::Get(), TEXT("schadefoto"));
	Klus.bFoto = FParse::Param(FCommandLine::Get(), TEXT("klusfoto"));
	Helling.bFoto = Helling.bFoto || Klus.bFoto;      // begint met dezelfde rit
	bLaadfilm = FParse::Param(FCommandLine::Get(), TEXT("laadfilm"));
	bWalFoto = bLaadfilm || Bami.bFoto || Eigen.bFoto || Schade.bFoto || Helling.bFoto || bMotorFoto || bAvontuurFoto || bRouteFoto || bPontonFoto || bEffectFoto || bBootFoto || bNatuurFoto || bZwaanFoto || bSloepFoto || bSteigerFoto || bFpsProef || FParse::Param(FCommandLine::Get(), TEXT("walfoto"));
	FParse::Value(FCommandLine::Get(), TEXT("-samenfoto="), SamenFoto);
	bHulp = !bProefvaart;
	LeesInstellingen();
	LeesGebied();
	LeesKeuzes();
	if (PlekElders())      // de vorige keer op de andere kaart gestopt
	{
		Reis(PlekNr, *ReisDoel);
		return;
	}
	BeginDag();

	Spel = MakeUnique<vletspel::VletSpel>();
	const std::string Mis = Spel->laad(LeesTekst, Gebied);
	Spel->laat_rondvaren(true);
	Spel->vul_haven(!MetFotos() || Bami.bFoto || bSteigerFoto || bFpsProef);      // op de andere foto's blijft de haven zoals hij was
	if (!Mis.empty())
	{
		FoutTekst = FString::Printf(TEXT("Kan %s niet lezen."), UTF8_TO_TCHAR(Mis.c_str()));
		UE_LOG(LogVlet, Error, TEXT("%s"), *FoutTekst);
		return;
	}
	LeesEigen();
	Spel->zet_windkracht(2 + BeginWind);
	ZetBoot(BootNr);      // voor BeginPlek: een andere soort boot begint opnieuw
	BeginPlek();

	for (int32 I = 0; I < vletspel::DELEN; I++) Delen.Add(MaakModel(UTF8_TO_TCHAR(vletspel::DEEL_NAAM[I])));
	NaamDeel = MaakModel(TEXT("naam_3"), false);
	MaakZeilen();
	MaakLoper();
	MaakMotorboten();
	MaakWater();
	MaakEffecten();
	MaakWolken(); MaakPlantenwind(); MaakLantaarns();
	MaakSluis();
	MaakHelling();
	MaakSchade();
	MaakKlus();
	MaakGeluid();
	MaakSpullen();
	LeesSamen();
	BeginPad();

	bGeladen = true;
	Teken();
	ZetCamera(0.0f);
	MaakMeters();
	const bool bZelf = bProefvaart || bWalFoto || bPadFoto || bUitlegFoto || !SamenFoto.IsEmpty();      // vaart vanzelf en maakt foto's
	vletlaad::WachtOpBeeld(GetWorld(), bZelf || bMenuFoto || bLesFoto ? 12.0 : 45.0);      // de eerste foto komt na 20 s
	if (!bZelf) KomAan();
}

void AVletPawn::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);
	if (!bGeladen) return;
	if (DeltaSeconds > 0.0f) Fps = FMath::Lerp(Fps > 0.0 ? Fps : 1.0 / DeltaSeconds, 1.0 / DeltaSeconds, 0.05);
	if (bMenuFoto) MenuFotos(DeltaSeconds);
	if (bLesFoto) LesFotos(DeltaSeconds);
	if (bPadFoto) PadFotos(DeltaSeconds);
	WerkReisBij(DeltaSeconds);
	if (!bMenu) LetOpController();
	const bool bKnoppen = LesSchermOpen();      // de toets waarmee je een scherm sluit, is niet ook voor de boot
	WerkLessenBij(DeltaSeconds);
	WerkSamenBij();
	BewaarEigen(DeltaSeconds);
	if (!bGeladen) return;      // op weg naar een andere kaart
	vletspel::Invoer In;
	const bool bVaart = !bMenu && !bKnoppen && !LesSchermOpen();
	if (bMenu || (LesSchermOpen() && !Spel->in_les())) In = MenuVaart(DeltaSeconds);
	else if (bVaart) In = LeesInvoer(DeltaSeconds);
	if (bProefvaart) Proefvaart(DeltaSeconds, In);
	if (!SamenFoto.IsEmpty()) SamenFotos(DeltaSeconds, In);
	if (bWalFoto)
	{
		if (bLaadfilm) LaadFilm(DeltaSeconds);
		else if (bMotorFoto) MotorFotos(DeltaSeconds);
		else if (bAvontuurFoto) AvontuurFotos(DeltaSeconds);
		else if (bEffectFoto) EffectFotos(DeltaSeconds);
		else if (bBootFoto) BootFotos(DeltaSeconds);
		else if (bNatuurFoto) NatuurFotos(DeltaSeconds);
		else if (bZwaanFoto) ZwaanFotos(DeltaSeconds);
		else if (bSloepFoto) SloepFotos(DeltaSeconds);
		else if (Bami.bFoto) BamiFotos(DeltaSeconds);
		else if (bSteigerFoto) SteigerFotos(DeltaSeconds);
		else if (bFpsProef) FpsProef(DeltaSeconds);
		else if (Eigen.bFoto) EigenFotos(DeltaSeconds);
		else if (Schade.bFoto) SchadeFotos(DeltaSeconds);
		else if (Helling.bFoto) HellingFotos(DeltaSeconds);
		else if (bRouteFoto) RouteFotos(DeltaSeconds);
		else if (bPontonFoto) PontonFotos(DeltaSeconds);
		else WalFotos(DeltaSeconds);
		In = WalIn;
	}
	if (bUitlegFoto)
	{
		UitlegFotos(DeltaSeconds);
		In = WalIn;
	}
	if (!MetFotos()) VolgSnelheid(Keuzes()[4].Standen[BeeldNr], bVaart && !Pauze(), DeltaSeconds);
	Spel->verder(Pauze() ? 0.0 : DeltaSeconds, In);
	if (!Spel->meters().bericht.empty())
	{
		BerichtTekst = UTF8_TO_TCHAR(Spel->meters().bericht.c_str());
		BerichtTijd = FMath::Max(2.5, BerichtTekst.Len() * 0.06);      // een lange uitleg blijft langer staan
	}
	BerichtTijd -= DeltaSeconds;
	if (BerichtTijd <= 0.0) BerichtTekst.Reset();
	Teken();
	TekenWolken(Pauze() ? 0.0f : DeltaSeconds); TekenPlantenwind(Pauze() ? 0.0f : DeltaSeconds);
	TekenSluis(); TekenSluisLicht(); TekenSluisRamen(); TekenLantaarns(DeltaSeconds);
	TekenHelling();
	TekenKlus();
	TekenBami();
	TekenPontons();
	TekenLoper();
	TekenSpullen();
	SpeelGeluid(DeltaSeconds);
	if (!FilmCamera() && !VlagCamera() && !ZwaanCamera() && !SloepCamera()) ZetCamera(DeltaSeconds);
	MaakPadBeeld(bVaart && !bMenu && !LesSchermOpen());
}
