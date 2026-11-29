{ ==================================================================== }
{ Moteur Jx : production du bytecode (motifs, instructions, fonctions,  }
{ classes, programmes)                                                  }
{ ==================================================================== }

Procedure GenStmt(N : LongInt); Forward;
Procedure GenStmtList(L : LongInt); Forward;
Function CompileFunction(F : LongInt) : LongInt; Forward;

{ --- motifs : la valeur au sommet est consommee --- }

{ gestionnaire de fermeture d'iterateur (destructuration, for-of) :
  [iter, next, exception] -> ferme sans erreur, relance }

Function PatTargetName(P : LongInt) : LongInt;
Begin
  If (P <> 0) And (PJn(P)^.T = N_IDENT) Then PatTargetName := PJn(P)^.S Else PatTargetName := 0;
  If (P <> 0) And (PJn(P)^.T = N_IDENT) And (PJn(P)^.S = ScStarDefault) And (ScStarDefault <> 0) Then
    PatTargetName := JxAtomP('default');
End;

Procedure GenPatternAssign(P : LongInt; Init : Boolean);
Var E, J, St, Dp, KeysR, R, J2 : LongInt; HasRest : Boolean;
Begin
  If (P = 0) Or LxErr Then
  Begin
    Op0(OP_POP);
    Exit;
  End;
  Case PJn(P)^.T Of
    N_IDENT :
      Begin
        GenStoreIdent(P, Init);
        Op0(OP_POP);
      End;
    N_MEMBER :
      Begin
        GenExpr(PJn(P)^.A);
        Op0(OP_SWAP);
        Op1(OP_SETP, CgStr(PJn(P)^.S));
        Op0(OP_POP);
      End;
    N_INDEX :
      Begin
        GenExpr(PJn(P)^.A);
        GenExpr(PJn(P)^.B);
        Op0(OP_ROT3);
        Op0(OP_SETI);
        Op0(OP_POP);
      End;
    N_PRIVMEMBER :
      Begin
        GenExpr(PJn(P)^.A);
        Op0(OP_SWAP);
        GenGetBind(PJn(P)^.X, PJn(P)^.S, False);
        Op0(OP_SETPRIV);
        Op0(OP_POP);
      End;
    N_SUPERMEMBER :
      Begin
        If (PJn(P)^.Fl And NF_COMPUTED) <> 0 Then
        Begin
          GenExpr(PJn(P)^.A);
          Op0(OP_TOPROPKEY);
        End
        Else Op1(OP_CONST, CgStr(PJn(P)^.S));
        Op0(OP_SWAP);
        Op0(OP_SETSUPERI);
        Op0(OP_POP);
      End;
    N_DEFAULT :
      Begin
        J := OpJ(OP_JNUNDEF);
        Op0(OP_POP);
        GenNamed(PJn(P)^.B, PatTargetName(PJn(P)^.A));
        Patch(J);
        GenPatternAssign(PJn(P)^.A, Init);
      End;
    N_ARRPAT :
      Begin
        Op0(OP_GETITER);
        St := Cg.Len; Dp := Cg.Depth;
        E := PJn(P)^.A;
        While E <> 0 Do
        Begin
          If PJn(E)^.T = N_HOLE Then
          Begin
            Op0(OP_ITERVAL);
            Op0(OP_POP);
          End
          Else If PJn(E)^.T = N_REST Then
          Begin
            Op0(OP_ITERREST);
            GenPatternAssign(PJn(E)^.A, Init);
          End
          Else
          Begin
            Op0(OP_ITERVAL);
            GenPatternAssign(E, Init);
          End;
          E := PJn(E)^.Nx;
        End;
        J := OpJ(OP_JMP);
        { exception pendant la destructuration : fermer l'iterateur }
        CgHandler(St, Cg.Len, Cg.Len, Dp);
        Cg.Depth := Dp + 1;
        R := NewReg;
        Op1(OP_PUTR, R);
        Op1(OP_ITERCLOSE, 1);
        Op1(OP_GETR, R);
        Op0(OP_THROW);
        Cg.Depth := Dp;
        Patch(J);
        Op0(OP_ITERDONE);
      End;
    N_OBJPAT :
      Begin
        Op0(OP_TOOBJ);
        HasRest := False;
        E := PJn(P)^.A;
        While E <> 0 Do
        Begin
          If PJn(E)^.T = N_REST Then HasRest := True;
          E := PJn(E)^.Nx;
        End;
        KeysR := -1;
        If HasRest Then
        Begin
          KeysR := NewReg;
          Op1(OP_NEWARR, 0);
          Op1(OP_PUTR, KeysR);
        End;
        E := PJn(P)^.A;
        While E <> 0 Do
        Begin
          If PJn(E)^.T = N_REST Then
          Begin
            Op0(OP_DUP);
            Op1(OP_GETR, KeysR);
            Op0(OP_OBJREST);
            GenPatternAssign(PJn(E)^.A, Init);
          End
          Else
          Begin
            Op0(OP_DUP);
            If (PJn(E)^.Fl And NF_COMPUTED) <> 0 Then
            Begin
              GenExpr(PJn(E)^.A);
              Op0(OP_TOPROPKEY);
              If HasRest Then
              Begin
                Op0(OP_DUP);
                Op1(OP_GETR, KeysR);
                Op0(OP_SWAP);
                Op0(OP_ARRPUSH);
                Op0(OP_POP);
              End;
              Op0(OP_GETI);
            End
            Else
            Begin
              If HasRest Then
              Begin
                Op1(OP_GETR, KeysR);
                Op1(OP_CONST, CgStr(PJn(PJn(E)^.A)^.S));
                Op0(OP_ARRPUSH);
                Op0(OP_POP);
              End;
              Op1(OP_GETP, CgStr(PJn(PJn(E)^.A)^.S));
            End;
            GenPatternAssign(PJn(E)^.B, Init);
          End;
          E := PJn(E)^.Nx;
        End;
        Op0(OP_POP);
      End;
  Else
    CgError('Invalid destructuring target', P);
    Op0(OP_POP);
  End;
End;

{ --- portees --- }

Procedure GenInitLexRegs(S : LongInt);
Var B : LongInt;
Begin
  B := PJsc(S)^.Binds;
  While B <> 0 Do
  Begin
    If (PJbd(B)^.Reg >= 0) And NeedsTdz(B) And Not IsGlobalBind(B) And (PJbd(B)^.Kind <> BK_THIS) Then
    Begin
      Op0(OP_EMPTY);
      Op1(OP_PUTR, PJbd(B)^.Reg);
    End;
    B := PJbd(B)^.Next;
  End;
End;

{ fonctions declarees dans un bloc (hissees a l'entree) }
Procedure GenHoistFuncs(S : LongInt; Kind : LongInt);
Var B : LongInt;
Begin
  B := PJsc(S)^.Binds;
  While B <> 0 Do
  Begin
    If (PJbd(B)^.Kind = Kind) And (PJbd(B)^.Node <> 0) And (PJn(PJbd(B)^.Node)^.T = N_FUNC) And
       Not IsGlobalBind(B) Then
    Begin
      GenFunc(PJbd(B)^.Node, 0);
      GenSetBind(B, PJbd(B)^.Name, True);
      Op0(OP_POP);
    End;
    B := PJbd(B)^.Next;
  End;
End;

Procedure EnterScope(S : LongInt);
Begin
  If S = 0 Then Exit;
  Cg.Scope := S;
  If PJsc(S)^.HasEnv Then
  Begin
    Op1(OP_PUSHENV, PJsc(S)^.Desc);
    CtPush(CT_SCOPE);
  End;
  GenInitLexRegs(S);
  GenHoistFuncs(S, BK_BLOCKFN);
End;

Procedure ExitScope(S : LongInt);
Begin
  If S = 0 Then Exit;
  If PJsc(S)^.HasEnv Then
  Begin
    Op0(OP_POPENV);
    CtPop;
  End;
  Cg.Scope := PJsc(S)^.Parent;
End;

{ --- sauts sortants (break, continue, return) --- }
Procedure GenJumpOut(Tgt, Mode : LongInt);
Var I, D, C, J, Lo : LongInt; NeedReg : Boolean;
Begin
  D := Cg.Depth;
  If Mode = JM_RET Then Lo := Cg.CtBase Else Lo := Tgt + 1;
  { continue : l'entree d'iteration de la boucle cible reste en place }
  If (Mode = JM_CONT) And (Lo < Cg.NCtl) And (CtKind[Lo] In [CT_FORIN, CT_FOROF, CT_FORAWAIT]) Then Inc(Lo);
  If Mode = JM_RET Then
  Begin
    NeedReg := False;
    For I := Cg.NCtl - 1 DownTo Lo Do
      If CtKind[I] In [CT_FORIN, CT_FOROF, CT_FINALLY, CT_FORAWAIT] Then NeedReg := True;
    If NeedReg Then Op1(OP_PUTR, Cg.RetReg);
  End;
  For I := Cg.NCtl - 1 DownTo Lo Do
  Begin
    Case CtKind[I] Of
      CT_SCOPE : If Mode <> JM_RET Then Op0(OP_POPENV);
      CT_FORIN : Op0(OP_POP);
      CT_FOROF : Op1(OP_ITERCLOSE, 0);
      CT_FORAWAIT :
        Begin
          J := OpJ(OP_ITERRETCALL);
          Op0(OP_AWAIT);
          Op0(OP_CHKOBJ);
          Op0(OP_POP);
          Patch(J);
        End;
      CT_FINALLY :
        Begin
          C := CtNComp[I];
          If C < 16 Then
          Begin
            CtCompCode[I, C] := C + 3; CtCompTgt[I, C] := Tgt; CtCompMode[I, C] := Mode;
            CtNComp[I] := C + 1;
          End;
          Op1(OP_INT, C + 3);
          Op1(OP_PUTR, CtKindReg[I]);
          J := OpJ(OP_JMP);
          JList(CtFinJmp[I], J);
          Cg.Depth := D;
          Exit;
        End;
    End;
  End;
  If Mode = JM_RET Then
  Begin
    If NeedReg Then Op1(OP_GETR, Cg.RetReg);
    If Cg.Derived Then
    Begin
      If (Cg.Fs <> 0) And (PJsc(Cg.Fs)^.ThisB <> 0) Then
      Begin
        GenGetBind(PJsc(Cg.Fs)^.ThisB, JxAt[A_THIS], False);
      End
      Else Op0(OP_THIS);
      Op0(OP_DERIVEDRET);
    End
    Else Op0(OP_RET);
  End
  Else If Mode = JM_BREAK Then
  Begin
    J := OpJ(OP_JMP);
    JList(CtBreak[Tgt], J);
  End
  Else
  Begin
    If CtContPc[Tgt] >= 0 Then OpJmpTo(OP_JMP, CtContPc[Tgt])
    Else
    Begin
      J := OpJ(OP_JMP);
      JList(CtCont[Tgt], J);
    End;
  End;
  Cg.Depth := D;
End;

{ cible de boucle avec les etiquettes en attente }
Function PushLoop(IsLoop : Boolean) : LongInt;
Var T, I : LongInt;
Begin
  T := CtPush(CT_TARGET);
  CtIsLoop[T] := IsLoop;
  For I := 0 To CgNPend - 1 Do
    If Cg.NLab < 256 Then
    Begin
      CgLabA[Cg.NLab] := CgPendLab[I]; CgLabT[Cg.NLab] := T;
      Inc(Cg.NLab);
    End;
  CgNPend := 0;
  PushLoop := T;
End;

Procedure PopLoop(T : LongInt);
Begin
  JListPatch(CtBreak[T], Cg.Len);
  CtPop;
End;

{ sous-instruction : bloc implicite d'une fonction (annexe B) }
Procedure GenSub(N : LongInt);
Begin
  If N = 0 Then Exit;
  If (PJn(N)^.X <> 0) And (PJn(N)^.T <> N_BLOCK) And (PJn(N)^.T <> N_FOR) And (PJn(N)^.T <> N_FORIN) And
     (PJn(N)^.T <> N_FOROF) And (PJn(N)^.T <> N_SWITCH) And (PJn(N)^.T <> N_TRY) And (PJn(N)^.T <> N_WITH) Then
  Begin
    EnterScope(PJn(N)^.X);
    GenStmt(N);
    ExitScope(PJn(N)^.X);
  End
  Else GenStmt(N);
End;

Procedure ComplUndef;
Begin
  If Cg.ComplReg >= 0 Then
  Begin
    Op0(OP_UNDEF);
    Op1(OP_PUTR, Cg.ComplReg);
  End;
End;

Procedure GenVarDecl(N : LongInt);
Var D, T : LongInt; Init : Boolean;
Begin
  Init := PJn(N)^.Op > 0;
  D := PJn(N)^.A;
  While D <> 0 Do
  Begin
    T := PJn(D)^.A;
    If PJn(D)^.B <> 0 Then
    Begin
      GenNamed(PJn(D)^.B, PatTargetName(T));
      GenPatternAssign(T, Init);
    End
    Else If Init Then
    Begin
      Op0(OP_UNDEF);
      GenPatternAssign(T, True);
    End;
    D := PJn(D)^.Nx;
  End;
End;

Procedure GenFor(N : LongInt);
Var S, T, Top, J, Init : LongInt;
Begin
  ComplUndef;
  S := PJn(N)^.X;
  Init := PJn(N)^.A;
  If S <> 0 Then EnterScope(S);
  If Init <> 0 Then
  Begin
    If PJn(Init)^.T = N_VAR Then GenVarDecl(Init)
    Else
    Begin
      GenExpr(Init);
      Op0(OP_POP);
    End;
  End;
  If (S <> 0) And PJsc(S)^.HasEnv Then Op0(OP_COPYENV);
  T := PushLoop(True);
  Top := Cg.Len;
  J := -1;
  If PJn(N)^.B <> 0 Then
  Begin
    GenExpr(PJn(N)^.B);
    J := OpJ(OP_JF);
  End;
  GenSub(PJn(N)^.D);
  JListPatch(CtCont[T], Cg.Len);
  If (S <> 0) And PJsc(S)^.HasEnv Then Op0(OP_COPYENV);
  If PJn(N)^.C <> 0 Then
  Begin
    GenExpr(PJn(N)^.C);
    Op0(OP_POP);
  End;
  OpJmpTo(OP_JMP, Top);
  Patch(J);
  PopLoop(T);
  If S <> 0 Then ExitScope(S);
End;

{ cible d'un for-in / for-of : valeur au sommet consommee }
Procedure GenForTarget(N : LongInt);
Var L : LongInt;
Begin
  L := PJn(N)^.A;
  If PJn(L)^.T = N_VAR Then
    GenPatternAssign(PJn(PJn(L)^.A)^.A, PJn(L)^.Op > 0)
  Else GenPatternAssign(L, False);
End;

Procedure GenForIn(N : LongInt);
Var S, T, Top, J, St, D, L : LongInt; Lex : Boolean;
Begin
  ComplUndef;
  S := PJn(N)^.X;
  L := PJn(N)^.A;
  Lex := (S <> 0);
  { for (var x = init in o) : annexe B }
  If (PJn(L)^.T = N_VAR) And (PJn(PJn(L)^.A)^.B <> 0) Then
  Begin
    GenNamed(PJn(PJn(L)^.A)^.B, PatTargetName(PJn(PJn(L)^.A)^.A));
    GenPatternAssign(PJn(PJn(L)^.A)^.A, False);
  End;
  { la droite est evaluee avec les noms lexicaux en TDZ }
  If Lex Then EnterScope(S);
  GenExpr(PJn(N)^.B);
  If Lex Then ExitScope(S);
  If PJn(N)^.T = N_FORIN Then Op0(OP_FORINSTART)
  Else If (PJn(N)^.Fl And NF_AWAIT) <> 0 Then Op0(OP_ASYNCITER)
  Else Op0(OP_GETITER);
  D := Cg.Depth;
  T := PushLoop(True);
  If PJn(N)^.T = N_FORIN Then CtKind[CtPush(CT_FORIN)] := CT_FORIN
  Else If (PJn(N)^.Fl And NF_AWAIT) <> 0 Then CtKind[CtPush(CT_FORAWAIT)] := CT_FORAWAIT
  Else CtKind[CtPush(CT_FOROF)] := CT_FOROF;
  { la cible "continue" est sous l'entree d'iteration }
  Top := Cg.Len;
  CtContPc[T] := Top;
  If PJn(N)^.T = N_FORIN Then J := OpJ(OP_FORINNEXT)
  Else If (PJn(N)^.Fl And NF_AWAIT) <> 0 Then
  Begin
    { for await : next(), await, verification, done }
    Op0(OP_ITERNEXT);
    Op0(OP_AWAIT);
    Op0(OP_CHKOBJ);
    J := OpJ(OP_ITERDONEJ);
  End
  Else J := OpJ(OP_ITERSTEP);
  St := Cg.Len;
  If Lex Then EnterScope(S);
  GenForTarget(N);
  GenSub(PJn(N)^.D);
  If Lex Then ExitScope(S);
  OpJmpTo(OP_JMP, Top);
  If PJn(N)^.T <> N_FORIN Then
  Begin
    { exception dans le corps : fermer l'iterateur (sans erreur) }
    CgHandler(St, Cg.Len, Cg.Len, D);
    Cg.Depth := D + 1;
    L := NewReg;
    Op1(OP_PUTR, L);
    If (PJn(N)^.Fl And NF_AWAIT) <> 0 Then Op1(OP_ITERCLOSE, 3) Else Op1(OP_ITERCLOSE, 1);
    Op1(OP_GETR, L);
    Op0(OP_THROW);
  End;
  Cg.Depth := D;
  Patch(J);
  CtPop;
  { fin normale : l'iteration est retiree par ITERSTEP / FORINNEXT }
  If PJn(N)^.T = N_FORIN Then Cg.Depth := D - 1 Else Cg.Depth := D - 2;
  JListPatch(CtBreak[T], Cg.Len);
  CtPop;
End;

Procedure GenSwitch(N : LongInt);
Var S, R, C, T, I, NC, J, Def : LongInt; Js : Array[0..255] Of LongInt;
Begin
  ComplUndef;
  GenExpr(PJn(N)^.A);
  R := NewReg;
  Op1(OP_PUTR, R);
  S := PJn(N)^.X;
  EnterScope(S);
  T := PushLoop(False);
  CtIsLoop[T] := False;
  CtIsSwitch[T] := True;
  C := PJn(N)^.B; NC := 0; Def := -1;
  While C <> 0 Do
  Begin
    If PJn(C)^.Fl = 0 Then
    Begin
      Op1(OP_GETR, R);
      GenExpr(PJn(C)^.A);
      Op0(OP_SEQ);
      If NC < 256 Then Js[NC] := OpJ(OP_JT);
    End
    Else
    Begin
      Def := NC;
      Js[NC] := -1;
    End;
    Inc(NC);
    C := PJn(C)^.Nx;
  End;
  J := OpJ(OP_JMP);
  C := PJn(N)^.B; I := 0;
  While C <> 0 Do
  Begin
    If I = Def Then Patch(J)
    Else If I < 256 Then Patch(Js[I]);
    GenStmtList(PJn(C)^.B);
    Inc(I);
    C := PJn(C)^.Nx;
  End;
  If Def < 0 Then Patch(J);
  PopLoop(T);
  ExitScope(S);
End;

Procedure GenTry(N : LongInt);
Var REnv, Fi, St, Dp, J1, H, J2, I, C, Lc, S, Save, NCtl0 : LongInt; HasFin, HasCatch : Boolean;
Begin
  ComplUndef;
  HasFin := PJn(N)^.D <> 0;
  HasCatch := PJn(N)^.Fl <> 0;
  REnv := NewReg;
  Op1(OP_SAVEENV, REnv);
  Fi := -1;
  If HasFin Then
  Begin
    Fi := CtPush(CT_FINALLY);
    CtKindReg[Fi] := NewReg; CtValReg[Fi] := NewReg;
  End;
  St := Cg.Len; Dp := Cg.Depth;
  NCtl0 := Cg.NCtl;
  GenStmt(PJn(N)^.A);
  If HasCatch Then
  Begin
    J1 := OpJ(OP_JMP);
    CgHandler(St, J1 - 1, Cg.Len, Dp);
    Cg.Depth := Dp + 1;
    Op1(OP_LOADENV, REnv);
    S := PJn(N)^.X;
    EnterScope(S);
    If PJn(N)^.B <> 0 Then GenPatternAssign(PJn(N)^.B, True) Else Op0(OP_POP);
    GenStmt(PJn(N)^.C);
    ExitScope(S);
    Patch(J1);
  End;
  If HasFin Then
  Begin
    Op1(OP_INT, 0);
    Op1(OP_PUTR, CtKindReg[Fi]);
    J2 := OpJ(OP_JMP);
    CgHandler(St, J2 - 1, Cg.Len, Dp);
    Cg.Depth := Dp + 1;
    Op1(OP_LOADENV, REnv);
    Op1(OP_PUTR, CtValReg[Fi]);
    Op1(OP_INT, 1);
    Op1(OP_PUTR, CtKindReg[Fi]);
    Patch(J2);
    JListPatch(CtFinJmp[Fi], Cg.Len);
    { le finally s'execute hors de sa propre entree }
    Save := Fi;
    Cg.NCtl := Fi;
    While (Cg.NLab > 0) And (CgLabT[Cg.NLab - 1] >= Cg.NCtl) Do Dec(Cg.NLab);
    GenStmt(PJn(N)^.D);
    { reprise de la completion }
    Op1(OP_GETR, CtKindReg[Save]);
    Op1(OP_INT, 1);
    Op0(OP_SEQ);
    Lc := OpJ(OP_JF);
    Op1(OP_GETR, CtValReg[Save]);
    Op0(OP_THROW);
    Patch(Lc);
    For I := 0 To CtNComp[Save] - 1 Do
    Begin
      Op1(OP_GETR, CtKindReg[Save]);
      Op1(OP_INT, CtCompCode[Save, I]);
      Op0(OP_SEQ);
      Lc := OpJ(OP_JF);
      If CtCompMode[Save, I] = JM_RET Then
      Begin
        Op1(OP_GETR, Cg.RetReg);
        GenJumpOut(-1, JM_RET);
        Cg.Depth := Cg.Depth - 1;
      End
      Else GenJumpOut(CtCompTgt[Save, I], CtCompMode[Save, I]);
      Patch(Lc);
    End;
  End;
End;

Procedure GenReturn(N : LongInt);
Begin
  If PJn(N)^.A <> 0 Then GenExpr(PJn(N)^.A) Else Op0(OP_UNDEF);
  If Cg.IsAsync And Cg.IsGen And (PJn(N)^.A <> 0) Then Op0(OP_AWAIT);
  GenJumpOut(-1, JM_RET);
  Cg.Depth := Cg.Depth - 1;
End;

Procedure GenStmt(N : LongInt);
Var T, J, J2, Top, B, A : LongInt;
Begin
  If (N = 0) Or LxErr Then Exit;
  CgLine(N);
  Case PJn(N)^.T Of
    N_EXPRSTMT :
      Begin
        GenExpr(PJn(N)^.A);
        If Cg.ComplReg >= 0 Then Op1(OP_PUTR, Cg.ComplReg) Else Op0(OP_POP);
      End;
    N_VAR : GenVarDecl(N);
    N_EMPTY, N_DEBUGGER : ;
    N_FUNCDECL :
      Begin
        { annexe B : copie dans la var de la fonction }
        A := PJn(N)^.A;
        B := ScFindName(Cg.Scope, PJn(A)^.S);
        If (B <> 0) And (PJbd(B)^.Kind = BK_BLOCKFN) And (PJbd(B)^.Annex <> 0) Then
        Begin
          GenGetBind(B, PJbd(B)^.Name, False);
          GenSetBind(PJbd(B)^.Annex, PJbd(B)^.Name, False);
          Op0(OP_POP);
        End;
      End;
    N_CLASSDECL :
      Begin
        A := PJn(N)^.A;
        GenClass(A, PJn(A)^.S, False);
        B := ScFindName(Cg.Scope, PJn(A)^.S);
        If B <> 0 Then GenSetBind(B, PJn(A)^.S, True)
        Else
        Begin
          { classe globale : declaration lexicale du script }
          Op1(OP_DECLVAR, CgStr(PJn(A)^.S));
        End;
        Op0(OP_POP);
      End;
    N_RETURN : GenReturn(N);
    N_IF :
      Begin
        ComplUndef;
        GenExpr(PJn(N)^.A);
        J := OpJ(OP_JF);
        GenSub(PJn(N)^.B);
        If PJn(N)^.C <> 0 Then
        Begin
          J2 := OpJ(OP_JMP);
          Patch(J);
          GenSub(PJn(N)^.C);
          Patch(J2);
        End
        Else Patch(J);
      End;
    N_BLOCK :
      Begin
        If CgNPend > 0 Then
        Begin
          T := PushLoop(False);
          CtCont[T] := -2;
          EnterScope(PJn(N)^.X);
          GenStmtList(PJn(N)^.A);
          ExitScope(PJn(N)^.X);
          PopLoop(T);
        End
        Else
        Begin
          EnterScope(PJn(N)^.X);
          GenStmtList(PJn(N)^.A);
          ExitScope(PJn(N)^.X);
        End;
      End;
    N_FOR : GenFor(N);
    N_FORIN, N_FOROF : GenForIn(N);
    N_WHILE :
      Begin
        ComplUndef;
        T := PushLoop(True);
        Top := Cg.Len;
        CtContPc[T] := Top;
        GenExpr(PJn(N)^.A);
        J := OpJ(OP_JF);
        GenSub(PJn(N)^.B);
        OpJmpTo(OP_JMP, Top);
        Patch(J);
        PopLoop(T);
      End;
    N_DOWHILE :
      Begin
        ComplUndef;
        T := PushLoop(True);
        Top := Cg.Len;
        GenSub(PJn(N)^.B);
        JListPatch(CtCont[T], Cg.Len);
        GenExpr(PJn(N)^.A);
        OpJmpTo(OP_JT, Top);
        PopLoop(T);
      End;
    N_BREAK, N_CONTINUE :
      Begin
        T := CtFindTarget(PJn(N)^.S, PJn(N)^.T = N_CONTINUE);
        If T < 0 Then CgError('Illegal break or continue', N)
        Else If PJn(N)^.T = N_BREAK Then GenJumpOut(T, JM_BREAK)
        Else GenJumpOut(T, JM_CONT);
      End;
    N_THROW :
      Begin
        GenExpr(PJn(N)^.A);
        Op0(OP_THROW);
      End;
    N_TRY : GenTry(N);
    N_SWITCH : GenSwitch(N);
    N_LABEL :
      Begin
        If CgNPend < 32 Then
        Begin
          CgPendLab[CgNPend] := PJn(N)^.S;
          Inc(CgNPend);
        End;
        A := PJn(N)^.A;
        If (A <> 0) And (PJn(A)^.T In [N_FOR, N_FORIN, N_FOROF, N_WHILE, N_DOWHILE, N_LABEL]) Then
        Begin
          If PJn(N)^.X <> 0 Then
          Begin
            EnterScope(PJn(N)^.X);
            GenStmt(A);
            ExitScope(PJn(N)^.X);
          End
          Else GenStmt(A);
        End
        Else
        Begin
          { etiquette d'une instruction quelconque : break seulement }
          T := PushLoop(False);
          CtCont[T] := -2;
          If PJn(N)^.X <> 0 Then
          Begin
            EnterScope(PJn(N)^.X);
            GenStmt(A);
            ExitScope(PJn(N)^.X);
          End
          Else GenStmt(A);
          PopLoop(T);
        End;
        CgNPend := 0;
      End;
    N_WITH :
      Begin
        ComplUndef;
        GenExpr(PJn(N)^.A);
        Op0(OP_PUSHWITH);
        CtPush(CT_SCOPE);
        Cg.Scope := PJn(N)^.X;
        GenStmt(PJn(N)^.B);
        Cg.Scope := PJsc(PJn(N)^.X)^.Parent;
        Op0(OP_POPENV);
        CtPop;
      End;
  Else
    CgError('Unsupported statement', N);
  End;
  CgNPend := 0;
End;

Procedure GenStmtList(L : LongInt);
Begin
  While (L <> 0) And Not LxErr Do
  Begin
    GenStmt(L);
    L := PJn(L)^.Nx;
  End;
End;

{ --- generateurs et async --- }
Procedure GenYield(N : LongInt);
Var J, R, Rm, L, Ldone, Lret, J2, D : LongInt;
Begin
  If (PJn(N)^.Fl And NF_DELEGATE) <> 0 Then
  Begin
    GenExpr(PJn(N)^.A);
    If Cg.IsAsync Then Op0(OP_ASYNCITER) Else Op0(OP_GETITER);
    Rm := NewReg;
    Op1(OP_INT, 0); Op1(OP_PUTR, Rm);
    Op0(OP_UNDEF);
    D := Cg.Depth;
    L := Cg.Len;
    { [iter, next, recu] -> [iter, next, resultat interne] }
    CgW(OP_YSCALL); CgW(Rm); Lret := Cg.Len; CgW(-1);
    If Cg.IsAsync Then Op0(OP_AWAIT);
    Op0(OP_CHKOBJ);
    Op0(OP_DUP);
    Op1(OP_GETP, CgStr(JxAt[A_DONE]));
    Ldone := OpJ(OP_JT);
    If Cg.IsAsync Then Op1(OP_GETP, CgStr(JxAt[A_VALUE]));
    { suspension : reprise -> [iter, next, valeur, mode] }
    Op0(OP_YIELDRAW);
    CgAdj(2);
    Op1(OP_PUTR, Rm);
    OpJmpTo(OP_JMP, L);
    Cg.Depth := D;
    Patch(Ldone);
    Op1(OP_GETP, CgStr(JxAt[A_VALUE]));
    Op1(OP_GETR, Rm);
    Op1(OP_INT, 2);
    Op0(OP_SEQ);
    J := OpJ(OP_JT);
    Op0(OP_ROT3); Op0(OP_POP); Op0(OP_POP);
    J2 := OpJ(OP_JMP);
    { retour force : [iter, next, valeur] -> return valeur }
    Cg.Depth := D;
    Patch(J);
    PatchTo(Lret, Cg.Len);
    Op0(OP_ROT3); Op0(OP_POP); Op0(OP_POP);
    If Cg.IsAsync Then Op0(OP_AWAIT);
    GenJumpOut(-1, JM_RET);
    Cg.Depth := D - 2;
    Patch(J2);
    Exit;
  End;
  If PJn(N)^.A <> 0 Then GenExpr(PJn(N)^.A) Else Op0(OP_UNDEF);
  If Cg.IsAsync Then Op0(OP_AWAIT);
  CgW(OP_YIELD);
  J := Cg.Len;
  CgW(-1);
  R := OpJ(OP_JMP);
  PatchTo(J, Cg.Len);
  { reprise par return() : comme une instruction return a cet endroit }
  If Cg.IsAsync Then Op0(OP_AWAIT);
  GenJumpOut(-1, JM_RET);
  Patch(R);
End;

Procedure GenAwait(N : LongInt);
Begin
  GenExpr(PJn(N)^.A);
  Op0(OP_AWAIT);
End;
