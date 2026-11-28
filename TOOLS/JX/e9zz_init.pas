{ ==================================================================== }
{ Moteur Jx : initialisation                                             }
{ ==================================================================== }
Procedure JxEngineInit;
Begin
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
