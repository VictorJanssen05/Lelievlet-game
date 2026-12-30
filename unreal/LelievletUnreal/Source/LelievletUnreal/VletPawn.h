// De vlet die je bestuurt. Elk onderwerp heeft een eigen .cpp: VletPawn (opstarten), VletInvoer (toetsen), VletPad (controller), VletModellen, VletBemanning, VletLoper (aan wal), VletWater, VletCamera, VletDag, VletGeluid, VletKlanken (riet, vogels, zeilen en haven), VletKeuzes (menu), VletGebied (welke kaart), VletLessen (zeillessen en parkoersen), VletAnderen (computerboten en andere spelers), VletSamen (samen zeilen), VletBouw (zelf een parkoers maken), VletInstellen (toetsen en voorkeuren), VletUitleg (krachtpijlen en wolletjes), VletEigen (Mijn Vlet en Jouw zeiler), VletHelling (botenhelling en botenloods), VletSchade (krassen, deuken en vuil), VletKlus (klussen in de loods), VletEffect (spetters en schroefwater), VletNatuur (foto's van de oever), VletPonton (oefenpontons), VletProefvaart.
#pragma once

#include "CoreMinimal.h"
#include "GenericPlatform/GenericPlatformInputDeviceMapper.h"
#include "GameFramework/Pawn.h"
#include "VletBouw.h"
#include "VletDelen.h"
#include "VletEigen.h"
#include "VletSchade.h"
#include "bedien_paneel.h"
#include "geluid.h"
#include "pad.h"
#include "voorkeuren.h"

#include "VletPawn.generated.h"

namespace boten { struct Vloot; }
struct FKey;
class SVletMenu;
class SVletMeters;

UCLASS()
class AVletPawn : public APawn
{
	GENERATED_BODY()

public:
	AVletPawn();
	virtual void BeginPlay() override;
	virtual void Tick(float DeltaSeconds) override;
	virtual void EndPlay(const EEndPlayReason::Type Reden) override;

	const vletspel::Meters* Meters() const { return bGeladen ? &Spel->meters() : nullptr; }
	const FString& Fout() const { return FoutTekst; }
	const FString& Bericht() const { return BerichtTekst; }
	bool ToonHulp() const { return bHulp; }
	bool MetController() const { return bController; }
	double BeeldenPerSeconde() const { return vletspel::wil_aan(vletspel::FPS_TELLER) || MetFotos() ? Fps : 0.0; }      // 0 = niet tonen

	// voor het startmenu (VletMenu)
	bool PlekElders() const;                // de gekozen plek is op de andere kaart
	const TArray<FVletKeuze>& Keuzes() const { return KeuzeLijst; }
	static FString GegevensPad(const FString& Naam);      // leeg als het bestand er niet is
	int32 KeuzeStand(int32 Nr) const;
	void Kies(int32 Nr, int32 Stap);
	bool MenuOpen() const { return bMenu; }
	bool Onderweg() const { return bOnderweg; }           // al uitgevaren: het menu is dan een pauze
	void SluitMenu();
	void Stoppen();
	UTexture2D* MenuPlaatje(const FString& Naam);

	// de zeillessen (VletLessen.cpp)
	void OpenLessen(); void OpenParkoersen(); FString MenuStand(bool bParkoersen) const;
	bool LesOpen() const { return bGeladen && Spel->lessen_open(); }
	bool LesSchermOpen() const { return bGeladen && Spel->scherm_open(); }
	const std::vector<vletspel::MeterDing>& LesBeeld() const { return LesLijst; }
	const std::vector<vletspel::MeterDing>& PadBeeld() const { return PadLijst; }      // VletPad.cpp
	std::vector<vletspel::MeterDing> NamenBeeld(const std::vector<vletspel::SchermVak>& Bezet) const;      // VletAnderen.cpp
	std::vector<vletspel::MeterDing> UitlegBeeld() const;     // VletUitleg.cpp
	const vletspel::BedienPaneel& Bedienpaneel() const { return Paneel; }
	const vletspel::Uitleg& Uitleg() const { return Spel->uitleg(); }
	std::vector<vletspel::MeterDing> Kaartje(double Breed) const { return Spel->kaartje(Breed); } bool IemandPraat() const { return bGeladen && !Spel->wolken().empty(); }

