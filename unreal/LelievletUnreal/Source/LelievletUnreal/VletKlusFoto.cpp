// -klusfoto: na dezelfde rit als -loodsfoto pakt de speler spullen uit de verfhoek, en schuurt, wast en stookt hij aan je vlet. Daarna ruilt hij van boot met de reservevlet.
#include "VletPawn.h"

#include "VletHulp.h"
#include "../../../zeilkern/helling/erf.h"

namespace
{
	constexpr int32 BEGIN = 15;      // de stappen hiervoor zijn van HellingFotos
	const eigen::Spul NEEM[] = { eigen::K80, eigen::AMMONIA, eigen::BRANDER };

	helling::Terrein Terrein()      // zoals in Bron/motorboot_beeld.json
	{
		helling::Terrein T;
		T.nul[0] = -566.6;
		T.nul[1] = -68.4;
		T.langs[0] = -0.4132046;
		T.langs[1] = 0.9106383;
		T.uit[0] = 0.9106383;
		T.uit[1] = 0.4132046;
		return T;
	}
}

/// Een eigen vlet om foto's van te maken, in de boot waar je nu in zit.
void AVletPawn::GeefVlet(double Vuil)
{
	eigen::Profiel P;
	P.vlet.er = true;
	P.vlet.naam = "Zilvermeeuw";
	P.vlet.nummer = "2087";
	P.vlet.plek = Spel->boot_nr();
	P.vlet.vuil = Vuil;
	Spel->zet_profiel(eigen::profiel_tekst(P));
}

