{ ==================================================================== }
{ Moteur Jx : objet RegExp et methodes                                   }
{ ==================================================================== }

Var JxNatRxIterNext : LongInt;

{ SpeciesConstructor(O, defaut) }
Function JxSpeciesCtor(O, DefI : LongInt; Var C : TJx) : Boolean;
Var S : TJx;
Begin
  JxSpeciesCtor := False;
  If Not JxGet(O, JxAt[A_CONSTRUCTOR], C) Then Exit;
  If C.K = JX_UNDEF Then
  Begin
    JxObjV(C, JxIntr[DefI]);
    JxSpeciesCtor := True;
    Exit;
  End;
  If C.K <> JX_OBJ Then
  Begin
    JxThrowType('object.constructor is not an object');
    Exit;
  End;
  If Not JxGet(C.P, JxWks[JW_SPECIES], S) Then Exit;
  If (S.K = JX_UNDEF) Or (S.K = JX_NULL) Then JxObjV(C, JxIntr[DefI])
  Else If JxIsCtor(S) Then C := S
  Else
  Begin
    JxThrowType('object.constructor[Symbol.species] is not a constructor');
    Exit;
  End;
  JxSpeciesCtor := True;
End;

Function JxRxProg(O : LongInt) : LongInt;
Begin
  If JxSlot(O, 0)^.K <> JX_INTERNAL Then JxRxProg := 0
  Else JxRxProg := JxValAt(JxSlot(O, 0)^.P, 0)^.P;
End;

Function JxRxNames(O : LongInt) : LongInt;
Begin
  JxRxNames := JxValAt(JxSlot(O, 0)^.P, 1)^.P;
End;

Function JxRxFlags(O : LongInt) : LongInt;
Begin
  If JxRxProg(O) = 0 Then JxRxFlags := 0 Else JxRxFlags := PJxL(JxRxProg(O) + 8)^;
End;

{ RegExpInitialize }
Function JxRxInit(O : LongInt; Var P, F : TJx) : Boolean;
Var Ps, Fs, Prog, V : LongInt; Z : TJx;
Begin
  JxRxInit := False;
  If P.K = JX_UNDEF Then Ps := JxAt[A_EMPTY]
  Else If Not JxToStr(P, Ps) Then Exit;
  If F.K = JX_UNDEF Then Fs := JxAt[A_EMPTY]
  Else If Not JxToStr(F, Fs) Then Exit;
  Prog := RxCompile(Ps, Fs);
  If Prog = 0 Then
  Begin
    JxThrowSyntax(RxErrMsg);
    Exit;
  End;
  V := JxValsNew(2);
  JxValAt(V, 0)^.K := JX_INTERNAL; JxValAt(V, 0)^.P := Prog;
  If RxNamedSeen Then
  Begin
    JxValAt(V, 1)^.K := JX_INTERNAL; JxValAt(V, 1)^.P := RxNames;
  End;
  JxSlot(O, 0)^.K := JX_INTERNAL; JxSlot(O, 0)^.P := V;
  JxStrV(JxSlot(O, 1)^, Ps);
  JxStrV(JxSlot(O, 2)^, Fs);
  JxNum(Z, 0);
  If Not JxSetOrThrow(O, JxAt[A_LASTINDEX], Z) Then Exit;
  JxRxInit := True;
End;

Function JxRxAlloc(Var NT : TJx) : LongInt;
Var O : LongInt; Z : TJx;
Begin
  O := JxCreateFromCtor(NT, JC_REGEXP, JI_REGEXPPROTO);
  JxRxAlloc := O;
  If JxExc Then Exit;
  JxNum(Z, 0);
  JxPropAdd(O, JxAt[A_LASTINDEX], JP_W, Z);
End;

Function JxRegExpCreate(Pat, Fl : LongInt; Var R : TJx) : Boolean;
Var O : LongInt; NT, P, F : TJx;
Begin
  JxRegExpCreate := False;
  JxObjV(NT, JxIntr[JI_REGEXPCTOR]);
  O := JxRxAlloc(NT);
  If JxExc Then Exit;
  JxStrV(P, Pat); JxStrV(F, Fl);
  If Not JxRxInit(O, P, F) Then Exit;
  JxObjV(R, O);
  JxRegExpCreate := True;
End;

