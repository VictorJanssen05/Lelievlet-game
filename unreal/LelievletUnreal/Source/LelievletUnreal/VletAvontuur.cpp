// De Avontuur tekenen voor zover hij anders is dan de andere motorboten: zijn landvasten, het licht in de stuurhut, en -avontuurfoto. De losse delen gaan mee in VletMotorboot.cpp,
// wat er beweegt rekent zeilkern/spel/vlet_avontuur.cpp uit.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "Components/PointLightComponent.h"
#include "VletHulp.h"

/// Alle stukjes touw samen in een component. Ligt het schip stil, dan verandert er niets en wordt er ook niets naar de videokaart gestuurd.
void AVletPawn::TekenTrossen(FMotorboot& Boot, const vletspel::MotorBeeld& M)
{
	if (!Boot.Touw)
	{
		if (M.touwen.empty()) return;
		Boot.Touw = NewObject<UInstancedStaticMeshComponent>(this);
		Boot.Touw->SetMobility(EComponentMobility::Movable);
		Boot.Touw->SetStaticMesh(LaadModel(TEXT("avontuur_touw")));
		Boot.Touw->SetCastShadow(false);      // te dun, en wel honderd stukjes
		Boot.Touw->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		Boot.Touw->SetupAttachment(Boot.Wortel);
		Boot.Touw->RegisterComponent();
	}
	TArray<FTransform> Nu;
	Nu.Reserve(static_cast<int32>(M.touwen.size()));
	for (const vletspel::Houding& H : M.touwen) Nu.Add(Omzetten(H));
	bool bZelfde = Nu.Num() == Boot.TouwWas.Num();
	for (int32 I = 0; bZelfde && I < Nu.Num(); I++) bZelfde = Nu[I].Equals(Boot.TouwWas[I], 0.01);
	if (bZelfde) return;
	if (Nu.Num() == Boot.TouwWas.Num()) Boot.Touw->BatchUpdateInstancesTransforms(0, Nu, false, true, true);
	else
	{
		Boot.Touw->ClearInstances();
		if (Nu.Num() > 0) Boot.Touw->AddInstances(Nu, false);
	}
	Boot.TouwWas = MoveTemp(Nu);
}

/// Door de kleine ruiten komt te weinig daglicht binnen om het dashboard te zien; je eigen ogen zouden daaraan wennen, de camera niet.
/// De lamp doet dat na: op elk moment van de dag even licht in beeld. Hij is alleen aan als je zelf in de hut staat.
void AVletPawn::TekenLamp(FMotorboot& Boot, const vletspel::MotorBeeld& M, bool bAan)
{
	if (M.sleutel != "avontuur" || (!bAan && !Boot.Lamp)) return;
	if (!Boot.Lamp)
	{
		Boot.Lamp = NewObject<UPointLightComponent>(this);
		Boot.Lamp->SetMobility(EComponentMobility::Movable);
		Boot.Lamp->SetupAttachment(Boot.Wortel);
		Boot.Lamp->SetRelativeLocation(Plek({ M.oog.x + 0.1, M.oog.y + 0.3, M.oog.z }));      // vlak onder het dak
		Boot.Lamp->SetIntensityUnits(ELightUnits::Candelas);
		Boot.Lamp->SetAttenuationRadius(260.0f);
		Boot.Lamp->SetSourceRadius(40.0f);      // groot en zacht, geen lampje dat in het glas spiegelt
		Boot.Lamp->SetSpecularScale(0.0f);
		Boot.Lamp->SetCastShadows(false);
		Boot.Lamp->SetLightColor(FLinearColor(1.0f, 0.95f, 0.88f));
		Boot.Lamp->RegisterComponent();
	}
	if (Boot.Lamp->GetVisibleFlag() != bAan) Boot.Lamp->SetVisibility(bAan);
	if (bAan) Boot.Lamp->SetIntensity(1.5f * FMath::Pow(2.0f, -Camera->PostProcessSettings.AutoExposureBias));
}

/// -avontuurfoto: op zijn ligplaats, in de stuurhut, een lijn los bij de bolder, wegvaren, en de stuurhut omlaag.
void AVletPawn::AvontuurFotos(float DeltaSeconds)
{
	WalIn = vletspel::Invoer();
	const double Toen = ProefWacht;
	ProefWacht += DeltaSeconds;
	const auto Nu = [&](double Tijd) { return Toen < Tijd && ProefWacht >= Tijd; };
	const auto Kijk = [&](double Graden, double Hoogte, double Afstand)
	{
		const vletspel::Houding B = Spel->vaartuig();
		Stand = ECamera::Vrij;
		KijkRichting = FMath::Atan2(-B.x.z, B.x.x) + FMath::DegreesToRadians(Graden);
		KijkHoogte = Hoogte;
		KijkAfstand = Afstand;
		KijkRust = 0.0;
	};
	int32 Nr = INDEX_NONE;
	for (int32 I = 0; I < Motorboten.Num(); I++) if (Spel->motorboten()[I].sleutel == "avontuur") Nr = I;
	if (Nr == INDEX_NONE) return Stoppen();
	const double T = ProefWacht - 24.0;
	if (T < 0.0) return;
	if (Nu(24.0)) Spel->neem_motorboot(Nr);
	// de kop ligt naar de wal: achteruit van de steiger, dan vooruit de plas op
	WalIn.vastmaken = Nu(45.0);
	WalIn.gas = T > 21.5 && T < 40.0 ? -1.0 : T > 40.0 ? 1.0 : 0.0;
	WalIn.roer = T > 42.0 && T < 60.0 ? 1.0 : 0.0;
	WalIn.stuurhut = Nu(52.0);
	if (T < 5.0) Kijk(-40.0, 0.2, 24.0);
	else if (T < 9.0) Kijk(40.0, 0.35, 20.0);
	else if (T < 13.0) Kijk(150.0, 0.3, 16.0);
	else if (T < 17.0) { Stand = ECamera::AanBoord; KijkRichting = 0.0; KijkHoogte = -0.32; }      // aan boord telt de richting vanaf de boeg: over het stuurwiel naar het dashboard
	else if (T < 28.0) Kijk(110.0, 0.3, 24.0);
	else if (T < 38.0) Kijk(-140.0, 0.4, 14.0);
	else Kijk(150.0, 0.3, 26.0);
	if (Nu(28.0)) Foto(TEXT("avontuur_1_steiger"));
	if (Nu(32.0)) Foto(TEXT("avontuur_2_stuurboord"));
	if (Nu(36.0)) Foto(TEXT("avontuur_3_achter"));
	if (Nu(40.0)) Foto(TEXT("avontuur_4_stuurhut"));
	if (Nu(50.0)) Foto(TEXT("avontuur_5_los"));
	if (Nu(56.0)) Foto(TEXT("avontuur_6_hut_half"));
	if (Nu(61.0)) Foto(TEXT("avontuur_7_hut_laag"));
	if (Nu(78.0)) Foto(TEXT("avontuur_8_vaart"));
	if (Nu(80.0))
	{
		UE_LOG(LogVlet, Display, TEXT("Foto's van de Avontuur klaar, %.1f fps, %d delen"), Fps, Motorboten[Nr].Delen.Num());
		Stoppen();
	}
}
