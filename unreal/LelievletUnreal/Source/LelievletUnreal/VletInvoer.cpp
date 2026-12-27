// Toetsen, muis en controller.
#include "VletPawn.h"

#include "Engine/World.h"
#include "GameFramework/PlayerController.h"
#include "InputCoreTypes.h"
#include "VletHulp.h"

namespace
{
	/// Sturen met de stick: rond het midden fijn, vol roer pas helemaal opzij (Pad.stuurkromme).
	double Stuurkromme(double X)
	{
		const double A = FMath::Abs(X);
		if (A <= 0.12) return 0.0;
		const double R = FMath::Min((A - 0.12) / 0.83, 1.0);
		return FMath::Sign(X) * (FMath::Exp(3.0 * R) - 1.0) / (FMath::Exp(3.0) - 1.0);
	}
}

vletspel::Invoer AVletPawn::LeesInvoer(float DeltaSeconds)
{
	vletspel::Invoer In;
	const APlayerController* Speler = Cast<APlayerController>(GetController());
	if (!Speler) return In;
	const auto Vast = [&](std::initializer_list<FKey> Toetsen) { for (const FKey& K : Toetsen) if (Speler->IsInputKeyDown(K)) return 1.0; return 0.0; };
	const auto Tik = [&](std::initializer_list<FKey> Toetsen) { for (const FKey& K : Toetsen) if (Speler->WasInputKeyJustPressed(K)) return true; return false; };
	const auto As = [&](const FKey& K) { return static_cast<double>(Speler->GetInputAnalogKeyState(K)); };

	In.roep_motorboot = Tik({ EKeys::F6 });
	In.sluis = Tik({ EKeys::G });
	bHoorn = false;
	if (Spel->te_voet() || Spel->aan_stuur() >= 0)
	{
		if (Spel->aan_stuur() >= 0) LeesMotorboot(In);
		else LeesLopen(In);
		LeesKijken(DeltaSeconds);
		return In;
	}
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
	const bool bVast = Spel->meters().vast != 0;      // vastgemaakt is A op de controller uitstappen, anders de fok over
	In.in_uit = Tik({ EKeys::Enter }) || (bVast && Tik({ EKeys::Gamepad_FaceButton_Bottom }));
	In.fok_over = Tik({ EKeys::F }) || (!bVast && Tik({ EKeys::Gamepad_FaceButton_Bottom }));
	In.zwaard = Tik({ EKeys::Z, EKeys::Gamepad_FaceButton_Right });
	In.hijs_groot = Tik({ EKeys::Seven });
	In.hijs_fok = Tik({ EKeys::Eight });
	In.zeil_knop = Tik({ EKeys::Gamepad_RightThumbstick });
	In.rif = Tik({ EKeys::Period });
	In.stormfok = Tik({ EKeys::Slash });
	In.hozen = Tik({ EKeys::L });
	In.vanzelf_uitzitten = Tik({ EKeys::U, EKeys::Gamepad_LeftThumbstick });
	In.vastmaken = Tik({ EKeys::Nine, EKeys::Gamepad_FaceButton_Left });
	In.opnieuw = Tik({ EKeys::R, EKeys::Gamepad_Special_Left });
	In.windkracht = (Tik({ EKeys::Equals, EKeys::Add }) ? 1 : 0) - (Tik({ EKeys::Hyphen, EKeys::Subtract }) ? 1 : 0);

	LeesKijken(DeltaSeconds);
	return In;
}

/// Wat aan boord en aan wal hetzelfde is: camera, menu, uitleg, geluid en dagdeel.
void AVletPawn::LeesKijken(float DeltaSeconds)
{
	const APlayerController* Speler = Cast<APlayerController>(GetController());
	if (!Speler) return;
	const auto Vast = [&](std::initializer_list<FKey> Toetsen) { for (const FKey& K : Toetsen) if (Speler->IsInputKeyDown(K)) return 1.0; return 0.0; };
	const auto Tik = [&](std::initializer_list<FKey> Toetsen) { for (const FKey& K : Toetsen) if (Speler->WasInputKeyJustPressed(K)) return true; return false; };
	const auto As = [&](const FKey& K) { return static_cast<double>(Speler->GetInputAnalogKeyState(K)); };
	if (Tik({ EKeys::H })) bHulp = !bHulp;
	if (Tik({ EKeys::F8 })) VolgendDagdeel();
	if (Tik({ EKeys::F7 }))
	{
		bGeluid = !bGeluid;
		BerichtTekst = bGeluid ? TEXT("Geluid aan") : TEXT("Geluid uit");
		BerichtTijd = 2.5;
	}
	if (Tik({ EKeys::C, EKeys::Gamepad_FaceButton_Top }))
	{
		Stand = static_cast<ECamera>((static_cast<uint8>(Stand) + 1) % static_cast<uint8>(ECamera::Aantal));
		if (Stand == ECamera::AanBoord && Spel->te_voet()) Stand = ECamera::Boven;
		bKijkKlaar = false;
		const TCHAR* Namen[] = { TEXT("Camera: volgen"), TEXT("Camera: vrij"), TEXT("Camera: aan boord"), TEXT("Camera: van boven") };
		BerichtTekst = Namen[static_cast<uint8>(Stand)];
		BerichtTijd = 2.5;
	}
	if (Tik({ EKeys::Escape, EKeys::Gamepad_Special_Right }))
	{
		if (Spel->in_les()) Spel->pauzeer_les();
		else OpenMenu();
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
	KijkAfstand = FMath::Clamp(KijkAfstand, Spel->te_voet() ? 2.5 : 5.0, 60.0);
}

/// Stuurt de speler met een controller of met het toetsenbord? Daar hangt de uitleg van af.
void AVletPawn::LetOpController()
{
	const APlayerController* Speler = Cast<APlayerController>(GetController());
	if (!Speler) return;
	bool bKnop = false;
	for (const FKey& K : { EKeys::Gamepad_FaceButton_Bottom, EKeys::Gamepad_FaceButton_Right, EKeys::Gamepad_FaceButton_Left, EKeys::Gamepad_FaceButton_Top, EKeys::Gamepad_LeftShoulder, EKeys::Gamepad_RightShoulder,
		EKeys::Gamepad_DPad_Up, EKeys::Gamepad_DPad_Down, EKeys::Gamepad_DPad_Left, EKeys::Gamepad_DPad_Right }) bKnop = bKnop || Speler->WasInputKeyJustPressed(K);
	for (const FKey& K : { EKeys::Gamepad_LeftX, EKeys::Gamepad_LeftY, EKeys::Gamepad_LeftTriggerAxis, EKeys::Gamepad_RightTriggerAxis }) bKnop = bKnop || FMath::Abs(Speler->GetInputAnalogKeyState(K)) > 0.3f;
	if (bKnop) bController = true;
	else if (Speler->WasInputKeyJustPressed(EKeys::AnyKey)) bController = false;
}
