{ ==================================================================== }
{ Moteur Jx : fonctions, classes et programmes (bytecode)               }
{ ==================================================================== }

Procedure CgInitEff;
Var I : LongInt;
Procedure CgEffDef(Op, D : LongInt);
Begin
  JxStkEff[Op] := D;
End;
Begin
  For I := 0 To 255 Do JxStkEff[I] := 0;
  CgEffDef(OP_GETR, 1); CgEffDef(OP_PUTR, -1); CgEffDef(OP_CONST, 1); CgEffDef(OP_JF, -1); CgEffDef(OP_POP, -1); CgEffDef(OP_DUP, 1);
  CgEffDef(OP_INT, 1); CgEffDef(OP_GETE, 1); CgEffDef(OP_GETI, -1); CgEffDef(OP_SETP, -1); CgEffDef(OP_SETI, -2); CgEffDef(OP_ADD, -1);
  CgEffDef(OP_SUB, -1); CgEffDef(OP_LT, -1); CgEffDef(OP_SEQ, -1); CgEffDef(OP_JT, -1); CgEffDef(OP_GETG, 1); CgEffDef(OP_UNDEF, 1);
  CgEffDef(OP_NULL, 1); CgEffDef(OP_TRUE, 1); CgEffDef(OP_FALSE, 1); CgEffDef(OP_THIS, 1); CgEffDef(OP_RET, -1); CgEffDef(OP_GETRC, 1);
  CgEffDef(OP_GETEC, 1); CgEffDef(OP_MUL, -1); CgEffDef(OP_DIV, -1); CgEffDef(OP_MOD, -1); CgEffDef(OP_POW, -1); CgEffDef(OP_SHL, -1);
  CgEffDef(OP_SAR, -1); CgEffDef(OP_SHR, -1); CgEffDef(OP_BAND, -1); CgEffDef(OP_BOR, -1); CgEffDef(OP_BXOR, -1); CgEffDef(OP_EQ, -1);
  CgEffDef(OP_NE, -1); CgEffDef(OP_SNE, -1); CgEffDef(OP_GT, -1); CgEffDef(OP_LE, -1); CgEffDef(OP_GE, -1); CgEffDef(OP_INSTANCEOF, -1);
  CgEffDef(OP_IN, -1); CgEffDef(OP_OVER, 1); CgEffDef(OP_DUP2, 2); CgEffDef(OP_NEWOBJ, 1); CgEffDef(OP_NEWARR, 1); CgEffDef(OP_ARRPUSH, -1);
  CgEffDef(OP_ARRSPREAD, -1); CgEffDef(OP_DEFP, -1); CgEffDef(OP_DEFI, -2); CgEffDef(OP_DEFGET, -1); CgEffDef(OP_DEFSET, -1);
  CgEffDef(OP_SETPROTO, -1); CgEffDef(OP_COPYDATA, -1); CgEffDef(OP_FUNC, 1); CgEffDef(OP_FUNCN, 1); CgEffDef(OP_REGEXP, 1);
  CgEffDef(OP_TEMPLATE, 1); CgEffDef(OP_THROW, -1); CgEffDef(OP_CALLSPREAD, -2); CgEffDef(OP_NEWSPREAD, -2); CgEffDef(OP_DELI, -1);
  CgEffDef(OP_TYPEOFG, 1); CgEffDef(OP_DELG, 1); CgEffDef(OP_GETITER, 1); CgEffDef(OP_ITERSTEP, 1); CgEffDef(OP_ITERCLOSE, -2);
  CgEffDef(OP_FORINNEXT, 1); CgEffDef(OP_EMPTY, 1); CgEffDef(OP_ITERREST, 1); CgEffDef(OP_OBJREST, -1); CgEffDef(OP_DGET, 1);
  CgEffDef(OP_DTYPEOF, 1); CgEffDef(OP_DDEL, 1); CgEffDef(OP_DCALLREF, 2); CgEffDef(OP_NEWTARGET, 1); CgEffDef(OP_ARGUMENTS, 1);
  CgEffDef(OP_REST, 1); CgEffDef(OP_CLASS, 1); CgEffDef(OP_DEFMETHOD, -1); CgEffDef(OP_DEFFIELD, -2); CgEffDef(OP_GETSUPER, 1);
  CgEffDef(OP_GETPRIV, -1); CgEffDef(OP_SETPRIV, -2); CgEffDef(OP_INPRIV, -1); CgEffDef(OP_NEWPRIV, 1); CgEffDef(OP_YIELDSTAR, -1);
  CgEffDef(OP_CALLEE, 1); CgEffDef(OP_HOME, 1); CgEffDef(OP_GETARG, 1); CgEffDef(OP_ITERNEXT, 1); CgEffDef(OP_ITERVAL, 1);
  CgEffDef(OP_ITERDONE, -2); CgEffDef(OP_PICK, 1); CgEffDef(OP_ASYNCITER, 1); CgEffDef(OP_DEFGETI, -2); CgEffDef(OP_DEFSETI, -2);
  CgEffDef(OP_DEFMETHODI, -2); CgEffDef(OP_SETSUPERI, -1); CgEffDef(OP_DELSUPER, 1); CgEffDef(OP_DTHIS, 1);
  CgEffDef(OP_DERIVEDRET, -2); CgEffDef(OP_PUSHWITH, -1); CgEffDef(OP_SETSUPER, -1); CgEffDef(OP_YIELDRAW, -1); CgEffDef(OP_ITERRETCALL, -1); CgEffDef(OP_ITERDONEJ, 0);
  CgEffDef(OP_IMPORTMETA, 1); CgEffDef(OP_MODPAUSE, 1); CgEffDef(OP_IMPREF, 0);
