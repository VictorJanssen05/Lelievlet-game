// Hoe je zeiler eruit kan zien: de kleuren uit "Jouw zeiler" (scripts/render/sailor.gd) en welk deel van het model Joe ermee verft
// (scripts/render/mens.gd). Een ander kapsel, hoeden en dassen zijn er niet: zelfgemaakte vormen passen niet bij dit model.
#pragma once
#include <cstdint>

#include "eigen_staat.h"

namespace eigen {

constexpr int HUIDEN = 5, HAREN = 6, STOFFEN = 10;
extern const uint32_t HUID[HUIDEN], HAAR[HAREN], STOF[STOFFEN];      // RGB zoals op het scherm; STOF is voor shirt en broek

/// Keuzes buiten de lijst worden de eerste.
void keur(Zeiler& z);
/// Iets anders, met een getal van buiten; de naam blijft.
Zeiler willekeurig(const Zeiler& nu, uint32_t zaad);

/// Een scout van de groep: bij hetzelfde nummer altijd dezelfde kleren, en acht nummers achter elkaar zien er nooit twee keer hetzelfde uit.
Zeiler iemand(int nummer);

/// De delen van het model Joe, in de volgorde van alle modellen (vlet_stuurman, schouw_stuurman, vlet_te_voet).
enum MensDeel { HAND, ROMP, OGEN, GEZICHT, HAARDOS, VOETEN, BENEN, MOND, SCHOENEN, BROEK, SHIRT, SHIRT_RAND, MENSDELEN };
struct Tint { double r = 1.0, g = 1.0, b = 1.0; };
/// Waar het plaatje van dit deel mee vermenigvuldigd wordt, in lineaire kleur; mag boven 1 zijn (het haar is in het plaatje middelgrijs).
Tint tint(const Zeiler& z, MensDeel deel);

}  // namespace eigen
