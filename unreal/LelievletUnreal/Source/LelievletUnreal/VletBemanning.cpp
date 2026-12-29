// Iedereen die in een boot zit tekenen: in je eigen boot, die van anderen en de motorboten. Wie er zit en hoe hij beweegt rekent de zeilkern uit
// (spel/bemanning.cpp), hoe een mens getekend wordt staat in VletMens.cpp en zijn kleren in VletEigenVerf.cpp.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Components/MeshComponent.h"
#include "VletHulp.h"
#include "../../../zeilkern/eigen/zeiler.h"

namespace
{
	constexpr double VER = 6000.0;                          // cm: verder weg krijgt hij maar af en toe een nieuwe houding
	constexpr double SCHADUW_TOT = 3500.0, SCHADUW_UIT = 4500.0;      // cm: de schaduw van een mens op een andere boot zie je alleen van dichtbij
}

/// Boot: waar zij aan vastzitten. bIk: de eerste ben jij en je kijkt door zijn ogen, dan is zijn hoofd weg. Weg: deze laat je helemaal weg. Leeg: er zit niemand.
void AVletPawn::TekenBemanning(TArray<FLoper>& Wie, const std::vector<vletspel::Opvarende>* Mensen, USceneComponent* Boot, bool bIk, int32 Weg)
{
	const int32 Aantal = Mensen && !Zonder(TEXT("mensen")) ? static_cast<int32>(Mensen->size()) : 0;
	const double Ver = Boot == Wortel ? 0.0 : FVector::Dist(Camera->GetComponentLocation(), Boot->GetComponentLocation());
	while (Wie.Num() < Aantal) Wie.AddDefaulted();
	for (int32 I = 0; I < Wie.Num(); I++)
	{
		FLoper& W = Wie[I];
		const bool bEr = I < Aantal && I != Weg && (*Mensen)[I].zichtbaar;
		if (W.Mens && W.Mens->GetVisibleFlag() != bEr) W.Mens->SetVisibility(bEr);
		if (!bEr)
		{
			W.bWasEr = false;
			continue;
		}
		const vletspel::Opvarende& O = (*Mensen)[I];
		const bool bNieuw = !W.Mens;
		if (bNieuw) W.Mens = MaakMens(Boot);
		if (bNieuw || W.Kleren != O.kleren)
		{
			W.Kleren = O.kleren;
			KleedZeiler(W.Mens, O.kleren);
			W.bZonderKop = false;
		}
		if (const bool bZonderKop = bIk && I == 0; W.bZonderKop != bZonderKop)
		{
			W.bZonderKop = bZonderKop;
			for (const eigen::MensDeel Deel : { eigen::OGEN, eigen::GEZICHT, eigen::HAARDOS, eigen::MOND }) ToonMensdeel(W.Mens, Deel, !bZonderKop);
		}
		const bool bSchaduw = Ver < (W.Mens->CastShadow ? SCHADUW_UIT : SCHADUW_TOT);
		if (bSchaduw != static_cast<bool>(W.Mens->CastShadow)) W.Mens->SetCastShadow(bSchaduw);
		if (W.bWasEr && !bNieuw && Ver > VER && (GFrameCounter + I) % 16 != 0) continue;
		W.bWasEr = true;
		BeweegMens(W.Mens, *O.lijf);
	}
}
