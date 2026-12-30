// De motorboten (RIB, Baldur, Thor, Avontuur): tekenen, en de toetsen om ze te varen. Waar ze zijn rekent de zeilkern uit (spel/vlet_motorboot.cpp).
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "GameFramework/PlayerController.h"
#include "InputCoreTypes.h"
#include "VletHulp.h"

void AVletPawn::MaakMotorboten()
{
	for (const vletspel::MotorBeeld& M : Spel->motorboten())
	{
		FMotorboot& Boot = Motorboten.AddDefaulted_GetRef();
		Boot.Wortel = NewObject<USceneComponent>(this);
		Boot.Wortel->SetMobility(EComponentMobility::Movable);
		Boot.Wortel->SetupAttachment(Wortel);
		Boot.Wortel->SetUsingAbsoluteLocation(true);
		Boot.Wortel->SetUsingAbsoluteRotation(true);
		Boot.Wortel->SetUsingAbsoluteScale(true);      // zie MaakAnder
		Boot.Wortel->RegisterComponent();
		for (const vletspel::MotorBeeld::Deel& D : M.delen)
		{
			const FString Naam = UTF8_TO_TCHAR(D.model.c_str());
			UStaticMeshComponent* Deel = D.man ? MaakLos(TEXT(""), false) : MaakModel(*Naam, !Naam.EndsWith(TEXT("_glas")));      // waar de stuurman zit: alleen een plek
			Deel->SetUsingAbsoluteLocation(false);
			Deel->SetUsingAbsoluteRotation(false);
			Deel->AttachToComponent(Boot.Wortel, FAttachmentTransformRules::KeepRelativeTransform);
			if (Deel->GetStaticMesh() && Deel->GetStaticMesh()->GetBounds().SphereRadius < 60.0 && !Naam.EndsWith(TEXT("_anker")))
			{
				Deel->SetCullDistance(6000.0f);      // naalden en hendels zie je van ver toch niet, en hun schaduw nooit
				Deel->SetCastShadow(false);
			}
			Boot.Delen.Add(Deel);
		}
	}
}

void AVletPawn::TekenMotorboten()
{
	if (Spel->aan_stuur() != MotorNr)
	{
		// net in- of uitgestapt: de camera erachter
		MotorNr = Spel->aan_stuur();
		bKijkKlaar = false;
		KijkAfstand = VaartuigAfstand();
		if (Stand == ECamera::Boven) Stand = ECamera::Volgen;
	}
	const std::vector<vletspel::MotorBeeld>& Beelden = Spel->motorboten();
	for (int32 Nr = 0; Nr < Motorboten.Num(); Nr++)
	{
		const vletspel::MotorBeeld& M = Beelden[Nr];
		if (Motorboten[Nr].Wortel->GetVisibleFlag() != M.zichtbaar) Motorboten[Nr].Wortel->SetVisibility(M.zichtbaar, true);
		if (!M.zichtbaar) continue;      // een extra RIB die niemand opriep
		if (Nr == MotorNr) Motorboten[Nr].Wortel->SetWorldTransform(Omzetten(M.boot));
		else if (!Zonder(TEXT("boten")) || Motorboten[Nr].Wortel->GetComponentLocation().IsZero()) ZetAlsTeZien(Motorboten[Nr].Wortel, Omzetten(M.boot), Camera->GetComponentLocation());
		for (int32 K = 0; K < Motorboten[Nr].Delen.Num(); K++)
		{
			const bool bZie = M.delen[K].man ? M.vol : M.delen[K].stand.zichtbaar;
			Motorboten[Nr].Delen[K]->SetVisibility(bZie);
			if (bZie) Motorboten[Nr].Delen[K]->SetRelativeTransform(Omzetten(M.delen[K].stand));
			if (M.delen[K].man) TekenBemanning(Motorboten[Nr].Mensen, M.vol && M.mensen ? &M.mensen->wie : nullptr, Motorboten[Nr].Delen[K], false, Stand == ECamera::AanBoord ? M.ik : -1);      // door je eigen ogen zie je alleen de anderen
		}
		TekenTrossen(Motorboten[Nr], M);
		TekenDoeken(Motorboten[Nr], M);
		TekenLamp(Motorboten[Nr], M, Nr == MotorNr && Stand == ECamera::AanBoord);
	}
}

