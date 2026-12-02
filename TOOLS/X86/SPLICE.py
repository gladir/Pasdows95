#!/usr/bin/env python3
# Insere l'emulateur x86 (TOOLS/X86) dans Virtualisation (APPS/VIRTUAL.PAS).
#
# Virtualisation est un programme unique (ni unite, ni fichier
# d'inclusion) : sa region marquee
#
#   { >>> X86 moteur ... }  ...  { <<< X86 moteur }
#
# est remplacee par les morceaux x*.pas de l'emulateur, dans l'ordre de
# BUILD.sh (le banc d'essai zbench.pas et l'essai differentiel zdiff.pas
# n'y vont pas). Le programme fournit les crochets XHostIn, XHostOut,
# XHostIoExit, XHostVgaRd et XHostVgaWr.
#
# Utilisation : python3 TOOLS/X86/SPLICE.py [APPS/VIRTUAL.PAS]
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
TARGET = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, 'APPS', 'VIRTUAL.PAS')
PARTS = ['x0_state.pas', 'x1_alu.pas', 'x3_prot.pas', 'x2_exec.pas', 'x4_fpu.pas', 'x5_run.pas']

src = open(TARGET, encoding='latin-1').read()
a = src.index('{ >>> X86 moteur')
a = src.index('\n', a) + 1
b = src.index('{ <<< X86 moteur }')
body = ''
for p in PARTS:
    body += '{ ---- TOOLS/X86/' + p + ' ---- }\n' + open(os.path.join(HERE, p), encoding='latin-1').read()
    if not body.endswith('\n'):
        body += '\n'
open(TARGET, 'w', encoding='latin-1').write(src[:a] + body + src[b:])
print('emulateur insere dans', TARGET)
