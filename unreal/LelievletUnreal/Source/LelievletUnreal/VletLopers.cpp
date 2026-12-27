// Andere mensen te voet tekenen: spelers bij samen zeilen, scouts die helpen bij de helling en scouts die klussen in de loods.
#include "VletPawn.h"

#include "Async/ParallelFor.h"
#include "Camera/CameraComponent.h"
#include "Engine/World.h"
#include "VletHuid.h"

namespace
{
	constexpr double VER = 15000.0;                    // cm: verder weg zie je iemand niet meer bewegen

	/// Om de hoeveel s iemand een nieuwe huid krijgt. Dat is veel werk: 18.000 punten per mens, en bij de helling zijn het er twaalf.
	double Tempo(const FVector& Oog, const FVector& Kijk, const FVector& Waar)
	{
		const FVector Heen = Waar + FVector(0.0, 0.0, 90.0) - Oog;
		const double Ver = Heen.Size();
		if (Ver > 250.0 && FVector::DotProduct(Heen, Kijk) < Ver * 0.4) return 1.0 / 6.0;      // buiten beeld, alleen zijn schaduw kan te zien zijn
		return Ver < 450.0 ? 0.0 : Ver < 900.0 ? 1.0 / 45.0 : Ver < 2000.0 ? 1.0 / 30.0 : 1.0 / 15.0;
	}
}

/// De andere spelers die lopen of zwemmen, en scouts die helpen bij de helling.
void AVletPawn::TekenAndereLopers()
{
	TekenLopers(AndereLopers, Spel->andere_lopers());
}

/// Zet deze mensen neer, met hun kleren en wat ze in hun hand hebben. Wie blijft bestaan en gaat uit als er minder zijn.
void AVletPawn::TekenLopers(TArray<FLoper>& Wie, const std::vector<vletspel::AndereLoper>& Lopers)
{
	while (Wie.Num() < static_cast<int32>(Lopers.size()))
	{
		UProceduralMeshComponent* Mens = NewObject<UProceduralMeshComponent>(this);
		Mens->SetMobility(EComponentMobility::Movable);
		Mens->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		Mens->SetupAttachment(Wortel);
		Mens->SetUsingAbsoluteLocation(true);
		Mens->SetUsingAbsoluteRotation(true);
		Mens->RegisterComponent();
		if (KleedHuid(Mens, Spel->lijf(), TEXT("te_voet"))) TekenHuid(Mens, Spel->lijf(), true);
		Wie.AddDefaulted_GetRef().Mens = Mens;
	}
	// eerst wie er aan de beurt is, zodat de huiden tegelijk op verschillende draden gemaakt worden
	const FVector Oog = Camera->GetComponentLocation(), Kijk = Camera->GetForwardVector();
	const double Dt = GetWorld()->GetDeltaSeconds();
	TArray<int32> Beurt;
	for (int32 I = 0; I < Wie.Num(); I++)
	{
		FLoper& W = Wie[I];
		const bool bEr = I < static_cast<int32>(Lopers.size());
		W.Sinds += Dt;
		if (bEr && W.Mens->GetNumSections() > 0 && !vletunreal::Zonder(TEXT("mensen")))
		{
			const FVector Waar = Plek(Lopers[I].plek);
			const double Wacht = Tempo(Oog, Kijk, Waar);
			if (!W.bWasEr || (W.Sinds >= Wacht && FVector::Dist(Oog, Waar) < VER))
			{
				Beurt.Add(I);
				W.Sinds = W.bWasEr ? FMath::Min(W.Sinds - Wacht, Wacht) : Wacht * (I % 4) * 0.25;      // niet allemaal in hetzelfde beeld
			}
		}
		W.bWasEr = bEr;
	}
	ParallelFor(Beurt.Num(), [&](int32 Nr) { Lopers[Beurt[Nr]].lijf->punten(); });
	for (const int32 I : Beurt) TekenHuid(Wie[I].Mens, *Lopers[I].lijf, false);
	for (int32 I = 0; I < Wie.Num(); I++)
	{
		FLoper& W = Wie[I];
		const bool bEr = I < static_cast<int32>(Lopers.size());
		W.Mens->SetVisibility(bEr);
		if (W.Vast) W.Vast->SetVisibility(bEr && !Lopers[I].vast.empty());
		if (!bEr) continue;
		const vletspel::AndereLoper& L = Lopers[I];
		const eigen::Zeiler &Wil = L.kleren, &Nu = W.Kleren;
		if (Wil.gekozen != Nu.gekozen || Wil.huid != Nu.huid || Wil.haar != Nu.haar || Wil.jas != Nu.jas || Wil.broek != Nu.broek)
		{
			W.Kleren = Wil;
			KleedZeiler(W.Mens, Wil);
		}
		const FVector Waar = Plek(L.plek);
		W.Mens->SetWorldLocationAndRotation(Waar, FRotator(0.0, FMath::RadiansToDegrees(L.koers) - 90.0, 0.0));      // zoals in TekenLoper
		if (L.vast.empty()) continue;
		if (!W.Vast) W.Vast = MaakLos(TEXT(""), false);
		const FString Ding = UTF8_TO_TCHAR(L.vast.c_str());
		if (Ding != W.Ding) W.Vast->SetStaticMesh(LaadModel(*Ding));
		W.Ding = Ding;
		W.Vast->SetWorldTransform(Omzetten(L.hand));
	}
}
