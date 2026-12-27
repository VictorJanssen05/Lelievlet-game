// De schipper aan wal: tekenen, en de toetsen om te lopen. Waar hij is en hoe hij beweegt rekent de zeilkern uit (vlet_wal.cpp, wal/).
#include "VletPawn.h"

#include "GameFramework/PlayerController.h"
#include "InputCoreTypes.h"
#include "VletHuid.h"

void AVletPawn::MaakLoper()
{
	Schipper = NewObject<UProceduralMeshComponent>(this);
	Schipper->SetMobility(EComponentMobility::Movable);
	Schipper->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Schipper->SetupAttachment(Wortel);
	Schipper->SetUsingAbsoluteLocation(true);
	Schipper->SetUsingAbsoluteRotation(true);
	Schipper->RegisterComponent();
	if (KleedHuid(Schipper, Spel->lijf(), TEXT("te_voet"))) TekenHuid(Schipper, Spel->lijf(), true);
	Schipper->SetVisibility(false);
}

void AVletPawn::TekenLoper()
{
	const bool bNu = Spel->te_voet();
	Schipper->SetVisibility(bNu && !Spel->meters().in_kajuit);
	if (bNu != bTeVoet)
	{
		// net uit- of ingestapt: de camera erachter, dichterbij als je loopt
		bTeVoet = bNu;
		bKijkKlaar = false;
		KijkAfstand = VaartuigAfstand();
		if (bNu && Stand == ECamera::AanBoord) Stand = ECamera::Volgen;
	}
	if (!bNu) return;
	TekenHuid(Schipper, Spel->lijf(), false);
	// koers 0 = noord en met de klok mee; zijn model kijkt langs x, het oosten
	Schipper->SetWorldLocationAndRotation(Plek(Spel->loper()), FRotator(0.0, FMath::RadiansToDegrees(Spel->loper_koers()) - 90.0, 0.0));
}

void AVletPawn::LeesLopen(vletspel::Invoer& In) const
{
	const APlayerController* Speler = Cast<APlayerController>(GetController());
	if (!Speler) return;
	const auto Vast = [&](std::initializer_list<FKey> Toetsen) { for (const FKey& K : Toetsen) if (Speler->IsInputKeyDown(K)) return true; return false; };
	const auto Tik = [&](std::initializer_list<FKey> Toetsen) { for (const FKey& K : Toetsen) if (Speler->WasInputKeyJustPressed(K)) return true; return false; };
	const auto Stick = [&](const FKey& K) { const double W = Speler->GetInputAnalogKeyState(K); return FMath::Abs(W) > 0.18 ? W : 0.0; };
	In.lopen.vooruit = (Vast({ EKeys::W, EKeys::Up }) ? 1.0 : 0.0) - (Vast({ EKeys::S, EKeys::Down }) ? 1.0 : 0.0) + Stick(EKeys::Gamepad_LeftY);
	In.lopen.opzij = (Vast({ EKeys::D, EKeys::Right }) ? 1.0 : 0.0) - (Vast({ EKeys::A, EKeys::Left }) ? 1.0 : 0.0) + Stick(EKeys::Gamepad_LeftX);
	In.lopen.kijk = Stand == ECamera::Boven ? -UE_DOUBLE_HALF_PI : KijkRichting;      // van boven is vooruit het noorden
	In.lopen.rennen = Vast({ EKeys::LeftShift, EKeys::RightShift, EKeys::Gamepad_FaceButton_Right });
	In.lopen.bukken = Vast({ EKeys::LeftControl, EKeys::RightControl }) || Speler->GetInputAnalogKeyState(EKeys::Gamepad_LeftTriggerAxis) > 0.35f;
	In.lopen.springen = Tik({ EKeys::SpaceBar, EKeys::Gamepad_FaceButton_Bottom });
	In.in_uit = Tik({ EKeys::Enter, EKeys::Gamepad_FaceButton_Left });
	In.vastmaken = Tik({ EKeys::Nine });
	In.opnieuw = Tik({ EKeys::R, EKeys::Gamepad_Special_Left });
}

/// -walfoto: legt aan bij Maasgroep 18, stapt uit, zwemt een stukje, en loopt en rent naar het terrein. Dezelfde punten als in wal/test_wal.cpp.
void AVletPawn::WalFotos(float DeltaSeconds)
{
	struct FPunt { double X, Z; bool bRen; double FotoBij; const TCHAR* Naam; };      // FotoBij: s nadat hij naar dit punt vertrok
	static const FPunt Route[] = {
		{ -526.0, -62.0, false, 3.5, TEXT("wal_2_zwemmen") }, { -532.8, -61.0, false, 0.0, nullptr }, { -531.5, -65.6, false, 0.0, nullptr },
		{ -545.0, -72.2, false, 3.0, TEXT("wal_3_lopen") }, { -558.0, -79.0, true, 1.2, TEXT("wal_4_rennen") }, { -566.0, -78.0, true, 0.0, nullptr },
		{ -576.0, -79.0, false, 4.0, TEXT("wal_5_terrein") },
	};
	WalIn = vletspel::Invoer();
	const double Toen = ProefWacht;
	ProefWacht += DeltaSeconds;
	const auto Nu = [&](double Tijd) { return Toen < Tijd && ProefWacht >= Tijd; };
	if (Nu(25.0))
	{
		Spel->zet_start(-530.6, -61.6, 335.6);
		bKijkKlaar = false;
		WalIn.hijs_groot = WalIn.hijs_fok = true;
	}
	if (Nu(29.0) || Nu(31.0)) WalIn.vastmaken = Spel->meters().vast == 0;
	if (Nu(33.0)) WalIn.in_uit = true;
	if (Nu(36.0)) { Foto(TEXT("wal_1_uitgestapt")); ProefTijd = 0.0; ProefStap = 0; }
	if (ProefWacht < 36.5) return;
	if (ProefStap >= UE_ARRAY_COUNT(Route) || ProefWacht > 100.0)
	{
		UE_LOG(LogVlet, Display, TEXT("Walfoto's klaar na %.0f s, bij punt %d van %d, te voet %d"), ProefWacht, ProefStap, static_cast<int32>(UE_ARRAY_COUNT(Route)), Spel->te_voet() ? 1 : 0);
		if (ProefWacht > 40.0) Stoppen();
		return;
	}
	const FPunt& P = Route[ProefStap];
	const Punt Hier = Spel->loper();
	const double DX = P.X - Hier.x, DZ = P.Z - Hier.z, Was = ProefTijd;
	ProefTijd += DeltaSeconds;
	if (P.Naam && Was < P.FotoBij && ProefTijd >= P.FotoBij) Foto(P.Naam);
	if (FMath::Square(DX) + FMath::Square(DZ) < 0.25)
	{
		ProefStap++;
		ProefTijd = 0.0;
		return;
	}
	WalIn.lopen.vooruit = 1.0;
	WalIn.lopen.rennen = P.bRen;
	WalIn.lopen.kijk = FMath::Atan2(DZ, -DX);
	KijkRichting = WalIn.lopen.kijk + 0.7;      // schuin van achteren
	KijkRust = 0.0;
}
