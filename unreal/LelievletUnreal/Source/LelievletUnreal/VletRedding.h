// -reddingfoto: laat de les man over boord voordoen en maakt foto's van het juichen, en van de drenkeling die aan loef aan boord klimt.
#pragma once

#include "CoreMinimal.h"
#include "Misc/CommandLine.h"
#include "Misc/Parse.h"

#include "../../../zeilkern/spel/vlet_spel.h"

namespace vletredding
{
	inline bool Aan()
	{
		static const bool bAan = FParse::Param(FCommandLine::Get(), TEXT("reddingfoto"));
		return bAan;
	}

	/// Voor het logboek: hoe het gaat.
	inline FString Stand(const vletspel::VletSpel& Spel)
	{
		const vletspel::Punt Hier = Spel.boot().plek;
		double Ver = -1.0;
		int Versie = 0;
		for (const vletspel::Voorwerp& V : Spel.voorwerpen(Versie))
			if (V.soort == vletspel::Voorwerp::DRENKELING) Ver = FMath::Sqrt(FMath::Square(V.plek.x - Hier.x) + FMath::Square(V.plek.z - Hier.z));
		return FString::Printf(TEXT("les %d, scherm %d, boot %.1f %.1f, %.1f kn, drenkeling op %.1f m"), Spel.in_les() ? 1 : 0, Spel.scherm_open() ? 1 : 0, Hier.x, Hier.z,
			Spel.meters().vaart_kn, Ver);
	}

	/// Elk beeld een keer. Geeft de naam van de foto van dit moment, "" als alles klaar is, en anders niets. Richting: waar de camera staat, aan de loefkant voor de boot.
	inline const TCHAR* Foto(double Dt, vletspel::VletSpel& Spel, double& Richting)
	{
		static double T = 0.0, Lag = 0.0, Gered = -1.0, Klimt = -1.0;      // s: sinds het begin, dat hij in het water lag, sinds je hem hebt, en sinds hij klimt
		const double Toen = T, ToenGered = Gered, ToenKlimt = Klimt;
		T += Dt;
		if (Toen < 20.0 && T >= 20.0) Spel.begin_les("W4-06", true);
		if (T < 21.0) return nullptr;
		if (T > 200.0) return TEXT("");
		int Versie = 0;
		bool bLigt = false;
		for (const vletspel::Voorwerp& V : Spel.voorwerpen(Versie)) bLigt = bLigt || V.soort == vletspel::Voorwerp::DRENKELING;
		if (bLigt) Lag += Dt;
		else if (Lag > 5.0) Gered = Gered < 0.0 ? 0.0 : Gered + Dt;
		if (Gered < 0.0) return nullptr;
		const auto& Wie = Spel.opvarenden();
		if (Wie.size() > 3 && Wie[3].zichtbaar) Klimt = Klimt < 0.0 ? 0.0 : Klimt + Dt;
		// de fokkenmaat zit aan loef: daar komt hij binnen
		const vletspel::Houding B = Spel.boot();
		const double Kant = Wie.size() > 1 && Wie[1].lijf && Wie[1].lijf->heup_in(Wie[1].lijf->stand_nu())[2] < 0.0 ? -1.0 : 1.0;
		Richting = FMath::Atan2(-(B.x.z * 0.6 + B.z.z * Kant), B.x.x * 0.6 + B.z.x * Kant);

		struct FMoment { bool bKlimt; double Bij; const TCHAR* Naam; };
		static const FMoment Momenten[] = {
			{ false, 1.2, TEXT("redding_1_juichen") }, { false, 2.2, TEXT("redding_2_zwemt") }, { true, 1.0, TEXT("redding_3_pakt_het_boord") }, { true, 1.7, TEXT("redding_4_trekt_zich_op") },
			{ true, 2.4, TEXT("redding_5_over_het_boord") }, { true, 3.2, TEXT("redding_6_binnen") }, { true, 7.0, TEXT("redding_7_zit") },
		};
		for (const FMoment& M : Momenten)
			if ((M.bKlimt ? ToenKlimt : ToenGered) < M.Bij && (M.bKlimt ? Klimt : Gered) >= M.Bij) return M.Naam;
		return Klimt > 9.0 || Gered > 25.0 ? TEXT("") : nullptr;
	}
}
