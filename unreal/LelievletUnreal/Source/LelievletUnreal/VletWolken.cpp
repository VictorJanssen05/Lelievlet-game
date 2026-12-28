// De wolken: hoeveel, hoe hoog en hoe dik past bij de windkracht (zeilkern/spel/hemel.cpp), en ze drijven mee met de wind. Het materiaal maakt plas/wolken.py.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Components/VolumetricCloudComponent.h"
#include "EngineUtils.h"
#include "HAL/IConsoleManager.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Misc/CommandLine.h"
#include "Misc/Parse.h"
#include "VletHulp.h"
#include "../../../zeilkern/bron/golf_veld.h"

namespace
{
	constexpr double WENNEN = 12.0;          // s: zo lang duurt het ongeveer tot de lucht bij een nieuwe windkracht past
	constexpr double VERZET = 25.0;          // m: pas dan de hele laag verzetten, want dat kost werk
	constexpr float FIJN = 4.0f;             // km: vanaf zo ver door de laag het volle aantal monsters. Gewoon is dat 15, dan krijgt een wolk recht boven je er maar vier en is de rand korrelig
	constexpr double RUIMTE = 60.0;          // m lucht onder en boven de wolken
}

/// -wolken=gewoon houdt de wolken van Unreal zelf, om te vergelijken; -bedekking=0.6 zet zelf hoeveel wolken er zijn .
void AVletPawn::MaakWolken()
{
	for (TActorIterator<AVolumetricCloud> W(GetWorld()); W; ++W) Wolken.Laag = W->FindComponentByClass<UVolumetricCloudComponent>();
	FString Welke;
	if (!Wolken.Laag) return;
	if (FParse::Value(FCommandLine::Get(), TEXT("-wolken="), Welke) && Welke == TEXT("gewoon"))
	{
		if (UMaterialInterface* Oud = LoadObject<UMaterialInterface>(nullptr, TEXT("/Engine/EngineSky/VolumetricClouds/m_SimpleVolumetricCloud_Inst.m_SimpleVolumetricCloud_Inst"))) Wolken.Laag->SetMaterial(Oud);
		return;
	}
	UMaterialInterface* Stof = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Plas/materialen/M_wolken.M_wolken"), nullptr, LOAD_NoWarn | LOAD_Quiet);
	if (!Stof)
	{
		UE_LOG(LogVlet, Warning, TEXT("M_wolken ontbreekt, bouw het onderdeel licht; tot dan de gewone wolken"));
		return;
	}
	if (IConsoleVariable* Ver = IConsoleManager::Get().FindConsoleVariable(TEXT("r.VolumetricCloud.DistanceToSampleMaxCount"))) Ver->Set(FIJN);
	Wolken.Stof = UMaterialInstanceDynamic::Create(Stof, this);
	Wolken.Laag->SetMaterial(Wolken.Stof);
	FParse::Value(FCommandLine::Get(), TEXT("-bedekking="), Wolken.Zelf);
	TekenWolken(0.0f);
}

void AVletPawn::TekenWolken(float DeltaSeconds)
{
	if (!Wolken.Stof) return;
	const vletspel::Meters& M = Spel->meters();
	vletspel::Wolkendek Doel = vletspel::wolkendek(M.windkracht);
	if (Wolken.Zelf >= 0.0) Doel.bedekking = FMath::Min(Wolken.Zelf, 1.0);
	vletspel::Wolkendek& D = Wolken.Dek;
	const double T = Wolken.bKlaar ? 1.0 - FMath::Exp(-DeltaSeconds / WENNEN) : 1.0, Was = D.stops;
	Wolken.bKlaar = Wolken.bKlaar || (DeltaSeconds > 0.0f && M.windkracht > 0.0);
	const auto Naar = [T](double& Nu, double Straks) { Nu += (Straks - Nu) * T; };
	Naar(D.bedekking, Doel.bedekking);
	Naar(D.onder, Doel.onder);
	Naar(D.dik, Doel.dik);
	Naar(D.dicht, Doel.dicht);
	Naar(D.stops, Doel.stops);
	if (!Wolken.bVast) Camera->PostProcessSettings.AutoExposureBias += static_cast<float>(D.stops - Was);
	vletspel::drijf(Wolken.Drijf, M.wind_uit, zeil::GolfVeld::beaufort(M.windkracht), DeltaSeconds);
	if (FMath::Abs(D.onder - Wolken.Onder) > VERZET || FMath::Abs(D.dik - Wolken.Dik) > VERZET)
	{
		Wolken.Onder = D.onder;
		Wolken.Dik = D.dik;
		Wolken.Laag->SetLayerBottomAltitude(static_cast<float>((D.onder - RUIMTE) * 0.001));      // km
		Wolken.Laag->SetLayerHeight(static_cast<float>((D.dik + 2.0 * RUIMTE) * 0.001));
	}
	Wolken.Stof->SetVectorParameterValue(TEXT("Laag"), FLinearColor(FVector4(D.onder, D.dik, D.bedekking, D.dicht)));
	Wolken.Stof->SetVectorParameterValue(TEXT("Drijf"), FLinearColor(FVector4(Wolken.Drijf.x, Wolken.Drijf.z, Wolken.Drijf.y, 0.0)));
}
