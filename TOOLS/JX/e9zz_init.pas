{ ==================================================================== }
{ Moteur Jx : initialisation                                             }
{ ==================================================================== }
Procedure JxNoTick;
Begin
End;

Procedure JxEngineInit;
Begin
  JxSteps := JX_TICK; JxStopReq := False; JxTerm := False;
  JxTickHook := JxNoTick;
  { tables allouees a la demande : oubliees (le tas va etre remis a neuf) }
  JxAtTab := 0; JxAtCap := 0; JxAtN := 0;
  LxBuf := 0; LxBufCap := 0; LxBufN := 0;
  RxBt := 0; RxBtCap := 0; RxBtN := 0;
  JnArena := 0; JnArP := 0; JnArEnd := 0;
  JxHeapInit;
  { memoire refusee par le systeme : moteur inutilisable, l'hote le voit
    a JxOutOfMem (rien n'est alloue sur un tas vide) }
  If (JxNReg = 0) Or (JxScratch = 0) Or (JxMkStk = 0) Or JxOutOfMem Then
  Begin
    JxOutOfMem := True;
    Exit;
  End;
  UniInit;
  JxObjInit;
  JxChStr := JxRawAlloc(1024);
  PsInitKw;
  CgInitEff;
  JxVsCap := JX_VSCAP;
  JxVs := 0;
  If Not JxLowMem Then JxVs := JxRawAlloc(JxVsCap * 16);
  If (JxVs = 0) Or (JxVs = JxScratch + JX_CHHDR) Then
  Begin
    { peu de memoire (machine de 64 Mo) : pile de valeurs de 1 Mo,
      recursion moins profonde }
    JxOutOfMem := False; JxSysFull := False;
    JxVsCap := 65520;
    JxVs := JxRawAlloc(JxVsCap * 16);
    If JxVs = JxScratch + JX_CHHDR Then JxVs := 0;
  End;
  { pile de valeurs refusee : rien ne doit s'executer }
  If (JxVs = 0) Or JxOutOfMem Then
  Begin
    JxVs := 0; JxOutOfMem := True;
    Exit;
  End;
  JxSp := 0; JxNFr := 0; JxNatN := 0; JxNatDepth := 0; JxCurFn := 0;
  JxUndef(JxNewTgt);
  JxRoot(JxVs, LongInt(@JxSp), 2);
  JxGenInit;
  JxInitBase;
  JxInitArray;
  JxInitString;
  JxInitColl;
  JxInitAsync;
  JxInitJson;
  JxInitRegExp;
  JxInitDate;
  JxInitBigInt;
  JxInitTyped;
  JxInitModules;
  JxInitIterHelpers;
  JxInitPrelude;
End;
