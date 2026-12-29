// Eigen parkoersen lezen en bewaren, en wat de muis en de controller op de kaart doen.
#include "VletBouw.h"

#include "GameFramework/PlayerController.h"
#include "HAL/FileManager.h"
#include "InputCoreTypes.h"
#include "Misc/FileHelper.h"
#include "Misc/Paths.h"
#include "VletHulp.h"

namespace
{
	constexpr int64 GROOTST = 256 * 1024;      // bytes; een parkoers is er een paar duizend
	constexpr float DOOD = 0.2f;               // zo ver mag een stick uit het midden staan
	FString EigenMap() { return FPaths::ProjectSavedDir() / TEXT("Parkoersen"); }
}

void FVletBouw::Lees(vletspel::VletSpel& Spel)
{
	TArray<FString> Namen;
	IFileManager::Get().FindFiles(Namen, *(EigenMap() / TEXT("*.json")), true, false);
	for (const FString& Naam : Namen)
	{
		const FString Pad = EigenMap() / Naam;
		TArray<uint8> Ruw;
		if (IFileManager::Get().FileSize(*Pad) > GROOTST || !FFileHelper::LoadFileToArray(Ruw, *Pad)) continue;
		const int32 Begin = Ruw.Num() >= 3 && Ruw[0] == 0xEF && Ruw[1] == 0xBB && Ruw[2] == 0xBF ? 3 : 0;      // Kladblok zet er soms iets voor
		Bewaard[TCHAR_TO_UTF8(*Naam)] = std::string(reinterpret_cast<const char*>(Ruw.GetData()) + Begin, static_cast<size_t>(Ruw.Num() - Begin));
	}
	Spel.zet_eigen_parkoersen(Bewaard);
	Spel.eigen_parkoersen(Versie);
}

void FVletBouw::Bewaar(const vletspel::VletSpel& Spel)
{
	int Nu = 0;
	const std::map<std::string, std::string>& Alle = Spel.eigen_parkoersen(Nu);
	if (Nu == Versie) return;
	Versie = Nu;
	if (bFoto) return;
	for (const auto& [Naam, Inhoud] : Alle)
	{
		const auto Oud = Bewaard.find(Naam);
		if (Oud != Bewaard.end() && Oud->second == Inhoud) continue;
		const FString Pad = EigenMap() / UTF8_TO_TCHAR(Naam.c_str());
		const TArrayView<const uint8> Ruw(reinterpret_cast<const uint8*>(Inhoud.data()), static_cast<int32>(Inhoud.size()));
		if (FFileHelper::SaveArrayToFile(Ruw, *Pad)) Bewaard[Naam] = Inhoud;
		else UE_LOG(LogVlet, Error, TEXT("Kan het parkoers niet bewaren: %s"), *Pad);
	}
	for (auto Oud = Bewaard.begin(); Oud != Bewaard.end();)      // weggegooid: apart gelegd, dan is een vergissing nog te herstellen
	{
		if (Alle.count(Oud->first)) { ++Oud; continue; }
		const FString Naam = UTF8_TO_TCHAR(Oud->first.c_str());
		if (!IFileManager::Get().Move(*(EigenMap() / TEXT("Weggegooid") / Naam), *(EigenMap() / Naam))) UE_LOG(LogVlet, Error, TEXT("Kan het parkoers niet weggooien: %s"), *Naam);
		Oud = Bewaard.erase(Oud);
	}
}

void FVletBouw::Invoer(const APlayerController& Speler, vletspel::SchermInvoer& In)
{
	const auto As = [&](const FKey& K) { const float V = Speler.GetInputAnalogKeyState(K); return FMath::Abs(V) < DOOD ? 0.0 : static_cast<double>(V); };
	In.vast = Speler.IsInputKeyDown(EKeys::LeftMouseButton) || Speler.IsInputKeyDown(EKeys::Gamepad_FaceButton_Bottom);
	In.schuif = Speler.IsInputKeyDown(EKeys::RightMouseButton) || Speler.IsInputKeyDown(EKeys::MiddleMouseButton);
	In.weg = Speler.WasInputKeyJustPressed(EKeys::Delete) || Speler.WasInputKeyJustPressed(EKeys::BackSpace) || Speler.WasInputKeyJustPressed(EKeys::Gamepad_FaceButton_Left);
	In.wijs_x = As(EKeys::Gamepad_LeftX);
	In.wijs_y = -As(EKeys::Gamepad_LeftY);
	In.duw_x = As(EKeys::Gamepad_RightX);
	In.duw_y = As(EKeys::Gamepad_RightY);      // omlaag is plus; Unreal heeft deze as al omgedraaid
	In.zoom = (Speler.WasInputKeyJustPressed(EKeys::MouseScrollUp) ? 1.0 : 0.0) - (Speler.WasInputKeyJustPressed(EKeys::MouseScrollDown) ? 1.0 : 0.0)
		+ 0.12 * (As(EKeys::Gamepad_RightTriggerAxis) - As(EKeys::Gamepad_LeftTriggerAxis));
	if (!bNep) return;
	bNep = false;
	In.klik = true;
	In.x = NepX;
	In.y = NepY;
}

const TCHAR* FVletBouw::Foto(double Toen, double Nu, vletspel::VletSpel& Spel)
{
	const auto Op = [&](double Tijd) { return Toen < Tijd && Nu >= Tijd; };
	const auto Klik = [&](double Tijd, double X, double Y)
	{
		if (!Op(Tijd)) return;
		bNep = true;
		NepX = X;
		NepY = Y;
	};
	if (Op(20.0)) Spel.open_bouwen("T1-02");
	if (Op(24.0)) return TEXT("bouw_1_kaart");
	Klik(25.0, 440.0, 116.0);          // het blad Naam en wind
	if (Op(27.0)) return TEXT("bouw_2_naam");
	Klik(28.0, 160.0, 940.0);          // Opslaan
	Klik(29.0, 300.0, 1020.0);         // Terug
	if (Op(31.0)) return TEXT("bouw_3_lijst");
	Klik(32.0, 300.0, 240.0);          // het parkoers dat er net bij kwam
	if (Op(34.0)) return TEXT("bouw_4_uitleg");
	if (Op(35.0)) Spel.open_bouwen("EIGEN-01");
	Klik(36.0, 300.0, 850.0);          // Uitproberen
	if (Op(46.0)) return TEXT("bouw_5_uitproberen");
	return Op(48.0) ? TEXT("") : nullptr;
}
