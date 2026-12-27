// Samen zeilen in Unreal: het scherm openen, je naam intypen, naar de kaart van het gekozen spel, en de andere spelers te voet tekenen.
// Wat er in het scherm staat en alles over het netwerk zit in de zeilkern (spel/samen_scherm.cpp, spel/vlet_samen.cpp, net/).
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Dom/JsonObject.h"
#include "Engine/World.h"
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
	const TCHAR* const PROEF = TEXT("127.0.0.1,48800,");      // het spel dat -samenfoto=open op deze computer openzet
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

bool AVletPawn::TypToets(const FKey& Toets, bool bHerhaling)
{
	if (!Typt()) return false;
	if (Spel->vraagt_toets())      // het scherm Instellingen wacht op een nieuwe toets
	{
		if (Toets == EKeys::Escape || Toets == EKeys::Gamepad_FaceButton_Right) bTypTerug = true;
		else if (!bHerhaling && !Toets.IsGamepadKey()) NieuweToets = TCHAR_TO_UTF8(*Toets.GetFName().ToString());
		return true;
	}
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
	NieuweToets.clear();
	Gewist = 0;
	bTypKlaar = bTypTerug = false;
	const bool bTyptNu = Typt() && MeterVlak.IsValid();
	if (bTyptNu && !MeterVlak->HasKeyboardFocus()) FSlateApplication::Get().SetAllUserFocus(MeterVlak);
	else if (!bTyptNu && bTypte) FSlateApplication::Get().SetAllUserFocusToGameViewport();
	bTypte = bTyptNu;

	if (Spel->samen() && !bOnderweg)
	{
		bOnderweg = true;      // ga je eruit, dan vaar je alleen verder
		if (bMenu) HaalMenuWeg();
	}
	if (!bTyptNu && SamenFoto.IsEmpty())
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

/// De andere spelers die lopen of zwemmen, en scouts die helpen bij de helling.
void AVletPawn::TekenAndereLopers()
{
	TekenLopers(AndereLopers, Spel->andere_lopers());
}

/// Zet deze mensen neer, met hun kleren en wat ze in hun hand hebben. Wie blijft bestaan en gaat uit als er minder zijn.
void AVletPawn::TekenLopers(TArray<FLoper>& Wie, const std::vector<vletspel::AndereLoper>& Lopers)
{
	while (Wie.Num() < static_cast<int32>(Lopers.size()))
	{
		UProceduralMeshComponent* Mens = NewObject<UProceduralMeshComponent>(this);
		Mens->SetMobility(EComponentMobility::Movable);
		Mens->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		Mens->SetupAttachment(Wortel);
		Mens->SetUsingAbsoluteLocation(true);
		Mens->SetUsingAbsoluteRotation(true);
		Mens->RegisterComponent();
		if (KleedHuid(Mens, Spel->lijf(), TEXT("te_voet"))) TekenHuid(Mens, Spel->lijf(), true);
		Wie.AddDefaulted_GetRef().Mens = Mens;
	}
	for (int32 I = 0; I < Wie.Num(); I++)
	{
		FLoper& W = Wie[I];
		const bool bEr = I < static_cast<int32>(Lopers.size());
		W.Mens->SetVisibility(bEr);
		if (W.Vast) W.Vast->SetVisibility(bEr && !Lopers[I].vast.empty());
		if (!bEr) continue;
		const vletspel::AndereLoper& L = Lopers[I];
		const eigen::Zeiler &Wil = L.kleren, &Nu = W.Kleren;
		if (Wil.gekozen != Nu.gekozen || Wil.huid != Nu.huid || Wil.haar != Nu.haar || Wil.jas != Nu.jas || Wil.broek != Nu.broek)
		{
			W.Kleren = Wil;
			KleedZeiler(W.Mens, Wil);
		}
		const FVector Waar = Plek(L.plek);
		if (W.Mens->GetNumSections() > 0 && FVector::Dist(Camera->GetComponentLocation(), Waar) < VER) TekenHuid(W.Mens, *L.lijf, false);
		W.Mens->SetWorldLocationAndRotation(Waar, FRotator(0.0, FMath::RadiansToDegrees(L.koers) - 90.0, 0.0));      // zoals in TekenLoper
		if (L.vast.empty()) continue;
		if (!W.Vast) W.Vast = MaakLos(TEXT(""), false);
		const FString Ding = UTF8_TO_TCHAR(L.vast.c_str());
		if (Ding != W.Ding) W.Vast->SetStaticMesh(LaadModel(*Ding));
		W.Ding = Ding;
		W.Vast->SetWorldTransform(Omzetten(L.hand));
	}
}

/// Start het spel twee keer, vlak na elkaar: met -samenfoto=open -naam=Anna en met -samenfoto=mee -naam=Bram. Anna zet een spel open, Bram doet
/// mee in een schouw, ze varen naast elkaar en Anna neemt de RIB. Allebei maken ze foto's; de tijden tellen vanaf het moment dat je meedoet.
void AVletPawn::SamenFotos(float DeltaSeconds, vletspel::Invoer& In)
{
	const bool bOpen = SamenFoto == TEXT("open");
	const FString Wie = bOpen ? TEXT("anna") : TEXT("bram");
	ProefWacht += DeltaSeconds;
	const double Toen = ProefTijd;
	if (Spel->samen() && (!bOpen || !Spel->anderen().empty())) ProefTijd += DeltaSeconds;
	else if (ProefTijd > 0.0 || GetWorld()->GetTimeSeconds() > 300.0)      // de ander is weg, of kwam nooit
	{
		UE_LOG(LogVlet, Display, TEXT("Samen zeilen: gestopt na %.0f s samen"), ProefTijd);
		Stoppen();
		return;
	}
	else if (ProefWacht > 20.0 && !Spel->samen() && !LesSchermOpen())
	{
		if (bOpen)
		{
			GeefSamenVlet();
			UE_LOG(LogVlet, Display, TEXT("Spel openzetten: %s"), UTF8_TO_TCHAR(Spel->samen_zet_open().c_str()));
		}
		else
		{
			ZetBoot(6);      // de eerste schouw
			Spel->samen_verder(TCHAR_TO_UTF8(PROEF));
		}
	}
	else if (LesSchermOpen() && !Spel->samen() && ProefWacht > 30.0)      // Anna was er nog niet: straks nog eens
	{
		Spel->sluit_samen();
		Spel->sluit_scherm();
		ProefWacht = 16.0;
	}
	const auto Nu = [&](double Tijd) { return Toen < Tijd && ProefTijd >= Tijd; };
	const auto Beeld = [&](double Tijd, const TCHAR* Naam) { if (Nu(Tijd)) Foto(*FString::Printf(TEXT("samen_%s_%s"), Naam, *Wie)); };
	In = vletspel::Invoer();
	In.automaat = true;
	In.koers_doel = 73.0;
	// de camera kijkt over de eigen boot naar de ander
	if (!Spel->anderen().empty())
	{
		const Punt Hier = Spel->vaartuig().plek, Daar = Spel->anderen()[0].boot.plek;
		KijkRichting = FMath::Atan2(Hier.z - Daar.z, Daar.x - Hier.x) + UE_DOUBLE_PI + 0.35;
		KijkRust = 0.0;
		if (ProefTijd > 28.0 && !Spel->motorboten().empty())      // de RIB: hoger, en precies tussen de lege vlet en wat ernaast vaart door
		{
			const Punt Leeg = bOpen ? Spel->boot().plek : Daar, Ernaast = bOpen ? Daar : Spel->motorboten()[0].boot.plek;
			const FVector2D Een = FVector2D(Leeg.x - Hier.x, Hier.z - Leeg.z).GetSafeNormal(), Twee = FVector2D(Ernaast.x - Hier.x, Hier.z - Ernaast.z).GetSafeNormal();
			KijkRichting = FMath::Atan2(Een.Y + Twee.Y, Een.X + Twee.X) + UE_DOUBLE_PI;
			KijkHoogte = 0.6;
			KijkAfstand = 16.0;
		}
	}
	Beeld(8.0, TEXT("1_naast_elkaar"));
	Beeld(14.0, TEXT("5_eigen_vlet"));      // van dichtbij, de camera staat in KijkSchade
	Beeld(20.0, TEXT("2_varen"));
	if (Nu(22.0)) Spel->open_samen();
	Beeld(24.0, TEXT("3_wie_doet_mee"));
	if (Nu(26.0)) Spel->sluit_scherm();
	if (Nu(28.0) && bOpen) In.roep_motorboot = true;
	if (ProefTijd > 30.0 && bOpen) In.gas = 0.3;
	Beeld(36.0, TEXT("4_rib"));
	if (!Nu(40.0)) return;
	UE_LOG(LogVlet, Display, TEXT("Samen zeilen: foto's klaar, %.1f fps"), Fps);
	Stoppen();
}
