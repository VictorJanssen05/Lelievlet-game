// Schade aan een eigen vlet tekenen, van jou of van een andere speler: krassen als een dun vel over de romp, deuken in de romp zelf, en
// vuil. Wat er stuk is en welke vorm dat heeft rekent zeilkern/eigen uit; de materialen staan in Content/Python/plas/schade.py.
#include "VletPawn.h"

#include "Async/Async.h"
#include "Camera/CameraComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/Texture2D.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Misc/FileHelper.h"
#include "ProceduralMeshComponent.h"
#include "RHITypes.h"
#include "VletHulp.h"
#include "../../../zeilkern/eigen/romp.h"

/// Wat er op de achtergrond klaargemaakt wordt; Af levert op zodra alles erin staat.
struct FRompWerk
{
	int32 Versie = 0;
	std::vector<eigen::Kuil> Kuil;
	std::vector<eigen::Mesh> Delen;      // per eigen::RompDeel, leeg als er geen deuken zijn
	eigen::VelOpRomp Vuil;
	TFuture<void> Af;
};

namespace
{
	constexpr double VUIL_TIL = 0.0015;      // m boven de lak, onder de krassen

	UMaterialInterface* Materiaal(const TCHAR* Naam)
	{
		UMaterialInterface* M = LoadObject<UMaterialInterface>(nullptr, *FString::Printf(TEXT("/Game/Plas/materialen/%s.%s"), Naam, Naam), nullptr, LOAD_NoWarn | LOAD_Quiet);
		if (!M) UE_LOG(LogVlet, Warning, TEXT("Materiaal %s ontbreekt: het onderdeel 'eigen' moet gebouwd worden"), Naam);
		return M;
	}

	UTexture2D* Plaat(int32 Breed, int32 Hoog, TextureFilter Filter)
	{
		UTexture2D* T = UTexture2D::CreateTransient(Breed, Hoog, PF_R8G8B8A8);
		T->SRGB = false;
		T->Filter = Filter;
		T->AddressX = TA_Clamp;
		T->AddressY = TA_Clamp;
		T->NeverStream = true;
		T->UpdateResource();
		return T;
	}

	void Vul(UTexture2D* T, const std::vector<uint8_t>& Punten)
	{
		const int32 Breed = T->GetSizeX(), Hoog = T->GetSizeY();
		if (Punten.size() != static_cast<size_t>(Breed) * Hoog * 4) return;
		uint8* Kopie = static_cast<uint8*>(FMemory::Malloc(Punten.size()));      // de tekendraad leest dit later en ruimt het op
		FMemory::Memcpy(Kopie, Punten.data(), Punten.size());
		FUpdateTextureRegion2D* Vak = new FUpdateTextureRegion2D(0, 0, 0, 0, Breed, Hoog);
		T->UpdateTextureRegions(0, 1, Vak, Breed * 4, 4, Kopie, [](uint8* Data, const FUpdateTextureRegion2D* Vakken) { FMemory::Free(Data); delete Vakken; });
	}

	FVector Naar(const float* P) { return Richting({ P[0], P[1], P[2] }); }

	void ZetDeel(UProceduralMeshComponent* Vel, int32 Nr, const eigen::Mesh& M)
	{
		const int32 N = static_cast<int32>(M.punten());
		TArray<FVector> Punten, Normalen;
		TArray<FVector2D> Uv;
		TArray<FProcMeshTangent> Raak;
		Punten.Reserve(N);
		Normalen.Reserve(N);
		Uv.Reserve(N);
		Raak.Reserve(N);
		for (int32 I = 0; I < N; I++)
		{
			Punten.Add(Naar(&M.p[I * 3]) * 100.0);
			Normalen.Add(Naar(&M.n[I * 3]));
			if (!M.uv.empty()) Uv.Add(FVector2D(M.uv[I * 2], M.uv[I * 2 + 1]));
			if (!M.raak.empty()) Raak.Add(FProcMeshTangent(Naar(&M.raak[I * 4]), M.raak[I * 4 + 3] < 0.0f));
		}
		TArray<int32> Driehoeken;      // de hoeken blijven op volgorde: uit een glb staan ze goed voor Unreal, anders dan bij naamplaat.bin
		Driehoeken.Reserve(static_cast<int32>(M.hoek.size()));
		for (const uint32_t H : M.hoek) Driehoeken.Add(static_cast<int32>(H));
		Vel->CreateMeshSection(Nr, Punten, Driehoeken, Normalen, Uv, TArray<FColor>(), Raak, false);
	}
}

/// Een onderdeel dat tijdens het spelen zijn vorm krijgt, in de assen van Ouder.
UProceduralMeshComponent* AVletPawn::MaakVel(USceneComponent* Ouder, bool bSchaduw)
{
	UProceduralMeshComponent* Vel = NewObject<UProceduralMeshComponent>(this);
	Vel->SetMobility(EComponentMobility::Movable);
	Vel->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Vel->SetCastShadow(bSchaduw);
	Vel->SetupAttachment(Ouder);
	Vel->RegisterComponent();
	return Vel;
}

