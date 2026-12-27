// Je eigen vlet en je zeiler verven: de naam op de boeg, het nummer in het grootzeil, de kleur van het beslag, en huid, haar en kleren van
// de stuurman en de schipper aan wal. De plaatjes worden tijdens het spelen gemaakt met de letters en cijfers uit Bron (zeilkern/eigen).
#include "VletPawn.h"

#include "Components/PoseableMeshComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/SkeletalMesh.h"
#include "Engine/StaticMesh.h"
#include "Engine/Texture2D.h"
#include "ImageCore.h"
#include "ImageUtils.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Misc/FileHelper.h"
#include "ProceduralMeshComponent.h"
#include "TextureResource.h"
#include "VletHulp.h"
#include "../../../zeilkern/eigen/naam_plaat.h"
#include "../../../zeilkern/eigen/zeiler.h"
#include "../../../zeilkern/eigen/zeilnummer.h"

struct FEigenBron
{
	eigen::NaamPlaat Plaat;
	eigen::ZeilCijfers Cijfers;
	std::vector<uint8_t> Doek[2];      // het grootzeil zonder jouw nummer: blauw, groen, rood, dekking
	int32 Breed = 0, Hoog = 0;
};

namespace
{
	const FName KLEURVAK(TEXT("bootkleur"));                   // zo heet het beslag in de modellen
	const FName PLAATJE(TEXT("BaseColorTexture")), TINT(TEXT("BaseColorFactor"));      // zo noemt Unreal ze zelf in materialen uit een glb
	constexpr uint32 GEEL = 0xFAB814;                          // van de bies en de letters (ModelData.COL_STRIPE)
	const TCHAR* const KANTEN[2] = { TEXT("bb"), TEXT("sb") };

	std::string LeesRuw(const TCHAR* Naam)
	{
		TArray<uint8> Ruw;
		const FString Pad = AVletPawn::GegevensPad(Naam);
		if (Pad.IsEmpty() || !FFileHelper::LoadFileToArray(Ruw, *Pad)) return std::string();
		return std::string(reinterpret_cast<const char*>(Ruw.GetData()), static_cast<size_t>(Ruw.Num()));
	}

	UMaterialInterface* Materiaal(const FString& Naam)
	{
		return LoadObject<UMaterialInterface>(nullptr, *FString::Printf(TEXT("/Game/Plas/materialen/%s.%s"), *Naam, *Naam), nullptr, LOAD_NoWarn | LOAD_Quiet);
	}

	bool HeeftPlaatje(const UMaterialInterface* M) { UTexture* T = nullptr; return M && M->GetTextureParameterValue(FHashedMaterialParameterInfo(PLAATJE), T); }
	bool HeeftTint(const UMaterialInterface* M) { FLinearColor K; return M && M->GetVectorParameterValue(FHashedMaterialParameterInfo(TINT), K); }

	/// Een plaatje met alle kleinere maten erbij, anders flikkert het in de verte. Punten: blauw, groen, rood, dekking.
	UTexture2D* MaakBeeld(const uint8* Punten, int32 Breed, int32 Hoog)
	{
		UTexture2D* Beeld = UTexture2D::CreateTransient(Breed, Hoog, PF_B8G8R8A8);
		if (!Beeld) return nullptr;
		Beeld->SRGB = true;
		Beeld->Filter = TF_Trilinear;
		Beeld->AddressX = TA_Clamp;
		Beeld->AddressY = TA_Clamp;
		Beeld->NeverStream = true;
		TArray<uint8> Nu(Punten, Breed * Hoog * 4);
		FTexturePlatformData* Gegevens = Beeld->GetPlatformData();
		for (int32 Maat = 0; ; Maat++)
		{
			if (Maat > 0) Gegevens->Mips.Add(new FTexture2DMipMap(Breed, Hoog, 1));
			FTexture2DMipMap& Mip = Gegevens->Mips[Maat];
			Mip.BulkData.Lock(LOCK_READ_WRITE);
			FMemory::Memcpy(Mip.BulkData.Realloc(Nu.Num()), Nu.GetData(), Nu.Num());
			Mip.BulkData.Unlock();
			if (Breed == 1 && Hoog == 1) break;
			const int32 B = FMath::Max(1, Breed / 2), H = FMath::Max(1, Hoog / 2);
			TArray<uint8> Klein;
			Klein.SetNumUninitialized(B * H * 4);
			for (int32 Y = 0; Y < H; Y++)
				for (int32 X = 0; X < B; X++)
					for (int32 E = 0; E < 4; E++)
					{
						const int32 X1 = FMath::Min(X * 2 + 1, Breed - 1), Y1 = FMath::Min(Y * 2 + 1, Hoog - 1);
						const auto Uit = [&](int32 Px, int32 Py) { return static_cast<int32>(Nu[(Py * Breed + Px) * 4 + E]); };
						Klein[(Y * B + X) * 4 + E] = static_cast<uint8>((Uit(X * 2, Y * 2) + Uit(X1, Y * 2) + Uit(X * 2, Y1) + Uit(X1, Y1) + 2) / 4);
					}
			Nu = MoveTemp(Klein);
			Breed = B;
			Hoog = H;
		}
		Beeld->UpdateResource();
		return Beeld;
	}

