// Bamischijven tekenen: in je hand, in de lucht, en de oranje vlekken die ze achterlaten. Waar alles is rekent de zeilkern uit (spel/frituur.cpp).
// Ook -bamifoto: loopt de buitentrap op, pakt schijven uit de frituurpan en gooit ze in het water en op de kade.
#include "VletPawn.h"

#include "Components/StaticMeshComponent.h"
#include "Kismet/KismetSystemLibrary.h"
#include "VletHulp.h"

namespace
{
	constexpr float SCHIJF_VER = 8000.0f, VLEK_VER = 6000.0f;      // cm: verder weg is hij nog geen beeldpunt groot
	constexpr double BEGIN = 20.0;                                  // s, de eerste foto; tot dan laadt alles nog
	constexpr double BALKON = 3.6;                                  // m boven het water: wie hoger staat, is op het balkon
	// de assen van het terrein: a langs de kade, d naar het water (Bron/motorboot_beeld.json)
	constexpr double NUL[2] = { -566.6, -68.4 }, LANGS[2] = { -0.4132046, 0.9106383 }, UIT[2] = { 0.9106383, 0.4132046 };
	FVector2D Hier(const Punt& P) { const double X = P.x - NUL[0], Z = P.z - NUL[1]; return FVector2D(X * LANGS[0] + Z * LANGS[1], X * UIT[0] + Z * UIT[1]); }
	/// Zo staat de kijkrichting als je van hier naar daar kijkt (zoals In.lopen.kijk).
	double Kijkend(const FVector2D& Van, double A, double D) { const double DA = A - Van.X, DD = D - Van.Y; return FMath::Atan2(LANGS[1] * DA + UIT[1] * DD, -(LANGS[0] * DA + UIT[0] * DD)); }
}

void AVletPawn::TekenBami()
{
	const vletspel::FrituurBeeld& F = Spel->frituur();
	const auto Zet = [this](TArray<TObjectPtr<UStaticMeshComponent>>& Delen_, const std::vector<vletspel::Houding>& Wil, const TCHAR* Naam, bool bSchaduw, float Ver)
	{
		while (Delen_.Num() < static_cast<int32>(Wil.size()))      // pas maken als hij nodig is
		{
			UStaticMeshComponent* Deel = MaakLos(Naam, bSchaduw);
			Deel->SetCullDistance(Ver);
			Delen_.Add(Deel);
		}
		for (int32 I = 0; I < Delen_.Num(); I++)
		{
			const bool bZien = I < static_cast<int32>(Wil.size()) && Wil[I].zichtbaar;
			if (Delen_[I]->GetVisibleFlag() != bZien) Delen_[I]->SetVisibility(bZien);
			if (!bZien) continue;
			const FTransform Nu = Omzetten(Wil[I]);
			if (!Delen_[I]->GetComponentTransform().Equals(Nu, 0.001)) Delen_[I]->SetWorldTransform(Nu);      // een vlek ligt meestal stil
		}
	};
	Zet(Bami.Schijven, F.schijven, TEXT("loods_bami"), true, SCHIJF_VER);
	Zet(Bami.Vlekken, F.vlekken, TEXT("loods_vlek"), false, VLEK_VER);
}

void AVletPawn::BamiFotos(float DeltaSeconds)
{
	WalIn = vletspel::Invoer();
	ProefWacht += DeltaSeconds;
	if (Bami.Stap == 0 && ProefWacht < BEGIN - 5.0) return;
	const double Toen = Bami.Tijd;
	Bami.Tijd += DeltaSeconds;
	const auto Nu = [&](double T) { return Toen < T && Bami.Tijd >= T; };
	const auto Verder = [this] { Bami.Stap++; Bami.Tijd = 0.0; };
	const Punt P = Spel->loper();
	const FVector2D Ik = Hier(P);
	const auto Kijk = [&](double A, double D)
	{
		KijkRust = 0.0;
		KijkRichting = Kijkend(Ik, A, D);
		WalIn.lopen.kijk = KijkRichting;
	};
	const auto Loop = [&](double A, double D)
	{
		Kijk(A, D);
		WalIn.lopen.vooruit = 1.0;
		if (FVector2D::Distance(Ik, FVector2D(A, D)) < 0.25 || Bami.Tijd > 25.0) Verder();
	};
	const auto Gooi = [&](double A, double D, double Vast, const TCHAR* Naam, double Foto1, const TCHAR* Naam2, double Foto2)      // eerst pakken bij de pan, dan gooien bij de reling
	{
		Kijk(A, D);
		KijkHoogte = 0.25;
		WalIn.gebruiken = Nu(1.0);
		WalIn.gebruiken_houd = Bami.Tijd > 1.0 && Bami.Tijd < 1.0 + Vast;
		if (Nu(Foto1)) Foto(Naam);
		if (Nu(Foto2)) Foto(Naam2);
		if (Bami.Tijd > Foto2 + 1.0) Verder();
	};
	const auto Pak = [&]
	{
		Kijk(9.95, -10.6);
		WalIn.gebruiken = Nu(0.5);
		if (Bami.Tijd > 2.0) Verder();
	};
	switch (Bami.Stap)
	{
	case 0: GeefVlet(0.0); Spel->zet_start_steiger(); Stand = ECamera::Volgen; KijkSteiger(); Verder(); break;
	case 1: Loop(12.0, 0.5); break;
	case 2: Loop(12.2, -7.2); break;
	case 3:      // de trap op: gewoon vooruit blijven lopen
		if (Nu(0.01)) Bami.Kijk = Kijkend(Ik, 12.45, -8.4);
		KijkRust = 0.0;
		KijkRichting = WalIn.lopen.kijk = Bami.Kijk;
		WalIn.lopen.vooruit = 1.0;
		if (Nu(2.0)) Foto(TEXT("bami_1_trap"));
		if ((P.y > BALKON && Ik.X < 11.3) || Bami.Tijd > 20.0) Verder();
		break;
	case 4: Loop(9.95, -9.7); break;
	case 5: if (Nu(1.0)) Foto(TEXT("bami_2_frituurpan")); Pak(); break;
	case 6: Loop(8.9, -9.1); break;
	case 7: Gooi(2.0, 30.0, 2.0, TEXT("bami_3_klaar_om_te_gooien"), 2.6, TEXT("bami_4_plons"), 5.6); break;
	case 8: Loop(9.95, -9.7); break;
	case 9: Pak(); break;
	case 10: Loop(11.0, -9.1); break;
	case 11: Gooi(20.0, -7.0, 0.4, TEXT("bami_5_in_de_lucht"), 1.9, TEXT("bami_6_vlek"), 5.0); break;
	default: UKismetSystemLibrary::QuitGame(this, nullptr, EQuitPreference::Quit, false); break;
	}
}
