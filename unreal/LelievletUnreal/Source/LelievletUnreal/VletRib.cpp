// De RIB: tekenen, en de toetsen om hem te varen. Waar hij is rekent de zeilkern uit (spel/vlet_rib.cpp).
#include "VletPawn.h"

#include "Components/StaticMeshComponent.h"
#include "GameFramework/PlayerController.h"
#include "InputCoreTypes.h"
#include "VletHulp.h"

namespace
{
	enum ERibDeel : int32 { RibRomp, RibMotor, RibSchroef, RibMan, RibAantal };
	const TCHAR* const RIB_MODEL[RibAantal] = { TEXT("rib_romp"), TEXT("rib_motor"), TEXT("rib_schroef"), TEXT("rib_man") };
}

void AVletPawn::MaakRib()
{
	RibWortel = NewObject<USceneComponent>(this);
	RibWortel->SetMobility(EComponentMobility::Movable);
	RibWortel->SetupAttachment(Wortel);
	RibWortel->SetUsingAbsoluteLocation(true);
	RibWortel->SetUsingAbsoluteRotation(true);
	RibWortel->RegisterComponent();
	for (const TCHAR* Naam : RIB_MODEL)
	{
		UStaticMeshComponent* Deel = MaakModel(Naam);
		Deel->AttachToComponent(RibWortel, FAttachmentTransformRules::KeepRelativeTransform);
		RibDelen.Add(Deel);
	}
}

void AVletPawn::TekenRib()
{
	const vletspel::RibBeeld& R = Spel->rib();
	if (R.bemand != bInRib)
	{
		// net in- of uitgestapt: de camera erachter
		bInRib = R.bemand;
		bKijkKlaar = false;
		KijkAfstand = bInRib ? 7.5 : bTeVoet ? 5.5 : 12.0;
		if (Stand == ECamera::Boven) Stand = ECamera::Volgen;
	}
	RibWortel->SetWorldTransform(Omzetten(R.boot));
	RibDelen[RibMotor]->SetRelativeTransform(Omzetten(R.motor));
	RibDelen[RibSchroef]->SetRelativeTransform(Omzetten(R.schroef));
	RibDelen[RibMan]->SetVisibility(R.bemand);
}

void AVletPawn::LeesRib(vletspel::Invoer& In) const
{
	const APlayerController* Speler = Cast<APlayerController>(GetController());
	if (!Speler) return;
	const auto Vast = [&](std::initializer_list<FKey> Toetsen) { for (const FKey& K : Toetsen) if (Speler->IsInputKeyDown(K)) return 1.0; return 0.0; };
	const auto Tik = [&](std::initializer_list<FKey> Toetsen) { for (const FKey& K : Toetsen) if (Speler->WasInputKeyJustPressed(K)) return true; return false; };
	In.gas = Vast({ EKeys::W, EKeys::Up }) - Vast({ EKeys::S, EKeys::Down }) + Speler->GetInputAnalogKeyState(EKeys::Gamepad_RightTriggerAxis) - Speler->GetInputAnalogKeyState(EKeys::Gamepad_LeftTriggerAxis);
	In.roer = Vast({ EKeys::D, EKeys::Right }) - Vast({ EKeys::A, EKeys::Left });
	const double Stick = Speler->GetInputAnalogKeyState(EKeys::Gamepad_LeftX);
	In.stick = FMath::Abs(Stick) > 0.12 ? Stick : 0.0;
	In.motortrim = Vast({ EKeys::E, EKeys::Gamepad_RightShoulder }) - Vast({ EKeys::Q, EKeys::Gamepad_LeftShoulder });
	In.in_uit = Tik({ EKeys::Enter, EKeys::Gamepad_FaceButton_Left });
	In.opnieuw = Tik({ EKeys::R, EKeys::Gamepad_Special_Left });
}

/// -ribfoto: roept de RIB op, vaart weg, planeert en maakt een bocht.
void AVletPawn::RibFotos(float DeltaSeconds)
{
	WalIn = vletspel::Invoer();
	const double Toen = ProefWacht;
	ProefWacht += DeltaSeconds;
	const auto Nu = [&](double Tijd) { return Toen < Tijd && ProefWacht >= Tijd; };
	const auto Kijk = [&](double Graden, double Hoogte, double Afstand)
	{
		const vletspel::Houding B = Spel->vaartuig();
		KijkRichting = FMath::Atan2(-B.x.z, B.x.x) + FMath::DegreesToRadians(Graden);
		KijkHoogte = Hoogte;
		KijkAfstand = Afstand;
		KijkRust = 0.0;
	};
	if (Nu(25.0)) WalIn.roep_rib = true;
	if (ProefWacht > 28.0 && ProefWacht < 46.0) WalIn.gas = 1.0;
	if (ProefWacht > 40.0 && ProefWacht < 43.0) WalIn.roer = 1.0;
	if (ProefWacht < 28.0) Kijk(40.0, 0.25, 5.5);
	else if (ProefWacht < 36.0) Kijk(155.0, 0.2, 7.0);
	else if (ProefWacht < 43.0) Kijk(60.0, 0.15, 6.5);
	else Kijk(180.0, 0.5, 14.0);
	if (Nu(27.5)) Foto(TEXT("rib_1_stil"));
	if (Nu(35.5)) Foto(TEXT("rib_2_planeren"));
	if (Nu(42.0)) Foto(TEXT("rib_3_bocht"));
	if (Nu(45.5)) Foto(TEXT("rib_4_golf"));
	if (Nu(49.0))
	{
		UE_LOG(LogVlet, Display, TEXT("Ribfoto's klaar, in de RIB %d"), Spel->in_rib() ? 1 : 0);
		Stoppen();
	}
}
