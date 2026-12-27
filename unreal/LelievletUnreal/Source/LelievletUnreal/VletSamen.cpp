// Samen zeilen in Unreal: het scherm openen, je naam intypen, naar de kaart van het gekozen spel, en de andere spelers te voet tekenen.
// Wat er in het scherm staat en alles over het netwerk zit in de zeilkern (spel/samen_scherm.cpp, spel/vlet_samen.cpp, net/).
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Dom/JsonObject.h"
#include "Framework/Application/SlateApplication.h"
#include "HttpModule.h"
#include "InputCoreTypes.h"
#include "Interfaces/IHttpRequest.h"
#include "Interfaces/IHttpResponse.h"
#include "Misc/CommandLine.h"
#include "Misc/ConfigCacheIni.h"
#include "Misc/PackageName.h"
#include "Misc/Parse.h"
#include "Serialization/JsonReader.h"
#include "Serialization/JsonSerializer.h"
#include "VletHuid.h"
#include "VletMeters.h"
#include "../../../zeilkern/spel/gebied.h"

namespace
{
	const TCHAR* const VAK = TEXT("Vlet.Samen");
	const TCHAR* const KEUZE = TEXT("Keuze");
	const TCHAR* const SERVERS = TEXT("Servers");      // adres|naam|adres|naam..., voor als de lijst even niet te halen is
	const TCHAR* const LIJST = TEXT("https://raw.githubusercontent.com/VictorJanssen05/Lelievlet-game/main/internet-servers.json");
	constexpr double VER = 15000.0;                    // cm: verder weg zie je iemand niet meer bewegen
}

/// Je naam en keuzes van de vorige keer.
void AVletPawn::LeesSamen()
{
	GConfig->GetString(VAK, KEUZE, SamenBewaard, GGameUserSettingsIni);
	FString Naam;
	if (FParse::Value(FCommandLine::Get(), TEXT("-naam="), Naam)) SamenBewaard = FString(TEXT("0 4 5 0 1 0 60 ")) + Naam;      // om op een computer twee spelers te proberen
	Spel->zet_samen_keuze(TCHAR_TO_UTF8(*SamenBewaard));
}

void AVletPawn::OpenSamen()
{
	if (!bMenu) return;
	HaalMenuWeg();
	if (!bOnderweg) Stand = ECamera::Volgen;
	HaalServers();
	Spel->open_samen();
}

/// Tijdens het varen staat alles stil als het menu open is, behalve als er anderen meedoen.
bool AVletPawn::Pauze() const { return bOnderweg && (bMenu || (LesSchermOpen() && !Spel->in_les())) && !Spel->samen(); }

/// De servers op internet, uit dezelfde lijst als het Godot-spel. Wie niet antwoordt komt niet in beeld.
void AVletPawn::HaalServers()
{
	if (bServersGevraagd) return;
	bServersGevraagd = true;
	FString Oud;
	if (GConfig->GetString(VAK, SERVERS, Oud, GGameUserSettingsIni)) NeemServers(Oud);
	const TSharedRef<IHttpRequest, ESPMode::ThreadSafe> Vraag = FHttpModule::Get().CreateRequest();
	Vraag->SetURL(LIJST);
	Vraag->SetVerb(TEXT("GET"));
	Vraag->SetTimeout(8.0f);
	Vraag->OnProcessRequestComplete().BindWeakLambda(this, [this](FHttpRequestPtr, FHttpResponsePtr Antwoord, bool bGelukt)
	{
		if (!bGelukt || !Antwoord.IsValid() || Antwoord->GetResponseCode() != 200 || Antwoord->GetContentLength() > 8192) return;
		TSharedPtr<FJsonObject> Inhoud;
		const TArray<TSharedPtr<FJsonValue>>* Rij = nullptr;
		if (!FJsonSerializer::Deserialize(TJsonReaderFactory<>::Create(Antwoord->GetContentAsString()), Inhoud) || !Inhoud.IsValid() || !Inhoud->TryGetArrayField(TEXT("servers"), Rij)) return;
		TArray<FString> Stukken;
		for (const TSharedPtr<FJsonValue>& Een : *Rij)
		{
			const TSharedPtr<FJsonObject>* Server = nullptr;
			FString Adres, Naam;
			if (!Een.IsValid() || !Een->TryGetObject(Server) || !(*Server)->TryGetStringField(TEXT("adres"), Adres)) continue;
			(*Server)->TryGetStringField(TEXT("naam"), Naam);
			Stukken.Append({ Adres.Replace(TEXT("|"), TEXT("")), Naam.Replace(TEXT("|"), TEXT("")) });
		}
		const FString Regel = FString::Join(Stukken, TEXT("|"));
		GConfig->SetString(VAK, SERVERS, *Regel, GGameUserSettingsIni);
		NeemServers(Regel);
	});
	Vraag->ProcessRequest();
}

