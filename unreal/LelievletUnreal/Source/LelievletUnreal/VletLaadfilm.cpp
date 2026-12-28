// -laadfilm -UseFixedTimeStep -FPS=30: neemt de dronevlucht voor het laadscherm op, beeld voor beeld, zodat hij ook op een trage pc vloeiend wordt.
// Wie er meevaart en waar de drone hangt staat in zeilkern/spel/vlet_film.cpp. Omzetten naar video: gereedschap/laadfilm.sh.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Misc/App.h"
#include "Misc/Paths.h"
#include "UnrealClient.h"
#include "VletHulp.h"
#if WITH_EDITOR
#include "ShaderCompiler.h"
#endif

namespace
{
	constexpr double PER_SECONDE = 30.0;      // beelden
	constexpr double LADEN = 25.0;            // s, tot de bomen en texturen scherp zijn
	constexpr float BEELDHOEK = 65.8f;       // graden van links naar rechts: 40 van onder naar boven, net als in Godot
}

/// Schrijft Beelden/laadfilm/f0000.png en verder, en stopt dan.
void AVletPawn::LaadFilm(float DeltaSeconds)
{
	WalIn = vletspel::Invoer();
	WalIn.automaat = true;
	WalIn.koers_doel = 315.0;
	if (Gebied > 0)
	{
		UE_LOG(LogVlet, Error, TEXT("De laadfilm is van de plas: start zonder -harderhaven"));
		return Stoppen();
	}
	ProefWacht += DeltaSeconds;
#if WITH_EDITOR
	if (GShaderCompilingManager && GShaderCompilingManager->IsCompiling() && ProefWacht < 900.0) return;
#endif
	if (ProefWacht < LADEN) return;
	if (ProefStap == 0)
	{
		// vanaf hier duurt elk beeld in het spel even lang, hoe lang de pc er ook over doet
		if (!FApp::UseFixedTimeStep()) UE_LOG(LogVlet, Error, TEXT("Start de laadfilm met -UseFixedTimeStep -FPS=30, anders gaat hij te snel"));
		FApp::SetUseFixedTimeStep(true);
		FApp::SetFixedDeltaTime(1.0 / PER_SECONDE);
		Spel->begin_film();
		Camera->SetFieldOfView(BEELDHOEK);
		ProefStap = 1;
		return;
	}
	if (Spel->film_klaar())
	{
		UE_LOG(LogVlet, Display, TEXT("Laadfilm klaar: %d beelden"), ProefStap - 1);
		return Stoppen();
	}
	if (Spel->film_tijd() < 0.0) return;      // ze varen nog in
	const FString Pad = FPaths::ConvertRelativePathToFull(FPaths::ProjectDir()) / TEXT("Beelden/laadfilm") / FString::Printf(TEXT("f%04d.png"), ProefStap - 1);
	FScreenshotRequest::RequestScreenshot(Pad, false, false);      // zonder meters in beeld
	ProefStap++;
}

/// De drone. Geeft false als er geen film loopt.
bool AVletPawn::FilmCamera()
{
	const vletspel::Houding Oog = Spel->film_oog();
	if (!Oog.zichtbaar) return false;
	Camera->SetWorldLocationAndRotation(Plek(Oog.plek), FRotationMatrix::MakeFromXZ(Richting(Oog.x), Richting(Oog.y)).ToQuat());
	return true;
}