	std::shared_ptr<FEigenBron> LeesBron()
	{
		const std::shared_ptr<FEigenBron> Bron = std::make_shared<FEigenBron>();
		if (!Bron->Plaat.lees(LeesRuw(TEXT("naamplaat.bin")))) UE_LOG(LogVlet, Warning, TEXT("naamplaat.bin ontbreekt: geen eigen naam op de boeg"));
		if (!Bron->Cijfers.lees(LeesRuw(TEXT("cijfers.bin")))) UE_LOG(LogVlet, Warning, TEXT("cijfers.bin ontbreekt: geen eigen nummer in het zeil"));
		for (int32 Kant = 0; Kant < 2; Kant++)
		{
			FImage Beeld;
			const FString Pad = AVletPawn::GegevensPad(FString::Printf(TEXT("zeil_groot_%s.png"), KANTEN[Kant]));
			if (Pad.IsEmpty() || !FImageUtils::LoadImage(*Pad, Beeld))
			{
				UE_LOG(LogVlet, Warning, TEXT("zeil_groot_%s.png ontbreekt"), KANTEN[Kant]);
				continue;
			}
			Beeld.ChangeFormat(ERawImageFormat::BGRA8, EGammaSpace::sRGB);
			Bron->Doek[Kant].assign(Beeld.RawData.GetData(), Beeld.RawData.GetData() + Beeld.RawData.Num());
			Bron->Breed = Beeld.SizeX;
			Bron->Hoog = Beeld.SizeY;
		}
		return Bron;
	}
}

/// Zit je in je eigen vlet, dan komen jouw naam, nummer en kleur over die van de clubboot heen. bOpnieuw: de boot is net als clubboot geverfd.
void AVletPawn::VerfEigen(bool bOpnieuw)
{
	const vletspel::EigenBeeld Wil = Spel->eigen_beeld();
	if (Wil.er && Gebied == 0 && !Spel->schouw() && ToonNr == Wil.plek)
	{
		int Deuk = 0;
		const std::vector<eigen::Kuil>& Kuil = Spel->kuilen(Deuk);
		VerfVlet(Eigen.Verf, Wil, Kuil, Deuk, bOpnieuw, Delen, Zeilen, NaamDeel);
		return;
	}
	if (!bOpnieuw && Eigen.Verf.bOpBoot) VerfBoot(ToonNr, Delen, Zeilen, NaamDeel);
	if (Eigen.Verf.Naam) Eigen.Verf.Naam->SetVisibility(false);
	Eigen.Verf.bOpBoot = false;
}