	// samen zeilen (VletSamen.cpp)
	void OpenSamen();
	bool Typt() const { return bGeladen && Spel->typt(); }      // de toetsen zijn voor je naam of een adres
	void TypLetter(TCHAR Letter);
	void OpenInstellingen();                                     // VletInstellen.cpp
	void OpenMijnVlet(); void OpenZeiler();                      // VletEigen.cpp
	bool TypToets(const FKey& Toets, bool bHerhaling);                            // nee: deze toets doet niets

private:
	enum class ECamera : uint8 { Volgen, Vrij, AanBoord, Boven, Aantal };

	UStaticMesh* LaadModel(const FString& Naam);
	UStaticMeshComponent* MaakModel(const TCHAR* Naam, bool bSchaduw = true);
	void TekenLijnen(TArray<TObjectPtr<UStaticMeshComponent>>& Stukken, const std::vector<vletspel::Houding>& Touw, USceneComponent* Aan);
	UTexture2D* MaakPlaatje(int32 Breedte, int32 Hoogte, EPixelFormat Soort = PF_A32B32G32R32F);
	static void VulPlaatje(UTexture2D* Plaatje, const std::vector<float>& Getallen);
	vletspel::Invoer LeesInvoer(float DeltaSeconds);
	void MaakZeilen();
	UProceduralMeshComponent* MaakDoek(int32 Nr, int32 Kant, USceneComponent* Ouder);
	void VulDoek(UProceduralMeshComponent* Doek, const vletspel::Zeil& Z, int32 Nr, int32 Kant, bool bSchouw, bool bEersteKeer, bool bStil = false);
	void MaakAnder(FAndereVlet& Nieuw, const vletspel::AndereBoot& Boot); void TekenAnder(FAndereVlet& A, const vletspel::AndereBoot* Boot);
	void TekenAnderen();
	void MaakSoort(FAndereVlet& A, const vletspel::AndereBoot& Boot); void TekenUiterlijk(FAndereVlet& A, const vletspel::AndereBoot& Boot, bool bOpnieuw);      // VletUiterlijk.cpp
	void ZetFok(const TArray<TObjectPtr<UProceduralMeshComponent>>& Doeken, bool bSchouw);
	void LeesSamen();
	void HaalServers();
	void NeemServers(const FString& Regel);
	void WerkSamenBij();
	void SamenFotos(float DeltaSeconds, vletspel::Invoer& In);
	void LeesMens(); UMeshComponent* MaakMens(USceneComponent* Boot = nullptr); void ToonMensdeel(UMeshComponent* M, int32 Deel, bool bZien); void BeweegMens(UMeshComponent* M, const vletspel::Lijf& Lijf); void TekenAndereLopers(); void TekenLopers(TArray<FLoper>& Wie, const std::vector<vletspel::AndereLoper>& Lopers);
	bool Pauze() const;
	FBootVerf& Verf(int32 Nr);
	void VerfBoot(int32 Nr, const TArray<TObjectPtr<UStaticMeshComponent>>& BootDelen, const TArray<TObjectPtr<UProceduralMeshComponent>>& Doeken, UStaticMeshComponent* Naam);
	void ZetBoot(int32 Nr); void KiesBoot(int32 Nr); int32 MotorNu() const;
	void VolgBoot();
	void VerfBootje(const FBootVerf& V, const TArray<TObjectPtr<UStaticMeshComponent>>& BootDelen, bool bZwaard);
	TArray<FString> BootNamen() const;
	const boten::Vloot& Vloot() const;      // de boten van dit gebied
	void LeesGebied();
	static TArray<FString> PlekNamen();
	void Reis(int32 Nr, const TCHAR* Doel);
	void KiesPlek(int32 Nr);
	void WerkReisBij(float DeltaSeconds);
	void KomAan();
	double PlekKoers() const;
	void MaakKeuzes();
	const TCHAR* KeuzeSleutel(int32 Nr) const;
	void TekenBemanning(TArray<FLoper>& Wie, const std::vector<vletspel::Opvarende>* Mensen, USceneComponent* Boot, bool bIk, int32 Weg = -1);      // VletBemanning.cpp
	void LeesEigen(); void BewaarEigen(float DeltaSeconds, bool bNu = false); bool KijkEigen(float DeltaSeconds); void EigenFotos(float DeltaSeconds);      // VletEigen.cpp
	void VerfEigen(bool bOpnieuw); void VerfVlet(FVletVerf& V, const vletspel::EigenBeeld& Wil, const std::vector<eigen::Kuil>& Kuil, int32 Deuk, bool bOpnieuw, const TArray<TObjectPtr<UStaticMeshComponent>>& BootDelen, const TArray<TObjectPtr<UProceduralMeshComponent>>& Doeken, UStaticMeshComponent* Bord); void KleedZeiler(UMeshComponent* Wie, const eigen::Zeiler& Keuze);      // VletEigenVerf.cpp
	void MaakSchade(); void TekenSchade(); void WerkSchade(FVletSchade& S, const FSchadeVan& Van); void BuigRomp(FVletSchade& S, const FSchadeVan& Van); void VerfRomp(const FVletSchade& S, const UStaticMeshComponent* Romp); void KlaarSchade(); void KlaarSchade(FVletSchade& S); void SchadeFotos(float DeltaSeconds); bool KijkSchade(); void GeefVlet(double Vuil); void GeefSamenVlet();      // VletSchade.cpp en VletSchadeFoto.cpp
	UProceduralMeshComponent* MaakVel(USceneComponent* Ouder, bool bSchaduw); void TekenLaag(FSchadeLaag& Laag, const eigen::SchadeBeeld& B, USceneComponent* Ouder, bool bZien);
	UStaticMeshComponent* MaakLos(const TCHAR* Naam, bool bSchaduw); void MaakKlus(); void TekenKlus(); void TekenLoods(); void TekenLigplaatsen(); void SteigerFotos(float DeltaSeconds); void TekenBami(); void BamiFotos(float DeltaSeconds); void TekenStof(); void SpeelKlus(float DeltaSeconds); void LeesKlus(vletspel::Invoer& In) const; bool KijkKlus(); void KlusFotos(float DeltaSeconds);      // VletKlus.cpp, VletLoods.cpp en VletSteiger.cpp
	void MaakLoper(); void TekenLoper();
	void LeesLopen(vletspel::Invoer& In) const;
	void LeesZeilen(vletspel::Invoer& In) const;
	void MaakMotorboten();
	void TekenMotorboten(); void TekenSloepen(); void SloepFotos(float DeltaSeconds); bool SloepCamera();      // de laatste drie: VletSloepen.cpp
	double VaartuigAfstand() const;
	void LeesMotorboot(vletspel::Invoer& In);
	bool KijktOmhoog() const; void KlemKijken();
	void LeesKijken(float DeltaSeconds); void LeesPaneel();
	double Houdt(vletspel::Actie A) const;
	bool Drukt(vletspel::Actie A) const;
	bool MetFotos() const;
	void LeesInstellingen(); void BewaarInstellingen();
	void VolgendeCamera();
	void DrukMenu();
	void BeginPad();
	void PadAanUit(EInputDeviceConnectionState Nu, FPlatformUserId Speler, FInputDeviceId Apparaat);
	void PadValtWeg();
	vletspel::PadStand LeesPadStand() const; vletspel::WielMuis LeesWielMuis() const;
	void LeesPad(float DeltaSeconds, vletspel::Invoer& In);
	void MaakPadBeeld(bool bVaart);
	void PadFotos(float DeltaSeconds);
	void WalFotos(float DeltaSeconds);
	void MotorFotos(float DeltaSeconds);
	void TekenTrossen(FMotorboot& Boot, const vletspel::MotorBeeld& M); void TekenStukjes(TObjectPtr<UInstancedStaticMeshComponent>& Deel, TArray<FTransform>& Was, const std::vector<vletspel::Houding>& Stukjes, const TCHAR* Model, USceneComponent* Aan);
	void TekenLamp(FMotorboot& Boot, const vletspel::MotorBeeld& M, bool bAan); void TekenDoeken(FMotorboot& Boot, const vletspel::MotorBeeld& M);      // VletZeeschouw.cpp
	void AvontuurFotos(float DeltaSeconds);
	void MaakWater(); void ZetWaterStof();
	void LegOever();
	void MaakSluis(); void MaakHelling(); void TekenHelling(); void HellingFotos(float DeltaSeconds);      // VletHelling.cpp
	void TekenWol(); void KleurZeilen(); void TekenSchoten(); void TekenRif(FRifDoek& F, const vletspel::RifRol* Rol, UStaticMeshComponent* Giek, UStaticMeshComponent* Lijn, const UProceduralMeshComponent* Zeil); void TekenFokpak(FFokpak& F, const vletspel::Houding& H, bool bSchouw, USceneComponent* Boot, const UProceduralMeshComponent* Zeil);
	void UitlegFotos(float DeltaSeconds);
	void NatteStof(UStaticMeshComponent* Deel, int32 Nr); void TekenSluis(); void TekenSluisLicht(); void TekenSluisRamen();
	void TekenPontons(); void MaakToplicht(UStaticMeshComponent* Ponton, const vletspel::Punt& Plaats); void TekenToplichten();
	void PontonFotos(float DeltaSeconds);
	void TekenSpatten(const FVector& Oog);
	void LaadFilm(float DeltaSeconds);
	bool FilmCamera();
	void BootFotos(float DeltaSeconds); void SchaduwProef(double Tijd, double Toen); double ZonKant(double Graden) const;
	bool VlagCamera(); bool ZwaanCamera(); void ZwaanFotos(float DeltaSeconds);
	void RouteFotos(float DeltaSeconds); void AvontuurSluisFotos(float DeltaSeconds); void FpsProef(float DeltaSeconds); void FpsWeg(const FString& Wat, bool bWeg);
	void Teken(); void TekenZeil(int32 Nr, bool bEersteKeer); void TekenWater(); void TekenHekgolf(FVletEffecten& E);
	void MaakEffecten(); void TekenEffecten(); void TekenSchroef(double X, double Z);
	void EffectFotos(float DeltaSeconds);
	void NatuurFotos(float DeltaSeconds);
	void BeginDag(); void ZetDag(int32 Nr); void VolgendDagdeel(); void MaakWolken(); void TekenWolken(float DeltaSeconds); void MaakPlantenwind(); void TekenPlantenwind(float DeltaSeconds); void MaakLantaarns(); void KiesLantaarns(); void TekenLantaarns(float DeltaSeconds);
	void MaakGeluid(); void SpeelGeluid(float DeltaSeconds); void MaakKlanken(); void Ruimte(float Galm, bool bDof); void SpeelKlanken(float DeltaSeconds); void SpeelRadio(float DeltaSeconds); void Demp(bool bDof);      // VletKlanken.cpp en VletRadio.cpp
	void ZetCamera(float DeltaSeconds);
	void Proefvaart(float DeltaSeconds, vletspel::Invoer& In);
	void Foto(const TCHAR* Naam);
	void MenuFotos(float DeltaSeconds);
	void LesFotos(float DeltaSeconds);
	void WerkLessenBij(float DeltaSeconds);
	vletspel::SchermInvoer LeesScherm();
	void MaakSpullen(); void TekenSpullen();
	void HaalMenuWeg();
	void ZetMuis(bool bAan);
	void LetOpController();
	void OpenMenu();
	void MaakMeters();
	void LeesKeuzes(); void BewaarKeuzes() const;
	void ZetKeuze(int32 Nr, int32 Waarde);
	void ZetBeeld(int32 Nr);
	void BeginPlek(); bool AchterMenu() const; int32 BeginNr() const; void KijkSteiger();
	vletspel::Invoer MenuVaart(float DeltaSeconds);