void AVletPawn::NeemServers(const FString& Regel)
{
	TArray<FString> Stukken;
	Regel.ParseIntoArray(Stukken, TEXT("|"), false);
	if (!Spel.IsValid()) return;
	for (int32 I = 0; I + 1 < Stukken.Num(); I += 2) Spel->ook_server(TCHAR_TO_UTF8(*Stukken[I]), TCHAR_TO_UTF8(*Stukken[I + 1]));
}

void AVletPawn::TypLetter(TCHAR Letter)
{
	if (Typt() && Letter >= 32 && Letter != 127) Getypt.AppendChar(Letter);
}

bool AVletPawn::TypToets(const FKey& Toets)
{
	if (!Typt()) return false;
	if (Toets == EKeys::BackSpace) Gewist++;
	else if (Toets == EKeys::Enter || Toets == EKeys::Gamepad_FaceButton_Bottom) bTypKlaar = true;
	else if (Toets == EKeys::Escape || Toets == EKeys::Gamepad_FaceButton_Right) bTypTerug = true;
	else return false;
	return true;
}

/// Elk beeld, na het scherm (WerkLessenBij).
void AVletPawn::WerkSamenBij()
{
	Getypt.Reset();
	Gewist = 0;
	bTypKlaar = bTypTerug = false;
	const bool bTyptNu = Typt() && MeterVlak.IsValid();
	if (bTyptNu && !MeterVlak->HasKeyboardFocus()) FSlateApplication::Get().SetAllUserFocus(MeterVlak);
	else if (!bTyptNu && bTypte) FSlateApplication::Get().SetAllUserFocusToGameViewport();
	bTypte = bTyptNu;

	if (Spel->samen()) bOnderweg = true;      // ga je eruit, dan vaar je alleen verder
	if (!bTyptNu)
	{
		const FString Nu = UTF8_TO_TCHAR(Spel->samen_keuze().c_str());
		if (Nu != SamenBewaard)
		{
			SamenBewaard = Nu;
			GConfig->SetString(VAK, KEUZE, *Nu, GGameUserSettingsIni);
			GConfig->Flush(false, GGameUserSettingsIni);
		}
	}

	int NaarGebied = 0;
	std::string Doel;
	if (!Spel->samen_reis(NaarGebied, Doel)) return;
	for (int32 I = 0; I < static_cast<int32>(UE_ARRAY_COUNT(vletspel::STARTPLEKKEN)); I++)
	{
		if (vletspel::STARTPLEKKEN[I].gebied != NaarGebied) continue;
		if (!FPackageName::DoesPackageExist(FString(TEXT("/Game/Plas/")) + UTF8_TO_TCHAR(vletspel::GEBIEDEN[NaarGebied].level))) break;
		Reis(I, *(FString(TEXT("samen,")) + UTF8_TO_TCHAR(Doel.c_str())));
		bGeladen = false;      // dit level doet niets meer
		return;
	}
	Spel->samen_blijf("Dit spel is op een kaart die jij niet hebt.");
}

/// De andere spelers die lopen of zwemmen.
void AVletPawn::TekenAndereLopers()
{
	const std::vector<vletspel::AndereLoper>& Lopers = Spel->andere_lopers();
	while (AndereLopers.Num() < static_cast<int32>(Lopers.size()))
	{
		UProceduralMeshComponent* Mens = NewObject<UProceduralMeshComponent>(this);
		Mens->SetMobility(EComponentMobility::Movable);
		Mens->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		Mens->SetupAttachment(Wortel);
		Mens->SetUsingAbsoluteLocation(true);
		Mens->SetUsingAbsoluteRotation(true);
		Mens->RegisterComponent();
		if (KleedHuid(Mens, Spel->lijf(), TEXT("te_voet"))) TekenHuid(Mens, Spel->lijf(), true);
		AndereLopers.Add(Mens);
	}
	for (int32 I = 0; I < AndereLopers.Num(); I++)
	{
		const bool bEr = I < static_cast<int32>(Lopers.size());
		AndereLopers[I]->SetVisibility(bEr);
		if (!bEr) continue;
		const vletspel::AndereLoper& L = Lopers[I];
		const FVector Waar = Plek(L.plek);
		if (AndereLopers[I]->GetNumSections() > 0 && FVector::Dist(Camera->GetComponentLocation(), Waar) < VER) TekenHuid(AndereLopers[I], *L.lijf, false);
		AndereLopers[I]->SetWorldLocationAndRotation(Waar, FRotator(0.0, FMath::RadiansToDegrees(L.koers) - 90.0, 0.0));      // zoals in TekenLoper
	}
}