/// Verft een boot als eigen vlet, van jou of van een ander. Deuk: de versie van Kuil, want de letters buigen mee met een deuk in de boeg.
void AVletPawn::VerfVlet(FVletVerf& V, const vletspel::EigenBeeld& Wil, const std::vector<eigen::Kuil>& Kuil, int32 Deuk, bool bOpnieuw,
	const TArray<TObjectPtr<UStaticMeshComponent>>& BootDelen, const TArray<TObjectPtr<UProceduralMeshComponent>>& Doeken, UStaticMeshComponent* Bord)
{
	const bool bAlles = bOpnieuw || !V.bOpBoot;
	const bool bBuig = Deuk != V.NaamDeuk;
	if (!bAlles && !bBuig && Wil == V.Toont) return;
	V.NaamDeuk = Deuk;
	if (!Eigen.Bron) Eigen.Bron = LeesBron();
	const vletspel::EigenBeeld Was = V.Toont;
	V.bOpBoot = true;
	V.Toont = Wil;

	if (!V.Beslag) V.Beslag = UMaterialInstanceDynamic::Create(Materiaal(TEXT("M_bootkleur")), this);
	V.Beslag->SetVectorParameterValue(TEXT("Kleur"), FLinearColor::FromSRGBColor(FColor((Wil.beslag >> 16) & 255, (Wil.beslag >> 8) & 255, Wil.beslag & 255)));
	if (bAlles)
	{
		for (UStaticMeshComponent* Deel : BootDelen)
		{
			const int32 Vak = Deel->GetMaterialIndex(KLEURVAK);
			if (Vak != INDEX_NONE) Deel->SetMaterial(Vak, V.Beslag);
		}
	}

	if (V.Nummers.IsEmpty() || Wil.nummer != Was.nummer)
	{
		V.Nummers.Reset();
		for (int32 Kant = 0; Kant < 2; Kant++)
		{
			std::vector<uint8_t> Beeld = Eigen.Bron->Doek[Kant];
			Eigen.Bron->Cijfers.zet(Beeld, Eigen.Bron->Breed, Eigen.Bron->Hoog, Kant == 1, Wil.nummer);
			V.Nummers.Add(Beeld.empty() ? nullptr : MaakBeeld(Beeld.data(), Eigen.Bron->Breed, Eigen.Bron->Hoog));
			if (V.Doek.Num() <= Kant) V.Doek.Add(UMaterialInstanceDynamic::Create(Materiaal(FString::Printf(TEXT("M_zeil_groot_%s"), KANTEN[Kant])), this));
			if (V.Nummers[Kant]) V.Doek[Kant]->SetTextureParameterValue(TEXT("Doek"), V.Nummers[Kant]);
		}
	}
	if (bAlles) for (int32 Kant = 0; Kant < 2; Kant++) if (V.Nummers[Kant]) Doeken[Kant]->SetMaterial(0, V.Doek[Kant]);

	if (bAlles) Bord->SetStaticMesh(nullptr);
	if (!V.Naam)
	{
		V.Naam = NewObject<UProceduralMeshComponent>(this);
		V.Naam->SetMobility(EComponentMobility::Movable);
		V.Naam->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		V.Naam->SetCastShadow(false);
		V.Naam->SetupAttachment(Bord->GetAttachParent());
		V.Naam->SetRelativeTransform(Bord->GetRelativeTransform());
		V.Naam->RegisterComponent();
	}
	V.Naam->SetVisibility(true);
	if (!bAlles && !bBuig && Wil.naam == Was.naam) return;
	V.Naam->ClearAllMeshSections();
	if (Wil.naam.empty() || !Eigen.Bron->Plaat.er()) return;
	const eigen::LetterBeeld Letters = Eigen.Bron->Plaat.beeld(Wil.naam);
	TArray<uint8> Verflaag;
	Verflaag.Reserve(static_cast<int32>(Letters.punten.size()) * 4);
	for (const uint8_t P : Letters.punten) Verflaag.Append({ static_cast<uint8>(GEEL & 255), static_cast<uint8>((GEEL >> 8) & 255), static_cast<uint8>(GEEL >> 16), P });
	V.Letters = MaakBeeld(Verflaag.GetData(), Letters.breed, Letters.hoog);
	const eigen::NaamVorm Vorm = Eigen.Bron->Plaat.vorm(Wil.naam, Kuil);
	TArray<FVector> Punten, Normalen;
	TArray<FVector2D> Uv;
	TArray<int32> Driehoeken;
	const int32 N = static_cast<int32>(Vorm.punten.size());
	for (int32 I = 0; I < N; I++)
	{
		Punten.Add(Plek({ Vorm.punten[I].x, Vorm.punten[I].y, Vorm.punten[I].z }));
		Normalen.Add(Richting({ Vorm.normalen[I].x, Vorm.normalen[I].y, Vorm.normalen[I].z }));
		Uv.Add(FVector2D(Vorm.uv[I * 2], Vorm.uv[I * 2 + 1]));
	}
	for (int32 I = 0; I + 2 < N; I += 3) Driehoeken.Append({ I, I + 2, I + 1 });      // Unreal telt de hoeken andersom
	V.Naam->CreateMeshSection(0, Punten, Driehoeken, Normalen, Uv, TArray<FColor>(), TArray<FProcMeshTangent>(), false);
	UMaterialInterface* Stof = Materiaal(TEXT("M_rompnaam"));      // uit plas/eigen.py; dat van een clubboot herhaalt zijn plaatje
	if (!HeeftPlaatje(Stof))
	{
		UE_LOG(LogVlet, Warning, TEXT("Geen materiaal voor de naam op de boeg: het onderdeel 'eigen' moet gebouwd worden"));
		V.Naam->ClearAllMeshSections();
		return;
	}
	UMaterialInstanceDynamic* Lak = UMaterialInstanceDynamic::Create(Stof, this);
	Lak->SetTextureParameterValue(PLAATJE, V.Letters);
	V.Naam->SetMaterial(0, Lak);
}