/// Werk een vel met krassen bij; bZien: nee als deze boot er niet staat.
void AVletPawn::TekenLaag(FSchadeLaag& Laag, const eigen::SchadeBeeld& B, USceneComponent* Ouder, bool bZien)
{
	const bool bIets = bZien && !B.punten.empty();
	if (Laag.Vel && Laag.Vel->GetVisibleFlag() != bIets) Laag.Vel->SetVisibility(bIets);
	if (!bIets) return;
	if (!Laag.Vel)
	{
		UMaterialInterface* Stof = Materiaal(TEXT("M_schade"));
		Laag.Vel = MaakVel(Ouder, false);
		Laag.Verf = UMaterialInstanceDynamic::Create(Stof, this);
		constexpr int32 Z = eigen::SchadeBeeld::ZIJDE;
		Laag.Platen = { Plaat(Z, Z, TF_Bilinear), Plaat(Z, Z, TF_Bilinear), Plaat(eigen::SchadeBeeld::PLEKKEN, eigen::SchadeBeeld::RIJEN, TF_Nearest) };
		const TCHAR* const Namen[3] = { TEXT("A"), TEXT("B"), TEXT("Eig") };
		for (int32 I = 0; I < 3; I++) if (Laag.Verf) Laag.Verf->SetTextureParameterValue(Namen[I], Laag.Platen[I]);
		Laag.Vel->SetVisibility(Stof != nullptr);
	}
	if (Laag.Vorm != B.vorm_versie)
	{
		Laag.Vorm = B.vorm_versie;
		eigen::Mesh M;
		M.p = B.punten;
		M.n = B.normalen;
		M.uv = B.uv;
		M.hoek.resize(M.punten());
		for (size_t I = 0; I < M.hoek.size(); I++) M.hoek[I] = static_cast<uint32_t>(I);
		ZetDeel(Laag.Vel, 0, M);
		Laag.Vel->SetMaterial(0, Laag.Verf);
	}
	if (Laag.Plaat != B.plaat_versie)
	{
		Laag.Plaat = B.plaat_versie;
		const std::vector<uint8_t>* const Inhoud[3] = { &B.a, &B.b, &B.eig };
		for (int32 I = 0; I < 3; I++) Vul(Laag.Platen[I], *Inhoud[I]);
	}
	// gloeiend staal is in elk dagdeel even fel: de belichting van de camera gaat 's avonds omhoog
	if (Laag.Verf) Laag.Verf->SetScalarParameterValue(TEXT("Licht"), 2.0f * FMath::Pow(2.0f, -Camera->PostProcessSettings.AutoExposureBias));
}

void AVletPawn::MaakSchade()
{
	if (Gebied > 0) return;
	TArray<uint8> Ruw;
	const FString Pad = GegevensPad(TEXT("vlet_romp.glb"));
	if (!Pad.IsEmpty()) FFileHelper::LoadFileToArray(Ruw, *Pad);
	Schade.bRomp = Spel->zet_romp(std::string(reinterpret_cast<const char*>(Ruw.GetData()), static_cast<size_t>(Ruw.Num())));
	if (!Schade.bRomp) UE_LOG(LogVlet, Warning, TEXT("vlet_romp.glb is niet te lezen: geen schade te zien"));
}

/// Nog bezig op de achtergrond? Dan eerst afwachten: hij leest uit dit spel.
void AVletPawn::KlaarSchade(FVletSchade& S)
{
	if (S.Werk) S.Werk->Af.Wait();
	S.Werk.Reset();
}

void AVletPawn::KlaarSchade()
{
	KlaarSchade(Schade);
	for (TArray<FAndereVlet>* Boten : { &Anderen, &Tweede, &AanSteiger }) for (FAndereVlet& A : *Boten) KlaarSchade(A.Schade);
}

/// De schade aan de boot waar je in vaart: je eigen vlet of de reservevlet; die van anderen gaat via VletUiterlijk.cpp.
void AVletPawn::TekenSchade()
{
	FSchadeVan Van;
	Van.Wortel = Wortel;
	Van.Romp = Delen[vletspel::ROMP];
	Van.bRompTeZien = Spel->deel(vletspel::ROMP).zichtbaar;
	if (Eigen.Verf.bOpBoot)
	{
		int Versie = 0;
		Van.Beeld = &Spel->schade();
		Van.Kuil = &Spel->kuilen(Versie);
		Van.Versie = Versie;
		Van.Vuil = static_cast<float>(Spel->profiel().vlet.vuil);
	}
	else if (Spel->in_reserve())
	{
		static const std::vector<eigen::Kuil> GeenDeuken;
		Van.Beeld = &Spel->reserve_schade();
		Van.Kuil = &GeenDeuken;
	}
	if (Van.Beeld && Van.Beeld != Schade.Bron)
	{
		// je zit nu in een andere boot: de versienummers van de vorige zeggen niets meer
		KlaarSchade(Schade);
		Schade.Krassen.Vorm = Schade.Krassen.Plaat = Schade.Deuken = -1;
		Schade.bDeuken = Schade.bToont = false;
		Schade.Bron = Van.Beeld;
	}
	WerkSchade(Schade, Van);
}

