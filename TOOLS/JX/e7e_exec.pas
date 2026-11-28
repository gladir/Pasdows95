{ ==================================================================== }
{ Moteur Jx : compilation et execution des scripts, eval                }
{ ==================================================================== }

Var
  JxErrLine : LongInt;
  JxScriptRef : LongInt;           { URL du script en cours de compilation (import dynamique) }
  JxEvalVarsSym : LongInt;

Procedure JxMarkExtra;
Var I : LongInt;
Begin
  For I := 0 To JxNFr - 1 Do
  Begin
    JxMark(JxFr[I].Fn); JxMark(JxFr[I].Code); JxMark(JxFr[I].Env); JxMark(JxFr[I].Extra);
    JxMark(JxFr[I].Gen);
    JxMarkV(LongInt(@JxFr[I].This)); JxMarkV(LongInt(@JxFr[I].NewT));
  End;
  JxMark(JxCurFn);
  JxMarkV(LongInt(@JxNewTgt));
End;

Function JxHasOwnName(F : LongInt) : Boolean;
Var E : LongInt;
Begin
  E := JxOwnEnt(F, JxAt[A_NAME]);
  JxHasOwnName := (E <> 0) And Not ((PJx(E + 8)^.K = JX_STR) And (JxSLen(PJx(E + 8)^.P) = 0));
End;

{ erreur de syntaxe (analyse) -> SyntaxError }
Procedure JxSyntaxFromParse;
Begin
  JxThrowSyntax(LxErrMsg);
  JxErrLine := LxErrLine;
End;

{ compile un programme : Src chaine du moteur ; Kind SC_SCRIPT / SC_EVAL }
Function JxCompile(Src, Kind : LongInt; Strict : Boolean; Var Code : LongInt) : Boolean;
Var Prog, Sc, SaveSrc : LongInt;
Begin
  JxCompile := False;
  Inc(JxNoGc);
  SaveSrc := CgSrcStr;
  CgSrcStr := Src;
  CgReferrer := JxScriptRef;
  Prog := ParseProgram(Src, Strict, Kind = SC_EVAL, False, False, False, False, False);
  If Not LxErr Then
  Begin
    Sc := ScAnalyze(Prog, Kind, (PJn(Prog)^.Op And FN_STRICT) <> 0);
    If Not LxErr Then Code := CompileProgram(Prog, Sc);
  End;
  CgSrcStr := SaveSrc;
  JnFreeAll;
  Dec(JxNoGc);
  If LxErr Then
  Begin
    JxSyntaxFromParse;
    Exit;
  End;
  JxCompile := True;
End;

{ execute un code de programme (script global) }
Function JxRunCode(Code : LongInt; Var R : TJx) : Boolean;
Var F, Base : LongInt; NT, T : TJx;
Begin
  JxRunCode := False;
  F := JxMakeFunction(Code, 0, -1);
  Base := JxSp;
  JxPushUndef; JxObjV(JxTop^, F);
  JxPushUndef; JxObjV(JxTop^, JxGlobal);
  JxUndef(NT);
  If Not JxPushFrame(F, 0, FR_BASE, NT) Then
  Begin
    JxSp := Base;
    Exit;
  End;
  JxRun(JxNFr - 1);
  If Not JxExc Then R := JxV(Base)^;
  JxSp := Base;
  JxRunCode := Not JxExc;
End;

Function JxRunScript(Src : LongInt; Var R : TJx) : Boolean;
Var Code : LongInt;
Begin
  JxRunScript := False;
  JxExc := False;
  If Not JxCompile(Src, SC_SCRIPT, False, Code) Then Exit;
  JxRunScript := JxRunCode(Code, R);
End;

