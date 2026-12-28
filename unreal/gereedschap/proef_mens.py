"""Proef in Unreal: is de mens met skelet (Joe) in te lezen, en staat hij goed? Bouwt geen level. Het verslag staat in LelievletUnreal/bouwverslag.txt.

    UnrealEditor-Cmd.exe <map>/LelievletUnreal.uproject -run=pythonscript -script=<map>/gereedschap/proef_mens.py -AllowCommandletRendering

Zonder die laatste optie stopt hij met "this editor has no renderer".

Of in de Editor: Tools > Execute Python Script.
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "LelievletUnreal", "Content", "Python"))

from plas.basis import zeg      # noqa: E402
from plas.mensen import mensen      # noqa: E402

zeg("proef mens: " + ("gelukt" if mensen() else "mislukt"))
