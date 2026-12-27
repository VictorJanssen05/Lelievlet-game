"""Proef in Unreal: zijn de zes mensen met skelet in te lezen, en staan ze goed? Bouwt geen level. Het verslag staat in LelievletUnreal/bouwverslag.txt.

    UnrealEditor-Cmd.exe <map>/LelievletUnreal.uproject -run=pythonscript -script=<map>/gereedschap/proef_mens.py

Of in de Editor: Tools > Execute Python Script.
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "LelievletUnreal", "Content", "Python"))

from plas.basis import zeg      # noqa: E402
from plas.mensen import mensen      # noqa: E402

zeg("proef mensen: %d van 6 gelukt" % mensen())