Procedure NatRegExpCtor(Argc, Argv : LongInt; Var This_, R : TJx);
Var P, F, NT, C, X, Y : TJx; IsRx : Boolean; O : LongInt;
Begin
  P := JxArg(Argc, Argv, 0)^; F := JxArg(Argc, Argv, 1)^;
  If Not JxIsRegExp(P, IsRx) Then Exit;
  If JxNewTgt.K = JX_UNDEF Then
  Begin
    JxObjV(NT, JxCurFn);
    If IsRx And (F.K = JX_UNDEF) Then
    Begin
      If Not JxGet(P.P, JxAt[A_CONSTRUCTOR], C) Then Exit;
      If JxSameValue(NT, C) Then
      Begin
        R := P;
        Exit;
      End;
    End;
  End
  Else NT := JxNewTgt;
  If (P.K = JX_OBJ) And (JxCls(P.P) = JC_REGEXP) Then
  Begin
    X := JxSlot(P.P, 1)^;
    If F.K = JX_UNDEF Then Y := JxSlot(P.P, 2)^ Else Y := F;
  End
  Else If IsRx Then
  Begin
    If Not JxGet(P.P, JxAt[A_SOURCE], X) Then Exit;
    If F.K = JX_UNDEF Then
    Begin
      If Not JxGet(P.P, JxAt[A_FLAGS], Y) Then Exit;
    End
    Else Y := F;
  End
  Else
  Begin
    X := P; Y := F;
  End;
  O := JxRxAlloc(NT);
  If JxExc Then Exit;
  If JxRxInit(O, X, Y) Then JxObjV(R, O);
End;

{ AdvanceStringIndex }
Function JxAdvIdx(S : LongInt; I : Double; Uni : Boolean) : Double;
Var C, D : LongInt;
Begin
  JxAdvIdx := I + 1;
  If Not Uni Then Exit;
  If I + 1 >= JxSLen(S) Then Exit;
  C := JxSCh(S, Trunc(I));
  If (C < $D800) Or (C > $DBFF) Then Exit;
  D := JxSCh(S, Trunc(I) + 1);
  If (D >= $DC00) And (D <= $DFFF) Then JxAdvIdx := I + 2;
End;

{ RegExpBuiltinExec }
Function JxRxBuiltinExec(O, S : LongInt; Var R : TJx) : Boolean;
Var LI, Prog, Fl, NG, I, A, Grp, Names, Ind, Pair, St : LongInt; V, X, Gv : TJx; Last : Double;
    Glob, Sticky, HasNames : Boolean;
Begin
  JxRxBuiltinExec := False;
  If Not JxGet(O, JxAt[A_LASTINDEX], V) Then Exit;
  If Not JxToLength(V, Last) Then Exit;
  Prog := JxRxProg(O);
  Fl := PJxL(Prog + 8)^;
  Glob := (Fl And RF_G) <> 0; Sticky := (Fl And RF_Y) <> 0;
  If Not Glob And Not Sticky Then Last := 0;
  If Last > JxSLen(S) Then
  Begin
    If Glob Or Sticky Then
    Begin
      JxNum(X, 0);
      If Not JxSetOrThrow(O, JxAt[A_LASTINDEX], X) Then Exit;
    End;
    JxNull(R);
    JxRxBuiltinExec := True;
    Exit;
  End;
  St := RxSearch(Prog, S, Trunc(Last), Sticky);
  If JxExc Then Exit;
  If St < 0 Then
  Begin
    If Glob Or Sticky Then
    Begin
      JxNum(X, 0);
      If Not JxSetOrThrow(O, JxAt[A_LASTINDEX], X) Then Exit;
    End;
    JxNull(R);
    JxRxBuiltinExec := True;
    Exit;
  End;
  If Glob Or Sticky Then
  Begin
    JxNum(X, RxCaps[1]);
    If Not JxSetOrThrow(O, JxAt[A_LASTINDEX], X) Then Exit;
  End;
  NG := PJxL(Prog + 12)^;
  A := JxNewArray(0);
  JxStrV(X, JxSubStr(S, RxCaps[0], RxCaps[1] - RxCaps[0]));
  JxArrPush(A, X);
  For I := 1 To NG Do
  Begin
    If (RxCaps[I * 2] >= 0) And (RxCaps[I * 2 + 1] >= 0) Then
      JxStrV(X, JxSubStr(S, RxCaps[I * 2], RxCaps[I * 2 + 1] - RxCaps[I * 2]))
    Else JxUndef(X);
    JxArrPush(A, X);
  End;
  JxDefNum(A, JxAt[A_INDEX], RxCaps[0], JP_WEC);
  JxDefStr(A, JxAt[A_INPUT], S, JP_WEC);
  { groupes nommes : noms recompiles depuis la source }
  Names := JxRxNames(O);
  HasNames := False;
  Grp := 0;
  If Names <> 0 Then
  Begin
    HasNames := True;
    Grp := JxObjNew(JC_OBJECT, 0);
    For I := 1 To NG Do
      If JxValAt(Names, I)^.K = JX_STR Then
        JxCreateData(Grp, JxValAt(Names, I)^.P, JxEl(A, I)^);
    JxObjV(Gv, Grp);
  End
  Else JxUndef(Gv);
  JxDefData(A, JxAt[A_GROUPS], Gv, JP_WEC);
  If (Fl And RF_D) <> 0 Then
  Begin
    Ind := JxNewArray(0);
    For I := 0 To NG Do
    Begin
      If (RxCaps[I * 2] >= 0) And (RxCaps[I * 2 + 1] >= 0) Then
      Begin
        Pair := JxNewArray(0);
        JxNum(X, RxCaps[I * 2]); JxArrPush(Pair, X);
        JxNum(X, RxCaps[I * 2 + 1]); JxArrPush(Pair, X);
        JxObjV(X, Pair);
      End
      Else JxUndef(X);
      JxArrPush(Ind, X);
    End;
    If HasNames Then
    Begin
      Grp := JxObjNew(JC_OBJECT, 0);
      For I := 1 To NG Do
        If JxValAt(Names, I)^.K = JX_STR Then
          JxCreateData(Grp, JxValAt(Names, I)^.P, JxEl(Ind, I)^);
      JxObjV(Gv, Grp);
    End
    Else JxUndef(Gv);
    JxDefData(Ind, JxAt[A_GROUPS], Gv, JP_WEC);
    JxDefObj(A, JxAt[A_INDICES], Ind, JP_WEC);
  End;
  JxObjV(R, A);
  JxRxBuiltinExec := True;
