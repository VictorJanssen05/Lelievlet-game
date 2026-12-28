// Een PlayStation- of Switch-controller in Unreal: de drukken uit de zeilkern (spel/pad_ander.h) komen binnen alsof het een Xbox-controller is.
#pragma once

#include "CoreMinimal.h"

namespace vletpad
{
void Begin();      // één keer, als Unreal klaar is met opstarten
void Einde();
/// Naam van de controller die nu leest, leeg als er geen is of als hij al als Xbox-controller binnenkomt.
const char* Naam();
/// Eén keer waar nadat hij uitgevallen is.
bool ValtWeg();
}