void AVletPawn::KlusFotos(float DeltaSeconds)
{
	const helling::Terrein T = Terrein();
	const vletspel::KlusBeeld& K = Spel->klus();
	const helling::Plek Ik = T.naar_terrein(Spel->loper().x, Spel->loper().z);
	const auto Verder = [this]() { ProefStap++; ProefTijd = 0.0; };
	const auto Nu = [&](double Tijd) { return ProefTijd - DeltaSeconds < Tijd && ProefTijd >= Tijd; };
	const auto Mik = [&](const Punt& W)
	{
		const double X = W.x - K.oog.x, Y = W.y - K.oog.y, Z = W.z - K.oog.z;
		WalIn.kijk_x = -FMath::UnwindRadians(FMath::Atan2(Z, -X) - FMath::Atan2(K.kijk.z, -K.kijk.x));
		WalIn.kijk_y = -(FMath::Atan2(Y, FMath::Sqrt(X * X + Z * Z)) - FMath::Asin(K.kijk.y));
	};
	const auto Loop = [&](double A, double D)      // ja: hij is er
	{
		if (FMath::Square(A - Ik.a) + FMath::Square(D - Ik.d) < 0.03 || ProefTijd > 14.0) return true;
		Punt W;
		T.naar_kaart({ A, D }, W.x, W.z);
		const double Wil = FMath::Atan2(W.z - Spel->loper().z, -(W.x - Spel->loper().x));
		const double Af = K.bezig ? Wil - FMath::Atan2(K.kijk.z, -K.kijk.x) : 0.0;      // klussend loop je schuin, waar je ook kijkt
		WalIn.lopen.kijk = Wil;
		WalIn.lopen.vooruit = FMath::Cos(Af);
		WalIn.lopen.opzij = -FMath::Sin(Af);
		return false;
	};
	const auto OpBoot = [&](double X, double Y, double Z)
	{
		const FVector P = Omzetten(Spel->boot()).TransformPosition(Plek({ X, Y, Z })) * 0.01;
		return Punt{ P.X, P.Z, P.Y };
	};
	const Punt Stuurboord = OpBoot(0.0, 0.0, 1.0);      // de andere kant staat tegen de muur
	const double Kant = T.naar_terrein(Stuurboord.x, Stuurboord.z).d < helling::LOODS_PLEK[helling::VRIJE_PLEK].d ? 1.0 : -1.0;
	const auto Naast = [&](double X)
	{
		const Punt W = OpBoot(X, 0.0, 1.75 * Kant);
		const helling::Plek Q = T.naar_terrein(W.x, W.z);
		return Loop(Q.a, Q.d);
	};
	const auto Wrijf = [&](const eigen::Plaats& P, double Maat)
	{
		Mik(OpBoot(P.x + Maat * FMath::Sin(ProefTijd * 6.6), P.y + Maat * FMath::Sin(ProefTijd * 4.4), P.z));
		WalIn.klus_werk = ProefTijd > 1.0;
	};
	const eigen::EigenVlet& V = Spel->profiel().vlet;
	switch (ProefStap - BEGIN)
	{
	case 0:
		for (const bool bDeuk : { false, true })
		{
			eigen::Klap Q;
			Q.stof = eigen::STAAL;
			Q.x = bDeuk ? -0.9 : 0.9;
			Q.z = 0.9 * Kant;
			Q.nz = Kant;
			Q.e = bDeuk ? 500.0 : 60.0;
			Q.v = bDeuk ? 2.0 : 0.8;
			Spel->doe_klap(Q);
		}
		Verder();
		break;
	case 1: if (Loop(7.0, -14.5)) Verder(); break;
	case 2: if (Loop(6.2, -12.7)) Verder(); break;
	case 3: if (Loop(4.4, -12.6)) Verder(); break;
	case 4:
		if (Nu(0.2)) WalIn.gebruiken = true;
		if (Nu(2.0)) Foto(TEXT("klus_1_verfhoek"));
		if (Nu(2.5)) Verder();
		break;
	case 5:
	case 6:
	case 7:
	{
		const int32 Welk = NEEM[ProefStap - BEGIN - 5];
		const Punt P = K.spul[Welk].plek;
		if (ProefTijd < 2.0) Loop(FMath::Max(T.naar_terrein(P.x, P.z).a, 3.1), -12.5);
		else Mik({ P.x, P.y + (Welk == eigen::AMMONIA ? 0.13 : Welk == eigen::BRANDER ? 0.30 : 0.01), P.z });
		if (Nu(3.0)) WalIn.gebruiken = true;
		if (Nu(3.5)) Verder();
		break;
	}
	case 8: if (Loop(6.6, -13.8)) Verder(); break;
	case 9: if (Naast(0.9)) Verder(); break;
	case 10:
	case 11:
		if (V.plekken.empty()) return Verder();
		if (Nu(0.3)) WalIn.klus_kies = ProefStap - BEGIN == 10 ? eigen::K80 : eigen::AMMONIA;
		Wrijf(V.plekken[0].p, V.plekken[0].r * 0.9);
		if (Nu(6.0)) Foto(ProefStap - BEGIN == 10 ? TEXT("klus_2_schuren") : TEXT("klus_3_wassen"));
		if (Nu(ProefStap - BEGIN == 10 ? 40.0 : 8.0)) Verder();
		break;
	case 12: if (Naast(-0.9)) Verder(); break;
	case 13:
		if (V.deuken.empty()) return Verder();
		if (Nu(0.3)) WalIn.klus_kies = eigen::BRANDER;
		Wrijf(V.deuken[0].p, 0.04);
		if (Nu(6.0)) Foto(TEXT("klus_4_stoken"));
		if (Nu(7.0)) Verder();
		break;
	case 14:
		if (Nu(0.2)) WalIn.in_uit = true;
		if (Nu(1.5)) Foto(TEXT("klus_5_klaar"));
		if (Nu(3.0)) Verder();
		break;
	// ruilen met de reservevlet, en daarmee varen
	case 15: if (Loop(8.6, -15.2)) Verder(); break;
	case 16: if (Loop(5.5, -16.1)) Verder(); break;
	case 17:
		if (Nu(0.2)) WalIn.gebruiken = true;
		if (Nu(8.0)) Foto(TEXT("klus_6_geruild"));
		if (Nu(9.0)) Verder();
		break;
	default:
		if (Nu(0.2)) Spel->zet_start(-283.0, -351.0, 73.0);
		if (Nu(8.0)) Foto(TEXT("klus_7_reservevlet"));
		if (Nu(9.0)) Stoppen();
		break;
	}
}