	UPROPERTY() TObjectPtr<USceneComponent> Wortel;
	UPROPERTY() TObjectPtr<UCameraComponent> Camera;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Delen;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Lijnen;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Leuvers; UPROPERTY() FRifDoek Rif; UPROPERTY() FFokpak Fokpak;      // haakjes van de fok aan de voorstag; bij een rif de lijn om de mast en het doek om de giek (VletRif.cpp)
	UPROPERTY() TObjectPtr<UStaticMeshComponent> NaamDeel;               // de letters op de boeg
	UPROPERTY() TArray<FBootVerf> Verven;                                // per boot van de club
	UPROPERTY() TArray<TObjectPtr<UProceduralMeshComponent>> Zeilen;      // per zeil de bakboord- en de stuurboordkant
	UPROPERTY() TObjectPtr<UProceduralMeshComponent> Wol;                // de wolletjes in de zeilen: rood en groen
	UPROPERTY() TObjectPtr<UProceduralMeshComponent> Schoten;            // grootschoot en fokkenschoot (VletSchoot.cpp)
	UPROPERTY() TArray<FLoper> Bemanning;                                // in je eigen boot
	UPROPERTY() TObjectPtr<UMeshComponent> Schipper; UPROPERTY() FVletMens Mens;           // de speler aan wal, en het model van iedereen
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Water;
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> WaterMateriaal;
	UPROPERTY() TObjectPtr<UTexture2D> GolfPlaatje;
	UPROPERTY() TObjectPtr<UTexture2D> TabelPlaatje;
	UPROPERTY() TObjectPtr<UTexture2D> HekPlaatje;
	UPROPERTY() TObjectPtr<UTexture2D> VeldPlaatje;
	UPROPERTY() TObjectPtr<UTexture2D> OeverPlaatje;
	UPROPERTY() FVletEffecten Effecten;
	UPROPERTY() FVletHelling Helling;
	UPROPERTY() FVletEigen Eigen;                                        // je eigen vlet en je zeiler
	UPROPERTY() FVletSchade Schade;
	UPROPERTY() FVletKlus Klus;                                          // in de botenloods
	UPROPERTY() FVletSluis Sluis;
	UPROPERTY() FVletPontons Pontons;                                    // de oefenpontons van Harderhaven
	UPROPERTY() TObjectPtr<UAudioComponent> WindGeluid;
	UPROPERTY() TObjectPtr<UAudioComponent> WaterGeluid;
	UPROPERTY() TObjectPtr<UAudioComponent> MotorLaag;
	UPROPERTY() TObjectPtr<UAudioComponent> MotorHoog;
	UPROPERTY() TObjectPtr<UAudioComponent> Diesel;
	UPROPERTY() TObjectPtr<UAudioComponent> Hoorn;
	UPROPERTY() TArray<TObjectPtr<UAudioComponent>> SchipGeluid;      // de Avontuur: stationair, op toeren, hoorn
	UPROPERTY() FVletKlappen Klappen; UPROPERTY() FVletKlanken Klanken;
	UPROPERTY() TMap<FString, TObjectPtr<UTexture2D>> MenuPlaatjes;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Spullen;      // boeien en steigers van de les, één component per model en plek
	UPROPERTY() TObjectPtr<UStaticMeshComponent> DoelPijl; UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> KeusPijlen;      // klein, boven de andere palen die je kunt kiezen
	UPROPERTY() TArray<FMotorboot> Motorboten; UPROPERTY() TArray<FMotorboot> Sloepen;                        // zelfde volgorde als Spel->motorboten()
	UPROPERTY() TArray<FAndereVlet> Anderen;                          // blijven bestaan en gaan uit als je alleen vaart
	UPROPERTY() TArray<FAndereVlet> Tweede; UPROPERTY() TArray<FAndereVlet> AanSteiger;      // de boot die je liet staan, hooguit een (VletLoods.cpp); de boten aan de steiger (VletSteiger.cpp)
	UPROPERTY() TArray<FLoper> AndereLopers;                          // andere spelers te voet, idem
	UPROPERTY() TArray<FLoper> Klussers;                              // de scouts in de loods

