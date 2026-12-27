// Hoe de boot en de zeiler van een andere speler eruitzien, en de boot die jij liet staan (zeilkern/spel/loods.h): zijn eigen vlet met naam, nummer, beslag, schade en vuil, zijn kleren en zijn
// stootwillen. Wat hij meestuurt staat in zeilkern/net/pas.h; het verven zelf in VletEigenVerf.cpp, de schade in VletSchade.cpp.
#include "VletPawn.h"

#include "Components/StaticMeshComponent.h"
#include "ProceduralMeshComponent.h"
#include "../../../zeilkern/spel/uiterlijk.h"

/// Elk beeld, voor elke andere boot. bOpnieuw: hij is net als clubboot geverfd.
void AVletPawn::TekenUiterlijk(FAndereVlet& A, const vletspel::AndereBoot& Boot, bool bOpnieuw)
{
	if (A.Van != Boot.uiterlijk)
	{
		// nu van iemand anders: de versienummers van de vorige zeggen niets meer
		KlaarSchade(A.Schade);
		A.Schade.Krassen.Vorm = A.Schade.Krassen.Plaat = A.Schade.Deuken = -1;
		A.Schade.bDeuken = A.Schade.bToont = false;
		A.Verf.NaamDeuk = A.Versie = -1;
		A.Van = Boot.uiterlijk;
	}
	vletspel::Uiterlijk* U = A.Van.get();      // leeg bij een computerboot
	const bool bEigen = U && U->boot.er && !Boot.schouw && Gebied == 0;
	FSchadeVan Van;
	Van.Wortel = A.Wortel;
	Van.Romp = A.Delen[0];
	if (U && U->heeft_schade() && !Boot.schouw && Gebied == 0)
	{
		Van.Beeld = &U->toon().beeld();
		Van.Kuil = &U->toon().kuil();
		Van.Versie = U->toon().deuk_versie();
		Van.Vuil = static_cast<float>(U->vuil);
		if (bOpnieuw) A.Schade.bToont = false;      // de romp met deuken ook opnieuw verven
	}
	if (bEigen)
	{
		VerfVlet(A.Verf, U->boot, *Van.Kuil, Van.Versie, bOpnieuw, A.Delen, A.Zeilen, A.Naam);
	}
	else if (A.Verf.bOpBoot)
	{
		if (!bOpnieuw) VerfBoot(A.Vloot, A.Delen, A.Zeilen, A.Naam);
		A.Verf.bOpBoot = false;
	}
	if (A.Verf.Naam) A.Verf.Naam->SetVisibility(bEigen);
	WerkSchade(A.Schade, Van);
	A.Delen[0]->SetVisibility(!(A.Schade.bToont && A.Schade.bDeuken));      // dan staat er een romp met deuken
	for (int32 I = 0; I < A.Stoot.Num(); I++) A.Stoot[I]->SetVisibility(U && !Boot.schouw && U->stoot == I + 1);

	const int32 Versie = U ? U->versie : 0;
	if (A.Versie == Versie) return;
	A.Versie = Versie;
	KleedZeiler(A.Man, U ? U->zeiler : eigen::Zeiler());
}
