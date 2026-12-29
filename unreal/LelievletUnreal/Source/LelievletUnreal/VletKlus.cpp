// Klussen in de botenloods: de verfhoek met alle spullen, je handen in first person, het geluid, de toetsen en de camera. Wat er gebeurt rekent
// zeilkern/spel/vlet_klus.cpp uit; het scherm erbij staat in klus_hud.cpp. De foto's (-klusfoto) maakt VletKlusFoto.cpp.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Components/AudioComponent.h"
#include "Components/PointLightComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/Engine.h"
#include "GameFramework/PlayerController.h"
#include "InputCoreTypes.h"
#include "Kismet/GameplayStatics.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "ProceduralMeshComponent.h"
#include "Sound/SoundWave.h"
#include "VletHulp.h"

namespace
{
	const TCHAR* const LUSSEN[] = { TEXT("klus_schuren"), TEXT("klus_spons"), TEXT("klus_kwast"), TEXT("klus_brander") };
	const TCHAR* const LOS[] = { TEXT("klus_hamer_1"), TEXT("klus_hamer_2"), TEXT("klus_hamer_3"), TEXT("klus_hamer_4"), TEXT("klus_bel_1") };
	constexpr int32 HAMERS = 4;
	constexpr float KLUSHOEK = 86.0f;      // graden van links naar rechts, zoals in Godot: smaller vallen je handen half buiten beeld
	constexpr double MUIS = 0.03;      // rad per stap van de muis, net als bij het rondkijken buiten

	void ZetNeer(UStaticMeshComponent* Deel, const vletspel::Houding& H)
	{
		if (Deel->GetVisibleFlag() != H.zichtbaar) Deel->SetVisibility(H.zichtbaar);
		if (H.zichtbaar) Deel->SetWorldTransform(Omzetten(H));
	}
}

/// Een los model op de kaart; een lege naam: het model komt later.
UStaticMeshComponent* AVletPawn::MaakLos(const TCHAR* Naam, bool bSchaduw)
{
	UStaticMeshComponent* Deel = NewObject<UStaticMeshComponent>(this);
	Deel->SetMobility(EComponentMobility::Movable);
	if (*Naam) Deel->SetStaticMesh(LaadModel(Naam));
	Deel->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Deel->SetCastShadow(bSchaduw);
	Deel->SetupAttachment(Wortel);
	Deel->SetUsingAbsoluteLocation(true);
	Deel->SetUsingAbsoluteRotation(true);
	Deel->SetUsingAbsoluteScale(true);      // zie MaakAnder
	Deel->RegisterComponent();
	return Deel;
}

