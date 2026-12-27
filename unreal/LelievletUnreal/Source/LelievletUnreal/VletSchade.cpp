// Schade aan je eigen vlet tekenen: krassen als een dun vel over de romp, deuken in de romp zelf, en vuil. Wat er stuk is en welke vorm dat heeft
// rekent zeilkern/eigen uit; de materialen staan in Content/Python/plas/schade.py. En -schadefoto.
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
		TArray<int32> Driehoeken;
		Driehoeken.Reserve(static_cast<int32>(M.hoek.size()));
		for (size_t I = 0; I + 2 < M.hoek.size(); I += 3) Driehoeken.Append({ static_cast<int32>(M.hoek[I]), static_cast<int32>(M.hoek[I + 2]), static_cast<int32>(M.hoek[I + 1]) });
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
void AVletPawn::KlaarSchade()
{
	if (Schade.Werk) Schade.Werk->Af.Wait();
	Schade.Werk.Reset();
}

void AVletPawn::TekenSchade()
{
	if (!Schade.bRomp) return;
	const bool bMijn = Eigen.bOpBoot;
	if (bMijn || Schade.bToont) TekenLaag(Schade.Krassen, Spel->schade(), Wortel, bMijn);
	if (bMijn) BuigRomp();
	const bool bDeuk = bMijn && Schade.bDeuken;
	const float Vies = bMijn ? static_cast<float>(Spel->profiel().vlet.vuil) : 0.0f;
	if (Schade.Romp)
	{
		if (bDeuk && !Schade.bToont) VerfRomp();      // de boot is net opnieuw geverfd
		Schade.Romp->SetVisibility(bDeuk && Spel->deel(vletspel::ROMP).zichtbaar);      // Teken() laat het gewone model dan weg
	}
	if (Schade.Vuil)
	{
		Schade.Vuil->SetVisibility(Vies > 0.01f && Schade.VuilVerf != nullptr);
		if (Schade.VuilVerf) Schade.VuilVerf->SetScalarParameterValue(TEXT("Vuil"), Vies);
	}
	Schade.bToont = bMijn;
}

/// Een nieuwe deuk: de romp en de laag vuil op de achtergrond opnieuw maken, en neerzetten zodra dat klaar is.
void AVletPawn::BuigRomp()
{
	int Versie = 0;
	const std::vector<eigen::Kuil>& Kuil = Spel->kuilen(Versie);
	if (!Schade.Werk && Versie != Schade.Deuken)
	{
		Schade.Werk = MakeShared<FRompWerk>();
		Schade.Werk->Versie = Versie;
		Schade.Werk->Kuil = Kuil;
		FRompWerk* W = Schade.Werk.Get();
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
	if (!Schade.Werk || !Schade.Werk->Af.IsReady()) return;
	const TSharedPtr<FRompWerk> W = Schade.Werk;
	Schade.Werk.Reset();
	Schade.Deuken = W->Versie;
	Schade.bDeuken = !W->Delen.empty();
	if (!Schade.Vuil)
	{
		Schade.Vuil = MaakVel(Wortel, false);
		if (UMaterialInterface* Stof = Materiaal(TEXT("M_vuil"))) Schade.VuilVerf = UMaterialInstanceDynamic::Create(Stof, this);
	}
	eigen::Mesh Laag;
	for (size_t I = 0; I < W->Vuil.p.size(); I++)
	{
		const eigen::Plaats &P = W->Vuil.p[I], &N = W->Vuil.n[I];
		for (const double Q : { P.x, P.y, P.z }) Laag.p.push_back(static_cast<float>(Q));
		for (const double Q : { N.x, N.y, N.z }) Laag.n.push_back(static_cast<float>(Q));
		Laag.hoek.push_back(static_cast<uint32_t>(I));
	}
	ZetDeel(Schade.Vuil, 0, Laag);
	Schade.Vuil->SetMaterial(0, Schade.VuilVerf);
	if (!Schade.bDeuken) return;
	if (!Schade.Romp) Schade.Romp = MaakVel(Wortel, true);
	for (size_t I = 0; I < W->Delen.size(); I++) ZetDeel(Schade.Romp, static_cast<int32>(I), W->Delen[I]);
	VerfRomp();
}

/// De romp met deuken krijgt de materialen van het gewone model; de vakken heten zoals in vlet_romp.glb.
void AVletPawn::VerfRomp()
{
	const std::vector<eigen::RompDeel>& Stukken = Spel->romp().delen();
	for (size_t I = 0; I < Stukken.size(); I++)
	{
		const int32 Vak = Delen[vletspel::ROMP]->GetMaterialIndex(FName(UTF8_TO_TCHAR(Stukken[I].stof.c_str())));
		if (Vak == INDEX_NONE) UE_LOG(LogVlet, Warning, TEXT("De romp heeft geen vak %s"), UTF8_TO_TCHAR(Stukken[I].stof.c_str()));
		else Schade.Romp->SetMaterial(static_cast<int32>(I), Delen[vletspel::ROMP]->GetMaterial(Vak));
	}
}

/// -schadefoto: je eigen vlet, eerst gaaf en vuil, dan steeds erger beschadigd, van dichtbij en van ver.
void AVletPawn::SchadeFotos(float DeltaSeconds)
{
	const double Toen = ProefWacht;
	ProefWacht += DeltaSeconds;
	const auto Nu = [&](double Tijd) { return Toen < Tijd && ProefWacht >= Tijd; };
	WalIn = vletspel::Invoer();
	WalIn.automaat = true;
	WalIn.koers_doel = PlekKoers();
	const auto Klap = [this](double X, double Z, double Energie, double Schuif)
	{
		eigen::Klap K;
		K.stof = eigen::STAAL;
		K.x = X;
		K.z = Z;
		K.nz = Z > 0.0 ? 1.0 : -1.0;
		K.e = Energie;
		K.v = 1.4;
		K.vt = Schuif;
		Spel->doe_klap(K);
	};
	if (Nu(20.0)) GeefVlet(1.0);
	if (Nu(26.0)) Foto(TEXT("schade_1_vuil"));
	if (Nu(27.0)) { Klap(0.9, 0.9, 25.0, 1.5); Klap(0.1, 0.9, 90.0, 1.0); Klap(1.7, 0.8, 200.0, 0.0); }
	if (Nu(31.0)) Foto(TEXT("schade_2_krassen"));
	if (Nu(32.0)) { Klap(0.5, 0.9, 900.0, 0.0); Klap(2.2, 0.7, 1400.0, 0.4); }
	if (Nu(36.0)) Foto(TEXT("schade_3_deuken"));
	if (Nu(41.0)) Foto(TEXT("schade_4_dichtbij"));
	if (Nu(46.0)) Foto(TEXT("schade_5_van_ver"));
	if (Nu(48.0)) Stoppen();
}

/// De camera bij -schadefoto, aan stuurboord naast de romp.
bool AVletPawn::KijkSchade()
{
	if (!Schade.bFoto || ProefWacht < 20.0) return false;
	const Punt Oog = ProefWacht < 37.0 ? Punt{ 3.0, 1.1, 4.6 } : ProefWacht < 42.0 ? Punt{ 0.9, 0.7, 2.3 } : Punt{ 9.0, 3.0, 14.0 };
	const FTransform Boot = Omzetten(Spel->boot());
	const FVector Van = Boot.TransformPosition(Plek(Oog)), Doel = Boot.TransformPosition(Plek({ 0.7, 0.45, 0.8 }));
	Camera->SetWorldLocationAndRotation(Van, FRotationMatrix::MakeFromXZ(Doel - Van, FVector::UpVector).ToQuat());
	return true;
}