End;

{ RegExpExec }
Function JxRxExec(Var Rx : TJx; S : LongInt; Var R : TJx) : Boolean;
Var E, Sv : TJx;
Begin
  JxRxExec := False;
  If Not JxGet(Rx.P, JxAt[A_EXEC], E) Then Exit;
  If JxIsCallable(E) Then
  Begin
    JxStrV(Sv, S);
    If Not JxCallFn(E, Rx, 1, LongInt(@Sv), R) Then Exit;
    If (R.K <> JX_OBJ) And (R.K <> JX_NULL) Then
    Begin
      JxThrowType('exec result must be an object or null');
      Exit;
    End;
    JxRxExec := True;
    Exit;
  End;
  If JxCls(Rx.P) <> JC_REGEXP Then
  Begin
    JxThrowType('RegExp exec method called on an incompatible receiver');
    Exit;
  End;
  JxRxExec := JxRxBuiltinExec(Rx.P, S, R);
End;

Function JxThisRx(Var T : TJx) : Boolean;
Begin
  JxThisRx := (T.K = JX_OBJ) And (JxCls(T.P) = JC_REGEXP);
  If Not ((T.K = JX_OBJ) And (JxCls(T.P) = JC_REGEXP)) Then
    JxThrowType('RegExp method called on incompatible receiver');
End;

Procedure NatRxExec(Argc, Argv : LongInt; Var This_, R : TJx);
Var S : LongInt;
Begin
  If Not JxThisRx(This_) Then Exit;
  If Not JxToStr(JxArg(Argc, Argv, 0)^, S) Then Exit;
  JxRxBuiltinExec(This_.P, S, R);
End;

Procedure NatRxTest(Argc, Argv : LongInt; Var This_, R : TJx);
Var S : LongInt; X : TJx;
Begin
  If This_.K <> JX_OBJ Then
  Begin
    JxThrowType('RegExp.prototype.test called on incompatible receiver');
    Exit;
  End;
  If Not JxToStr(JxArg(Argc, Argv, 0)^, S) Then Exit;
  If JxRxExec(This_, S, X) Then JxBool(R, X.K <> JX_NULL);
End;

Procedure NatRxToString(Argc, Argv : LongInt; Var This_, R : TJx);
Var P, F : TJx; Ps, Fs : LongInt;
Begin
  If This_.K <> JX_OBJ Then
  Begin
    JxThrowType('RegExp.prototype.toString called on incompatible receiver');
    Exit;
  End;
  If Not JxGet(This_.P, JxAt[A_SOURCE], P) Or Not JxToStr(P, Ps) Then Exit;
  If Not JxGet(This_.P, JxAt[A_FLAGS], F) Or Not JxToStr(F, Fs) Then Exit;
  JxStrV(R, JxCat3(JxCat3(JxCharStr(47), Ps, JxCharStr(47)), Fs, JxAt[A_EMPTY]));
End;