	TUniquePtr<vletspel::VletSpel> Spel;
	bool bGeladen = false, bHulp = true;
	UPROPERTY() FVletLantaarns Lantaarns;
	bool bGeluid = true;               // F7: even stil
	vletspel::ToetsHulp Hulp;
	vletspel::BedienPaneel Paneel;     // schuiven voor de muis
	std::string InstelBewaard;
	bool bInstellen = false;           // het vorige beeld: in het scherm Instellingen
	std::string NieuweToets;           // net ingedrukt, voor dat scherm
	bool bController = false;          // waarmee het laatst bestuurd is
	vletspel::Pad PadStuur;                 // de controller
	std::vector<vletspel::MeterDing> PadLijst;      // actiewiel of knoppenkaart van dit beeld
	vletspel::Geluid Geluid;
	int32 WaterVersie = -1;
	int32 Dag = 1, DagKeuze = 1;       // Dag: licht als overdag, avondzon, schemering of donker; DagKeuze: het moment uit het menu (VletDag.cpp)
	FString FoutTekst, BerichtTekst;
	double BerichtTijd = 0.0, Fps = 0.0;
	UPROPERTY() FVletWolken Wolken;

	ECamera Stand = ECamera::Volgen;
	double KijkRichting = 0.0, KijkHoogte = 0.22, KijkAfstand = 12.0, KijkRust = 0.0;
	vletspel::Punt KijkDoel;
	bool bKijkKlaar = false;
	bool bTeVoet = false;              // het vorige beeld
	int32 MotorNr = -1;                // idem, welke motorboot
	bool bHoorn = false;

