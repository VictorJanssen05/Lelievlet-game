// Telt hoe lang het spel, het tekenen en de videokaart over elk beeld doen, en wie de rem is. Voor VletFpsProef.cpp, VletProefvaart.cpp en VletSnelheid.cpp.
#pragma once

#include "ChartCreation.h"
#include "CoreMinimal.h"

namespace vletteller
{
struct FStand
{
	double Tijd = 0.0, Spel = 0.0, Teken = 0.0, Rhi = 0.0, Kaart = 0.0;      // s, alles bij elkaar
	int32 Beelden = 0, RemSpel = 0, RemTeken = 0, RemRhi = 0, RemKaart = 0;
	TArray<double> Alle;
};

/// Krijgt van Unreal bij elk beeld hoe lang elke draad en de videokaart bezig waren.
class FTeller : public IPerformanceDataConsumer
{
public:
	FStand Stand;
	bool bTelt = false;
	virtual void StartCharting() override {}
	virtual void StopCharting() override {}
	virtual void ProcessFrame(const FFrameData& B) override
	{
		if (!bTelt) return;
		FStand& S = Stand;
		S.Tijd += B.TrueDeltaSeconds;
		S.Spel += B.GameThreadTimeSeconds;
		S.Teken += B.RenderThreadTimeSeconds;
		S.Rhi += B.RHIThreadTimeSeconds;
		S.Kaart += B.GPUTimeSeconds;
		// de langste bepaalt het tempo; de vlaggen van Unreal zelf (bGameThreadBound en verder) gaan alleen aan bij een doel dat niet gehaald is
		const double Langst = FMath::Max(FMath::Max(B.GameThreadTimeSeconds, B.RenderThreadTimeSeconds), FMath::Max(B.RHIThreadTimeSeconds, B.GPUTimeSeconds));
		S.RemSpel += B.GameThreadTimeSeconds == Langst;
		S.RemTeken += B.RenderThreadTimeSeconds == Langst;
		S.RemRhi += B.RHIThreadTimeSeconds == Langst;
		S.RemKaart += B.GPUTimeSeconds == Langst;
		S.Alle.Add(B.TrueDeltaSeconds);
		S.Beelden++;
	}
};

FString Regel(const FStand& S);      // VletSnelheid.cpp
FString Computer();
}
