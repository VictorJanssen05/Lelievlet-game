// De uitleg over het zeilen: krachtpijlen en zeilpunten op het scherm, de druk als kleur op het zeil, en de wolletjes. En -uitlegfoto.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "GameFramework/PlayerController.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "ProceduralMeshComponent.h"
#include "VletHulp.h"

/// Pijlen, punten en stroomlijnen, op de plek waar ze door de camera te zien zijn.
std::vector<vletspel::MeterDing> AVletPawn::UitlegBeeld() const
{
	const APlayerController* Speler = Cast<APlayerController>(GetController());
	int32 Breed = 0, Hoog = 0;
	if (!Speler || !bGeladen || Spel->uitleg().toon == 0 || Spel->te_voet() || Spel->aan_stuur() >= 0) return {};
	Speler->GetViewportSize(Breed, Hoog);
	if (Hoog < 1) return {};
	const FVector Rechts = Camera->GetRightVector(), Voor = Camera->GetForwardVector(), Van = Camera->GetComponentLocation();
	vletspel::Oog Oog;
	Oog.rechts = { Rechts.X, Rechts.Z, Rechts.Y };
	Oog.op_scherm = [&](const Punt& P, double& X, double& Y)
	{
		const FVector W = Plek(P);
		FVector2D Op;
		if (FVector::DotProduct(W - Van, Voor) < 20.0 || !Speler->ProjectWorldLocationToScreen(W, Op, true)) return false;      // achter of vlak voor de camera
		X = Op.X * 1080.0 / Hoog;
		Y = Op.Y * 1080.0 / Hoog;
		return true;
	};
	return vletspel::uitlegbeeld(Spel->uitleg(), Oog);
}

/// Zet de druk als kleur op de zeilen aan of uit. Een andere boot heeft ander doek, dus elk beeld zolang het aanstaat.
void AVletPawn::KleurZeilen()
{
	const bool bAan = !Spel->zeil(0).kleuren.empty();
	if (!bAan && !bZeilKleur) return;
	bZeilKleur = bAan;
	for (UProceduralMeshComponent* Doek : Zeilen)
	{
		UMaterialInstanceDynamic* Stof = Doek->CreateAndSetMaterialInstanceDynamic(0);
		if (Stof) Stof->SetScalarParameterValue(TEXT("Druk"), bAan ? 0.86f : 0.0f);
	}
}

/// De wolletjes: per draad een plat lint van vier stukjes, van twee kanten te zien. Kleur 0 is rood (bakboord), 1 groen.
void AVletPawn::TekenWol()
{
	if (!Wol)
	{
		Wol = NewObject<UProceduralMeshComponent>(this);
		Wol->SetMobility(EComponentMobility::Movable);
		Wol->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		Wol->SetCastShadow(false);
		Wol->SetupAttachment(Wortel);
		Wol->RegisterComponent();
		UMaterialInterface* Gewoon = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Plas/materialen/M_bootkleur.M_bootkleur"));
		for (int32 Kleur = 0; Kleur < 2; Kleur++)
		{
			UMaterialInstanceDynamic* Stof = UMaterialInstanceDynamic::Create(Gewoon, this);
			Stof->SetVectorParameterValue(TEXT("Kleur"), Kleur == 0 ? FLinearColor(1.0f, 0.04f, 0.03f) : FLinearColor(0.03f, 0.88f, 0.12f));
			Wol->SetMaterial(Kleur, Stof);
		}
	}
	// minstens ongeveer een beeldpunt breed, net als de lijnen
	const double Ver = FVector::Dist(Camera->GetComponentLocation(), Wortel->GetComponentLocation());
	const double Dik = FMath::Max(0.4, Ver * 0.0008);
	const FVector Oog = Wortel->GetComponentTransform().InverseTransformPosition(Camera->GetComponentLocation());
	for (int32 Kleur = 0; Kleur < 2; Kleur++)
	{
		TArray<FVector> Punten, Normalen;
		TArray<int32> Driehoeken;
		if (Ver < 6000.0)
		{
			for (const std::vector<Punt>& Draad : Spel->uitleg().wol[Kleur])
			{
				const int32 Begin = Punten.Num();
				const int32 Laatste = static_cast<int32>(Draad.size()) - 1;
				for (int32 I = 0; I <= Laatste; I++)
				{
					// het lint staat altijd met zijn platte kant naar de camera, anders is een draad die omhoog wijst niet te zien
					const FVector P = Plek(Draad[I]), Langs = Plek(Draad[FMath::Min(I + 1, Laatste)]) - Plek(Draad[FMath::Max(I - 1, 0)]);
					const FVector Opzij = FVector::CrossProduct(Langs, Oog - P).GetSafeNormal(UE_SMALL_NUMBER, FVector::UpVector) * Dik;
					Punten.Add(P + Opzij);
					Punten.Add(P - Opzij);
					Normalen.Add(FVector(0.0, Kleur == 0 ? -1.0 : 1.0, 0.0));
					Normalen.Add(FVector(0.0, Kleur == 0 ? -1.0 : 1.0, 0.0));
				}
				for (int32 I = Begin; I + 3 < Punten.Num(); I += 2) Driehoeken.Append({ I, I + 1, I + 2, I + 2, I + 1, I + 3, I, I + 2, I + 1, I + 2, I + 3, I + 1 });
			}
		}
		const FProcMeshSection* Was = Wol->GetProcMeshSection(Kleur);
		if (Was && Was->ProcVertexBuffer.Num() == Punten.Num())
		{
			if (Punten.Num() > 0) Wol->UpdateMeshSection(Kleur, Punten, Normalen, TArray<FVector2D>(), TArray<FColor>(), TArray<FProcMeshTangent>());
		}
		else Wol->CreateMeshSection(Kleur, Punten, Driehoeken, Normalen, TArray<FVector2D>(), TArray<FColor>(), TArray<FProcMeshTangent>(), false);
	}
}