	// startmenu
	TSharedPtr<SVletMenu> Menu;
	TSharedPtr<SVletMeters> MeterVlak;
	bool bMenu = false, bOnderweg = false, bNieuweTocht = false;      // bNieuweTocht: bij samen zeilen begint je andere plek of boot pas als het menu dicht gaat
	bool bMenuFoto = false;            // -menufoto: foto's van het menu maken en weer stoppen
	int32 ToonNr = -1;                 // de boot die er nu staat (VolgBoot)
	int32 BootNr = 3, MotorKeuze = -1, PlekNr = 0, BeeldNr = 1, BeginWind = 1;
	double MenuTijd = 0.0;
	TArray<FVletKeuze> KeuzeLijst;
	int32 Gebied = 0;                  // welke van vletspel::GEBIEDEN
	bool bPlekVast = false;            // de plek kwam mee met de reis of de opdrachtregel
	double WisselTijd = 0.0; FString ReisDoel;           // s tot de andere kaart geladen wordt

	// samen zeilen
	FString Getypt, SamenBewaard;
	int32 Gewist = 0;
	FString SamenFoto;                 // -samenfoto=open of -samenfoto=mee
	bool bTypKlaar = false, bTypTerug = false, bTypte = false;      // bTypte: het vorige beeld
	bool bServersGevraagd = false;
	// zeillessen
	std::vector<vletspel::MeterDing> LesLijst;
	std::string Voortgang;             // zoals bewaard
	int32 SpullenVersie = -1;
	FVletBouw Bouw;                    // zelf een parkoers maken
	bool bLessen = false, bLesMuis = false;      // het vorige beeld: in de lessen
	FVector2D MuisWas = FVector2D::ZeroVector;
	bool bLesFoto = false;             // -lesfoto: laat lessen voordoen en maakt er foto's van
	bool bPadFoto = false;             // -padfoto: het actiewiel en de knoppenkaart
	vletspel::PadStand PadNep;         // wat hij dan indrukt
	bool bUitlegFoto = false;          // -uitlegfoto: krachtpijlen, zeilpunten, druk, stroming, meetgegevens en grafieken
	UPROPERTY() FBamiDelen Bami; bool bZeilKleur = false;           // de druk staat op de zeilen
	bool bWalFoto = false;             // -walfoto: stapt uit, loopt een rondje en maakt foto's
	bool bEffectFoto = false, bBootFoto = false, bFpsProef = false;      // -fpsproef: wat kost elke instelling; -effectfoto: spetters, schroefwater, deinende boten; -bootfoto: zeilen, lak en vlaggen
	bool bNatuurFoto = false, bRouteFoto = false, bZwaanFoto = false, bSloepFoto = false, bSteigerFoto = false;      // -sloepfoto: de sloepen van anderen; -steigerfoto: het begin op de steiger; -zwaanfoto: de zwanen; -natuurfoto: riet, bos en huizen langs de oever; -routefoto: langs de vaarroute
	bool bPontonFoto = false;          // -pontonfoto: de oefenpontons en het kiezen van een oefening
	bool bLaadfilm = false;            // -laadfilm: neemt de dronevlucht voor het laadscherm op
	bool bMotorFoto = false, bAvontuurFoto = false;      // -ribfoto en -avontuurfoto: hetzelfde met de motorboten
	vletspel::Invoer WalIn;            // wat de speler dan doet

	// proefvaart (-proefvaart op de opdrachtregel): vaart zelf een rondje, maakt foto's en meet de snelheid
	bool bProefvaart = false, bHaven = false;      // -haven: beginnen voor Maasgroep 18
	FString Kwaliteit;                 // -kwaliteit=, leeg = zoals Unreal het instelt
	FString ProefMap;                  // eigen map voor de beelden als -tijd= is meegegeven
	double ProefTijd = 0.0, ProefWacht = 0.0;
	int32 ProefStap = 0;
	TArray<float> ProefBeelden;
};