{ eval direct : code compile en SC_EVAL et execute dans la trame Fi }
Function JxDirectEval(Var Src : TJx; Fi : LongInt; Var R : TJx) : Boolean;
Var Code, F, Base, Fl, Strict0 : LongInt; Strict : Boolean; NT : TJx; I : LongInt;
Begin
  JxDirectEval := True;
  If Src.K <> JX_STR Then
  Begin
    R := Src;
    Exit;
  End;
  JxDirectEval := False;
  Strict := (PJxL(JxFr[Fi].Code + JK_FL)^ And CF_STRICT) <> 0;
  Inc(JxNoGc);
  CgSrcStr := Src.P;
  I := JxFr[Fi].Code;
  { contexte syntaxique de l'appelant : new.target, super }
  Fl := PJxL(I + JK_FL)^;
  Code := 0;
  If True Then
  Begin
    LxErr := False;
    Base := ParseProgram(Src.P, Strict, True, (Fl And CF_SCRIPT) = 0,
                         ((Fl And CF_METHOD) <> 0) Or (JxFrHome(Fi) <> 0),
                         (Fl And CF_DERIVED) <> 0,
                         ((Fl And CF_SCRIPT) = 0) And ((Fl And CF_ARROW) = 0) Or ((Fl And CF_ARROW) <> 0) And
                         (JxFr[Fi].NewT.K <> JX_UNDEF),
                         (Fl And CF_FIELDINIT) <> 0);
    If Not LxErr Then
    Begin
      ScEvalEnv := JxFr[Fi].Env;
      CgReferrer := PJxL(JxFr[Fi].Code + JK_REF)^;
      F := ScAnalyze(Base, SC_EVAL, (PJn(Base)^.Op And FN_STRICT) <> 0);
      ScEvalEnv := 0;
      If Not LxErr Then Code := CompileProgram(Base, F);
    End;
    JnFreeAll;
  End;
  Dec(JxNoGc);
  If LxErr Then
  Begin
    JxSyntaxFromParse;
    Exit;
  End;
  { trame d'eval : meme this, new.target, environnement et fonction }
  F := JxMakeFunction(Code, JxFr[Fi].Env, -1);
  Base := JxSp;
  JxPushUndef; JxObjV(JxTop^, F);
  JxPush(JxFr[Fi].This);
  NT := JxFr[Fi].NewT;
  If Not JxPushFrame(F, 0, FR_BASE Or FR_EVAL, NT) Then
  Begin
    JxSp := Base;
    Exit;
  End;
  JxFr[JxNFr - 1].This := JxFr[Fi].This;
  { super et la fonction active : celles de l'appelant }
  JxFr[JxNFr - 1].Fn := F;
  JxSlot(F, 2)^ := JxSlot(JxFr[Fi].Fn, 2)^;
  If (JxFr[Fi].Flags And FR_ARROW) <> 0 Then
  Begin
    JxSlot(F, 2)^ := JxSlot(JxFr[Fi].Fn, 2)^;
    JxFr[JxNFr - 1].Flags := JxFr[JxNFr - 1].Flags Or FR_ARROW;
  End;
  Inc(JxNatDepth);
  JxRun(JxNFr - 1);
  Dec(JxNatDepth);
  If Not JxExc Then R := JxV(Base)^;
  JxSp := Base;
  JxDirectEval := Not JxExc;
End;

{ eval indirect (global) }
Function JxIndirectEval(Var Src : TJx; Var R : TJx) : Boolean;
Var Code : LongInt;
Begin
  JxIndirectEval := True;
  If Src.K <> JX_STR Then
  Begin
    R := Src;
    Exit;
  End;
  JxIndirectEval := False;
  If Not JxCompile(Src.P, SC_EVAL, False, Code) Then Exit;
  JxIndirectEval := JxRunCode(Code, R);
End;

{ EvalDeclarationInstantiation (sloppy) : var et fonctions dans
  l'environnement des var de l'appelant (fonction) ou le global }
Function JxEvalDecl(D, Fi : LongInt) : Boolean;
Var N, I, K, Nm, E, Ve, Obj, F, G, J : LongInt; V : TJx; Dsc : TJxDesc; Slot : PJx;
Begin
  JxEvalDecl := False;
  N := JxValsCap(D) Div 3;
  { environnement des var : premier env de fonction (avec case eval) }
  E := JxFr[Fi].Env; Ve := 0;
  While E <> 0 Do
  Begin
    If Not JxEnvIsWith(E) Then
    Begin
      J := PJxL(E + 8)^;
      If (JxValsCap(J) > 1 + 2 * Trunc(JxValAt(J, 0)^.N)) Then
      Begin
        Ve := E;
        Break;
      End;
      { conflit avec une liaison lexicale entre eval et la portee des var }
      For I := 0 To N - 1 Do
      Begin
        Nm := JxValAt(D, 3 * I)^.P;
        For K := 0 To Trunc(JxValAt(J, 0)^.N) - 1 Do
          If (JxValAt(J, 1 + 2 * K)^.P = Nm) And (JxValAt(J, 2 + 2 * K)^.N <> 0) Then
          Begin
            JxThrowSyntax('Identifier ''' + JxPStr(Nm) + ''' has already been declared');
            Exit;
          End;
      End;
    End;
    E := PJxL(E + 4)^;
  End;
  If Ve = 0 Then
  Begin
    { niveau global }
    G := JxGlobal;
    For I := 0 To N - 1 Do
    Begin
      Nm := JxValAt(D, 3 * I)^.P;
      If JxOwnEnt(JxIntr[JI_GLOBALLEX], Nm) <> 0 Then
      Begin
        JxThrowSyntax('Identifier ''' + JxPStr(Nm) + ''' has already been declared');
        Exit;
      End;
    End;
    For I := 0 To N - 1 Do
    Begin
      Nm := JxValAt(D, 3 * I)^.P;
      K := Trunc(JxValAt(D, 3 * I + 1)^.N);
      If K = 1 Then
      Begin
        F := JxMakeFunction(JxValAt(D, 3 * I + 2)^.P, JxFr[Fi].Env, Fi);
        JxObjV(V, F);
        If JxGetOwn(G, Nm, Dsc) And ((Dsc.A And JP_C) = 0) Then
        Begin
          Dsc.Fl := JD_VALUE; Dsc.V := V;
        End
        Else
        Begin
          Dsc.Fl := JD_VALUE Or JD_W Or JD_E Or JD_C; Dsc.A := JP_WEC; Dsc.V := V;
        End;
        If Not JxDefineOrThrow(G, Nm, Dsc) Then Exit;
      End
      Else If Not JxHasOwn(G, Nm) Then
      Begin
        If JxExc Then Exit;
        JxUndef(V);
        Dsc.Fl := JD_VALUE Or JD_W Or JD_E Or JD_C; Dsc.A := JP_WEC; Dsc.V := V;
        If Not JxDefineOrThrow(G, Nm, Dsc) Then Exit;
      End;
    End;
    JxEvalDecl := True;
    Exit;
  End;
  { objet des var de eval de la fonction }
  J := PJxL(Ve + 8)^;
  Slot := PJx(Ve + 16 + Trunc(JxValAt(J, 0)^.N) * 16);
  If Slot^.K <> JX_OBJ Then JxObjV(Slot^, JxObjNew(JC_WITHVARS, 0));
  Obj := Slot^.P;
  For I := 0 To N - 1 Do
  Begin
    Nm := JxValAt(D, 3 * I)^.P;
    K := Trunc(JxValAt(D, 3 * I + 1)^.N);
    { deja une liaison de la fonction : rien a creer (sauf fonctions) }
    If K = 1 Then
    Begin
      F := JxMakeFunction(JxValAt(D, 3 * I + 2)^.P, JxFr[Fi].Env, Fi);
      JxObjV(V, F);
      If JxDynFind(JxFr[Fi].Env, Nm, Slot, E) = 1 Then Slot^ := V
      Else JxDefData(Obj, Nm, V, JP_WEC);
    End
    Else
    Begin
      If (JxDynFind(JxFr[Fi].Env, Nm, Slot, E) = 0) And (JxOwnEnt(Obj, Nm) = 0) Then
      Begin
        JxUndef(V);
        JxDefData(Obj, Nm, V, JP_WEC);
      End;
    End;
    If JxExc Then Exit;
  End;
  JxEvalDecl := True;
End;