Procedure NatRxCompile(Argc, Argv : LongInt; Var This_, R : TJx);
Var P, F : TJx;
Begin
  If Not JxThisRx(This_) Then Exit;
  P := JxArg(Argc, Argv, 0)^; F := JxArg(Argc, Argv, 1)^;
  If (P.K = JX_OBJ) And (JxCls(P.P) = JC_REGEXP) Then
  Begin
    If F.K <> JX_UNDEF Then
    Begin
      JxThrowType('Cannot supply flags when constructing one RegExp from another');
      Exit;
    End;
    F := JxSlot(P.P, 2)^;
    P := JxSlot(P.P, 1)^;
  End;
  If JxRxInit(This_.P, P, F) Then R := This_;
End;

{ accesseurs de drapeaux }
Procedure JxRxFlagGet(Var This_, R : TJx; Bit : LongInt);
Begin
  If This_.K <> JX_OBJ Then
  Begin
    JxThrowType('RegExp flag getter called on non-object');
    Exit;
  End;
  If JxCls(This_.P) <> JC_REGEXP Then
  Begin
    If This_.P = JxIntr[JI_REGEXPPROTO] Then Exit;
    JxThrowType('RegExp flag getter called on incompatible receiver');
    Exit;
  End;
  JxBool(R, (JxRxFlags(This_.P) And Bit) <> 0);
End;