void AVletPawn::MaakKlus()
{
	const vletspel::KlusBeeld& K = Spel->klus();
	if (!K.er) return;
	Klus.Verfhoek = MaakLos(TEXT("loods_verfhoek"), true);
	ZetNeer(Klus.Verfhoek, K.verfhoek);
	const auto Bewaar = [this](const FString& Naam) { if (!Klus.Modellen.Contains(Naam)) Klus.Modellen.Add(Naam, LaadModel(Naam)); };
	for (int32 I = 0; I < eigen::SPULLEN; I++)
	{
		const FString Sleutel = UTF8_TO_TCHAR(eigen::SPUL[I].sleutel);
		Klus.Spullen.Add(MaakLos(*(TEXT("loods_spul_") + Sleutel), true));
		Bewaar(TEXT("loods_spul_") + Sleutel);
		Bewaar(TEXT("loods_hand_") + (I == eigen::AMMONIA || I == eigen::WATER ? FString(TEXT("spons")) : Sleutel));
	}
	for (const TCHAR* Naam : { TEXT("loods_giek"), TEXT("loods_riem") }) Klus.Hout.Add(MaakLos(Naam, true));
	Klus.Krassen.SetNum(Klus.Hout.Num());
	for (int32 I = 0; I < Klus.Hout.Num(); I++) ZetNeer(Klus.Hout[I], K.hout[I]);
	for (const TCHAR* Naam : { TEXT("loods_hand_r"), TEXT("loods_hand_l"), TEXT("loods_hand_arm"), TEXT("loods_hand_arm") }) Klus.Handen.Add(MaakLos(Naam, false));
	Klus.Vast = MaakLos(TEXT(""), false);
	Klus.Pot = MaakLos(TEXT(""), false);
	Klus.Schuim = MaakLos(TEXT("loods_hand_schuim"), false);
	Klus.Vlam = MaakLos(TEXT("loods_hand_vlam"), false);
	if (UMaterialInterface* Licht = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Plas/materialen/M_vlam.M_vlam"), nullptr, LOAD_NoWarn | LOAD_Quiet))
	{
		const auto Kleur = [&](float R, float G, float B)
		{
			UMaterialInstanceDynamic* M = UMaterialInstanceDynamic::Create(Licht, this);
			M->SetVectorParameterValue(TEXT("Kleur"), FLinearColor(R, G, B));
			return M;
		};
		Klus.Oplicht = Kleur(0.22f, 0.17f, 0.07f);
		for (const auto& [Vak, Verf] : { TPair<FName, UMaterialInstanceDynamic*>(TEXT("vlam_buiten"), Kleur(0.007f, 0.035f, 0.35f)), TPair<FName, UMaterialInstanceDynamic*>(TEXT("vlam_kern"), Kleur(0.44f, 0.67f, 0.85f)) })
		{
			const int32 Nr = Klus.Vlam->GetMaterialIndex(Vak);
			if (Nr != INDEX_NONE) Klus.Vlam->SetMaterial(Nr, Verf);
		}
	}
	Klus.Stof = MaakVel(Wortel, false);
	Klus.Stof->SetUsingAbsoluteLocation(true);
	Klus.Stof->SetUsingAbsoluteRotation(true);
	Klus.Stof->SetUsingAbsoluteScale(true);
	Klus.Stof->SetWorldTransform(FTransform::Identity);

	Klus.Lamp = NewObject<UPointLightComponent>(this);      // de werklamp boven de bank
	Klus.Lamp->SetMobility(EComponentMobility::Movable);
	Klus.Lamp->SetupAttachment(Wortel);
	Klus.Lamp->SetUsingAbsoluteLocation(true);
	Klus.Lamp->RegisterComponent();
	Klus.Lamp->SetWorldLocation(Omzetten(K.verfhoek).TransformPosition(Plek({ -0.95, 2.3, 0.0 })));
	Klus.Lamp->SetIntensityUnits(ELightUnits::Candelas);
	Klus.Lamp->SetAttenuationRadius(320.0f);
	Klus.Lamp->SetLightColor(FLinearColor(1.0f, 0.95f, 0.86f));
	Klus.Lamp->SetCastShadows(false);

	const auto Laad = [this](const TCHAR* Naam)
	{
		USoundWave* Opname = LoadObject<USoundWave>(nullptr, *FString::Printf(TEXT("/Game/Plas/geluid/%s.%s"), Naam, Naam));
		if (!Opname) UE_LOG(LogVlet, Warning, TEXT("Geluid '%s' ontbreekt"), Naam);
		Klus.Opnames.Add(Naam, Opname);
	};
	for (const TCHAR* Naam : LUSSEN) Laad(Naam);
	for (const TCHAR* Naam : LOS) Laad(Naam);
	Klus.Lus = NewObject<UAudioComponent>(this);
	Klus.Lus->SetupAttachment(Wortel);
	Klus.Lus->bAllowSpatialization = false;
	Klus.Lus->bAutoActivate = false;
	Klus.Lus->RegisterComponent();
	for (UStaticMeshComponent* Deel : { Klus.Handen[0].Get(), Klus.Handen[1].Get(), Klus.Handen[2].Get(), Klus.Handen[3].Get(), Klus.Vast.Get(), Klus.Pot.Get(), Klus.Schuim.Get(), Klus.Vlam.Get() }) Deel->SetVisibility(false);
}

void AVletPawn::TekenKlus()
{
	const vletspel::KlusBeeld& K = Spel->klus();
	if (!K.er || !Klus.Verfhoek) return;
	for (int32 I = 0; I < Klus.Spullen.Num(); I++) ZetNeer(Klus.Spullen[I], K.spul[I]);
	if (K.kijkt != Klus.Kijkt)
	{
		if (Klus.Spullen.IsValidIndex(Klus.Kijkt)) Klus.Spullen[Klus.Kijkt]->SetOverlayMaterial(nullptr);
		if (Klus.Spullen.IsValidIndex(K.kijkt)) Klus.Spullen[K.kijkt]->SetOverlayMaterial(Klus.Oplicht);
		Klus.Kijkt = K.kijkt;
	}
	// van buiten de loods zie je geen krassen op de giek
	const bool bDichtbij = FVector::Dist(Camera->GetComponentLocation(), Klus.Verfhoek->GetComponentLocation()) < 2500.0;
	for (int32 I = 0; I < Klus.Hout.Num(); I++) TekenLaag(Klus.Krassen[I], Spel->hout_schade(I), Klus.Hout[I], bDichtbij);
	TekenLoods();
	const float Sterkte = 9.0f * FMath::Pow(2.0f, 0.3f - Camera->PostProcessSettings.AutoExposureBias);      // zoals de lampen in VletHelling.cpp
	if (!FMath::IsNearlyEqual(Klus.Lamp->Intensity, Sterkte)) Klus.Lamp->SetIntensity(Sterkte);

	if (K.bezig != Klus.bBezig)
	{
		Klus.bBezig = K.bezig;
		// je handen zijn vlak voor de camera
		if (GEngine) GEngine->Exec(GetWorld(), K.bezig ? TEXT("r.SetNearClipPlane 3") : TEXT("r.SetNearClipPlane 10"));
		if (!K.bezig)      // weer achter jezelf gaan staan, en kijken waar je al keek
		{
			KijkRichting = FMath::Atan2(K.kijk.z, -K.kijk.x);
			KijkHoogte = 0.22;
			KijkRust = 0.0;
		}
	}
	const auto Hand = [&](UStaticMeshComponent* Deel, vletspel::Houding H)
	{
		H.zichtbaar = H.zichtbaar && K.bezig;
		ZetNeer(Deel, H);
	};
	const auto Model = [&](UStaticMeshComponent* Deel, const std::string& Naam, vletspel::Houding H)
	{
		const TObjectPtr<UStaticMesh>* M = Naam.empty() ? nullptr : Klus.Modellen.Find(UTF8_TO_TCHAR(Naam.c_str()));
		if (M && Deel->GetStaticMesh() != *M) Deel->SetStaticMesh(*M);
		H.zichtbaar = H.zichtbaar && M;
		Hand(Deel, H);
	};
	for (int32 I = 0; I < 2; I++)
	{
		Hand(Klus.Handen[I], K.hand[I]);
		Hand(Klus.Handen[2 + I], K.arm[I]);
	}
	Model(Klus.Vast, K.vast, K.hand[0]);
	Model(Klus.Pot, K.pot, K.pot_stand);
	vletspel::Houding Sop = K.pot_stand;
	Sop.zichtbaar = Sop.zichtbaar && K.schuim;
	Hand(Klus.Schuim, Sop);
	Hand(Klus.Vlam, K.vlam);
	TekenStof();
}

/// Schuurstof en druppels: vierkantjes die naar de camera kijken, rond gemaakt door M_spetters.
void AVletPawn::TekenStof()
{
	const vletspel::KlusBeeld& K = Spel->klus();
	const bool bIets = K.bezig && !K.stof.empty();
	Klus.Stof->SetVisibility(bIets);
	if (!bIets) return;
	const FColor Kleur((K.stof_kleur >> 16) & 255, (K.stof_kleur >> 8) & 255, K.stof_kleur & 255);
	const FVector X = Camera->GetRightVector() * K.stof_maat * 70.0, Y = Camera->GetUpVector() * K.stof_maat * 70.0;
	TArray<FVector> Punten, Normalen;
	TArray<FVector2D> Uv;
	TArray<FColor> Kleuren;
	TArray<int32> Driehoeken;
	for (const Punt& S : K.stof)
	{
		const FVector P = Plek(S);
		const int32 B = Punten.Num();
		Punten.Append({ P - X - Y, P + X - Y, P + X + Y, P - X + Y });
		Uv.Append({ FVector2D(0.0, 0.0), FVector2D(1.0, 0.0), FVector2D(1.0, 1.0), FVector2D(0.0, 1.0) });
		for (int32 I = 0; I < 4; I++)
		{
			Normalen.Add(FVector::UpVector);
			Kleuren.Add(FLinearColor::FromSRGBColor(Kleur).ToFColor(false));
		}
		Driehoeken.Append({ B, B + 1, B + 2, B, B + 2, B + 3 });
	}
	Klus.Stof->CreateMeshSection(0, Punten, Driehoeken, Normalen, Uv, Kleuren, TArray<FProcMeshTangent>(), false);
	Klus.Stof->SetMaterial(0, LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Plas/materialen/M_spetters.M_spetters")));
}

void AVletPawn::SpeelKlus(float DeltaSeconds)
{
	if (!Klus.Lus) return;
	const vletspel::KlusBeeld& K = Spel->klus();
	const vletspel::KlusGeluid& G = K.geluid;
	const float Hard = bGeluid && !(bMenu && bOnderweg) ? static_cast<float>(vletspel::volume(vletspel::VOL_EFFECT)) : 0.0f;
	const FString Naam = UTF8_TO_TCHAR(G.lus);
	if (!Naam.IsEmpty() && Naam != Klus.LusNaam)
	{
		Klus.LusNaam = Naam;
		Klus.Lus->SetSound(Klus.Opnames.FindRef(Naam));
		Klus.Lus->SetVolumeMultiplier(0.0f);
		Klus.Lus->Play();
	}
	// niet ineens stil of ineens hard, dat tikt
	const float Wil = Naam.IsEmpty() ? 0.0f : Hard * static_cast<float>(G.sterkte);
	Klus.Lus->SetVolumeMultiplier(FMath::FInterpTo(Klus.Lus->VolumeMultiplier, Wil, DeltaSeconds, 12.0f));
	if (!Naam.IsEmpty()) Klus.Lus->SetPitchMultiplier(static_cast<float>(G.toon));
	else if (Klus.Lus->VolumeMultiplier < 0.002f && !Klus.LusNaam.IsEmpty())
	{
		Klus.Lus->Stop();
		Klus.LusNaam.Reset();
	}
	const auto Eens = [&](int32 Nr, float Sterkte, float Toon)
	{
		USoundWave* Opname = Klus.Opnames.FindRef(LOS[Nr]);
		if (Opname && Hard > 0.0f) UGameplayStatics::PlaySound2D(this, Opname, Hard * Sterkte, Toon);
	};
	if (G.hamer != Klus.Hamer) Eens(FMath::RandHelper(HAMERS), 0.6f, FMath::FRandRange(0.95f, 1.05f));
	if (G.bel != Klus.Bel) Eens(HAMERS, 0.5f, static_cast<float>(G.bel_toon));
	Klus.Hamer = G.hamer;
	Klus.Bel = G.bel;
	APlayerController* Speler = Cast<APlayerController>(GetController());
	if (Speler && bController && K.tril > 0.0 && vletspel::wil_aan(vletspel::TRILLEN)) Speler->PlayDynamicForceFeedback(static_cast<float>(K.tril), 0.1f, false, true, false, true);
}

/// Klussend kijk je met de muis rond en werk je met de linkerknop. De cijfers en F staan zo in beeld en zijn niet te wijzigen.
void AVletPawn::LeesKlus(vletspel::Invoer& In) const
{
	const APlayerController* Speler = Cast<APlayerController>(GetController());
	if (!Speler || !Spel->klus().bezig) return;
	float X = 0.0f, Y = 0.0f;
	Speler->GetInputMouseDelta(X, Y);
	double Opzij = X, Op = Y;
	vletspel::kijk_maat(Opzij, Op);
	In.kijk_x = Opzij * MUIS;
	In.kijk_y = -Op * MUIS;
	In.klus_werk = Speler->IsInputKeyDown(EKeys::LeftMouseButton);
	In.klus_draai = Speler->WasInputKeyJustPressed(EKeys::F);
	In.klus_hulp = Speler->WasInputKeyJustPressed(EKeys::L);
	In.klus_radio = Speler->WasInputKeyJustPressed(EKeys::M) ? 1 : Speler->WasInputKeyJustPressed(EKeys::N) ? 2 : 0;
	static const FKey Cijfers[] = { EKeys::One, EKeys::Two, EKeys::Three, EKeys::Four, EKeys::Five, EKeys::Six, EKeys::Seven, EKeys::Eight, EKeys::Nine, EKeys::Zero, EKeys::Hyphen, EKeys::Equals, EKeys::BackSpace };
	for (int32 I = 0; I < eigen::SPULLEN; I++) if (Speler->WasInputKeyJustPressed(Cijfers[I])) In.klus_kies = I;
	const bool bVerder = Speler->WasInputKeyJustPressed(EKeys::MouseScrollDown) || Speler->WasInputKeyJustPressed(EKeys::Tab);
	const bool bTerug = Speler->WasInputKeyJustPressed(EKeys::MouseScrollUp) || Speler->WasInputKeyJustPressed(EKeys::Q);
	In.klus_volgende = (bVerder ? 1 : 0) - (bTerug ? 1 : 0);
}

/// Door je eigen ogen zolang je klust.
bool AVletPawn::KijkKlus()
{
	const vletspel::KlusBeeld& K = Spel->klus();
	if (!K.bezig) return false;
	Camera->SetWorldLocationAndRotation(Plek(K.oog), FRotationMatrix::MakeFromXZ(Richting(K.kijk), FVector::UpVector).ToQuat());
	if (Camera->FieldOfView != KLUSHOEK) Camera->SetFieldOfView(KLUSHOEK);      // na het klussen zet ZetCamera hem terug
	return true;
}
