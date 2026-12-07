#!/bin/bash
# Banc d'essai de l'emulateur x86 de Virtualisation (TOOLS/X86).
#  assemble les morceaux x*.pas et zbench.pas en un seul programme
#  x86b.pas (aucune unite, aucun fichier d'inclusion) et le compile avec
#  Free Pascal i386 en mode Turbo Pascal : x86b (Linux, console).
# Utilisation : x86b image.bin [-at:adr] [-cs:seg] [-ip:ofs] [-max:n]
# Variables : FPC (ppc386), FPCOPT, W (dossier de travail, /tmp/x86).
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
FPC=${FPC:-ppc386}
W=${W:-/tmp/x86}
mkdir -p "$W"
cd "$HERE"
{
  echo "Program X86B;"
  echo "{\$IFDEF FPC}{\$asmmode intel}{\$ENDIF}"
  echo "{\$R-,S-,I-,Q-}"
  echo "Uses SysUtils;"
  cat x0_state.pas x1_alu.pas x3_prot.pas x2_exec.pas x4_fpu.pas x5_run.pas zbench.pas
} > "$W/x86b.pas"
"$FPC" -Mtp -O2 $FPCOPT "$W/x86b.pas" -o"$W/x86b" > "$W/fpc.log" 2>&1 || { grep -E "Error|Fatal" "$W/fpc.log"; exit 1; }
echo "x86b : $W/x86b"

# -d : essai differentiel (processeur de l'hote / emulateur) : x86d
if [ "$1" = "-d" ]; then
  {
    echo "Program X86D;"
    echo "{\$IFDEF FPC}{\$asmmode intel}{\$ENDIF}"
    echo "{\$R-,S-,I-,Q-}"
    echo "Uses SysUtils, BaseUnix;"
    cat x0_state.pas x1_alu.pas x3_prot.pas x2_exec.pas x4_fpu.pas x5_run.pas zdiff.pas
  } > "$W/x86d.pas"
  "$FPC" -Mtp -O2 $FPCOPT "$W/x86d.pas" -o"$W/x86d" > "$W/fpcd.log" 2>&1 || { grep -E "Error|Fatal" "$W/fpcd.log"; exit 1; }
  echo "x86d : $W/x86d"
fi