/// Wie hij is, en huid, haar, shirt en broek zoals gekozen bij Jouw zeiler, van jou of van een ander. Zonder keuze houdt hij de kleren van het model.
void AVletPawn::KleedZeiler(UMeshComponent* Wie, const eigen::Zeiler& Keuze, bool bVest)
{
	const UProceduralMeshComponent* Huid = Cast<UProceduralMeshComponent>(Wie);
	eigen::Zeiler Z = Keuze.gekozen ? Keuze : eigen::Zeiler();
	eigen::keur(Z);
	if (UPoseableMeshComponent* Pop = Cast<UPoseableMeshComponent>(Wie); Pop && Mens.Modellen.IsValidIndex(Z.wie) && Pop->GetSkinnedAsset() != Mens.Modellen[Z.wie].Get())
	{
		Pop->EmptyOverrideMaterials();      // iemand anders, met zijn eigen gezicht en haar
		Pop->SetSkinnedAssetAndUpdate(Mens.Modellen[Z.wie]);
	}
	const int32 Aantal = !Wie ? 0 : FMath::Min<int32>(Huid ? Huid->GetNumSections() : Wie->GetNumMaterials(), eigen::MENSDELEN);
	if (Aantal < eigen::ZWEMVEST) return;      // zonder skelet heeft hij geen zwemvest
	for (int32 I = 0; I < Aantal; I++)
	{
		const eigen::MensDeel Deel = static_cast<eigen::MensDeel>(I);
		if (Deel == eigen::OGEN || Deel == eigen::MOND || Deel == eigen::SCHOENEN) continue;
		int32 Vak = Huid ? I : Wie->GetMaterialIndex(FName(*FString::Printf(TEXT("mat_%d"), I)));      // het model met skelet mag een andere volgorde hebben
		if (Vak == INDEX_NONE) Vak = I;
		UMaterialInstanceDynamic* Tintverf = Cast<UMaterialInstanceDynamic>(Wie->GetMaterial(Vak));
		if (!Tintverf)
		{
			if (!Z.gekozen && Deel != eigen::ZWEMVEST) continue;
			UMaterialInterface* Stof = Wie->GetMaterial(Vak);
			if (!HeeftTint(Stof)) Stof = Materiaal(FString::Printf(TEXT("M_zeiler_%d"), I));
			if (!HeeftTint(Stof))
			{
				UE_LOG(LogVlet, Warning, TEXT("Geen verf voor deel %d van de zeiler: het onderdeel 'eigen' moet gebouwd worden"), I);
				continue;
			}
			Tintverf = UMaterialInstanceDynamic::Create(Stof, this);
			Wie->SetMaterial(Vak, Tintverf);
		}
		const eigen::Tint T = eigen::tint(Z, Deel);
		Tintverf->SetVectorParameterValue(TINT, FLinearColor(T.r, T.g, T.b, 1.0f));
	}
	for (int32 I = 0; I < Aantal; I++) ToonMensdeel(Wie, I, I != eigen::ZWEMVEST || bVest);
}
