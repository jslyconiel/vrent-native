$ErrorActionPreference = "Stop"

Set-Location (Split-Path $PSScriptRoot -Parent)

throw "Production build blocked pending security, configuration, signing and runtime verification."
