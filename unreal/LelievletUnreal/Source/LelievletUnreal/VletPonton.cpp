// De oefenpontons van de zeilschool in beeld, en -pontonfoto. Waar ze liggen en wat je er oefent staat in zeilkern (lessen/pontons.cpp, spel/ponton_spel.cpp).
#include "VletPawn.h"

#include "Components/StaticMeshComponent.h"
#include "VletHulp.h"

/// Drie modellen, die alleen verschuiven als de wind gedraaid is. Op de plas liggen er geen.
void AVletPawn::TekenPontons()
{
	const std::vector<vletspel::Houding>& Lijst = Spel->pontons();
	for (int32 Nr = 0; Nr < static_cast<int32>(Lijst.size()); Nr++)
	{
		if (Nr == Pontons.Num())
		{
			UStaticMeshComponent* Deel = MaakModel(UTF8_TO_TCHAR(vletspel::VletSpel::ponton_model(Nr)));
			Deel->SetUsingAbsoluteLocation(true);
			Deel->SetUsingAbsoluteRotation(true);
			Deel->SetUsingAbsoluteScale(true);
			Pontons.Add(Deel);
		}
		const FTransform Nu = Omzetten(Lijst[Nr]);
		if (!Pontons[Nr]->GetComponentTransform().Equals(Nu, 0.001)) Pontons[Nr]->SetWorldTransform(Nu);
	}
}

/// -pontonfoto (samen met -harderhaven): langs elk ponton, het keuzescherm, en een oefening die de computer voordoet.
void AVletPawn::PontonFotos(float DeltaSeconds)
{
	WalIn = vletspel::Invoer();
	const double Toen = ProefWacht;
	ProefWacht += DeltaSeconds;
	const auto Nu = [&](double Tijd) { return Toen < Tijd && ProefWacht >= Tijd; };
	const std::vector<vletspel::Houding>& Lijst = Spel->pontons();
	if (Lijst.empty())
	{
		UE_LOG(LogVlet, Error, TEXT("Hier liggen geen pontons: start -pontonfoto samen met -harderhaven"));
		return Stoppen();
	}
	constexpr double BEGIN = 24.0, PER_PONTON = 10.0;
	const double Klaar = BEGIN + PER_PONTON * Lijst.size();
	static const TCHAR* Namen[] = { TEXT("ponton_1_groot"), TEXT("ponton_2_banden"), TEXT("ponton_3_klein") };
	for (int32 Nr = 0; Nr < static_cast<int32>(Lijst.size()); Nr++)
	{
		const double Van = BEGIN + PER_PONTON * Nr;
		const vletspel::Houding& P = Lijst[Nr];
		// aan de lijkant, met de boeg langs het ponton: x is de lange kant, z wijst van de wind af
		if (Nu(Van)) Spel->zet_start(P.plek.x - P.x.x * 9.0 + P.z.x * 9.0, P.plek.z - P.x.z * 9.0 + P.z.z * 9.0, FMath::RadiansToDegrees(FMath::Atan2(P.x.x, -P.x.z)));
		if (Nr < static_cast<int32>(UE_ARRAY_COUNT(Namen)) && Nu(Van + 3.0)) Foto(Namen[Nr]);
	}
	WalIn.oefenen = Nu(Klaar);
	if (Nu(Klaar + 3.0)) Foto(TEXT("ponton_4_kiezen"));
	if (Nu(Klaar + 4.0)) Spel->begin_oefening(static_cast<int32>(Lijst.size()) - 1, "stilliggen", true);
	if (Nu(Klaar + 14.0)) Foto(TEXT("ponton_5_oefenen"));
	const vletspel::Houding B = Spel->vaartuig();      // van lij, met het ponton achter de boot
	Stand = ECamera::Vrij;
	KijkRichting = FMath::Atan2(-B.x.z, B.x.x) + FMath::DegreesToRadians(-120.0);
	KijkHoogte = 0.28;
	KijkAfstand = 15.0;
	KijkRust = 0.0;
	if (Nu(Klaar + 16.0))
	{
		UE_LOG(LogVlet, Display, TEXT("Foto's van de pontons klaar, %.1f fps"), Fps);
		Stoppen();
	}
}