/// Zo ver hangt de camera achter waar je nu in zit of loopt.
double AVletPawn::VaartuigAfstand() const
{
	const int32 Nr = Spel->aan_stuur() >= 0 ? Spel->aan_stuur() : Spel->meters().mee_motor;      // ook als je meevaart
	return Nr >= 0 ? Spel->motorboten()[Nr].kijk : Spel->te_voet() ? 5.5 : 12.0;
}

void AVletPawn::LeesMotorboot(vletspel::Invoer& In)
{
	using namespace vletspel;
	In.gas = Houdt(GAS_VOORUIT) - Houdt(GAS_ACHTERUIT);
	In.roer = Houdt(STUUR_SB) - Houdt(STUUR_BB);
	In.motortrim = Houdt(MOTOR_UIT) - Houdt(MOTOR_IN);
	In.vastmaken = Drukt(VASTMAKEN);      // de sleeplijn, of alle landvasten van de Avontuur
	In.vast_houd = Houdt(VASTMAKEN) > 0.0;
	In.slepen = Drukt(SLEPEN);
	In.stuurhut = Drukt(STUURHUT_TOETS);
	In.roeien = Drukt(ROEIEN_OM);      // alleen in een boot met riemen
	In.hijs_groot = Drukt(HIJS_GROOT);      // alleen op de Aphrodite
	In.anker = Drukt(ANKER_TOETS) ? 1 : Drukt(KETTING_TOETS) ? 2 : 0;
	In.scouts = Drukt(SCOUTS_OM);      // nog iemand mee
	for (int32 Nr = 0; Nr < 4; Nr++) if (Drukt(static_cast<Actie>(LANDVAST_1 + Nr))) In.landvast = Nr + 1;
	In.afduwen = Houdt(AFDUWEN) > 0.0;
	In.in_uit = Drukt(IN_UIT);
	In.opnieuw = Drukt(OPNIEUW_TOETS);
	bHoorn = Houdt(HOORN_TOETS) > 0.0;
}