End;

{ description d'une portee a environnement : VALS [n, nom0, genre0, ...] }
Function CgScopeDesc(S : LongInt) : LongInt;
Var D, B, I : LongInt;
Begin
  If PJsc(S)^.EvalVarsB <> 0 Then D := JxValsNew(2 + 2 * PJsc(S)^.NSlot)
  Else D := JxValsNew(1 + 2 * PJsc(S)^.NSlot);
  JxNum(JxValAt(D, 0)^, PJsc(S)^.NSlot);
  B := PJsc(S)^.Binds;
  While B <> 0 Do
  Begin
    If PJbd(B)^.Slot >= 0 Then
    Begin
      I := PJbd(B)^.Slot;
      JxStrV(JxValAt(D, 1 + 2 * I)^, PJbd(B)^.Name);
      If NeedsTdz(B) Or (PJbd(B)^.Kind = BK_PRIV) Then JxNum(JxValAt(D, 2 + 2 * I)^, 1)
      Else JxNum(JxValAt(D, 2 + 2 * I)^, 0);
    End;
    B := PJbd(B)^.Next;
  End;
  If PJsc(S)^.Kind = SC_WITH Then JxNum(JxValAt(D, 0)^, -1);
  CgScopeDesc := CgCell(D);
End;

{ liaisons -> registres ou cases d'environnement }
Procedure CgAllocScope(S : LongInt);
Var B : LongInt;
Begin
  B := PJsc(S)^.Binds;
  While B <> 0 Do
  Begin
    If (PJbd(B)^.Reg < 0) And (PJbd(B)^.Slot < 0) And Not IsGlobalBind(B) Then
    Begin
      If PJbd(B)^.Captured Or PJsc(S)^.Taint Then
      Begin
        PJbd(B)^.Slot := PJsc(S)^.NSlot;
        Inc(PJsc(S)^.NSlot);
      End
      Else PJbd(B)^.Reg := NewReg;
    End;
    B := PJbd(B)^.Next;
  End;
  { eval direct sloppy : case supplementaire pour l'objet des var }
  PJsc(S)^.EvalVarsB := 0;
  If (PJsc(S)^.Kind <> SC_SCRIPT) And (PJsc(S)^.Kind <> SC_EVAL) And
     (S = PJsc(PJsc(S)^.Fn)^.VarScope) And PJsc(PJsc(S)^.Fn)^.HasEval And Not PJsc(S)^.Strict Then
    PJsc(S)^.EvalVarsB := 1;
  PJsc(S)^.HasEnv := (PJsc(S)^.NSlot > 0) Or (PJsc(S)^.Kind = SC_WITH) Or (PJsc(S)^.EvalVarsB <> 0);
  If PJsc(S)^.HasEnv Then PJsc(S)^.Desc := CgScopeDesc(S);
End;

Procedure CgAllocFunction(Fs : LongInt);
Var S : LongInt;
Begin
  CgAllocScope(Fs);
  S := PJsc(Fs)^.NextS;
  While S <> 0 Do
  Begin
    CgAllocScope(S);
    S := PJsc(S)^.NextS;
  End;
End;

Procedure CgBegin(FnNode, Fs : LongInt);
Begin
  Cg.Cap := 256; Cg.Buf := JxRawAlloc(Cg.Cap * 4); Cg.Len := 0;
  Cg.Consts := JxValsNew(16); Cg.NConst := 0;
  Cg.HandCap := 8; Cg.Hand := JxRawAlloc(Cg.HandCap * 16); Cg.NHand := 0;
  Cg.LineCap := 64; Cg.Lines := JxRawAlloc(Cg.LineCap * 8); Cg.NLine := 0; Cg.LastLine := 0;
  Cg.Depth := 0; Cg.MaxDepth := 0; Cg.Fs := Fs; Cg.Scope := Fs; Cg.NReg := 0; Cg.FnNode := FnNode;
  Cg.RetReg := -1; Cg.FinCode := 0; Cg.CtBase := Cg.NCtl; Cg.ComplReg := -1;
  Cg.IsScript := False; Cg.IsEval := False; Cg.CodeFl := 0;
  CgNPend := 0;
End;

{ fin : cellule CODE }
Function CgFinish(NArgs, Length_, Name : LongInt) : LongInt;
Var C, B, H, L, K : LongInt;
Begin
  If (Name <> 0) And (Name = ScStarDefault) Then Name := JxAtomP('default');
  C := JxGcAlloc(JK_SIZE, JT_CODE);
  B := JxGcAlloc(8 + Cg.Len * 4, JT_RAW);
  JxCopy(Cg.Buf, B + 8, Cg.Len * 4);
  PJxL(C + JK_BC)^ := B;
  { constantes : copie exacte }
  K := JxValsNew(Cg.NConst);
  JxCopy(Cg.Consts + 8, K + 8, Cg.NConst * 16);
  PJxL(C + JK_CONSTS)^ := K;
  PJxL(C + JK_NAME)^ := Name;
  PJxL(C + JK_SRC)^ := CgSrcStr;
  PJxL(C + JK_REF)^ := CgReferrer;
  If Cg.NHand > 0 Then
  Begin
    H := JxGcAlloc(8 + Cg.NHand * 16, JT_RAW);
    JxCopy(Cg.Hand, H + 8, Cg.NHand * 16);
    PJxL(C + JK_HAND)^ := H;
  End;
  If Cg.NLine > 0 Then
  Begin
    L := JxGcAlloc(8 + Cg.NLine * 8, JT_RAW);
    JxCopy(Cg.Lines, L + 8, Cg.NLine * 8);
    PJxL(C + JK_LINES)^ := L;
  End;
  PJxL(C + JK_NARGS)^ := NArgs;
  PJxL(C + JK_NREGS)^ := Cg.NReg;
  PJxL(C + JK_MAXSTK)^ := Cg.MaxDepth + 16;
  PJxL(C + JK_FL)^ := Cg.CodeFl;
  PJxL(C + JK_BCLEN)^ := Cg.Len;
  PJxL(C + JK_NHAND)^ := Cg.NHand;
  PJxL(C + JK_NLINES)^ := Cg.NLine;
  PJxL(C + JK_LENGTH)^ := Length_;
  If Cg.FnNode <> 0 Then
  Begin
    PJxL(C + JK_SRCST)^ := PJn(Cg.FnNode)^.Pos;
    PJxL(C + JK_SRCEN)^ := PJn(Cg.FnNode)^.En;
  End;
  JxRawFree(Cg.Buf); JxRawFree(Cg.Hand); JxRawFree(Cg.Lines);
  CgFinish := C;
End;

{ fonction -> cellule CODE }
Function CompileFunction(F : LongInt) : LongInt;
Var Save : TJxCg; Fs, Vs, P, I, B, NArgs, Len_, Fl, Op, X, VB : LongInt; Simple, Mapped : Boolean;
Begin
  Save := Cg;
  Fs := PJn(F)^.X;
  Op := PJn(F)^.Op;
  CgBegin(F, Fs);
  Cg.Strict := (Op And FN_STRICT) <> 0;
  Cg.IsGen := (Op And FN_GEN) <> 0;
  Cg.IsAsync := (Op And FN_ASYNC) <> 0;
  Cg.Derived := (Op And FN_DERIVED) <> 0;
  Simple := (Op And FN_SIMPLE) <> 0;
  Fl := 0;
  If Cg.Strict Then Fl := Fl Or CF_STRICT;
  If (Op And FN_ARROW) <> 0 Then Fl := Fl Or CF_ARROW;
  If Cg.IsGen Then Fl := Fl Or CF_GEN;
  If Cg.IsAsync Then Fl := Fl Or CF_ASYNC;
  If (Op And FN_METHOD) <> 0 Then Fl := Fl Or CF_METHOD;
  If (Op And FN_CLASSCTOR) <> 0 Then Fl := Fl Or CF_CLASSCTOR;
  If Cg.Derived Then Fl := Fl Or CF_DERIVED;
  If (Op And FN_GETTER) <> 0 Then Fl := Fl Or CF_GETTER;
  If (Op And FN_SETTER) <> 0 Then Fl := Fl Or CF_SETTER;
  If (Op And FN_FIELDINIT) <> 0 Then Fl := Fl Or CF_FIELDINIT;
  If (Op And FN_STATICBLK) <> 0 Then Fl := Fl Or CF_STATICBLK;
  If (Op And FN_DEFAULTCTOR) <> 0 Then Fl := Fl Or CF_DEFAULTCTOR;
  { constructeur : fonctions ordinaires (non flechees, non methodes,
    non generatrices, non async) et constructeurs de classes }
  If ((Op And (FN_ARROW Or FN_METHOD Or FN_GEN Or FN_ASYNC)) = 0) Or ((Op And FN_CLASSCTOR) <> 0) Then
    Fl := Fl Or CF_CTOR;
  Mapped := Not Cg.Strict And Simple And ((Op And FN_ARROW) = 0) And (PJsc(Fs)^.ArgsB <> 0);
  If Mapped Then Fl := Fl Or CF_MAPPED;
  If PJsc(Fs)^.ArgsB <> 0 Then Fl := Fl Or CF_ARGS;
  { parametres }
  NArgs := 0; Len_ := -1;
  P := PJn(F)^.A;
  While P <> 0 Do
  Begin
    If PJn(P)^.T = N_REST Then
    Begin
      Fl := Fl Or CF_REST;
      If Len_ < 0 Then Len_ := NArgs;
    End
    Else
    Begin
      If (PJn(P)^.T = N_DEFAULT) And (Len_ < 0) Then Len_ := NArgs;
      Inc(NArgs);
    End;
    P := PJn(P)^.Nx;
  End;
  If Len_ < 0 Then Len_ := NArgs;
  Cg.CodeFl := Fl;
  { parametres simples : registre i (le dernier doublon l'emporte) }
  If Simple Then
  Begin
    P := PJn(F)^.A; I := 0;
    While P <> 0 Do
    Begin
      B := ScFindName(Fs, PJn(P)^.S);
      If Mapped And (B <> 0) Then PJbd(B)^.Captured := True;
      If (B <> 0) And Not PJbd(B)^.Captured And Not PJsc(Fs)^.Taint Then PJbd(B)^.Reg := I;
      Inc(I);
      P := PJn(P)^.Nx;
    End;
  End;
  Cg.NReg := NArgs;
  CgAllocFunction(Fs);
  Cg.RetReg := NewReg;
  { --- prologue --- }
  If PJsc(Fs)^.HasEnv Then Op1(OP_PUSHENV, PJsc(Fs)^.Desc);
  If Simple Then
  Begin
    { parametres captures : copie des registres d'arguments }
    P := PJn(F)^.A; I := 0;
    While P <> 0 Do
    Begin
      B := ScFindName(Fs, PJn(P)^.S);
      If (B <> 0) And (PJbd(B)^.Slot >= 0) Then
      Begin
        { seulement la derniere occurrence d'un nom en double }
        X := PJn(P)^.Nx;
        While (X <> 0) And (PJn(X)^.S <> PJn(P)^.S) Do X := PJn(X)^.Nx;
        If X = 0 Then
        Begin
          Op1(OP_GETR, I);
          GenSetBind(B, PJbd(B)^.Name, True);
          Op0(OP_POP);
        End;
      End;
      Inc(I);
      P := PJn(P)^.Nx;
    End;
  End;
  If PJsc(Fs)^.ArgsB <> 0 Then
  Begin
    If Mapped Then
    Begin
      X := JxValsNew(NArgs);
      P := PJn(F)^.A; I := 0;
      While P <> 0 Do
      Begin
        JxNum(JxValAt(X, I)^, -1);
        B := ScFindName(Fs, PJn(P)^.S);
        VB := PJn(P)^.Nx;
        While (VB <> 0) And (PJn(VB)^.S <> PJn(P)^.S) Do VB := PJn(VB)^.Nx;
        If (B <> 0) And (VB = 0) And (PJbd(B)^.Slot >= 0) Then JxNum(JxValAt(X, I)^, PJbd(B)^.Slot);
        Inc(I);
        P := PJn(P)^.Nx;
      End;
      Op1(OP_ARGUMENTS, CgCell(X));
    End
    Else Op1(OP_ARGUMENTS, -1);
    GenSetBind(PJsc(Fs)^.ArgsB, KW[K_ARGUMENTS], True);
    Op0(OP_POP);
  End;
  If Cg.Derived And (PJsc(Fs)^.ThisB <> 0) Then
  Begin
    Op0(OP_EMPTY);
    GenSetBind(PJsc(Fs)^.ThisB, JxAt[A_THIS], True);
    Op0(OP_POP);
  End;
  If Not Simple Then
  Begin
    GenInitLexRegs(Fs);
    P := PJn(F)^.A; I := 0;
    While P <> 0 Do
    Begin
      If PJn(P)^.T = N_REST Then
      Begin
        Op1(OP_REST, I);
        GenPatternAssign(PJn(P)^.A, True);
      End
      Else
      Begin
        Op1(OP_GETARG, I);
        GenPatternAssign(P, True);
        Inc(I);
      End;
      P := PJn(P)^.Nx;
    End;
  End;
  Vs := PJsc(Fs)^.VarScope;
  If (Vs <> 0) And (Vs <> Fs) Then
  Begin
    Cg.Scope := Vs;
    If PJsc(Vs)^.HasEnv Then Op1(OP_PUSHENV, PJsc(Vs)^.Desc);
    { var du meme nom qu'un parametre : valeur initiale du parametre }
    B := PJsc(Vs)^.Binds;
    While B <> 0 Do
    Begin
      If (PJbd(B)^.Kind = BK_VAR) Or (PJbd(B)^.Kind = BK_FUNC) Then
      Begin
        VB := ScFindName(Fs, PJbd(B)^.Name);
        If VB <> 0 Then
        Begin
          GenGetBind(VB, PJbd(VB)^.Name, False);
          GenSetBind(B, PJbd(B)^.Name, True);
          Op0(OP_POP);
        End;
      End;
      B := PJbd(B)^.Next;
    End;
  End;
  If Vs = 0 Then Vs := Fs;
  If Vs <> Fs Then GenInitLexRegs(Vs) Else If Simple Then GenInitLexRegs(Fs);
  GenHoistFuncs(Vs, BK_FUNC);
  GenHoistFuncs(Vs, BK_BLOCKFN);
  If (Op And FN_CLASSCTOR) <> 0 Then
  Begin
    If Not Cg.Derived Then
    Begin
      Op0(OP_THIS);
      Op0(OP_INITFIELDS);
      Op0(OP_POP);
    End;
  End;
  If Cg.IsGen Or Cg.IsAsync Then Op0(OP_GENSTART);
  { --- corps --- }
  If (Op And FN_EXPRBODY) <> 0 Then
  Begin
    GenNamed(PJn(F)^.B, PJn(F)^.S2);
    If Cg.IsAsync And Cg.IsGen Then Op0(OP_AWAIT);
    GenJumpOut(-1, JM_RET);
  End
  Else
  Begin
    GenStmtList(PJn(F)^.B);
    Op0(OP_UNDEF);
    GenJumpOut(-1, JM_RET);
  End;
  CompileFunction := CgFinish(NArgs, Len_, PJn(F)^.S);
  Cg := Save;
End;

Procedure GenFunc(F, NameAtom : LongInt);
Var Code, K, Cs, B : LongInt;
Begin
  If LxErr Then
  Begin
    Op0(OP_UNDEF);
    Exit;
  End;
  Code := CompileFunction(F);
  K := CgCell(Code);
  If ((PJn(F)^.Op And FN_NAMEDEXPR) <> 0) And (PJn(F)^.X <> 0) Then
  Begin
    Cs := PJsc(PJn(F)^.X)^.Parent;
    If (Cs <> 0) And PJsc(Cs)^.HasEnv Then
    Begin
      Op1(OP_PUSHENV, PJsc(Cs)^.Desc);
      Op1(OP_FUNC, K);
      B := PJsc(Cs)^.CalleeB;
      CgW(OP_SETE); CgW(0); CgW(PJbd(B)^.Slot);
      Op0(OP_POPENV);
      Exit;
    End;
  End;
  If NameAtom <> 0 Then Op2(OP_FUNCN, K, CgStr(NameAtom))
  Else Op1(OP_FUNC, K);
End;

{ constructeur par defaut : fonction vide (le VM traite CF_DEFAULTCTOR) }
Function DefaultCtor(C : LongInt; Derived : Boolean) : LongInt;
Var F : LongInt;
Begin
  F := JnNew(N_FUNC);
  PJn(F)^.Op := FN_METHOD Or FN_CLASSCTOR Or FN_STRICT Or FN_SIMPLE Or FN_DEFAULTCTOR;
  If Derived Then PJn(F)^.Op := PJn(F)^.Op Or FN_DERIVED;
  PJn(F)^.Pos := PJn(C)^.Pos; PJn(F)^.En := PJn(C)^.En; PJn(F)^.Line := PJn(C)^.Line;
  ScFunction(PJn(C)^.X, F);
  ScResFunc(PJn(C)^.X, F);
  DefaultCtor := F;
End;

Procedure GenClass(C, NameAtom : LongInt; NameOnStack : Boolean);
Var Cs, B, M, Ctor, Code, K, Fl, Kind, Nm : LongInt; IsStatic, IsPriv : Boolean;
Begin
  Cs := PJn(C)^.X;
  EnterScope(Cs);
  { noms prives : nouveaux a chaque evaluation }
  B := PJsc(Cs)^.Binds;
  While B <> 0 Do
  Begin
    If PJbd(B)^.Kind = BK_PRIV Then
    Begin
      Op1(OP_NEWPRIV, CgStr(PJbd(B)^.Name));
      GenSetBind(B, PJbd(B)^.Name, True);
      Op0(OP_POP);
    End;
    B := PJbd(B)^.Next;
  End;
  If PJn(C)^.A <> 0 Then GenExpr(PJn(C)^.A) Else Op0(OP_EMPTY);
  If PJn(C)^.C <> 0 Then Ctor := PJn(PJn(C)^.C)^.B
  Else Ctor := DefaultCtor(C, PJn(C)^.A <> 0);
  PJn(Ctor)^.Pos := PJn(C)^.Pos; PJn(Ctor)^.En := PJn(C)^.En;
  Code := CompileFunction(Ctor);
  If PJn(C)^.S <> 0 Then Nm := PJn(C)^.S Else Nm := NameAtom;
  If (Nm <> 0) And (Nm = ScStarDefault) Then Nm := JxAtomP('default');
  If Nm = 0 Then Nm := JxAt[A_EMPTY];
  Op2(OP_CLASS, CgCell(Code), CgStr(Nm));
  M := PJn(C)^.B;
  While M <> 0 Do
  Begin
    IsStatic := (PJn(M)^.Fl And NF_STATIC) <> 0;
    IsPriv := (PJn(M)^.Fl And NF_PRIVATE) <> 0;
    Kind := PJn(M)^.Op;
    If Kind = PK_CTOR Then
    Begin
      M := PJn(M)^.Nx;
      Continue;
    End;
    If ((Kind = PK_METHOD) Or (Kind = PK_GET) Or (Kind = PK_SET)) And Not IsPriv Then
    Begin
      If IsStatic Then Op0(OP_OVER) Else Op0(OP_DUP);
      If (PJn(M)^.Fl And NF_COMPUTED) <> 0 Then
      Begin
        GenExpr(PJn(M)^.A);
        Op0(OP_TOPROPKEY);
        GenFunc(PJn(M)^.B, 0);
        If Kind = PK_GET Then Op1(OP_DEFGETI, 1)
        Else If Kind = PK_SET Then Op1(OP_DEFSETI, 1)
        Else Op1(OP_DEFMETHODI, 1);
      End
      Else
      Begin
        GenFunc(PJn(M)^.B, 0);
        K := CgStr(PJn(PJn(M)^.A)^.S);
        If Kind = PK_GET Then Op2(OP_DEFGET, K, 1)
        Else If Kind = PK_SET Then Op2(OP_DEFSET, K, 1)
        Else Op2(OP_DEFMETHOD, K, 1);
      End;
      Op0(OP_POP);
    End
    Else
    Begin
      { champs, methodes privees, blocs statiques : liste d'elements }
      Fl := 0;
      If IsStatic Then Fl := Fl Or 1;
      If Kind = PK_METHOD Then Fl := Fl Or 2
      Else If Kind = PK_GET Then Fl := Fl Or 4
      Else If Kind = PK_SET Then Fl := Fl Or 6;
      If IsPriv Then Fl := Fl Or 8;
      If Kind = PK_BLOCK Then Fl := Fl Or 16;
      If Kind = PK_BLOCK Then Op0(OP_UNDEF)
      Else If IsPriv Then GenGetBind(ScFindPrivB(Cs, PJn(PJn(M)^.A)^.S), PJn(PJn(M)^.A)^.S, False)
      Else If (PJn(M)^.Fl And NF_COMPUTED) <> 0 Then
      Begin
        GenExpr(PJn(M)^.A);
        Op0(OP_TOPROPKEY);
      End
      Else Op1(OP_CONST, CgStr(PJn(PJn(M)^.A)^.S));
      If PJn(M)^.B <> 0 Then
      Begin
        If (Kind = PK_FIELD) And ((PJn(M)^.Fl And NF_COMPUTED) = 0) Then
          PJn(PJn(M)^.B)^.S2 := PJn(PJn(M)^.A)^.S;
        GenFunc(PJn(M)^.B, 0);
      End
      Else Op0(OP_UNDEF);
      Op1(OP_DEFFIELD, Fl);
    End;
    M := PJn(M)^.Nx;
  End;
  { nom interne de la classe }
  If PJn(C)^.S <> 0 Then
  Begin
    B := ScFindName(Cs, PJn(C)^.S);
    If B <> 0 Then
    Begin
      Op0(OP_OVER);
      GenSetBind(B, PJn(C)^.S, True);
      Op0(OP_POP);
    End;
  End;
  Op0(OP_INITCLASSFLD);
  Op0(OP_POP);
  ExitScope(Cs);
End;

{ programme : script (Kind = SC_SCRIPT) ou code de eval (SC_EVAL) }
Function CompileProgram(Prog, Sc : LongInt) : LongInt;
Var Save : TJxCg; B, D, N, I, K, Fl : LongInt; Strict, IsEval : Boolean; V : TJx;
Begin
  Save := Cg;
  Strict := PJsc(Sc)^.Strict;
  IsEval := PJsc(Sc)^.Kind = SC_EVAL;
  CgBegin(Prog, Sc);
  Cg.Strict := Strict;
  Cg.IsScript := Not IsEval; Cg.IsEval := IsEval;
  Fl := CF_SCRIPT;
  If Strict Then Fl := Fl Or CF_STRICT;
  If IsEval Then Fl := Fl Or CF_EVAL;
  Cg.CodeFl := Fl;
  CgAllocFunction(Sc);
  Cg.RetReg := NewReg;
  Cg.ComplReg := NewReg;
  Op0(OP_UNDEF);
  Op1(OP_PUTR, Cg.ComplReg);
  If PJsc(Sc)^.HasEnv Then Op1(OP_PUSHENV, PJsc(Sc)^.Desc);
  { declarations du niveau superieur : VALS [nom, genre, code] }
  N := 0;
  B := PJsc(Sc)^.Binds;
  While B <> 0 Do
  Begin
    If IsGlobalBind(B) Then Inc(N);
    B := PJbd(B)^.Next;
  End;
  If N > 0 Then
  Begin
    D := JxValsNew(3 * N);
    I := 0;
    B := PJsc(Sc)^.Binds;
    While B <> 0 Do
    Begin
      If IsGlobalBind(B) Then
      Begin
        JxStrV(JxValAt(D, 3 * I)^, PJbd(B)^.Name);
        Case PJbd(B)^.Kind Of
          BK_FUNC : K := 1;
          BK_LET : K := 2;
          BK_CONST : K := 3;
          BK_CLASS : K := 4;
        Else
          K := 0;
        End;
        JxNum(JxValAt(D, 3 * I + 1)^, K);
        If (K = 1) And (PJbd(B)^.Node <> 0) Then
        Begin
          V.K := JX_INTERNAL; V.N := 0; V.P := CompileFunction(PJbd(B)^.Node);
          JxValAt(D, 3 * I + 2)^ := V;
        End;
        Inc(I);
      End;
      B := PJbd(B)^.Next;
    End;
    If IsEval Then Op1(OP_EVALDECL, CgCell(D)) Else Op1(OP_GLOBALDECL, CgCell(D));
  End;
  GenInitLexRegs(Sc);
  GenHoistFuncs(Sc, BK_FUNC);
  GenHoistFuncs(Sc, BK_BLOCKFN);
  GenStmtList(PJn(Prog)^.A);
  Op1(OP_GETR, Cg.ComplReg);
  Op0(OP_RET);
  CompileProgram := CgFinish(0, 0, 0);
  Cg := Save;
End;

{ --- modules : compilation et metadonnees --- }
{ metadonnees : VALS [demandes, imports, exports locaux, exports indirects,
  exports etoile, await de premier niveau]
  demandes : specificateurs (chaines)
  imports : triplets (demande, nom importe ou indefini pour l'espace de noms, case)
  exports locaux : paires (nom exporte, case)
  exports indirects : triplets (nom exporte, demande, nom importe ou nul = espace)
  exports etoile : indices de demande }
Var CmReq, CmNReq : LongInt;

Function CmReqIdx(Spec : LongInt) : LongInt;
Var I : LongInt;
Begin
  For I := 0 To CmNReq - 1 Do
    If JxValAt(CmReq, I)^.P = Spec Then
    Begin
      CmReqIdx := I;
      Exit;
    End;
  If CmNReq >= JxValsCap(CmReq) Then
  Begin
    I := JxValsNew(CmNReq * 2 + 4);
    JxCopy(CmReq + 8, I + 8, CmNReq * 16);
    CmReq := I;
  End;
  JxStrV(JxValAt(CmReq, CmNReq)^, Spec);
  CmReqIdx := CmNReq;
  Inc(CmNReq);
End;

{ liste extensible de TJx (VALS, compteur en tete) }
Procedure CmPush(Var L : LongInt; Var V : TJx);
Var N, X : LongInt;
Begin
  N := Trunc(JxValAt(L, 0)^.N);
  If N + 2 > JxValsCap(L) Then
  Begin
    X := JxValsNew(JxValsCap(L) * 2 + 8);
    JxCopy(L + 8, X + 8, (N + 1) * 16);
    L := X;
  End;
  JxValAt(L, N + 1)^ := V;
  JxNum(JxValAt(L, 0)^, N + 1);
End;

Procedure CmPushNum(Var L : LongInt; D : Double);
Var V : TJx;
Begin
  JxNum(V, D);
  CmPush(L, V);
End;

Procedure CmPushStr(Var L : LongInt; S : LongInt);
Var V : TJx;
Begin
  If S = 0 Then JxNull(V) Else JxStrV(V, S);
  CmPush(L, V);
End;

Function CmNewList : LongInt;
Var L : LongInt;
Begin
  L := JxValsNew(8);
  JxNum(JxValAt(L, 0)^, 0);
  CmNewList := L;
End;

Function CmSlot(Sc, Name : LongInt) : LongInt;
Var B : LongInt;
Begin
  B := ScFind(Sc, Name);
  If B = 0 Then CmSlot := -1 Else CmSlot := PJbd(B)^.Slot;
End;

{ export local, ou indirect si le nom local est un import simple }
Procedure CmLocalExport(Sc, Prog, ExpName, Local : LongInt; Var LocE, IndE : LongInt);
Var B, L, Sp : LongInt;
Begin
  B := ScFind(Sc, Local);
  If (B <> 0) And ((PJbd(B)^.Kind = BK_IMPORT) Or (PJbd(B)^.Kind = BK_IMPNS)) Then
  Begin
    Sp := PJbd(B)^.Node;
    { retrouver la declaration d'import de ce specificateur }
    L := PJn(Prog)^.B;
    While L <> 0 Do
    Begin
      If PJn(L)^.T = N_IMPORT Then
      Begin
        B := PJn(L)^.A;
        While (B <> 0) And (B <> Sp) Do B := PJn(B)^.Nx;
        If B = Sp Then
        Begin
          CmPushStr(IndE, ExpName);
          CmPushNum(IndE, CmReqIdx(PJn(L)^.S));
          If PJn(Sp)^.Op = 1 Then CmPushStr(IndE, 0) Else CmPushStr(IndE, PJn(Sp)^.S);
          Exit;
        End;
      End;
      L := PJn(L)^.Nx;
    End;
    Exit;
  End;
  CmPushStr(LocE, ExpName);
  CmPushNum(LocE, CmSlot(Sc, Local));
End;

Function CompileModule(Prog, Sc : LongInt; Var Meta : LongInt) : LongInt;
Var Save : TJxCg; L, Sp, Imp, LocE, IndE, StarE, D, I, F : LongInt; V : TJx;
Begin
  Save := Cg;
  CgBegin(Prog, Sc);
  Cg.Strict := True;
  Cg.IsAsync := True;
  Cg.CodeFl := CF_STRICT Or CF_ASYNC Or CF_MODULE;
  CgAllocFunction(Sc);
  Cg.RetReg := NewReg;
  If PJsc(Sc)^.HasEnv Then Op1(OP_PUSHENV, PJsc(Sc)^.Desc);
  GenInitLexRegs(Sc);
  GenHoistFuncs(Sc, BK_FUNC);
  GenHoistFuncs(Sc, BK_BLOCKFN);
  Op0(OP_GENSTART);
  Op0(OP_MODPAUSE);
  Op0(OP_POP);
  GenStmtList(PJn(Prog)^.A);
  Op0(OP_UNDEF);
  Op0(OP_RET);
  CompileModule := CgFinish(0, 0, 0);
  Cg := Save;
  { metadonnees }
  CmReq := JxValsNew(8); CmNReq := 0;
  Imp := CmNewList; LocE := CmNewList; IndE := CmNewList; StarE := CmNewList;
  L := PJn(Prog)^.B;
  While L <> 0 Do
  Begin
    If PJn(L)^.T = N_IMPORT Then
    Begin
      I := CmReqIdx(PJn(L)^.S);
      Sp := PJn(L)^.A;
      While Sp <> 0 Do
      Begin
        CmPushNum(Imp, I);
        If PJn(Sp)^.Op = 1 Then CmPushStr(Imp, 0) Else CmPushStr(Imp, PJn(Sp)^.S);
        CmPushNum(Imp, CmSlot(Sc, PJn(Sp)^.S2));
        Sp := PJn(Sp)^.Nx;
      End;
    End
    Else If PJn(L)^.T = N_EXPORT Then
      Case PJn(L)^.Op Of
        EX_DECL :
          Begin
            D := PJn(L)^.A;
            If PJn(D)^.T = N_VAR Then
            Begin
              PsNNames := 0;
              Sp := PJn(D)^.A;
              While Sp <> 0 Do
              Begin
                CollectNames(PJn(Sp)^.A);
                Sp := PJn(Sp)^.Nx;
              End;
              For I := 0 To PsNNames - 1 Do
              Begin
                CmPushStr(LocE, PsNames[I]);
                CmPushNum(LocE, CmSlot(Sc, PsNames[I]));
              End;
            End
            Else
            Begin
              F := PJn(PJn(D)^.A)^.S;
              CmPushStr(LocE, F);
              CmPushNum(LocE, CmSlot(Sc, F));
            End;
          End;
        EX_DFLTDECL :
          Begin
            CmPushStr(LocE, JxAtomP('default'));
            CmPushNum(LocE, CmSlot(Sc, PJn(PJn(PJn(L)^.A)^.A)^.S));
          End;
        EX_DFLTEXPR :
          Begin
            CmPushStr(LocE, JxAtomP('default'));
            CmPushNum(LocE, CmSlot(Sc, ScStarDefault));
          End;
        EX_NAMED :
          Begin
            Sp := PJn(L)^.A;
            While Sp <> 0 Do
            Begin
              CmLocalExport(Sc, Prog, PJn(Sp)^.S2, PJn(Sp)^.S, LocE, IndE);
              Sp := PJn(Sp)^.Nx;
            End;
          End;
        EX_FROM :
          Begin
            I := CmReqIdx(PJn(L)^.S);
            Sp := PJn(L)^.A;
            While Sp <> 0 Do
            Begin
              CmPushStr(IndE, PJn(Sp)^.S2);
              CmPushNum(IndE, I);
              CmPushStr(IndE, PJn(Sp)^.S);
              Sp := PJn(Sp)^.Nx;
            End;
          End;
        EX_STAR :
          Begin
            I := CmReqIdx(PJn(L)^.S);
            If PJn(L)^.S2 <> 0 Then
            Begin
              CmPushStr(IndE, PJn(L)^.S2);
              CmPushNum(IndE, I);
              CmPushStr(IndE, 0);
            End
            Else CmPushNum(StarE, I);
          End;
      End;
    L := PJn(L)^.Nx;
  End;
  Meta := JxValsNew(6);
  V.K := JX_INTERNAL; V.N := 0;
  V.P := CmReq; V.N := CmNReq; JxValAt(Meta, 0)^ := V; V.N := 0;
  V.P := Imp; JxValAt(Meta, 1)^ := V;
  V.P := LocE; JxValAt(Meta, 2)^ := V;
  V.P := IndE; JxValAt(Meta, 3)^ := V;
  V.P := StarE; JxValAt(Meta, 4)^ := V;
  JxBool(JxValAt(Meta, 5)^, (PJn(Prog)^.Op And FN_TLA) <> 0);
End;
