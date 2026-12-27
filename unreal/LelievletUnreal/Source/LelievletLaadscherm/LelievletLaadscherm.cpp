// De module van het laadscherm aanmelden bij Unreal.
#include "Modules/ModuleManager.h"
#include "VletLaadscherm.h"

class FLelievletLaadscherm : public FDefaultModuleImpl
{
	virtual void StartupModule() override { vletlaad::Begin(); }
	virtual void ShutdownModule() override { vletlaad::Einde(); }
};

IMPLEMENT_MODULE(FLelievletLaadscherm, LelievletLaadscherm);
