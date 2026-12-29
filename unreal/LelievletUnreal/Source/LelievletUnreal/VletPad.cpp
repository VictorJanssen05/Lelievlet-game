// De controller: leest hem uit, en doet wat de zeilkern (spel/pad.cpp) ervan maakt: varen, kijken, trillen, en het actiewiel in beeld. En -padfoto.
#include "VletPawn.h"

#include "GameFramework/InputDeviceSubsystem.h"
#include "GameFramework/PlayerController.h"
#include "GameFramework/PlayerInput.h"
#include "GenericPlatform/GenericPlatformInputDeviceMapper.h"
#include "InputCoreTypes.h"
#include "VletAnderPad.h"
#include "VletHulp.h"

namespace
{
	/// Zelfde volgorde als vletspel::PadKnop.
	const TArray<FKey>& PadToetsen()
	{
		static const TArray<FKey> Toetsen = { EKeys::Gamepad_FaceButton_Bottom, EKeys::Gamepad_FaceButton_Right, EKeys::Gamepad_FaceButton_Left, EKeys::Gamepad_FaceButton_Top,
			EKeys::Gamepad_LeftShoulder, EKeys::Gamepad_RightShoulder, EKeys::Gamepad_LeftThumbstick, EKeys::Gamepad_RightThumbstick, EKeys::Gamepad_Special_Left, EKeys::Gamepad_Special_Right,
			EKeys::Gamepad_DPad_Up, EKeys::Gamepad_DPad_Down, EKeys::Gamepad_DPad_Left, EKeys::Gamepad_DPad_Right };
		return Toetsen;
	}
}

vletspel::PadStand AVletPawn::LeesPadStand() const
{
	vletspel::PadStand Nu;
	const APlayerController* Speler = Cast<APlayerController>(GetController());
	if (!Speler || !Speler->PlayerInput) return Nu;
	for (int32 K = 0; K < vletspel::PAD_KNOPPEN; K++) Nu.knop[K] = Speler->IsInputKeyDown(PadToetsen()[K]);
	const auto As = [&](const FKey& K) { return static_cast<double>(Speler->PlayerInput->GetRawKeyValue(K)); };      // zonder het dode midden van Unreal: dat zit al in de zeilkern
	Nu.lx = As(EKeys::Gamepad_LeftX);
	Nu.ly = As(EKeys::Gamepad_LeftY);
	Nu.rx = As(EKeys::Gamepad_RightX);
	Nu.ry = -As(EKeys::Gamepad_RightY);      // Unreal draait alleen deze as om (FSceneViewport): omhoog is daar -1
	Nu.lt = As(EKeys::Gamepad_LeftTriggerAxis);
	Nu.rt = As(EKeys::Gamepad_RightTriggerAxis);
	return Nu;
}

/// Het actiewiel met toetsenbord en muis (spel/wiel_muis.cpp).
vletspel::WielMuis AVletPawn::LeesWielMuis() const
{
	vletspel::WielMuis W;
	const APlayerController* Speler = Cast<APlayerController>(GetController());
	int32 Breed = 0, Hoog = 0;
	if (Speler) Speler->GetViewportSize(Breed, Hoog);
	if (Hoog < 1 || bPadFoto) return W;
	const double Maal = 1080.0 / Hoog;
	W.neer = Houdt(vletspel::WIEL_TOETS) > 0.0;
	float X = 0.0f, Y = 0.0f;
	W.wijzer = bLesMuis && Speler->GetMousePosition(X, Y);
	W.x = X * Maal;
	W.y = Y * Maal;
	Speler->GetInputMouseDelta(X, Y);
	constexpr double PER_PUNT = 0.07;      // zo veel maakt Unreal van een punt van de muis (DefaultInput: MouseX en MouseY)
	W.dx = X / PER_PUNT * Maal;
	W.dy = -Y / PER_PUNT * Maal;
	W.klik = Speler->WasInputKeyJustPressed(EKeys::LeftMouseButton);
	W.links = Speler->IsInputKeyDown(EKeys::LeftMouseButton);
	W.rechts = Speler->IsInputKeyDown(EKeys::RightMouseButton);
	W.blad = (Speler->WasInputKeyJustPressed(EKeys::MouseScrollDown) ? 1 : 0) - (Speler->WasInputKeyJustPressed(EKeys::MouseScrollUp) ? 1 : 0);
	return W;
}

