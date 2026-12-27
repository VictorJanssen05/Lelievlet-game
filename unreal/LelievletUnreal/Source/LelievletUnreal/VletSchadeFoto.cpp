// Foto's van schade: -schadefoto, en de camera naast een vlet. Het tekenen zelf staat in VletSchade.cpp.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "VletHulp.h"
#include "../../../zeilkern/eigen/eigen_staat.h"
#include "../../../zeilkern/eigen/schade_regels.h"

namespace
{
	/// Alsof er een stalen boot tegen de vlet voer.
	void KlapFoto(vletspel::VletSpel& Spel, double X, double Z, double Energie, double Schuif)
	{
		eigen::Klap K;
		K.stof = eigen::STAAL;
		K.x = X;
		K.z = Z;
		K.nz = Z > 0.0 ? 1.0 : -1.0;
		K.e = Energie;
		K.v = 1.4;
		K.vt = Schuif;
		Spel.doe_klap(K);
	}
}

/// Bij -samenfoto: Anna vaart in een eigen vlet met deuken, vuil en andere kleren, om bij Bram te bekijken.
void AVletPawn::GeefSamenVlet()
{
	GeefVlet(0.7);
	eigen::Profiel P = Spel->profiel();
	P.zeiler.gekozen = true;
	P.zeiler.jas = 4;
	P.zeiler.haar = 3;
	P.vlet.beslag = 11;
	Spel->zet_profiel(eigen::profiel_tekst(P));
	KlapFoto(*Spel, 0.9, 0.9, 90.0, 1.0);
	KlapFoto(*Spel, 0.5, 0.9, 1400.0, 0.4);
}

/// -schadefoto: je eigen vlet, eerst gaaf en vuil, dan steeds erger beschadigd, van dichtbij en van ver.
void AVletPawn::SchadeFotos(float DeltaSeconds)
{
	const double Toen = ProefWacht;
	ProefWacht += DeltaSeconds;
	const auto Nu = [&](double Tijd) { return Toen < Tijd && ProefWacht >= Tijd; };
	WalIn = vletspel::Invoer();
	WalIn.automaat = true;
	WalIn.koers_doel = ProefWacht < 20.0 ? PlekKoers() : 73.0;
	if (Nu(20.0))
	{
		Spel->zet_start(-283.0, -351.0, 73.0);      // op open water: bij de haven staat er een meerpaal voor
		GeefVlet(1.0);
	}
	if (Nu(26.0)) Foto(TEXT("schade_1_vuil"));
	if (Nu(27.0)) { KlapFoto(*Spel, 0.9, 0.9, 25.0, 1.5); KlapFoto(*Spel, 0.1, 0.9, 90.0, 1.0); KlapFoto(*Spel, 1.7, 0.8, 200.0, 0.0); }
	if (Nu(31.0)) Foto(TEXT("schade_2_krassen"));
	if (Nu(32.0)) { KlapFoto(*Spel, 0.5, 0.9, 900.0, 0.0); KlapFoto(*Spel, 2.2, 0.7, 1400.0, 0.4); }
	if (Nu(36.0)) Foto(TEXT("schade_3_deuken"));
	if (Nu(41.0)) Foto(TEXT("schade_4_dichtbij"));
	if (Nu(46.0)) Foto(TEXT("schade_5_van_ver"));
	if (Nu(48.0)) Stoppen();
}

/// De camera bij -schadefoto, aan stuurboord naast de romp; bij -samenfoto even naast de vlet van de ander.
bool AVletPawn::KijkSchade()
{
	const bool bAnder = !SamenFoto.IsEmpty() && ProefTijd > 9.0 && ProefTijd < 17.0 && !Spel->anderen().empty();
	if (!bAnder && (!Schade.bFoto || ProefWacht < 20.0)) return false;
	const Punt Oog = bAnder || ProefWacht < 37.0 ? Punt{ 3.0, 1.1, 4.6 } : ProefWacht < 42.0 ? Punt{ 0.9, 0.7, 2.3 } : Punt{ 9.0, 3.0, 14.0 };
	const FTransform Boot = Omzetten(bAnder ? Spel->anderen()[0].boot : Spel->boot());
	const FVector Van = Boot.TransformPosition(Plek(Oog)), Doel = Boot.TransformPosition(Plek({ 0.7, 0.45, 0.8 }));
	Camera->SetWorldLocationAndRotation(Van, FRotationMatrix::MakeFromXZ(Doel - Van, FVector::UpVector).ToQuat());
	return true;
}