Procedure NatRxHasIndices(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxRxFlagGet(This_, R, RF_D); End;
Procedure NatRxGlobal(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxRxFlagGet(This_, R, RF_G); End;
Procedure NatRxIgnoreCase(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxRxFlagGet(This_, R, RF_I); End;
Procedure NatRxMultiline(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxRxFlagGet(This_, R, RF_M); End;
Procedure NatRxDotAll(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxRxFlagGet(This_, R, RF_S); End;
Procedure NatRxUnicode(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxRxFlagGet(This_, R, RF_U); End;
Procedure NatRxUnicodeSets(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxRxFlagGet(This_, R, RF_V); End;
Procedure NatRxSticky(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxRxFlagGet(This_, R, RF_Y); End;

Procedure NatRxFlags(Argc, Argv : LongInt; Var This_, R : TJx);
Var S : String; V : TJx;
Procedure RxFlagDef(K : LongInt; C : Char);
Begin
  If JxExc Then Exit;
  If JxGet(This_.P, K, V) Then
    If JxToBool(V) Then S := S + C;
End;
Begin
  If This_.K <> JX_OBJ Then
  Begin
    JxThrowType('RegExp.prototype.flags getter called on non-object');
    Exit;
  End;
  S := '';
  RxFlagDef(JxAt[A_HASINDICES], 'd'); RxFlagDef(JxAt[A_GLOBAL], 'g'); RxFlagDef(JxAt[A_IGNORECASE], 'i');
  RxFlagDef(JxAt[A_MULTILINE], 'm'); RxFlagDef(JxAt[A_DOTALL], 's'); RxFlagDef(JxAt[A_UNICODE], 'u');
  RxFlagDef(JxAt[A_UNICODESETS], 'v'); RxFlagDef(JxAt[A_STICKY], 'y');
  If Not JxExc Then JxStrV(R, JxStrP(S));
End;

Procedure NatRxSource(Argc, Argv : LongInt; Var This_, R : TJx);
Var S, I, C : LongInt; InCls : Boolean;
Begin
  If This_.K <> JX_OBJ Then
  Begin
    JxThrowType('RegExp.prototype.source getter called on non-object');
    Exit;
  End;
  If JxCls(This_.P) <> JC_REGEXP Then
  Begin
    If This_.P = JxIntr[JI_REGEXPPROTO] Then
    Begin
      JxStrV(R, JxStrP('(?:)'));
      Exit;
    End;
    JxThrowType('RegExp.prototype.source getter called on incompatible receiver');
    Exit;
  End;
  S := JxSlot(This_.P, 1)^.P;
  If JxSLen(S) = 0 Then
  Begin
    JxStrV(R, JxStrP('(?:)'));
    Exit;
  End;
  LxBufReset;
  InCls := False;
  I := 0;
  While I < JxSLen(S) Do
  Begin
    C := JxSCh(S, I);
    If C = 92 Then
    Begin
      LxBufAdd(C);
      Inc(I);
      If I < JxSLen(S) Then
      Begin
        C := JxSCh(S, I);
        If C = 10 Then
        Begin
          LxBufAdd(110);
        End
        Else If C = 13 Then LxBufAdd(114)
        Else LxBufAdd(C);
      End;
      Inc(I);
      Continue;
    End;
    If C = 91 Then InCls := True Else If C = 93 Then InCls := False;
    If (C = 47) And Not InCls Then
    Begin
      LxBufAdd(92); LxBufAdd(47);
    End
    Else If C = 10 Then
    Begin
      LxBufAdd(92); LxBufAdd(110);
    End
    Else If C = 13 Then
    Begin
      LxBufAdd(92); LxBufAdd(114);
    End
    Else If C = $2028 Then
    Begin
      LxBufAdd(92); LxBufAdd(117); LxBufAdd(50); LxBufAdd(48); LxBufAdd(50); LxBufAdd(56);
    End
    Else If C = $2029 Then
    Begin
      LxBufAdd(92); LxBufAdd(117); LxBufAdd(50); LxBufAdd(48); LxBufAdd(50); LxBufAdd(57);
    End
    Else LxBufAdd(C);
    Inc(I);
  End;
  JxStrV(R, LxBufStr);
End;

Function JxRxFlagsStr(Var Rx : TJx; Var Fs : LongInt) : Boolean;
Var F : TJx;
Begin
  JxRxFlagsStr := False;
  If Not JxGet(Rx.P, JxAt[A_FLAGS], F) Then Exit;
  JxRxFlagsStr := JxToStr(F, Fs);
End;

Function JxSetLastIndex(Var Rx : TJx; D : Double) : Boolean;
Var V : TJx;
Begin
  JxNum(V, D);
  JxSetLastIndex := JxSetOrThrow(Rx.P, JxAt[A_LASTINDEX], V);
End;

Procedure NatRxMatch(Argc, Argv : LongInt; Var This_, R : TJx);
Var S, Fs, A, Ms : LongInt; Res, M, V : TJx; Uni : Boolean; Li : Double;
Begin
  If This_.K <> JX_OBJ Then
  Begin
    JxThrowType('RegExp.prototype[@@match] called on non-object');
    Exit;
  End;
  If Not JxToStr(JxArg(Argc, Argv, 0)^, S) Then Exit;
  If Not JxRxFlagsStr(This_, Fs) Then Exit;
  If JxStrFind(Fs, JxCharStr(103), 0) < 0 Then
  Begin
    JxRxExec(This_, S, R);
    Exit;
  End;
  Uni := (JxStrFind(Fs, JxCharStr(117), 0) >= 0) Or (JxStrFind(Fs, JxCharStr(118), 0) >= 0);
  If Not JxSetLastIndex(This_, 0) Then Exit;
  A := JxNewArray(0);
  Repeat
    If Not JxRxExec(This_, S, Res) Then Exit;
    If Res.K = JX_NULL Then
    Begin
      If JxElNum(A) = 0 Then JxNull(R) Else JxObjV(R, A);
      Exit;
    End;
    If Not JxGetIdx(Res.P, 0, M) Or Not JxToStr(M, Ms) Then Exit;
    JxStrV(M, Ms);
    JxArrPush(A, M);
    If JxSLen(Ms) = 0 Then
    Begin
      If Not JxGet(This_.P, JxAt[A_LASTINDEX], V) Or Not JxToLength(V, Li) Then Exit;
      If Not JxSetLastIndex(This_, JxAdvIdx(S, Li, Uni)) Then Exit;
    End;
  Until False;
End;

Procedure NatRxSearch(Argc, Argv : LongInt; Var This_, R : TJx);
Var S : LongInt; Prev, Cur, Res, Z : TJx;
Begin
  If This_.K <> JX_OBJ Then
  Begin
    JxThrowType('RegExp.prototype[@@search] called on non-object');
    Exit;
  End;
  If Not JxToStr(JxArg(Argc, Argv, 0)^, S) Then Exit;
  If Not JxGet(This_.P, JxAt[A_LASTINDEX], Prev) Then Exit;
  JxNum(Z, 0);
  If Not JxSameValue(Prev, Z) Then
    If Not JxSetOrThrow(This_.P, JxAt[A_LASTINDEX], Z) Then Exit;
  If Not JxRxExec(This_, S, Res) Then Exit;
  If Not JxGet(This_.P, JxAt[A_LASTINDEX], Cur) Then Exit;
  If Not JxSameValue(Cur, Prev) Then
    If Not JxSetOrThrow(This_.P, JxAt[A_LASTINDEX], Prev) Then Exit;
  If Res.K = JX_NULL Then JxNum(R, -1)
  Else JxGet(Res.P, JxAt[A_INDEX], R);
End;

Procedure NatRxReplace(Argc, Argv : LongInt; Var This_, R : TJx);
Var S, Fs, Rep, Results, I, J, N, Ms, Res, Acc, Next, X, Caps : LongInt; RV, Fn, M, V, Gr, U, Cv : TJx;
    Glob, Uni, Fnc : Boolean; Li, Pos, Len : Double; Args : LongInt;
Begin
  If This_.K <> JX_OBJ Then
  Begin
    JxThrowType('RegExp.prototype[@@replace] called on non-object');
    Exit;
  End;
  If Not JxToStr(JxArg(Argc, Argv, 0)^, S) Then Exit;
  Fn := JxArg(Argc, Argv, 1)^;
  Fnc := JxIsCallable(Fn);
  If Not Fnc Then
    If Not JxToStr(Fn, Rep) Then Exit;
  If Not JxRxFlagsStr(This_, Fs) Then Exit;
  Glob := JxStrFind(Fs, JxCharStr(103), 0) >= 0;
  Uni := False;
  If Glob Then
  Begin
    Uni := (JxStrFind(Fs, JxCharStr(117), 0) >= 0) Or (JxStrFind(Fs, JxCharStr(118), 0) >= 0);
    If Not JxSetLastIndex(This_, 0) Then Exit;
  End;
  Results := JxNewArray(0);
  Repeat
    If Not JxRxExec(This_, S, RV) Then Exit;
    If RV.K = JX_NULL Then Break;
    JxArrPush(Results, RV);
    If Not Glob Then Break;
    If Not JxGetIdx(RV.P, 0, M) Or Not JxToStr(M, Ms) Then Exit;
    If JxSLen(Ms) = 0 Then
    Begin
      If Not JxGet(This_.P, JxAt[A_LASTINDEX], V) Or Not JxToLength(V, Li) Then Exit;
      If Not JxSetLastIndex(This_, JxAdvIdx(S, Li, Uni)) Then Exit;
    End;
  Until False;
  Acc := JxAt[A_EMPTY];
  Next := 0;
  JxUndef(U);
  For I := 0 To JxElNum(Results) - 1 Do
  Begin
    RV := JxEl(Results, I)^;
    If Not JxLenOf(RV.P, Len) Then Exit;
    N := Trunc(Len) - 1;
    If N < 0 Then N := 0;
    If Not JxGetIdx(RV.P, 0, M) Or Not JxToStr(M, Ms) Then Exit;
    If Not JxGet(RV.P, JxAt[A_INDEX], V) Or Not JxToIntOrInf(V, Pos) Then Exit;
    If Pos < 0 Then Pos := 0;
    If Pos > JxSLen(S) Then Pos := JxSLen(S);
    Caps := JxValsNew(N);
    For J := 1 To N Do
    Begin
      If Not JxGetIdx(RV.P, J, Cv) Then Exit;
      If Cv.K <> JX_UNDEF Then
      Begin
        If Not JxToStr(Cv, X) Then Exit;
        JxStrV(Cv, X);
      End;
      JxValAt(Caps, J - 1)^ := Cv;
    End;
    If Not JxGet(RV.P, JxAt[A_GROUPS], Gr) Then Exit;
    If Fnc Then
    Begin
      Args := JxValsNew(N + 4);
      JxStrV(JxValAt(Args, 0)^, Ms);
      For J := 0 To N - 1 Do JxValAt(Args, 1 + J)^ := JxValAt(Caps, J)^;
      JxNum(JxValAt(Args, N + 1)^, Pos);
      JxStrV(JxValAt(Args, N + 2)^, S);
      J := N + 3;
      If Gr.K <> JX_UNDEF Then
      Begin
        JxValAt(Args, N + 3)^ := Gr;
        J := N + 4;
      End;
      If Not JxCallFn(Fn, U, J, Args + 8, V) Then Exit;
      If Not JxToStr(V, X) Then Exit;
    End
    Else
    Begin
      If Gr.K <> JX_UNDEF Then
      Begin
        If Not JxToObj(Gr, J) Then Exit;
        JxObjV(Gr, J);
      End;
      If Not JxGetSubst(Ms, S, Trunc(Pos), Caps, N, Gr, Rep, X) Then Exit;
    End;
    If Pos >= Next Then
    Begin
      Acc := JxConcat(Acc, JxSubStr(S, Next, Trunc(Pos) - Next));
      Acc := JxConcat(Acc, X);
      Next := Trunc(Pos) + JxSLen(Ms);
    End;
  End;
  If Next >= JxSLen(S) Then JxStrV(R, Acc)
  Else JxStrV(R, JxConcat(Acc, JxSubStr(S, Next, JxSLen(S) - Next)));
End;

Procedure NatRxSplit(Argc, Argv : LongInt; Var This_, R : TJx);
Var S, Fs, Nf, A, I, N : LongInt; C, Sp, Z, V, Cap : TJx; Lim, P, Q, E, Len : Double; Uni : Boolean;
    Args : Array[0..1] Of TJx;
Begin
  If This_.K <> JX_OBJ Then
  Begin
    JxThrowType('RegExp.prototype[@@split] called on non-object');
    Exit;
  End;
  If Not JxToStr(JxArg(Argc, Argv, 0)^, S) Then Exit;
  If Not JxSpeciesCtor(This_.P, JI_REGEXPCTOR, C) Then Exit;
  If Not JxRxFlagsStr(This_, Fs) Then Exit;
  Uni := (JxStrFind(Fs, JxCharStr(117), 0) >= 0) Or (JxStrFind(Fs, JxCharStr(118), 0) >= 0);
  If JxStrFind(Fs, JxCharStr(121), 0) >= 0 Then Nf := Fs Else Nf := JxConcat(Fs, JxCharStr(121));
  Args[0] := This_; JxStrV(Args[1], Nf);
  If Not JxConstruct(C, 2, LongInt(@Args[0]), C, Sp) Then Exit;
  A := JxNewArray(0);
  If JxArg(Argc, Argv, 1)^.K = JX_UNDEF Then Lim := 4294967295.0
  Else
  Begin
    If Not JxToNum(JxArg(Argc, Argv, 1)^, Lim) Then Exit;
    Lim := JxModU32(Lim);
  End;
  JxObjV(R, A);
  If Lim = 0 Then Exit;
  If JxSLen(S) = 0 Then
  Begin
    If Not JxRxExec(Sp, S, Z) Then Exit;
    If Z.K = JX_NULL Then
    Begin
      JxStrV(V, S);
      JxArrPush(A, V);
    End;
    Exit;
  End;
  P := 0; Q := 0;
  While Q < JxSLen(S) Do
  Begin
    If Not JxSetLastIndex(Sp, Q) Then Exit;
    If Not JxRxExec(Sp, S, Z) Then Exit;
    If Z.K = JX_NULL Then
    Begin
      Q := JxAdvIdx(S, Q, Uni);
      Continue;
    End;
    If Not JxGet(Sp.P, JxAt[A_LASTINDEX], V) Or Not JxToLength(V, E) Then Exit;
    If E > JxSLen(S) Then E := JxSLen(S);
    If E = P Then
    Begin
      Q := JxAdvIdx(S, Q, Uni);
      Continue;
    End;
    JxStrV(V, JxSubStr(S, Trunc(P), Trunc(Q - P)));
    JxArrPush(A, V);
    If JxElNum(A) = Lim Then Exit;
    P := E;
    If Not JxLenOf(Z.P, Len) Then Exit;
    N := Trunc(Len) - 1;
    If N < 0 Then N := 0;
    For I := 1 To N Do
    Begin
      If Not JxGetIdx(Z.P, I, Cap) Then Exit;
      JxArrPush(A, Cap);
      If JxElNum(A) = Lim Then Exit;
    End;
    Q := P;
  End;
  JxStrV(V, JxSubStr(S, Trunc(P), JxSLen(S) - Trunc(P)));
  JxArrPush(A, V);
End;

Procedure NatRxMatchAll(Argc, Argv : LongInt; Var This_, R : TJx);
Var S, Fs, It : LongInt; C, M, V, Sv : TJx; Li : Double; Args : Array[0..1] Of TJx; Glob, Uni : Boolean;
Begin
  If This_.K <> JX_OBJ Then
  Begin
    JxThrowType('RegExp.prototype[@@matchAll] called on non-object');
    Exit;
  End;
  If Not JxToStr(JxArg(Argc, Argv, 0)^, S) Then Exit;
  If Not JxSpeciesCtor(This_.P, JI_REGEXPCTOR, C) Then Exit;
  If Not JxRxFlagsStr(This_, Fs) Then Exit;
  Args[0] := This_; JxStrV(Args[1], Fs);
  If Not JxConstruct(C, 2, LongInt(@Args[0]), C, M) Then Exit;
  If Not JxGet(This_.P, JxAt[A_LASTINDEX], V) Or Not JxToLength(V, Li) Then Exit;
  If Not JxSetLastIndex(M, Li) Then Exit;
  Glob := JxStrFind(Fs, JxCharStr(103), 0) >= 0;
  Uni := (JxStrFind(Fs, JxCharStr(117), 0) >= 0) Or (JxStrFind(Fs, JxCharStr(118), 0) >= 0);
  It := JxObjNew(JC_ITER, JxIntr[JI_RXSTRITERPROTO]);
  JxSlot(It, 0)^ := M;
  JxStrV(JxSlot(It, 1)^, S);
  JxNum(JxSlot(It, 2)^, IT_REGEXP * 16 + Ord(Glob) + 2 * Ord(Uni));
  JxObjV(R, It);
End;

Procedure NatRxIterNext(Argc, Argv : LongInt; Var This_, R : TJx);
Var I, Fl, S, Ms : LongInt; Rx, M, V : TJx; Li : Double;
Begin
  If (This_.K <> JX_OBJ) Or (JxCls(This_.P) <> JC_ITER) Or (Trunc(JxSlot(This_.P, 2)^.N) Div 16 <> IT_REGEXP) Then
  Begin
    JxThrowType('next method called on incompatible receiver');
    Exit;
  End;
  I := This_.P;
  Fl := Trunc(JxSlot(I, 2)^.N) Mod 16;
  If (Fl And 4) <> 0 Then
  Begin
    JxObjV(R, JxIterResult(JxUndefV, True));
    Exit;
  End;
  Rx := JxSlot(I, 0)^; S := JxSlot(I, 1)^.P;
  If Not JxRxExec(Rx, S, M) Then Exit;
  If M.K = JX_NULL Then
  Begin
    JxSlot(I, 2)^.N := JxSlot(I, 2)^.N + 4;
    JxObjV(R, JxIterResult(JxUndefV, True));
    Exit;
  End;
  If (Fl And 1) = 0 Then
  Begin
    JxSlot(I, 2)^.N := JxSlot(I, 2)^.N + 4;
    JxObjV(R, JxIterResult(M, False));
    Exit;
  End;
  If Not JxGetIdx(M.P, 0, V) Or Not JxToStr(V, Ms) Then Exit;
  If JxSLen(Ms) = 0 Then
  Begin
    If Not JxGet(Rx.P, JxAt[A_LASTINDEX], V) Or Not JxToLength(V, Li) Then Exit;
    If Not JxSetLastIndex(Rx, JxAdvIdx(S, Li, (Fl And 2) <> 0)) Then Exit;
  End;
  JxObjV(R, JxIterResult(M, False));
End;

Procedure JxInitRegExp;
Var P, F, Ip : LongInt;
Begin
  P := JxObjNew(JC_OBJECT, JxIntr[JI_OBJPROTO]);
  JxIntr[JI_REGEXPPROTO] := P;
  F := JxMakeCtor('RegExp', NatRegExpCtor, 2, P);
  JxIntr[JI_REGEXPCTOR] := F;
  JxDefGetterK(F, JxWks[JW_SPECIES], NatGetSpecies);
  JxDefGlobal('RegExp', F);
  JxDefMethod(P, 'compile', NatRxCompile, 2);
  JxDefMethod(P, 'exec', NatRxExec, 1);
  JxDefMethod(P, 'test', NatRxTest, 1);
  JxDefMethod(P, 'toString', NatRxToString, 0);
  JxDefGetter(P, 'dotAll', NatRxDotAll);
  JxDefGetter(P, 'flags', NatRxFlags);
  JxDefGetter(P, 'global', NatRxGlobal);
  JxDefGetter(P, 'hasIndices', NatRxHasIndices);
  JxDefGetter(P, 'ignoreCase', NatRxIgnoreCase);
  JxDefGetter(P, 'multiline', NatRxMultiline);
  JxDefGetter(P, 'source', NatRxSource);
  JxDefGetter(P, 'sticky', NatRxSticky);
  JxDefGetter(P, 'unicode', NatRxUnicode);
  JxDefGetter(P, 'unicodeSets', NatRxUnicodeSets);
  JxDefMethodS(P, JxWks[JW_MATCH], NatRxMatch, 1);
  JxDefMethodS(P, JxWks[JW_MATCHALL], NatRxMatchAll, 1);
  JxDefMethodS(P, JxWks[JW_REPLACE], NatRxReplace, 2);
  JxDefMethodS(P, JxWks[JW_SEARCH], NatRxSearch, 1);
  JxDefMethodS(P, JxWks[JW_SPLIT], NatRxSplit, 2);
  Ip := JxObjNew(JC_OBJECT, JxIntr[JI_ITERPROTO]);
  JxIntr[JI_RXSTRITERPROTO] := Ip;
  JxDefMethod(Ip, 'next', NatRxIterNext, 0);
  JxDefStr(Ip, JxWks[JW_TOSTRINGTAG], JxAtomP('RegExp String Iterator'), JP_C);
  JxRoot(LongInt(@RxNames), 1, 1);
  JxRoot(LongInt(@RxPat), 1, 1);
End;
