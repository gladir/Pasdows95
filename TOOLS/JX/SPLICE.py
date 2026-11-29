#!/usr/bin/env python3
# Insere le moteur JavaScript Jx dans le navigateur (APPS/BROWSER.PAS).
#
# Le navigateur est un programme unique (ni unite, ni fichier d'inclusion) :
# ses deux regions marquees sont remplacees par
#
#   { >>> JX moteur ... }  ...  { <<< JX moteur }
#       les morceaux e*.pas du moteur, dans l'ordre de BUILD.sh, precedes
#       de {$DEFINE JXHOST} (l'hote fournit PByteP, VirtualAlloc, IStr et
#       les crochets JxHostGet / JxHostSet) ;
#
#   { >>> JX prelude ... }  ...  { <<< JX prelude }
#       la fonction BwPreludeSrc, qui rend le texte de bw_prelude.js
#       (la partie du DOM ecrite en JavaScript), une ligne Pascal par ligne.
#
# Utilisation : python3 TOOLS/JX/SPLICE.py [APPS/BROWSER.PAS]
import os, sys, glob

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
TARGET = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, 'APPS', 'BROWSER.PAS')

FIRST = ['e0_pre.pas', 'e1a_heap.pas', 'e1_core.pas', 'e1b_num.pas', 'e1c_uni.pas',
         'e3_obj.pas', 'e3b_conv.pas', 'e4_lex.pas', 'e5_parse.pas', 'e5b_stmt.pas',
         'e6_scope.pas', 'e6b_gen.pas', 'e6c_gen.pas', 'e6d_func.pas', 'e7_rt.pas',
         'e7b_ops.pas', 'e7c_vm.pas', 'e7d_gen.pas', 'e7e_exec.pas', 'e7f_exotic.pas',
         'e8_base.pas']


def engine_files():
    rest = sorted(glob.glob(os.path.join(HERE, 'e8[b-z]*.pas')) +
                  glob.glob(os.path.join(HERE, 'e9[a-y]*.pas')))
    names = FIRST + [os.path.basename(f) for f in rest] + ['e9z_stubs.pas', 'e9zz_init.pas']
    out = []
    for n in names:
        if n not in out:
            out.append(n)
    return out


def engine_text():
    parts = ['{$DEFINE JXHOST}\n']
    for n in engine_files():
        t = open(os.path.join(HERE, n), encoding='latin-1').read()
        parts.append('{ ---- TOOLS/JX/%s ---- }\n' % n)
        parts.append(t if t.endswith('\n') else t + '\n')
    return ''.join(parts)


def pas_quote(line):
    return "'" + line.replace("'", "''") + "'"


def prelude_text():
    src = open(os.path.join(HERE, 'bw_prelude.js'), encoding='utf-8').read()
    out = ['{ texte de TOOLS/JX/bw_prelude.js (genere par SPLICE.py) }\n',
           'Function BwPreludeSrc : LongInt;\n', 'Begin\n', '  BwPreBegin;\n']
    for line in src.split('\n'):
        s = line.rstrip()
        # commentaires de ligne entiere et lignes vides : omis
        if s.strip() == '' or s.strip().startswith('//'):
            continue
        b = s.encode('latin-1', 'replace').decode('latin-1')
        while len(b) > 200:
            out.append('  BwPreAdd(%s, False);\n' % pas_quote(b[:200]))
            b = b[200:]
        out.append('  BwPreAdd(%s, True);\n' % pas_quote(b))
    out.append('  BwPreludeSrc := BwPreEnd;\n')
    out.append('End;\n')
    return ''.join(out)


def splice(text, tag, body):
    a = '{ >>> JX %s' % tag
    b = '{ <<< JX %s }' % tag
    i = text.find(a)
    j = text.find(b)
    if i < 0 or j < 0 or j < i:
        sys.exit('marqueurs absents : %s / %s' % (a, b))
    i = text.index('\n', i) + 1
    return text[:i] + body + text[j:]


t = open(TARGET, encoding='latin-1').read()
t = splice(t, 'moteur', engine_text())
t = splice(t, 'prelude', prelude_text())
open(TARGET, 'w', encoding='latin-1', newline='').write(t)
print('moteur et prelude inseres dans', TARGET)
