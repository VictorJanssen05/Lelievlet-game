// De module van het spel aanmelden bij Unreal, en het laadscherm aanzetten.
#include "Modules/ModuleManager.h"
#include "VletLaadscherm.h"

class FLelievletUnreal : public FDefaultGameModuleImpl
{
	virtual void StartupModule() override { vletlaad::Begin(); }
	virtual void ShutdownModule() override { vletlaad::Einde(); }
};

IMPLEMENT_PRIMARY_GAME_MODULE(FLelievletUnreal, LelievletUnreal, "LelievletUnreal");
