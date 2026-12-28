// Geeft elk beeld door wat een PlayStation- of Switch-controller doet. Uitlezen gebeurt in spel/pad_lezer.cpp.
#include "VletAnderPad.h"

#include "Containers/Ticker.h"
#include "Framework/Application/SlateApplication.h"
#include "GenericPlatform/GenericApplicationMessageHandler.h"
#include "GenericPlatform/GenericPlatformInputDeviceMapper.h"
#include "Misc/App.h"
#include "VletHulp.h"
#include "pad_lezer.h"

namespace
{
TUniquePtr<vletspel::PadLezer> Lezer;
vletspel::PadDrukker Drukker;
vletspel::PadMerk Merk = vletspel::PadMerk::GEEN;
FTSTicker::FDelegateHandle PerBeeld;
double WegSinds = -10.0;
bool bAsWas[6] = {};
double Vorige = 0.0;

/// Zelfde volgorde als vletspel::PadKnop en daarna vletspel::PadToets.
const FGamepadKeyNames::Type& ToetsNaam(int32 Toets)
{
	static const FGamepadKeyNames::Type Namen[vletspel::PAD_TOETSEN] = {
		FGamepadKeyNames::FaceButtonBottom, FGamepadKeyNames::FaceButtonRight, FGamepadKeyNames::FaceButtonLeft, FGamepadKeyNames::FaceButtonTop,
		FGamepadKeyNames::LeftShoulder, FGamepadKeyNames::RightShoulder, FGamepadKeyNames::LeftThumb, FGamepadKeyNames::RightThumb,
		FGamepadKeyNames::SpecialLeft, FGamepadKeyNames::SpecialRight,
		FGamepadKeyNames::DPadUp, FGamepadKeyNames::DPadDown, FGamepadKeyNames::DPadLeft, FGamepadKeyNames::DPadRight,
		FGamepadKeyNames::LeftTriggerThreshold, FGamepadKeyNames::RightTriggerThreshold,
		FGamepadKeyNames::LeftStickUp, FGamepadKeyNames::LeftStickDown, FGamepadKeyNames::LeftStickLeft, FGamepadKeyNames::LeftStickRight,
		FGamepadKeyNames::RightStickUp, FGamepadKeyNames::RightStickDown, FGamepadKeyNames::RightStickLeft, FGamepadKeyNames::RightStickRight };
	return Namen[Toets];
}

void Beeld()
{
	if (!Lezer || !FSlateApplication::IsInitialized()) return;
	const double Nu = FPlatformTime::Seconds();
	const double Duur = FMath::Clamp(Nu - Vorige, 0.0, 0.1);
	Vorige = Nu;
	vletspel::PadStand Stand;
	const vletspel::PadMerk Was = Merk;
	Merk = Lezer->stand(Stand);
	if (Merk != Was)
	{
		const FString Tekst = Merk == vletspel::PadMerk::GEEN ? FString(TEXT("weg, of hij komt nu als Xbox-controller binnen")) : FString(UTF8_TO_TCHAR(vletspel::pad_merk_naam(Merk)));
		UE_LOG(LogVlet, Display, TEXT("Controller: %s"), *Tekst);
		WegSinds = Merk == vletspel::PadMerk::GEEN ? Nu : -10.0;
	}
	if (Merk == vletspel::PadMerk::GEEN || !FApp::HasFocus()) Stand = vletspel::PadStand();      // alles los als je in een ander venster zit

	FSlateApplication& Slate = FSlateApplication::Get();
	const IPlatformInputDeviceMapper& Apparaten = IPlatformInputDeviceMapper::Get();
	const FPlatformUserId Speler = Apparaten.GetPrimaryPlatformUser();
	const FInputDeviceId Apparaat = Apparaten.GetDefaultInputDevice();
	const FGamepadKeyNames::Type AsNaam[6] = { FGamepadKeyNames::LeftAnalogX, FGamepadKeyNames::LeftAnalogY, FGamepadKeyNames::RightAnalogX, FGamepadKeyNames::RightAnalogY, FGamepadKeyNames::LeftTriggerAnalog, FGamepadKeyNames::RightTriggerAnalog };
	const double Waarde[6] = { Stand.lx, Stand.ly, Stand.rx, Stand.ry, Stand.lt, Stand.rt };
	for (int32 A = 0; A < 6; A++)
	{
		const bool bUit = Waarde[A] != 0.0;
		if (bUit || bAsWas[A]) Slate.OnControllerAnalog(AsNaam[A], Speler, Apparaat, static_cast<float>(Waarde[A]));      // los: nog één keer nul
		bAsWas[A] = bUit;
	}
	for (const vletspel::PadDruk& D : Drukker.volg(Duur, Stand))
	{
		if (D.neer) Slate.OnControllerButtonPressed(ToetsNaam(D.toets), Speler, Apparaat, D.herhaling);
		else Slate.OnControllerButtonReleased(ToetsNaam(D.toets), Speler, Apparaat, false);
	}
}
}

void vletpad::Begin()
{
	if (Lezer || IsRunningCommandlet() || IsRunningDedicatedServer()) return;
	Lezer = MakeUnique<vletspel::PadLezer>();
	PerBeeld = FTSTicker::GetCoreTicker().AddTicker(FTickerDelegate::CreateLambda([](float) { Beeld(); return true; }));
}

void vletpad::Einde()
{
	if (PerBeeld.IsValid()) FTSTicker::RemoveTicker(PerBeeld);
	PerBeeld.Reset();
	Lezer.Reset();
}

const char* vletpad::Naam() { return vletspel::pad_merk_naam(Merk); }

bool vletpad::ValtWeg()
{
	const bool bNu = FPlatformTime::Seconds() - WegSinds < 1.0;      // viel hij uit terwijl het menu open stond, dan hoeft er later niets
	WegSinds = -10.0;
	return bNu;
}
