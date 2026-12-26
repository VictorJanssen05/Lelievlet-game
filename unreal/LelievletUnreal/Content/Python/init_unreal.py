"""Draait vanzelf als het project opent en bouwt de plas als dat nodig is.

Met PLAS_BOUW_EN_SLUIT=1 in de omgeving sluit Unreal daarna weer, voor een bouw zonder iemand erbij.
"""
import os

import unreal

if not unreal.SystemLibrary.get_command_line().lower().count("-game"):
    import plas_bouw

    sluit = unreal.SystemLibrary.quit_editor if os.environ.get("PLAS_BOUW_EN_SLUIT") == "1" else None
    if plas_bouw.nodig():
        plas_bouw.start(sluit)
    elif sluit:
        plas_bouw.sluit_straks(sluit)
