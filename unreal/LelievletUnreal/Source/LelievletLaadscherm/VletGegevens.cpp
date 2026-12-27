// Zoekt een bestand in de mappen van het project, of in die van de losse versie.
#include "VletGegevens.h"

#include "Misc/Paths.h"

FString VletGegevensPad(const FString& Naam)
{
	const FString Project = FPaths::ConvertRelativePathToFull(FPaths::ProjectDir());
	for (const FString& Map : { Project / TEXT("Bron"), Project / TEXT("../../data"), Project / TEXT("../../data/leerlijn"), Project / TEXT("../../data/courses"), Project / TEXT("Content/Data") })      // de losse versie heeft alleen Content/Data
	{
		if (FPaths::FileExists(Map / Naam)) return Map / Naam;
	}
	return FString();
}
