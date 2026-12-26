"""Draait vanzelf als het project opent en bouwt de plas als dat nodig is."""
import proef_bouw

if proef_bouw.nodig():
    proef_bouw.start()