/// -ribfoto: de motorboten op hun ligplaats, en dan met de RIB weg: planeren en een bocht. Dan sleept de Thor de vlet, en als laatste laat de schipper het stuur los.
void AVletPawn::MotorFotos(float DeltaSeconds)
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
	int32 Aantal = 0;      // zonder de extra RIB's
	for (const vletspel::MotorBeeld& M : Spel->motorboten()) Aantal += M.zichtbaar ? 1 : 0;
	const auto Stop = [&](int32 Nr) { if (Nu(24.0 + 8.0 * Nr)) Spel->neem_motorboot(Nr); };      // telkens de volgende boot
	for (int32 Nr = 1; Nr < Aantal; Nr++) Stop(Nr);
	const double Weg = 24.0 + 8.0 * Aantal;
	if (Nu(Weg)) BeginPlek();
	if (Nu(Weg + 1.0)) WalIn.roep_motorboot = true;
	const double T = ProefWacht - Weg;
	if (T > 4.0 && T < 22.0) WalIn.gas = 1.0;
	if (T > 16.0 && T < 19.0) WalIn.roer = 1.0;
	if (ProefWacht < Weg)
	{
		const double In8 = FMath::Fmod(FMath::Max(ProefWacht - 24.0, 0.0), 8.0), Ver = VaartuigAfstand();
		if (In8 < 4.0) Kijk(35.0, 0.25, Ver * 0.85);
		else if (In8 < 5.8) Kijk(150.0, 0.95, Ver * 0.5);      // op de vloer kijken: staat er water in?
		else Kijk(205.0, 0.45, Ver * 0.6);
	}
	else if (T < 4.0) Kijk(-40.0, 0.25, 5.5);
	else if (T < 12.0) Kijk(155.0, 0.2, 7.0);
	else if (T < 19.0) Kijk(60.0, 0.15, 6.5);
	else if (T < 25.0) Kijk(180.0, 0.5, 14.0);
	else if (T < 46.0) Kijk(150.0, 0.3, 16.0);
	else if (T < 52.0) Kijk(75.0, 0.25, 17.0);
	else if (T > 57.0) Kijk(150.0, 0.35, 5.5);
	for (int32 Nr = 1; Nr < Aantal; Nr++)
	{
		const FString Naam = UTF8_TO_TCHAR(Spel->motorboten()[Nr].sleutel.c_str());
		if (Nu(27.5 + 8.0 * Nr)) Foto(*FString::Printf(TEXT("%s_1_voor"), *Naam));
		if (Nu(29.6 + 8.0 * Nr)) Foto(*FString::Printf(TEXT("%s_3_vloer"), *Naam));
		if (Nu(31.5 + 8.0 * Nr)) Foto(*FString::Printf(TEXT("%s_2_achter"), *Naam));
	}
	if (Nu(Weg + 3.5)) Foto(TEXT("rib_1_stil"));
	if (Nu(Weg + 11.5)) Foto(TEXT("rib_2_planeren"));
	if (Nu(Weg + 18.0)) Foto(TEXT("rib_3_bocht"));
	if (Nu(Weg + 21.5)) Foto(TEXT("rib_4_golf"));
	if (Gebied > 0 && T > 24.0) return Stoppen();      // hier is geen Thor
	// slepen: zeilen neer, de Thor ervoor, lijn vast en rustig weg
	if (Nu(Weg + 25.0)) BeginPlek();
	if (Nu(Weg + 25.2)) WalIn.hijs_groot = WalIn.hijs_fok = true;
	for (int32 Nr = 0; Nr < Motorboten.Num(); Nr++) if (Nu(Weg + 34.0) && Spel->motorboten()[Nr].sleutel == "thor") Spel->neem_sleper(Nr);
	if (T > 34.1 && T < 52.0) WalIn.gas = 1.0;
	if (Nu(Weg + 34.6)) WalIn.vastmaken = true;
	if (Nu(Weg + 45.0)) Foto(TEXT("sleep_1_achter"));
	if (Nu(Weg + 50.0)) Foto(TEXT("sleep_2_opzij"));
	// het stuur loslaten: in de kajuit staan, en door de deur naar buiten lopen terwijl hij uitdrijft
	if (Nu(Weg + 52.0)) WalIn.in_uit = true;
	if (T > 54.0 && T < 58.0)
	{
		// eerst voor de deur gaan staan, dan de kuip in (m langs en dwars op het schip)
		for (const vletspel::MotorBeeld& M : Spel->motorboten())
		{
			if (M.sleutel != "thor") continue;
			const Punt P = Spel->loper();
			const vletspel::Houding& H = M.boot;
			const double Langs = (P.x - H.plek.x) * H.x.x + (P.z - H.plek.z) * H.x.z, Dwars = (P.x - H.plek.x) * H.z.x + (P.z - H.plek.z) * H.z.z;
			const double NaarX = (T < 55.0 ? 0.25 : -0.9) - Langs, NaarZ = -0.68 - Dwars;
			if (FMath::Sqrt(NaarX * NaarX + NaarZ * NaarZ) < 0.12) continue;
			WalIn.lopen.vooruit = 0.6;
			WalIn.lopen.kijk = FMath::Atan2(NaarX * H.x.z + NaarZ * H.z.z, -(NaarX * H.x.x + NaarZ * H.z.x));
		}
	}
	if (Nu(Weg + 53.5)) Foto(TEXT("dek_1_kajuit"));
	if (Nu(Weg + 58.0)) Foto(TEXT("dek_2_buiten"));
	if (Nu(Weg + 60.0))
	{
		UE_LOG(LogVlet, Display, TEXT("Foto's van de motorboten klaar, aan het stuur van %d"), Spel->aan_stuur());
		Stoppen();
	}
}