/// Na de toetsen: wat de controller doet komt erbij.
void AVletPawn::LeesPad(float DeltaSeconds, vletspel::Invoer& In)
{
	static const char* const Namen[] = { "volgen", "vrij", "door je eigen ogen", "van boven" };
	vletspel::PadUit Doe;
	PadStuur.met_toets(DeltaSeconds, LeesWielMuis(), Spel->meters(), Namen[static_cast<uint8>(Stand)], In, Doe);
	PadStuur.volg(DeltaSeconds, bPadFoto ? PadNep : LeesPadStand(), Spel->meters(), Namen[static_cast<uint8>(Stand)], In, Doe);
	vletspel::kijk_maat(Doe.kijk_x, Doe.kijk_y);
	if (Doe.kijk_x != 0.0 || Doe.kijk_y != 0.0)
	{
		KijkRichting -= Doe.kijk_x * 2.6 * DeltaSeconds;
		// omhoog is omhoog kijken: aan boord gaat je blik omhoog, daarbuiten zakt de camera (zie ZetCamera)
		KijkHoogte += (KijktOmhoog() ? 1.0 : -1.0) * Doe.kijk_y * 1.5 * DeltaSeconds;
		KlemKijken();
		KijkRust = 0.0;
	}
	if (Doe.zoom) KijkAfstand = vletspel::pad_zoom(KijkAfstand);
	if (Doe.camera) VolgendeCamera();
	bHoorn = bHoorn || Doe.hoorn;
	APlayerController* Speler = Cast<APlayerController>(GetController());
	if (Speler && bController && Doe.tril_s > 0.0)
	{
		Speler->PlayDynamicForceFeedback(static_cast<float>(Doe.tril_sterk), static_cast<float>(Doe.tril_s), true, false, true, false);
		Speler->PlayDynamicForceFeedback(static_cast<float>(Doe.tril_zwak), static_cast<float>(Doe.tril_s), false, true, false, true);
	}
	if (Doe.menu) DrukMenu();
}

/// Het actiewiel of de knoppenkaart van dit beeld. Bij een ander scherm eroverheen laat de speler alles los.
void AVletPawn::MaakPadBeeld(bool bVaart)
{
	PadLijst.clear();
	if (!bVaart) return PadStuur.los(LeesPadStand());
	if (!PadStuur.wiel_open() && !PadStuur.kaart_open()) return;
	const APlayerController* Speler = Cast<APlayerController>(GetController());
	int32 Breed = 0, Hoog = 0;
	if (Speler) Speler->GetViewportSize(Breed, Hoog);
	if (Hoog <= 0) return;
	const double Maal = 1080.0 / Hoog;
	FVector2D Boot(Breed * 0.5, Hoog * 0.5);
	FVector2D Raak;
	if (Speler->ProjectWorldLocationToScreen(Plek(Spel->vaartuig().plek), Raak)) Boot = Raak;
	PadLijst = PadStuur.beeld(Breed * Maal, Boot.X * Maal, Boot.Y * Maal, Spel->meters());
}

