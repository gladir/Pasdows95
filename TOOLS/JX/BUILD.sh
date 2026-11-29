#!/bin/bash
# Banc d'essai du moteur JavaScript Jx (celui du navigateur Web).
#
#  1. assemble les morceaux e*.pas et zmain.pas en un seul programme
#     jx.pas (aucune unite, aucun fichier d'inclusion), puis le compile
#     avec Free Pascal i386 en mode Turbo Pascal : jx (Linux, console).
#  2. avec -w : assemble aussi jxw.pas (zmain_w.pas : heure par l'API
#     Win32) et le compile avec WPC -CW32 : jx.exe (Pasdows 95).
#
# Utilisation : jx fichier.js | jx -module fichier.js [-base chemin]
#               jx -parse fichiers...
# test262 : JXEXE=$W/jx python3 run262x.py test/built-ins/Array ...
#           (T262 : copie de test262, voir run262x.py)
#
# Variables : FPC (ppc386 ou fpc capable de -Pi386), W (dossier de
# travail, defaut /tmp/jx), FPCOPT (options, ex. -Fu des unites), WPC
# (compilateur WPC, defaut $W/../wpc).
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
FPC=${FPC:-ppc386}
W=${W:-/tmp/jx}
mkdir -p "$W"
cd "$HERE"
FILES="e0_pre.pas e1a_heap.pas e1_core.pas e1b_num.pas e1c_uni.pas e3_obj.pas e3b_conv.pas
 e4_lex.pas e5_parse.pas e5b_stmt.pas e6_scope.pas e6b_gen.pas e6c_gen.pas e6d_func.pas
 e7_rt.pas e7b_ops.pas e7c_vm.pas e7d_gen.pas e7e_exec.pas e7f_exotic.pas e8_base.pas
 $(ls e8[b-z]*.pas e9[a-y]*.pas) e9z_stubs.pas e9zz_init.pas"
cat $FILES zmain.pas > "$W/jx.pas"
"$FPC" -Mtp -O1 -g $FPCOPT "$W/jx.pas" -o"$W/jx" > "$W/fpc.log" 2>&1 || { grep -E "Error|Fatal" "$W/fpc.log"; exit 1; }
echo "jx : $W/jx"
if [ "$1" = "-w" ]; then
  WPC=${WPC:-$W/../wpc}
  cat $FILES zmain_w.pas > "$W/jxw.pas"
  "$WPC" -CW32 "$W/jxw.pas" "$W/jx.exe" > "$W/wpc.log" 2>&1 || { cat "$W/wpc.log"; exit 1; }
  echo "jx.exe : $W/jx.exe"
fi
