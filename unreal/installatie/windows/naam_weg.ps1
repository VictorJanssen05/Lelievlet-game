# Haalt de gebruikersnaam van deze pc uit een programma: C:\Users\<naam>\ wordt C:\Users\xxxx\, even lang.  naam_weg.ps1 <programma> [naam]
param([Parameter(Mandatory)][string]$Programma, [string]$Naam = (Split-Path $env:USERPROFILE -Leaf))
$ErrorActionPreference = "Stop"
$latijn = [Text.Encoding]::GetEncoding(28591)      # elke byte een teken
$tekst = $latijn.GetString([IO.File]::ReadAllBytes($Programma))
$keer = 0
foreach ($soort in [Text.Encoding]::UTF8, [Text.Encoding]::Unicode) {
	foreach ($streep in "\", "/") {
		$oud = $latijn.GetString($soort.GetBytes("Users$streep$Naam$streep"))
		$weg = $latijn.GetString($soort.GetBytes("Users$streep" + ("x" * [int]($soort.GetByteCount($Naam) / $soort.GetByteCount("x"))) + $streep))
		$deel = [regex]::Matches($tekst, [regex]::Escape($oud), "IgnoreCase").Count
		if ($deel) { $tekst = [regex]::Replace($tekst, [regex]::Escape($oud), $weg, "IgnoreCase"); $keer += $deel }
	}
}
if ($keer) { [IO.File]::WriteAllBytes($Programma, $latijn.GetBytes($tekst)) }
Write-Host "Gebruikersnaam uit $(Split-Path $Programma -Leaf): $keer keer"
