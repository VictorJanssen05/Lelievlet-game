// Hoe je zeiler eruit kan zien: de kleuren uit "Jouw zeiler" (scripts/render/sailor.gd) en welk deel van het model Joe ermee verft
// (scripts/render/mens.gd). De zes mensen met hun eigen gezicht en haar komen uit gereedschap/mensen/maak_mensen.py (Bron/mens_0.glb tot en met mens_5).
#pragma once
#include <cstdint>

#include "eigen_staat.h"

namespace eigen {

constexpr int HUIDEN = 5, HAREN = 6, STOFFEN = 10, MENSEN = 6, VESTEN = 3;
extern const char* const MENS[MENSEN];                            // zoals ze in het scherm Jouw zeiler heten
extern const uint32_t HUID[HUIDEN], HAAR[HAREN], STOF[STOFFEN];      // RGB zoals op het scherm; STOF is voor shirt en broek

/// Keuzes buiten de lijst worden de eerste.
void keur(Zeiler& z);
/// Iets anders, met een getal van buiten; de naam blijft.
Zeiler willekeurig(const Zeiler& nu, uint32_t zaad);
/// Een scout van de groep: bij hetzelfde nummer altijd dezelfde, en vier nummers achter elkaar zijn nooit twee keer dezelfde.
Zeiler iemand(int nummer);

/// De delen van het model Joe, in de volgorde van alle modellen (mens_0 tot en met mens_5, en vlet_te_voet zonder zwemvest).
enum MensDeel { HAND, ROMP, OGEN, GEZICHT, HAARDOS, VOETEN, BENEN, MOND, SCHOENEN, BROEK, SHIRT, SHIRT_RAND, ZWEMVEST, MENSDELEN };
struct Tint { double r = 1.0, g = 1.0, b = 1.0; };
/// Waar het plaatje van dit deel mee vermenigvuldigd wordt, in lineaire kleur; mag boven 1 zijn (het haar is in het plaatje bijna zwart).
Tint tint(const Zeiler& z, MensDeel deel);

}  // namespace eigen
