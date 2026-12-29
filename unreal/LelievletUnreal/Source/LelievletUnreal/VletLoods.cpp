// Wat er ook zonder jou in de botenloods is: de scouts die klussen, en de boot waar je niet in vaart. Dat is eerst de reservevlet; ga je daarmee
// varen, dan is het de boot die je achterliet, in de loods of afgemeerd. Waar alles is rekent de zeilkern uit (spel/vlet_loods.cpp, tweede_boot.cpp).
#include "VletPawn.h"

void AVletPawn::TekenLoods()
{
	const bool bEr = Spel->tweede_te_zien();
	if (bEr && Tweede.IsEmpty()) MaakAnder(Tweede.AddDefaulted_GetRef(), Spel->tweede_boot());
	if (!Tweede.IsEmpty()) TekenAnder(Tweede[0], bEr ? &Spel->tweede_boot() : nullptr);
	TekenLopers(Klussers, Spel->klussers());
	TekenLigplaatsen();
}
