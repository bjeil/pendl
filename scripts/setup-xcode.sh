#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "${REPO_ROOT}"

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "xcodegen ble ikke funnet."
  if command -v brew >/dev/null 2>&1; then
    echo "Installerer xcodegen via Homebrew..."
    brew install xcodegen
  else
    echo "Installer XcodeGen først (https://github.com/yonaskolb/XcodeGen) og kjør skriptet på nytt."
    exit 1
  fi
fi

echo "Genererer Pendl.xcodeproj fra project.yml..."
xcodegen generate

echo ""
echo "Ferdig! Åpne prosjektet i Xcode:"
echo "  open Pendl.xcodeproj"
echo ""
echo "Tips før kjøring på fysisk iPhone:"
echo "  1. Velg Signing Team under både 'Pendl' og 'PendlWidget' -> Signing & Capabilities."
echo "  2. Kontroller at App Group 'group.no.bjeil.pendl' er aktivert på begge targets."