/// Stuurt de speler met een controller of met het toetsenbord? Daar hangt de uitleg van af.
void AVletPawn::LetOpController()
{
	const APlayerController* Speler = Cast<APlayerController>(GetController());
	if (!Speler || bPadFoto) return;
	if (vletpad::ValtWeg()) return PadValtWeg();
	bool bKnop = false;
	for (const FKey& K : PadToetsen()) bKnop = bKnop || Speler->WasInputKeyJustPressed(K);
	for (const FKey& K : { EKeys::Gamepad_LeftX, EKeys::Gamepad_LeftY, EKeys::Gamepad_RightX, EKeys::Gamepad_RightY, EKeys::Gamepad_LeftTriggerAxis, EKeys::Gamepad_RightTriggerAxis }) bKnop = bKnop || FMath::Abs(Speler->GetInputAnalogKeyState(K)) > 0.3f;
	if (!bKnop)
	{
		if (Speler->WasInputKeyJustPressed(EKeys::AnyKey)) bController = false;
		return;
	}
	if (!bController)      // net opgepakt: heet de onderste knop A, kruisje of B?
	{
		const UInputDeviceSubsystem* Apparaten = UInputDeviceSubsystem::Get();
		if (*vletpad::Naam()) vletspel::zet_pad_soort(vletpad::Naam());
		else if (Apparaten) vletspel::zet_pad_soort(TCHAR_TO_UTF8(*Apparaten->GetMostRecentlyUsedHardwareDevice(Speler->GetPlatformUserId()).HardwareDeviceIdentifier.ToString()));
	}
	bController = true;
}

void AVletPawn::BeginPad()
{
	IPlatformInputDeviceMapper::Get().GetOnInputDeviceConnectionChange().AddUObject(this, &AVletPawn::PadAanUit);
}

/// Valt de controller uit terwijl je ermee vaart, dan gaat het spel op pauze.
void AVletPawn::PadAanUit(EInputDeviceConnectionState Nu, FPlatformUserId, FInputDeviceId)
{
	if (Nu == EInputDeviceConnectionState::Disconnected) PadValtWeg();
}

void AVletPawn::PadValtWeg()
{
	if (!bController || !bGeladen || bPadFoto) return;
	bController = false;
	if (!bMenu && !LesSchermOpen()) DrukMenu();
	BerichtTekst = TEXT("Controller losgekoppeld");
	BerichtTijd = 4.0;
}

/// -padfoto: het actiewiel en de knoppenkaart, in de vlet en in de RIB. Drukt zelf op de knoppen.
void AVletPawn::PadFotos(float DeltaSeconds)
{
	const double Toen = ProefWacht;
	ProefWacht += DeltaSeconds;
	const auto Nu = [&](double Tijd) { return Toen < Tijd && ProefWacht >= Tijd; };
	const auto Tussen = [&](double Van, double Tot) { return ProefWacht >= Van && ProefWacht < Tot; };
	bController = true;
	PadNep = vletspel::PadStand();
	if (Nu(25.0)) BeginPlek();
	PadNep.knop[vletspel::PAD_L3] = Tussen(28.0, 38.0) || Tussen(46.0, 50.0);
	PadNep.rx = Tussen(29.0, 38.0) || Tussen(47.0, 50.0) ? 1.0 : 0.0;
	PadNep.knop[vletspel::PAD_RB] = Tussen(31.0, 31.2) || Tussen(34.0, 34.2);
	PadNep.knop[vletspel::PAD_B] = Tussen(37.5, 37.7) || Tussen(49.5, 49.7);
	PadNep.knop[vletspel::PAD_VIEW] = Tussen(39.0, 39.2) || Tussen(41.5, 41.7);      // open en weer dicht
	if (Nu(30.5)) Foto(TEXT("pad_1_zeilen"));
	if (Nu(33.5)) Foto(TEXT("pad_2_trim"));
	if (Nu(36.5)) Foto(TEXT("pad_3_camera"));
	if (Nu(41.0)) Foto(TEXT("pad_4_knoppen"));
	if (Nu(43.0))
	{
		Spel->neem_motorboot(0);      // de RIB
	}
	if (Nu(49.0)) Foto(TEXT("pad_5_rib"));
	if (Nu(51.0)) Stoppen();
}
