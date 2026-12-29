// De Avontuur tekenen voor zover hij anders is dan de andere motorboten: zijn landvasten, het licht in de stuurhut, en -avontuurfoto. De losse delen gaan mee in VletMotorboot.cpp,
// wat er beweegt rekent zeilkern/spel/vlet_avontuur.cpp uit.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "Components/PointLightComponent.h"
#include "VletHulp.h"

/// Alle stukjes van een model samen in een component. Ligt het schip stil, dan verandert er niets en wordt er ook niets naar de videokaart gestuurd.
void AVletPawn::TekenStukjes(TObjectPtr<UInstancedStaticMeshComponent>& Deel, TArray<FTransform>& Was, const std::vector<vletspel::Houding>& Stukjes, const TCHAR* Model, USceneComponent* Aan)
{
	if (!Deel)
	{
		if (Stukjes.empty()) return;
		Deel = NewObject<UInstancedStaticMeshComponent>(this);
		Deel->SetMobility(EComponentMobility::Movable);
		Deel->SetStaticMesh(LaadModel(Model));
		Deel->SetCastShadow(false);      // te dun, en wel honderd stukjes
		Deel->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		Deel->SetupAttachment(Aan);
		Deel->RegisterComponent();
	}
	TArray<FTransform> Nu;
	Nu.Reserve(static_cast<int32>(Stukjes.size()));
	for (const vletspel::Houding& H : Stukjes) Nu.Add(Omzetten(H));
	bool bZelfde = Nu.Num() == Was.Num();
	for (int32 I = 0; bZelfde && I < Nu.Num(); I++) bZelfde = Nu[I].Equals(Was[I], 0.01);
	if (bZelfde) return;
	if (Nu.Num() == Was.Num()) Deel->BatchUpdateInstancesTransforms(0, Nu, false, true, true);
	else
	{
		Deel->ClearInstances();
		if (Nu.Num() > 0) Deel->AddInstances(Nu, false);
	}
	Was = MoveTemp(Nu);
}

void AVletPawn::TekenTrossen(FMotorboot& Boot, const vletspel::MotorBeeld& M)
{
	TekenStukjes(Boot.Touw, Boot.TouwWas, M.touwen, TEXT("avontuur_touw"), Boot.Wortel);
	TekenStukjes(Boot.Ketting, Boot.KettingWas, M.ketting, TEXT("avontuur_schakel"), Boot.Wortel);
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

/// -avontuurfoto: op zijn ligplaats, in de stuurhut, een lijn los bij de bolder, wegvaren, de stuurhut omlaag, en voor anker.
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
	WalIn.gas = T > 21.5 && T < 40.0 ? -1.0 : T > 40.0 && T < 55.0 ? 1.0 : T > 58.0 && T < 60.0 ? -1.0 : 0.0;
	WalIn.motortrim = T > 55.0 && T < 58.0 ? -1.0 : 0.0;      // gas in het midden
	WalIn.anker = Nu(84.5) ? 1 : 0;
	WalIn.roer = T > 42.0 && T < 60.0 ? 1.0 : 0.0;
	WalIn.stuurhut = Nu(52.0);
	if (T < 5.0) Kijk(-40.0, 0.2, 24.0);
	else if (T < 9.0) Kijk(40.0, 0.35, 20.0);
	else if (T < 13.0) Kijk(150.0, 0.3, 16.0);
	else if (T < 17.0) { Stand = ECamera::AanBoord; KijkRichting = 0.0; KijkHoogte = -0.32; }      // aan boord telt de richting vanaf de boeg: over het stuurwiel naar het dashboard
	else if (T < 28.0) Kijk(110.0, 0.3, 24.0);
	else if (T < 38.0) Kijk(-140.0, 0.4, 14.0);
	else if (T < 55.0) Kijk(150.0, 0.3, 26.0);
	else if (T < 72.0) Kijk(22.0, 0.22, 15.0);      // bakboordboeg: de lier, de kluis en het anker
	else Kijk(40.0, 0.35, 24.0);
	if (Nu(28.0)) Foto(TEXT("avontuur_1_steiger"));
	if (Nu(32.0)) Foto(TEXT("avontuur_2_stuurboord"));
	if (Nu(36.0)) Foto(TEXT("avontuur_3_achter"));
	if (Nu(40.0)) Foto(TEXT("avontuur_4_stuurhut"));
	if (Nu(50.0)) Foto(TEXT("avontuur_5_los"));
	if (Nu(56.0)) Foto(TEXT("avontuur_6_hut_half"));
	if (Nu(61.0)) Foto(TEXT("avontuur_7_hut_laag"));
	if (Nu(78.0)) Foto(TEXT("avontuur_8_vaart"));
	if (Nu(85.2)) Foto(TEXT("avontuur_9_anker_zakt"));
	if (Nu(92.0)) Foto(TEXT("avontuur_10_ketting"));
	if (Nu(125.0)) Foto(TEXT("avontuur_11_voor_anker"));
	if (Nu(127.0))
	{
		UE_LOG(LogVlet, Display, TEXT("Foto's van de Avontuur klaar, %.1f fps, %d delen"), Fps, Motorboten[Nr].Delen.Num());
		Stoppen();
	}
}
