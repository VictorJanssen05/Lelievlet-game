// Omrekenen van het spel naar Unreal, gedeeld door de Vlet*.cpp.
#pragma once

#include "CoreMinimal.h"
#include "vlet_spel.h"

class UProceduralMeshComponent;
class USceneComponent;
class UWorld;
struct FProcMeshTangent;

DECLARE_LOG_CATEGORY_EXTERN(LogVlet, Log, All);

using vletspel::Punt;

namespace vletunreal
{
constexpr float KIJKHOEK = 75.0f;      // graden, van links naar rechts; bij het varen en lopen kiest de speler hem (vletspel::beeldhoek)

// Het spel rekent in meters met y omhoog en z naar stuurboord, Unreal in centimeters met z omhoog en y naar rechts.
inline FVector Richting(const Punt& P) { return FVector(P.x, P.z, P.y); }
inline FVector Plek(const Punt& P) { return Richting(P) * 100.0; }

inline FTransform Omzetten(const vletspel::Houding& H)
{
	// de schaal apart: het spel zet alleen lijnen en de rijglijn op maat
	const FVector X = Richting(H.x), Y = Richting(H.z), Z = Richting(H.y);
	const FMatrix M(X.GetSafeNormal(), Y.GetSafeNormal(), Z.GetSafeNormal(), FVector::ZeroVector);
	// afgerond: is de schaal door de laatste cijfers steeds net geen 1, dan schuift Unreal alles wat eraan vastzit elk beeld twee keer
	const auto Rond = [](double S) { return FMath::RoundToDouble(S * 1e5) * 1e-5; };
	return FTransform(FQuat(M), Plek(H.plek), FVector(Rond(X.Size()), Rond(Y.Size()), Rond(Z.Size())));
}

// VletMeten.cpp
bool Zonder(const TCHAR* Onderdeel);
void ZonderNu(const FString& Onderdelen);
void ZetAlsTeZien(USceneComponent* Deel, const FTransform& Nu, const FVector& Oog);
FString SchaduwLijst(const UWorld* Wereld);
FString SchuifLijst(const UWorld* Wereld);

// VletBeeldstand.cpp en VletSnelheid.cpp
int32 PassendBeeld();
void VolgSnelheid(const FString& Beeld, bool bVaart, float DeltaSeconds);

// VletModellen.cpp
TArray<FProcMeshTangent> Draadrichting(const TArray<FVector>& Punten, const TArray<FVector>& Normalen, const std::vector<float>& U, const std::vector<int32_t>& D);

// VletDoek.cpp
void ZetDoek(UProceduralMeshComponent* Doek, const TArray<FVector>& Punten, const TArray<FVector>& Normalen, const TArray<FColor>& Kleuren, const TArray<FProcMeshTangent>& Draden, bool bStil = false, const TArray<FVector2D>& Uv = TArray<FVector2D>());
bool DoekBeweegt(UProceduralMeshComponent* Doek);
void SchaduwDichtbij(UProceduralMeshComponent* Doek, double Afstand, double Tot);
}

using namespace vletunreal;
