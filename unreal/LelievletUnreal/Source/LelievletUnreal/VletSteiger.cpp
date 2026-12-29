// De steiger van Maasgroep 18 (de zes vletten, je eigen vlet en de schouwtjes) en die van de zeilschool in Harderhaven (de Bootjes): wat er ligt, en waar je naar kijkt als je er begint. Waar alles ligt
// en welke er nu zijn rekent de zeilkern uit (spel/ligplaatsen.cpp, steiger_begin.cpp). Ook -steigerfoto, die er foto's van maakt.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Kismet/KismetSystemLibrary.h"
#include "VletHulp.h"
#include "../../../zeilkern/spel/gebied.h"

namespace
{
	constexpr double TE_VER = 40000.0;                      // cm: verder weg is een boot in een volle haven niet meer te zien
	constexpr double BEGIN = 20.0;                          // s, de eerste foto; tot dan laadt alles nog
	constexpr int32 ORION = 5;
}

void AVletPawn::TekenLigplaatsen()
{
	for (int32 I = 0; I < vletspel::VletSpel::ligplaatsen(); I++)
	{
		const bool bEr = Spel->ligplaats_te_zien(I);
		if (!AanSteiger.IsValidIndex(I)) AanSteiger.AddDefaulted();
		if (!AanSteiger[I].Wortel)
		{
			if (!bEr) continue;      // pas maken als hij er een keer ligt
			MaakAnder(AanSteiger[I], Spel->ligplaats_boot(I));
		}
		const vletspel::AndereBoot& Boot = Spel->ligplaats_boot(I);
		const bool bDichtbij = bEr && FVector::Dist(Camera->GetComponentLocation(), Plek(Boot.boot.plek)) < TE_VER;
		TekenAnder(AanSteiger[I], bDichtbij ? &Boot : nullptr);
	}
}

/// Je begint op de steiger: van dichtbij, en schuin achter je (ZetCamera), want recht achter je ligt de Avontuur.
void AVletPawn::KijkSteiger()
{
	bTeVoet = true;      // anders zet TekenLoper de camera nog eens
	KijkAfstand = VaartuigAfstand();
	KijkRust = 0.0;
	bKijkKlaar = false;
}

/// -steigerfoto: zoals je begint, de hele steiger van boven en van het water, overstappen in de Orion (in Harderhaven Bootje Blauw), en dan met de RIB ergens anders beginnen.
void AVletPawn::SteigerFotos(float DeltaSeconds)
{
	WalIn = vletspel::Invoer();
	const double Toen = ProefWacht;
	ProefWacht += DeltaSeconds;
	const auto Nu = [&](double Tijd) { return Toen < Tijd && ProefWacht >= Tijd; };
	const double T = ProefWacht;
	if (Nu(BEGIN - 5.0)) { if (Gebied == 0) GeefVlet(0.0); Spel->zet_start_steiger(); Stand = ECamera::Volgen; KijkSteiger(); }
	if (Nu(BEGIN)) Foto(TEXT("steiger_1_begin"));
	if (T >= BEGIN && T < BEGIN + 12.0)      // schuin van boven, dan laag vanaf het water
	{
		const bool bLaag = T >= BEGIN + 6.0;
		const vletspel::Houding B = Spel->boot();
		Stand = ECamera::Vrij;
		KijkRust = 0.0;
		KijkRichting = FMath::Atan2(-B.x.z, B.x.x) + (bLaag ? 0.5 : -0.6);
		KijkHoogte = bLaag ? 0.12 : 0.75;
		KijkAfstand = bLaag ? 22.0 : 30.0;
	}
	if (Nu(BEGIN + 5.0)) Foto(TEXT("steiger_2_van_boven"));
	if (Nu(BEGIN + 11.0)) Foto(TEXT("steiger_3_van_het_water"));
	if (Nu(BEGIN + 12.0)) { Spel->zet_boot(ORION); Stand = ECamera::Volgen; }
	if (Nu(BEGIN + 12.5)) KijkSteiger();
	if (Nu(BEGIN + 16.0)) Foto(TEXT("steiger_4_bij_de_orion"));
	WalIn.in_uit = Nu(BEGIN + 17.0);
	if (Nu(BEGIN + 22.0)) Foto(TEXT("steiger_5_aan_boord"));
	if (Nu(BEGIN + 24.0)) Spel->begin_op(Gebied == 0 ? vletspel::PLEK_HARDERHAVEN - 1 : vletspel::PLEK_HARDERHAVEN + 2, 0);      // de Coolhaven of de Harderbrug
	if (Nu(BEGIN + 30.0)) Foto(TEXT("steiger_6_rib_op_een_andere_plek"));
	if (Nu(BEGIN + 33.0)) UKismetSystemLibrary::QuitGame(this, nullptr, EQuitPreference::Quit, false);
}
