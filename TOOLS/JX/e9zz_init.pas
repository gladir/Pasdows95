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
  UniInit;
  JxObjInit;
  JxChStr := JxRawAlloc(1024);
  PsInitKw;
  CgInitEff;
  JxVs := JxRawAlloc(JX_VSCAP * 16);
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
