// Toetsen en muis. De controller komt erbij in VletPad.cpp.
#include "VletPawn.h"

#include "Engine/World.h"
#include "GameFramework/PlayerController.h"
#include "InputCoreTypes.h"
#include "VletHulp.h"

vletspel::Invoer AVletPawn::LeesInvoer(float DeltaSeconds)
{
	vletspel::Invoer In;
	const APlayerController* Speler = Cast<APlayerController>(GetController());
	if (!Speler) return In;
	const auto Vast = [&](std::initializer_list<FKey> Toetsen) { for (const FKey& K : Toetsen) if (Speler->IsInputKeyDown(K)) return 1.0; return 0.0; };
	const auto Tik = [&](std::initializer_list<FKey> Toetsen) { for (const FKey& K : Toetsen) if (Speler->WasInputKeyJustPressed(K)) return true; return false; };

	In.roep_motorboot = Tik({ EKeys::F6 });
	bool bGrafieken = false;
	(Spel->meters().sluis_knop ? In.sluis : bGrafieken) = Tik({ EKeys::G });      // bij de sluis is G de knop, anders de grafieken
	bHoorn = false;
	if (Spel->te_voet() || Spel->aan_stuur() >= 0)
	{
		if (Spel->aan_stuur() >= 0) LeesMotorboot(In);
		else LeesLopen(In);
		LeesKijken();
		LeesPad(DeltaSeconds, In);
		return In;
	}
	In.roer = Vast({ EKeys::D, EKeys::Right }) - Vast({ EKeys::A, EKeys::Left });
	In.roer_midden = Vast({ EKeys::Zero }) > 0.0;
	In.grootschoot = Vast({ EKeys::S, EKeys::Down }) - Vast({ EKeys::W, EKeys::Up });
	In.fokkenschoot = Vast({ EKeys::E }) - Vast({ EKeys::Q });
	In.bemanning_voor = Vast({ EKeys::I }) - Vast({ EKeys::J });
	In.uitzitten = Vast({ EKeys::M }) - Vast({ EKeys::N });
	In.piekeval = Vast({ EKeys::Two }) - Vast({ EKeys::One });
	In.onderlijk = Vast({ EKeys::Four }) - Vast({ EKeys::Three });
	In.leioog = Vast({ EKeys::Six }) - Vast({ EKeys::Five });
	In.in_uit = Tik({ EKeys::Enter });
	In.fok_over = Tik({ EKeys::F });
	In.zwaard = Tik({ EKeys::Z });
	In.hijs_groot = Tik({ EKeys::Seven });
	In.hijs_fok = Tik({ EKeys::Eight });
	In.rif = Tik({ EKeys::Period });
	In.stormfok = Tik({ EKeys::Slash });
	In.hozen = Tik({ EKeys::L });
	In.vanzelf_uitzitten = Tik({ EKeys::U });
	In.vastmaken = Tik({ EKeys::Nine });
	In.opnieuw = Tik({ EKeys::R });
	In.wind_draai = Tik({ EKeys::V }) ? 1 : 0;
	In.windkracht = (Tik({ EKeys::Equals, EKeys::Add }) ? 1 : 0) - (Tik({ EKeys::Hyphen, EKeys::Subtract }) ? 1 : 0);

	In.scouts = Tik({ EKeys::B });
	In.toon = (Tik({ EKeys::X }) ? vletspel::TOON_PIJLEN : 0u) | (Tik({ EKeys::K }) ? vletspel::TOON_PUNTEN : 0u) | (Tik({ EKeys::P }) ? vletspel::TOON_DRUK : 0u)
		| (Tik({ EKeys::O }) ? vletspel::TOON_STROOM : 0u) | (Tik({ EKeys::T }) ? vletspel::TOON_METEN : 0u) | (bGrafieken ? vletspel::TOON_GRAFIEKEN : 0u);

	LeesKijken();
	LeesPad(DeltaSeconds, In);
	return In;
}

/// Wat aan boord en aan wal hetzelfde is: camera, menu, uitleg, geluid en dagdeel.
void AVletPawn::LeesKijken()
{
	const APlayerController* Speler = Cast<APlayerController>(GetController());
	if (!Speler) return;
	const auto Vast = [&](std::initializer_list<FKey> Toetsen) { for (const FKey& K : Toetsen) if (Speler->IsInputKeyDown(K)) return 1.0; return 0.0; };
	const auto Tik = [&](std::initializer_list<FKey> Toetsen) { for (const FKey& K : Toetsen) if (Speler->WasInputKeyJustPressed(K)) return true; return false; };
	if (Tik({ EKeys::H })) bHulp = !bHulp;
	if (Tik({ EKeys::F8 })) VolgendDagdeel();
	if (Tik({ EKeys::F7 }))
	{
		bGeluid = !bGeluid;
		BerichtTekst = bGeluid ? TEXT("Geluid aan") : TEXT("Geluid uit");
		BerichtTijd = 2.5;
	}
	if (Tik({ EKeys::C })) VolgendeCamera();
	if (Tik({ EKeys::Escape })) DrukMenu();

	// rondkijken: muis met een knop ingedrukt
	if (Vast({ EKeys::LeftMouseButton, EKeys::RightMouseButton }) > 0.0)
	{
		float X = 0.0f, Y = 0.0f;
		Speler->GetInputMouseDelta(X, Y);
		KijkRichting -= X * 0.03;
		KijkHoogte -= Y * 0.02;
		KijkRust = 0.0;
	}
	KijkHoogte = FMath::Clamp(KijkHoogte, -0.35, 1.3);
	if (Tik({ EKeys::MouseScrollUp })) KijkAfstand *= 0.9;
	if (Tik({ EKeys::MouseScrollDown })) KijkAfstand *= 1.11;
	KijkAfstand = FMath::Clamp(KijkAfstand, Spel->te_voet() ? 2.5 : 5.0, 60.0);
}

void AVletPawn::VolgendeCamera()
{
	Stand = static_cast<ECamera>((static_cast<uint8>(Stand) + 1) % static_cast<uint8>(ECamera::Aantal));
	if (Stand == ECamera::AanBoord && Spel->te_voet()) Stand = ECamera::Boven;
	bKijkKlaar = false;
	const TCHAR* Namen[] = { TEXT("Camera: volgen"), TEXT("Camera: vrij"), TEXT("Camera: aan boord"), TEXT("Camera: van boven") };
	BerichtTekst = Namen[static_cast<uint8>(Stand)];
	BerichtTijd = 2.5;
}

void AVletPawn::DrukMenu()
{
	if (Spel->in_les()) Spel->pauzeer_les();
	else OpenMenu();
}
