// Het laadscherm: tijdens het laden (VletLaadscherm.cpp), en daarna tot alles getekend kan worden (VletLaadwacht.cpp).
#pragma once

#include "CoreMinimal.h"

class SWidget;
class UWorld;

namespace vletlaad
{
/// Een keer, als het programma start (LelievletLaadscherm.cpp): vanaf dan staat er een laadscherm, nu en voor elk level dat geladen wordt.
void Begin();
void Einde();

/// Aan het eind van BeginPlay: de foto blijft over het spel heen staan tot de videokaart het water en de modellen kan tekenen, hooguit zoveel seconden.
LELIEVLETLAADSCHERM_API void WachtOpBeeld(UWorld* Wereld, double Hooguit);

// tussen VletLaadscherm.cpp en VletLaadwacht.cpp
TSharedRef<SWidget> MaakFotoScherm();
bool Wacht();
void Klaar();
void StopWacht();
}