void AVletPawn::WerkSchade(FVletSchade& S, const FSchadeVan& Van)
{
	if (!Schade.bRomp) return;
	const bool bZien = Van.Beeld != nullptr;
	if (bZien)
	{
		TekenLaag(S.Krassen, *Van.Beeld, Van.Wortel, true);
		BuigRomp(S, Van);
	}
	else if (S.Krassen.Vel) S.Krassen.Vel->SetVisibility(false);
	const bool bDeuk = bZien && S.bDeuken;
	if (S.Romp)
	{
		if (bDeuk && !S.bToont) VerfRomp(S, Van.Romp);      // de boot is net opnieuw geverfd
		S.Romp->SetVisibility(bDeuk && Van.bRompTeZien);      // het gewone model gaat dan weg
	}
	if (S.Vuil)
	{
		const float Vies = bZien ? Van.Vuil : 0.0f;
		S.Vuil->SetVisibility(Vies > 0.01f && S.VuilVerf != nullptr);
		if (S.VuilVerf) S.VuilVerf->SetScalarParameterValue(TEXT("Vuil"), Vies);
	}
	S.bToont = bZien;
}

/// Een nieuwe deuk: de romp en de laag vuil op de achtergrond opnieuw maken, en neerzetten zodra dat klaar is.
void AVletPawn::BuigRomp(FVletSchade& S, const FSchadeVan& Van)
{
	if (!S.Werk && Van.Versie != S.Deuken)
	{
		S.Werk = MakeShared<FRompWerk>();
		S.Werk->Versie = Van.Versie;
		S.Werk->Kuil = *Van.Kuil;
		FRompWerk* W = S.Werk.Get();
		const eigen::Romp* Gaaf = &Spel->romp();
		W->Af = Async(EAsyncExecution::ThreadPool, [W, Gaaf]()
		{
			W->Vuil = eigen::op_huid(Gaaf->buitenkant(eigen::ROOD), W->Kuil, VUIL_TIL);
			if (W->Kuil.empty()) return;
			for (const eigen::RompDeel& D : Gaaf->delen())
			{
				eigen::Mesh M;
				W->Delen.push_back(eigen::vervorm(D.mesh, W->Kuil, D.fijn, M) ? M : D.mesh);
			}
		});
		return;
	}
	if (!S.Werk || !S.Werk->Af.IsReady()) return;
	const TSharedPtr<FRompWerk> W = S.Werk;
	S.Werk.Reset();
	S.Deuken = W->Versie;
	S.bDeuken = !W->Delen.empty();
	if (!S.Vuil)
	{
		S.Vuil = MaakVel(Van.Wortel, false);
		if (UMaterialInterface* Stof = Materiaal(TEXT("M_vuil"))) S.VuilVerf = UMaterialInstanceDynamic::Create(Stof, this);
	}
	eigen::Mesh Laag;
	for (size_t I = 0; I < W->Vuil.p.size(); I++)
	{
		const eigen::Plaats &P = W->Vuil.p[I], &N = W->Vuil.n[I];
		for (const double Q : { P.x, P.y, P.z }) Laag.p.push_back(static_cast<float>(Q));
		for (const double Q : { N.x, N.y, N.z }) Laag.n.push_back(static_cast<float>(Q));
		Laag.hoek.push_back(static_cast<uint32_t>(I));
	}
	ZetDeel(S.Vuil, 0, Laag);
	S.Vuil->SetMaterial(0, S.VuilVerf);
	if (!S.bDeuken) return;
	if (!S.Romp) S.Romp = MaakVel(Van.Wortel, true);
	for (size_t I = 0; I < W->Delen.size(); I++) ZetDeel(S.Romp, static_cast<int32>(I), W->Delen[I]);
	VerfRomp(S, Van.Romp);
}

/// De romp met deuken krijgt de materialen van het gewone model; de vakken heten zoals in vlet_romp.glb.
void AVletPawn::VerfRomp(const FVletSchade& S, const UStaticMeshComponent* Romp)
{
	const std::vector<eigen::RompDeel>& Stukken = Spel->romp().delen();
	for (size_t I = 0; I < Stukken.size(); I++)
	{
		const int32 Vak = Romp->GetMaterialIndex(FName(UTF8_TO_TCHAR(Stukken[I].stof.c_str())));
		if (Vak == INDEX_NONE) { UE_LOG(LogVlet, Warning, TEXT("De romp heeft geen vak %s"), UTF8_TO_TCHAR(Stukken[I].stof.c_str())); }
		else S.Romp->SetMaterial(static_cast<int32>(I), Romp->GetMaterial(Vak));
	}
}
