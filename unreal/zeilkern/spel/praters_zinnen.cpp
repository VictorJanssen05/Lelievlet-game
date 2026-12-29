// Alles wat de praters zeggen (praters.h). Er spelen kinderen mee: brutaal en sarcastisch mag, geen discriminerende of seksuele woorden, en niets over echte personen.
#include "praters.h"

namespace vletspel {

const BalkonZinnen BALKON_Z{
	.klap = {"Raak! Tien punten.", "De steiger lag er gisteren ook al, hoor.", "Remmen zit in je hoofd, zeker?", "Dat heet dus aanleggen op gehoor.", "Zelfs met mijn ogen dicht raak ik niks.", "Mooi, weer een deuk voor de verzameling."},
	.nat = {"Het water is nat, hè?", "Dat is ook een manier om uit te stappen.", "Droog blijven hoort bij de basis, hoor.", "Ik ben nog nooit omgegaan. Echt nooit.", "Zwemles was op woensdag."},
	.te_snel = {"Zo, heb je haast of kun je niet remmen?", "Met die vaart leg je aan in de keuken.", "Rustig, dit is geen racebaan.", "Dit wordt geen aanleggen, dit wordt parkeren.", "Ik kom ook hard binnen, maar dan met stijl.", "Hou je vast, steiger!"},
	.veel_gas = {"Vol gas. Want nadenken is lastig.", "Hoor je dat? Dat is talent dat ontbreekt.", "Er zit ook een stand tussen nul en ramp.", "Meer gas helpt niet als je scheef vaart.", "Ik doe dat stationair, met één vinger.", "De benzine is zeker gratis?"},
	.te_langzaam = {"Leeft hij nog?", "Mijn oma roeit harder. Tegenstroom.", "Zal ik even een duwtje geven?", "Een eend haalde je net in.", "Ik had er al twee rondjes op zitten.", "Is dit varen of ben je aan het parkeren?", "Zet de wekker, dan zien we je morgen."},
	.roeien = {"Zeilen was te moeilijk zeker?", "Eén, twee, en weer uit de maat.", "Vroeger roeide ik dit met één arm.", "Zo krijg je wel spierballen. Ooit."},
	.scheef = {"Hij hoort rechtop, hoor.", "Uithangen! Nee, niet zo. Laat ook maar.", "Straks kun je de vissen tellen.", "Ik hou hem met dit weer gewoon vlak."},
	.bak = {"Je fok staat verkeerd. Maar je weet het vast beter.", "Bakke fok. Bewust? Vast niet.", "Zo kan ik ook achteruit varen."},
	.grond = {"Daar is het ondiep. Dat weet iedereen.", "Mooi geparkeerd, op de bodem.", "Het water is daar op, vriend."},
	.aangelegd = {"Hij ligt. Het heeft even geduurd.", "Acht pogingen? Ik telde er negen.", "Netjes. Voor een beginner.", "Die knoop heb ik ook ooit zo fout gelegd.", "Nou, applaus dan maar.", "Ik had hem met de neus andersom gelegd."},
	.vertrekt = {"Daar gaat hij. Dit wordt niks.", "Weet je zeker dat je dit wilt?", "Tot over vijf minuten, met een sleepje.", "Doei! Niet omslaan, hè!", "Ik geef het tien minuten."},
	.gewoon = {"Ik zou nu dus al overstag zijn.", "Kan ermee door. Net niet.", "Ik zeg niks. Maar ik zie het wel.", "Zo leer je het nooit, joh.", "Wie heeft die leren varen? Een duif?", "Het gaat, maar mooi is anders.", "Hier hadden wij vroeger geen les voor nodig.",
		"Die koers heb je zeker uit een puzzelboekje?", "Als ik daar zat, lag hij allang binnen."},
	.avontuur_binnen = {"Daar komt de Avontuur. Zet de koffie weg.", "Vijfenveertig ton en geen plan.", "Te schuin. Veel te schuin.", "Dat past nooit. Nou ja, met mij aan het roer wel.", "Iets meer links. Nee, jouw andere links!", "Ik leg hem erin met één hand en zonder mopperen.", "Pak de stootwillen maar vast. Allemaal."},
	.avontuur_weg = {"Daar gaat de Avontuur. Zijn de lijnen los?", "Wegvaren kan iedereen. Terugkomen is de kunst.", "Zo langzaam ging zelfs de Titanic niet weg.", "Zwaaien, jongens. Dan zijn we er vanaf.", "Wedden dat ze de koffie vergeten zijn?", "Ik had hem in één keer achteruit weggezet."},
	.anderen = {"Kijk, die kan het ook niet.", "Heeft die zijn boot gewonnen of zo?", "Die vaart alsof het zijn eerste dag is.", "Wij zijn hier echt de enige met verstand.", "Zie je dat? Nee? Hij ook niet.", "Zelfs vanaf hier zie ik wat er fout gaat."},
	.te_voet = {"Lopen. Dat gaat beter dan varen.", "Hé, jij daar! De boot ligt in het water, hoor.", "Kijk, een landrot.", "Heb je niks te doen? Wij ook niet.", "Als je tips wilt: wij geven ze toch wel."},
	.op_balkon = {"Dit balkon is voor kenners.", "Goed, je mag blijven. Maar geen meningen.", "Van hierboven vaart iedereen slecht.", "Kom je leren? Kijk en huiver.", "Niet leunen, dat is onze reling."},
	.bami = {"Zwak gegooid. Ik haal de overkant.", "Zonde van die bamischijf!", "Je moet hem vanuit je pols gooien.", "Een zeemeeuw had het beter gedaan.", "Bukken! O nee, veel te kort."},
	.onder_elkaar = {"Wij zijn eigenlijk best wel goed.", "Als wij zouden varen, was het klaar hier.", "Ik heb ooit gewonnen met een half zeil.", "Ze zouden ons moeten vragen als instructeur.", "Mooi uitzicht. Vooral op onszelf.", "Ik zou zo mee kunnen doen. Maar ja, eerlijk blijven.", "Geen wind? Ik zeil gewoon door."},
	.antwoord = {"Precies. Ik had het zelf gedaan.", "Amateurs.", "En dan achteruit, hè. Met één hand.", "Dat zeg ik al jaren.", "Zelfs ik kan niet zó slecht varen.", "Zal ik het even voordoen? Nee, geen zin.", "Opgeschreven. Onvoldoende.", "Wij zijn gewoon te goed voor dit water.", "Ik keek al niet eens meer."}};

const std::vector<Verhaal> VERHALEN{
	{{{0, "Ik had laatst een snoek van twee meter."}, {1, "Twee meter? Vorige week was het er één."}, {0, "Hij is gegroeid. In het verhaal."}, {2, "Mijn snoek sleepte me naar Delft."}, {3, "Die van mij vroeg de weg."}}},
	{{{1, "Ik ben ooit rechtdoor tegen de wind in gezeild."}, {2, "Dat kan helemaal niet."}, {1, "Klopt. Daarom keek iedereen zo."}, {0, "Ik doe dat elke zondag."}}},
	{{{2, "Ik til een lelievlet met één hand."}, {3, "Laat zien dan."}, {2, "Kan niet. Ik heb last van mijn andere hand."}, {0, "Logisch."}, {1, "Heel logisch."}}},
	{{{3, "Ik heb de Maas overgezwommen. Drie keer."}, {0, "Dan sta je nu aan de verkeerde kant."}, {3, "Daar kwam ik toen ook achter."}, {2, "En je schoenen?"}, {3, "Staan er nog."}}},
	{{{0, "Het waaide zo hard, mijn schaduw was weg."}, {1, "Die heb ik gevonden. In Capelle."}, {0, "Is hij boos?"}, {1, "Hij wil niet terug."}}},
	{{{2, "Weet je waarom boten drijven?"}, {1, "Omdat ze anders zinken."}, {2, "Zo had ik het nog nooit bekeken."}, {3, "Jij moet professor worden."}}},
	{{{1, "Mijn neef werkte op een onderzeeër."}, {3, "Knap. En?"}, {1, "Hij deed een raampje open. Voor frisse lucht."}, {0, "Dat zou ik ook doen."}}},
	{{{3, "Ik heb eens een meeuw leren praten."}, {2, "Wat zei hij?"}, {3, "Patat."}, {2, "Meer niet?"}, {3, "Meer hoeft een meeuw niet te zeggen."}}},
	{{{0, "Ik zat een keer negen uur vast in de sluis."}, {2, "Was hij stuk?"}, {0, "Nee, ik had niet op de knop gedrukt."}, {1, "Dat zeggen ze er ook nooit bij."}}},
	{{{1, "Ik kan de tijd aflezen aan het water."}, {0, "Hoe laat is het dan?"}, {1, "Nat."}, {3, "Verdraaid. Hij heeft gelijk."}}},
	{{{2, "Ik won vroeger alle wedstrijden."}, {3, "Waarom ben je gestopt?"}, {2, "De anderen kwamen ook opdagen."}, {0, "Flauw van ze."}}},
	{{{3, "Eén keer blies ik zelf in het zeil. Ging als een speer."}, {1, "Vooruit?"}, {3, "Dat heb ik niet gezegd."}, {0, "Ik had een ventilator mee. Met een heel lang snoer."}}}};

const Zinnen WACHT_Z{"Halt! Dit fort wordt verdedigd.", "Zoek eerst maar je eigen dweil.", "En nee, je mag hier niet komen poepen.", "Zonder dweil kom je er niet in. Met dweil ook niet."};
const Zinnen WACHT_NOG{"Die dweil daar is van mij. Zoek je eigen dweil.", "Ik heb net gedweild. Kijk niet zo naar mijn vloer.", "Poepen doe je maar thuis.", "Wat is het wachtwoord? Fout.", "Ook niet heel even. Ook niet op je sokken.", "Langs mij komt niemand. Zelfs de welpen niet.",
	"Heb je al een dweil? Nee? Nou dan.", "Dit is de schoonste wc van Rotterdam. Dat blijft zo."};
const Zinnen WACHT_WEG{"Goed zo. Het fort is veilig.", "En kom niet terug zonder dweil!", "Weer een aanval afgeslagen."};

}  // namespace vletspel