/// -uitlegfoto: zet alles om de beurt aan en maakt er foto's van.
void AVletPawn::UitlegFotos(float DeltaSeconds)
{
	const double Toen = ProefWacht;
	ProefWacht += DeltaSeconds;
	const auto Nu = [&](double Tijd) { return Toen < Tijd && ProefWacht >= Tijd; };
	WalIn = vletspel::Invoer();
	WalIn.automaat = true;
	WalIn.koers_doel = ProefWacht < 62.0 ? 80.0 : 270.0;
	struct FMoment { double Tijd; uint32 Toon; double Richting, Hoogte, Afstand; const TCHAR* Naam; };      // Richting: graden vanaf de boeg
	// de bemanning schuin van achteren: recht van opzij zitten er twee op dezelfde doft achter elkaar
	static const FMoment Momenten[] = {
		{ 32.0, 0, 215.0, 0.10, 6.0, TEXT("uitleg_1_wolletjes") },
		{ 37.0, vletspel::TOON_PIJLEN, 215.0, 0.18, 12.0, TEXT("uitleg_2_krachtpijlen") },
		{ 42.0, vletspel::TOON_PUNTEN, 215.0, 0.12, 9.0, TEXT("uitleg_3_zeilpunten") },
		{ 47.0, vletspel::TOON_DRUK, 145.0, 0.12, 9.0, TEXT("uitleg_4_druk") },
		{ 52.0, vletspel::TOON_DRUK | vletspel::TOON_STROOM, 145.0, 0.35, 10.0, TEXT("uitleg_5_luchtstroom") },
		{ 57.0, vletspel::TOON_METEN, 215.0, 0.18, 12.0, TEXT("uitleg_6_meetgegevens") },
		{ 62.0, vletspel::TOON_GRAFIEKEN, 215.0, 0.18, 12.0, TEXT("uitleg_7_grafieken") },
		{ 76.0, vletspel::TOON_DRUK | vletspel::TOON_PIJLEN, 215.0, 0.18, 12.0, TEXT("uitleg_8_voor_de_wind") },
		{ 79.0, 0, 205.0, 0.55, 5.5, TEXT("uitleg_9_met_zijn_vieren") },
		{ 83.4, 0, 205.0, 0.55, 5.5, TEXT("uitleg_9_hozen") },
		{ 87.0, 0, 205.0, 0.55, 5.5, TEXT("uitleg_10_met_zijn_drieen") },
		{ 90.0, 0, 215.0, 0.18, 12.0, TEXT("uitleg_11_sturen_met_de_muis") },
		{ 93.0, 0, 215.0, 0.18, 12.0, TEXT("uitleg_12_ontwikkelmodus_grote_tekst") },
		{ 107.0, 0, 35.0, 0.30, 5.5, TEXT("uitleg_13_roeien_van_voren") },
		{ 109.0, 0, 215.0, 0.35, 6.5, TEXT("uitleg_14_roeien") },
		{ 117.0, 0, 215.0, 0.35, 6.5, TEXT("uitleg_15_roeien_en_wrikken") },
	};
	if (Nu(25.0)) BeginPlek();
	double Vorige = 26.0;
	for (const FMoment& M : Momenten)
	{
		if (ProefWacht >= Vorige && ProefWacht < M.Tijd + 0.5)
		{
			WalIn.toon = Spel->meters().toon ^ M.Toon;      // aan wat nog uit is, en andersom
			const vletspel::Houding B = Spel->boot();
			Stand = ECamera::Vrij;
			KijkRichting = FMath::DegreesToRadians(M.Richting) + FMath::Atan2(-B.x.z, B.x.x);
			KijkHoogte = M.Hoogte;
			KijkAfstand = M.Afstand;
		}
		if (Nu(M.Tijd)) Foto(M.Naam);
		Vorige = M.Tijd + 0.5;
	}
	WalIn.scouts = Nu(77.0) || Nu(85.0);      // van drie naar vier, en terug naar drie
	WalIn.hozen = Nu(80.4) || Nu(84.0);
	if (ProefWacht > 80.0 && ProefWacht < 84.0) Spel->giet(3.0);      // een laagje, anders valt er niets te scheppen
	if (Nu(88.0)) vletspel::zet_voorkeur(vletspel::MUIS_STUREN, 1.0);
	if (Nu(91.0)) { vletspel::zet_voorkeur(vletspel::ONTWIKKEL, 1.0); vletspel::zet_voorkeur(vletspel::TEKST_MAAT, 2.0); }
	if (ProefWacht > 95.0)      // zeilen neer en roeien, daarna wrikt de stuurman mee
	{
		WalIn.automaat = false;
		WalIn.roeien = Nu(96.0);
		WalIn.wrikken = Nu(110.0);
		WalIn.groot_trigger = 1.0;
	}
	if (Nu(119.0)) Stoppen();
}
