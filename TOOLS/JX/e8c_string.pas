{ ==================================================================== }
{ Moteur Jx : String, Number, Math                                       }
{ ==================================================================== }

{ this -> chaine (RequireObjectCoercible + ToString) }
Function JxThisStr(Var T : TJx; Var S : LongInt) : Boolean;
Begin
  JxThisStr := False;
  If (T.K = JX_UNDEF) Or (T.K = JX_NULL) Then
  Begin
    JxThrowType('String.prototype method called on null or undefined');
    Exit;
  End;
  JxThisStr := JxToStr(T, S);
End;

Procedure NatStringCtor(Argc, Argv : LongInt; Var This_, R : TJx);
Var S, O, D : LongInt; V : PJx; X : TJx;
Begin
  If Argc = 0 Then S := JxAt[A_EMPTY]
  Else
  Begin
    V := JxArg(Argc, Argv, 0);
    If (JxNewTgt.K = JX_UNDEF) And (V^.K = JX_SYM) Then
    Begin
      D := PJxL(V^.P + 4)^;
      If D = 0 Then D := JxAt[A_EMPTY];
      JxStrV(R, JxCat3(JxStrP('Symbol('), D, JxStrP(')')));
      Exit;
    End;
    If Not JxToStr(V^, S) Then Exit;
  End;
  If JxNewTgt.K = JX_UNDEF Then
  Begin
    JxStrV(R, S);
    Exit;
  End;
  O := JxCreateFromCtor(JxNewTgt, JC_STRING, JI_STRPROTO);
  If JxExc Then Exit;
  PJxL(O + JO_FL)^ := PJxL(O + JO_FL)^ Or JF_EXOTIC;
  JxStrV(JxSlot(O, 0)^, S);
  JxNum(X, JxSLen(S));
  JxPropAdd(O, JxAt[A_LENGTH], 0, X);
  JxObjV(R, O);
End;

Procedure NatStrFromCharCode(Argc, Argv : LongInt; Var This_, R : TJx);
Var I, P : LongInt; D : Double;
Begin
  P := JxStrNew(Argc);
  For I := 0 To Argc - 1 Do
  Begin
    If Not JxToNum(PJx(Argv + I * 16)^, D) Then Exit;
    JxSSet(P, I, JxD2I32(D) And $FFFF);
  End;
  JxStrV(R, P);
End;

Procedure NatStrFromCodePoint(Argc, Argv : LongInt; Var This_, R : TJx);
Var I, C : LongInt; D : Double;
Begin
  LxBufReset;
  For I := 0 To Argc - 1 Do
  Begin
    If Not JxToNum(PJx(Argv + I * 16)^, D) Then Exit;
    If (D <> JxTrunc(D)) Or (D < 0) Or (D > $10FFFF) Or JxIsNaN(D) Then
    Begin
      JxThrowRange('Invalid code point ' + JxNumToPStr(D));
      Exit;
    End;
    C := Trunc(D);
    LxBufAddCp(C);
  End;
  JxStrV(R, LxBufStr);
End;

Procedure NatStrRaw(Argc, Argv : LongInt; Var This_, R : TJx);
Var Cooked, RawO, S : LongInt; RawV, V : TJx; Len, I : Double;
Begin
  If Not JxToObj(JxArg(Argc, Argv, 0)^, Cooked) Then Exit;
  If Not JxGet(Cooked, JxAt[A_RAW], RawV) Then Exit;
  If Not JxToObj(RawV, RawO) Then Exit;
  If Not JxLenOf(RawO, Len) Then Exit;
  R.K := JX_STR; R.P := JxAt[A_EMPTY];
  I := 0;
  While I < Len Do
  Begin
    If Not JxGetIdx(RawO, I, V) Then Exit;
    If Not JxToStr(V, S) Then Exit;
    R.P := JxConcat(R.P, S);
    If I + 1 >= Len Then Break;
    If I + 1 < Argc Then
    Begin
      If Not JxToStr(PJx(Argv + Trunc(I + 1) * 16)^, S) Then Exit;
      R.P := JxConcat(R.P, S);
    End;
    I := I + 1;
  End;
End;

Function JxThisStrVal(Var T : TJx; Var S : LongInt) : Boolean;
Begin
  JxThisStrVal := True;
  If T.K = JX_STR Then S := T.P
  Else If (T.K = JX_OBJ) And (JxCls(T.P) = JC_STRING) Then S := JxSlot(T.P, 0)^.P
  Else
  Begin
    JxThrowType('String.prototype.valueOf requires that ''this'' be a String');
    JxThisStrVal := False;
  End;
End;

Procedure NatStrToString(Argc, Argv : LongInt; Var This_, R : TJx);
Var S : LongInt;
Begin
  If JxThisStrVal(This_, S) Then JxStrV(R, S);
End;

Procedure NatStrCharAt(Argc, Argv : LongInt; Var This_, R : TJx);
Var S : LongInt; D : Double;
Begin
  If Not JxThisStr(This_, S) Then Exit;
  If Not JxToIntOrInf(JxArg(Argc, Argv, 0)^, D) Then Exit;
  If (D < 0) Or (D >= JxSLen(S)) Then JxStrV(R, JxAt[A_EMPTY])
  Else JxStrV(R, JxCharStr(JxSCh(S, Trunc(D))));
End;

Procedure NatStrCharCodeAt(Argc, Argv : LongInt; Var This_, R : TJx);
Var S : LongInt; D : Double;
Begin
  If Not JxThisStr(This_, S) Then Exit;
  If Not JxToIntOrInf(JxArg(Argc, Argv, 0)^, D) Then Exit;
  If (D < 0) Or (D >= JxSLen(S)) Then JxNum(R, JxNaN)
  Else JxNum(R, JxSCh(S, Trunc(D)));
End;

{ point de code a l'indice I }
Function JxCodePointAt(S, I : LongInt; Var W : LongInt) : LongInt;
Var C, D : LongInt;
Begin
  C := JxSCh(S, I); W := 1;
  If (C >= $D800) And (C <= $DBFF) And (I + 1 < JxSLen(S)) Then
  Begin
    D := JxSCh(S, I + 1);
    If (D >= $DC00) And (D <= $DFFF) Then
    Begin
      C := $10000 + ((C - $D800) Shl 10) + (D - $DC00);
      W := 2;
    End;
  End;
  JxCodePointAt := C;
End;

Procedure NatStrCodePointAt(Argc, Argv : LongInt; Var This_, R : TJx);
Var S, W : LongInt; D : Double;
Begin
  If Not JxThisStr(This_, S) Then Exit;
  If Not JxToIntOrInf(JxArg(Argc, Argv, 0)^, D) Then Exit;
  If (D < 0) Or (D >= JxSLen(S)) Then Exit;
  JxNum(R, JxCodePointAt(S, Trunc(D), W));
End;

Procedure NatStrAt(Argc, Argv : LongInt; Var This_, R : TJx);
Var S : LongInt; D : Double;
Begin
  If Not JxThisStr(This_, S) Then Exit;
  If Not JxToIntOrInf(JxArg(Argc, Argv, 0)^, D) Then Exit;
  If D < 0 Then D := JxSLen(S) + D;
  If (D < 0) Or (D >= JxSLen(S)) Then Exit;
  JxStrV(R, JxCharStr(JxSCh(S, Trunc(D))));
End;

Procedure NatStrConcat(Argc, Argv : LongInt; Var This_, R : TJx);
Var S, X, I : LongInt;
Begin
  If Not JxThisStr(This_, S) Then Exit;
  For I := 0 To Argc - 1 Do
  Begin
    If Not JxToStr(PJx(Argv + I * 16)^, X) Then Exit;
    S := JxConcat(S, X);
  End;
  JxStrV(R, S);
End;

{ recherche de B dans A a partir de From ; -1 si absent }
Function JxStrFind(A, B, From : LongInt) : LongInt;
Var I, J, La, Lb : LongInt; Ok : Boolean;
Begin
  JxStrFind := -1;
  La := JxSLen(A); Lb := JxSLen(B);
  If From < 0 Then From := 0;
  For I := From To La - Lb Do
  Begin
    Ok := True;
    For J := 0 To Lb - 1 Do
      If JxSCh(A, I + J) <> JxSCh(B, J) Then
      Begin
        Ok := False;
        Break;
      End;
    If Ok Then
    Begin
      JxStrFind := I;
      Exit;
    End;
  End;
End;

Function JxStrFindLast(A, B, From : LongInt) : LongInt;
Var I, J, La, Lb : LongInt; Ok : Boolean;
Begin
  JxStrFindLast := -1;
  La := JxSLen(A); Lb := JxSLen(B);
  If From > La - Lb Then From := La - Lb;
  For I := From DownTo 0 Do
  Begin
    Ok := True;
    For J := 0 To Lb - 1 Do
      If JxSCh(A, I + J) <> JxSCh(B, J) Then
      Begin
        Ok := False;
        Break;
      End;
    If Ok Then
    Begin
      JxStrFindLast := I;
      Exit;
    End;
  End;
End;

{ IsRegExp }
Function JxIsRegExp(Var V : TJx; Var B : Boolean) : Boolean;
Var M : TJx;
Begin
  JxIsRegExp := True;
  B := False;
  If V.K <> JX_OBJ Then Exit;
  JxIsRegExp := False;
  If Not JxGet(V.P, JxWks[JW_MATCH], M) Then Exit;
  If M.K <> JX_UNDEF Then B := JxToBool(M) Else B := JxCls(V.P) = JC_REGEXP;
  JxIsRegExp := True;
End;

Procedure NatStrIndexOf(Argc, Argv : LongInt; Var This_, R : TJx);
Var S, X : LongInt; D : Double;
Begin
  If Not JxThisStr(This_, S) Then Exit;
  If Not JxToStr(JxArg(Argc, Argv, 0)^, X) Then Exit;
  If Not JxToIntOrInf(JxArg(Argc, Argv, 1)^, D) Then Exit;
  If D < 0 Then D := 0;
  If D > JxSLen(S) Then D := JxSLen(S);
  JxNum(R, JxStrFind(S, X, Trunc(D)));
End;

Procedure NatStrLastIndexOf(Argc, Argv : LongInt; Var This_, R : TJx);
Var S, X : LongInt; D : Double;
Begin
  If Not JxThisStr(This_, S) Then Exit;
  If Not JxToStr(JxArg(Argc, Argv, 0)^, X) Then Exit;
  If Not JxToNum(JxArg(Argc, Argv, 1)^, D) Then Exit;
  If JxIsNaN(D) Then D := JxSLen(S) Else D := JxTrunc(D);
  If D < 0 Then D := 0;
  If D > JxSLen(S) Then D := JxSLen(S);
  JxNum(R, JxStrFindLast(S, X, Trunc(D)));
End;

{ includes, startsWith, endsWith }
Procedure JxStrTest(Argc, Argv : LongInt; Var This_, R : TJx; Mode : LongInt);
Var S, X, Ls, Lx, I : LongInt; D : Double; B : Boolean;
Begin
  If Not JxThisStr(This_, S) Then Exit;
  If Not JxIsRegExp(JxArg(Argc, Argv, 0)^, B) Then Exit;
  If B Then
  Begin
    JxThrowType('First argument must not be a regular expression');
    Exit;
  End;
  If Not JxToStr(JxArg(Argc, Argv, 0)^, X) Then Exit;
  Ls := JxSLen(S); Lx := JxSLen(X);
  If Mode = 2 Then
  Begin
    If JxArg(Argc, Argv, 1)^.K = JX_UNDEF Then D := Ls
    Else If Not JxToIntOrInf(JxArg(Argc, Argv, 1)^, D) Then Exit;
  End
  Else If Not JxToIntOrInf(JxArg(Argc, Argv, 1)^, D) Then Exit;
  If D < 0 Then D := 0;
  If D > Ls Then D := Ls;
  If Mode = 0 Then JxBool(R, JxStrFind(S, X, Trunc(D)) >= 0)
  Else
  Begin
    If Mode = 1 Then I := Trunc(D) Else I := Trunc(D) - Lx;
    If (I < 0) Or (I + Lx > Ls) Then
    Begin
      JxBool(R, False);
      Exit;
    End;
    JxBool(R, JxStrEq(JxSubStr(S, I, Lx), X));
  End;
End;

Procedure NatStrIncludes(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxStrTest(Argc, Argv, This_, R, 0);
End;

Procedure NatStrStartsWith(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxStrTest(Argc, Argv, This_, R, 1);
End;

Procedure NatStrEndsWith(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxStrTest(Argc, Argv, This_, R, 2);
End;

Procedure NatStrSlice(Argc, Argv : LongInt; Var This_, R : TJx);
Var S : LongInt; A, B : Double;
Begin
  If Not JxThisStr(This_, S) Then Exit;
  If Not JxRelIdx(JxArg(Argc, Argv, 0)^, JxSLen(S), 0, A) Then Exit;
  If Not JxRelIdx(JxArg(Argc, Argv, 1)^, JxSLen(S), JxSLen(S), B) Then Exit;
  If B < A Then B := A;
  JxStrV(R, JxSubStr(S, Trunc(A), Trunc(B - A)));
End;

Procedure NatStrSubstring(Argc, Argv : LongInt; Var This_, R : TJx);
Var S : LongInt; A, B, T : Double;
Begin
  If Not JxThisStr(This_, S) Then Exit;
  If Not JxToIntOrInf(JxArg(Argc, Argv, 0)^, A) Then Exit;
  If JxArg(Argc, Argv, 1)^.K = JX_UNDEF Then B := JxSLen(S)
  Else If Not JxToIntOrInf(JxArg(Argc, Argv, 1)^, B) Then Exit;
  If A < 0 Then A := 0; If A > JxSLen(S) Then A := JxSLen(S);
  If B < 0 Then B := 0; If B > JxSLen(S) Then B := JxSLen(S);
  If A > B Then
  Begin
    T := A; A := B; B := T;
  End;
  JxStrV(R, JxSubStr(S, Trunc(A), Trunc(B - A)));
End;

Procedure NatStrSubstr(Argc, Argv : LongInt; Var This_, R : TJx);
Var S : LongInt; A, L : Double;
Begin
  If Not JxThisStr(This_, S) Then Exit;
  If Not JxToIntOrInf(JxArg(Argc, Argv, 0)^, A) Then Exit;
  If A < 0 Then
  Begin
    A := JxSLen(S) + A;
    If A < 0 Then A := 0;
  End;
  If A > JxSLen(S) Then A := JxSLen(S);
  If JxArg(Argc, Argv, 1)^.K = JX_UNDEF Then L := JxSLen(S)
  Else If Not JxToIntOrInf(JxArg(Argc, Argv, 1)^, L) Then Exit;
  If L > JxSLen(S) - A Then L := JxSLen(S) - A;
  If L <= 0 Then JxStrV(R, JxAt[A_EMPTY]) Else JxStrV(R, JxSubStr(S, Trunc(A), Trunc(L)));
End;

{ casse : ASCII, Latin-1, grec, cyrillique, latin etendu (approche) }
Function JxUpper(C : LongInt) : LongInt;
Begin
  JxUpper := UniUpper(C);
End;

Function JxLower(C : LongInt) : LongInt;
Begin
  JxLower := UniLower(C);
End;

Var JxUniCased, JxUniCI : LongInt;

{ point de code a la position I (paire de substitution) ; L = longueur }
Function JxCpAt(S, I : LongInt; Var L : LongInt) : LongInt;
Var C, D : LongInt;
Begin
  C := JxSCh(S, I); L := 1;
  If (C >= $D800) And (C <= $DBFF) And (I + 1 < JxSLen(S)) Then
  Begin
    D := JxSCh(S, I + 1);
    If (D >= $DC00) And (D <= $DFFF) Then
    Begin
      C := $10000 + ((C - $D800) Shl 10) + (D - $DC00);
      L := 2;
    End;
  End;
  JxCpAt := C;
End;

Function JxCpBefore(S, I : LongInt; Var L : LongInt) : LongInt;
Var C, D : LongInt;
Begin
  C := JxSCh(S, I - 1); L := 1;
  If (C >= $DC00) And (C <= $DFFF) And (I >= 2) Then
  Begin
    D := JxSCh(S, I - 2);
    If (D >= $D800) And (D <= $DBFF) Then
    Begin
      C := $10000 + ((D - $D800) Shl 10) + (C - $DC00);
      L := 2;
    End;
  End;
  JxCpBefore := C;
End;

{ contexte Final_Sigma pour la position I }
Function JxFinalSigma(S, I : LongInt) : Boolean;
Var J, C, L : LongInt; Ok : Boolean;
Begin
  If JxUniCased < 0 Then
  Begin
    JxUniCased := UniFind('B', 'Cased'); JxUniCI := UniFind('B', 'Case_Ignorable');
  End;
  JxFinalSigma := False;
  J := I; Ok := False;
  While J > 0 Do
  Begin
    C := JxCpBefore(S, J, L);
    J := J - L;
    If UniHas(JxUniCI, C) Then Continue;
    Ok := UniHas(JxUniCased, C);
    Break;
  End;
  If Not Ok Then Exit;
  J := I + 1;
  While J < JxSLen(S) Do
  Begin
    C := JxCpAt(S, J, L);
    J := J + L;
    If UniHas(JxUniCI, C) Then Continue;
    If UniHas(JxUniCased, C) Then Exit;
    Break;
  End;
  JxFinalSigma := True;
End;

Procedure JxBufCp(C : LongInt);
Begin
  If C >= $10000 Then
  Begin
    LxBufAdd($D800 + ((C - $10000) Shr 10));
    LxBufAdd($DC00 + ((C - $10000) And $3FF));
  End
  Else LxBufAdd(C);
End;

Procedure JxStrCase(Var This_, R : TJx; Up : Boolean);
Var S, I, C, L, N, A, B, D : LongInt; Ascii : Boolean;
Begin
  If Not JxThisStr(This_, S) Then Exit;
  { chemin rapide : rien a changer }
  Ascii := True;
  For I := 0 To JxSLen(S) - 1 Do
  Begin
    C := JxSCh(S, I);
    If C >= 128 Then
    Begin
      Ascii := False;
      Break;
    End;
    If Up And (C >= 97) And (C <= 122) Then
    Begin
      Ascii := False;
      Break;
    End;
    If Not Up And (C >= 65) And (C <= 90) Then
    Begin
      Ascii := False;
      Break;
    End;
  End;
  If Ascii Then
  Begin
    JxStrV(R, S);
    Exit;
  End;
  LxBufReset;
  I := 0;
  While I < JxSLen(S) Do
  Begin
    C := JxCpAt(S, I, L);
    If Up Then
    Begin
      N := UniSpecUp(C, A, B, D);
      If N > 0 Then
      Begin
        JxBufCp(A);
        If N > 1 Then JxBufCp(B);
        If N > 2 Then JxBufCp(D);
      End
      Else JxBufCp(UniUpper(C));
    End
    Else
    Begin
      If C = $130 Then
      Begin
        LxBufAdd($69); LxBufAdd($307);
      End
      Else If (C = $3A3) And JxFinalSigma(S, I) Then LxBufAdd($3C2)
      Else JxBufCp(UniLower(C));
    End;
    I := I + L;
  End;
  JxStrV(R, LxBufStr);
End;

Procedure NatStrUpper(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxStrCase(This_, R, True);
End;

Procedure NatStrLower(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxStrCase(This_, R, False);
End;

{ Mode : 0 les deux, 1 debut, 2 fin }
Procedure JxStrTrim(Var This_, R : TJx; Mode : LongInt);
Var S, A, B : LongInt;
Begin
  If Not JxThisStr(This_, S) Then Exit;
  A := 0; B := JxSLen(S);
  If Mode <> 2 Then
    While (A < B) And JxIsWs(JxSCh(S, A)) Do Inc(A);
  If Mode <> 1 Then
    While (B > A) And JxIsWs(JxSCh(S, B - 1)) Do Dec(B);
  JxStrV(R, JxSubStr(S, A, B - A));
End;

Procedure NatStrTrim(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxStrTrim(This_, R, 0);
End;

Procedure NatStrTrimStart(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxStrTrim(This_, R, 1);
End;

Procedure NatStrTrimEnd(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxStrTrim(This_, R, 2);
End;

Procedure JxStrPad(Argc, Argv : LongInt; Var This_, R : TJx; AtStart : Boolean);
Var S, F, Fill, I, N : LongInt; L : Double;
Begin
  If Not JxThisStr(This_, S) Then Exit;
  If Not JxToLength(JxArg(Argc, Argv, 0)^, L) Then Exit;
  If JxArg(Argc, Argv, 1)^.K = JX_UNDEF Then F := JxCharStr(32)
  Else If Not JxToStr(JxArg(Argc, Argv, 1)^, F) Then Exit;
  If (L <= JxSLen(S)) Or (JxSLen(F) = 0) Then
  Begin
    JxStrV(R, S);
    Exit;
  End;
  If L > 536870888 Then
  Begin
    JxThrowRange('Invalid string length');
    Exit;
  End;
  N := Trunc(L) - JxSLen(S);
  Fill := JxStrNew(N);
  For I := 0 To N - 1 Do JxSSet(Fill, I, JxSCh(F, I Mod JxSLen(F)));
  If AtStart Then JxStrV(R, JxConcat(Fill, S)) Else JxStrV(R, JxConcat(S, Fill));
End;

Procedure NatStrPadStart(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxStrPad(Argc, Argv, This_, R, True);
End;

Procedure NatStrPadEnd(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxStrPad(Argc, Argv, This_, R, False);
End;

Procedure NatStrRepeat(Argc, Argv : LongInt; Var This_, R : TJx);
Var S, P, I, L : LongInt; D : Double;
Begin
  If Not JxThisStr(This_, S) Then Exit;
  If Not JxToIntOrInf(JxArg(Argc, Argv, 0)^, D) Then Exit;
  If (D < 0) Or Not JxIsFinite(D) Then
  Begin
    JxThrowRange('Invalid count value: ' + JxNumToPStr(D));
    Exit;
  End;
  L := JxSLen(S);
  If (L = 0) Or (D = 0) Then
  Begin
    JxStrV(R, JxAt[A_EMPTY]);
    Exit;
  End;
  If D * L > 536870888 Then
  Begin
    JxThrowRange('Invalid string length');
    Exit;
  End;
  P := JxStrNew(Trunc(D) * L);
  For I := 0 To Trunc(D) - 1 Do JxCopy(S + JXS_HDR, P + JXS_HDR + I * L * 2, L * 2);
  JxStrV(R, P);
End;

Procedure NatStrLocaleCompare(Argc, Argv : LongInt; Var This_, R : TJx);
Var S, X : LongInt;
Begin
  If Not JxThisStr(This_, S) Then Exit;
  If Not JxToStr(JxArg(Argc, Argv, 0)^, X) Then Exit;
  JxNum(R, JxStrCmp(S, X));
End;

Procedure NatStrNormalize(Argc, Argv : LongInt; Var This_, R : TJx);
Var S, F : LongInt;
Begin
  If Not JxThisStr(This_, S) Then Exit;
  If JxArg(Argc, Argv, 0)^.K <> JX_UNDEF Then
  Begin
    If Not JxToStr(JxArg(Argc, Argv, 0)^, F) Then Exit;
    If Not (JxStrEqP(F, 'NFC') Or JxStrEqP(F, 'NFD') Or JxStrEqP(F, 'NFKC') Or JxStrEqP(F, 'NFKD')) Then
    Begin
      JxThrowRange('The normalization form should be one of NFC, NFD, NFKC, NFKD.');
      Exit;
    End;
  End;
  JxStrV(R, S);
End;

Procedure NatStrIsWellFormed(Argc, Argv : LongInt; Var This_, R : TJx);
Var S, I, C, N : LongInt;
Begin
  If Not JxThisStr(This_, S) Then Exit;
  N := JxSLen(S); I := 0;
  JxBool(R, False);
  While I < N Do
  Begin
    C := JxSCh(S, I);
    If (C >= $DC00) And (C <= $DFFF) Then Exit;
    If (C >= $D800) And (C <= $DBFF) Then
    Begin
      If (I + 1 >= N) Or (JxSCh(S, I + 1) < $DC00) Or (JxSCh(S, I + 1) > $DFFF) Then Exit;
      Inc(I);
    End;
    Inc(I);
  End;
  JxBool(R, True);
End;

Procedure NatStrToWellFormed(Argc, Argv : LongInt; Var This_, R : TJx);
Var S, I, C, N, P : LongInt;
Begin
  If Not JxThisStr(This_, S) Then Exit;
  N := JxSLen(S);
  P := JxStrNew(N);
  I := 0;
  While I < N Do
  Begin
    C := JxSCh(S, I);
    If (C >= $D800) And (C <= $DBFF) And (I + 1 < N) And (JxSCh(S, I + 1) >= $DC00) And (JxSCh(S, I + 1) <= $DFFF) Then
    Begin
      JxSSet(P, I, C); JxSSet(P, I + 1, JxSCh(S, I + 1));
      I := I + 2;
      Continue;
    End;
    If (C >= $D800) And (C <= $DFFF) Then C := $FFFD;
    JxSSet(P, I, C);
    Inc(I);
  End;
  JxStrV(R, P);
End;

{ split sans expression rationnelle (les RegExp passent par @@split) }
Procedure NatStrSplit(Argc, Argv : LongInt; Var This_, R : TJx);
Var S, Sep, A, P, Q, Ls : LongInt; Lim : Double; M, X : TJx; Args : Array[0..1] Of TJx;
Begin
  If (This_.K = JX_UNDEF) Or (This_.K = JX_NULL) Then
  Begin
    JxThrowType('String.prototype.split called on null or undefined');
    Exit;
  End;
  X := JxArg(Argc, Argv, 0)^;
  If X.K = JX_OBJ Then
  Begin
    If Not JxGetMethod(X, JxWks[JW_SPLIT], M) Then Exit;
    If M.K <> JX_UNDEF Then
    Begin
      Args[0] := This_; Args[1] := JxArg(Argc, Argv, 1)^;
      JxCallFn(M, X, 2, LongInt(@Args[0]), R);
      Exit;
    End;
  End;
  If Not JxToStr(This_, S) Then Exit;
  If JxArg(Argc, Argv, 1)^.K = JX_UNDEF Then Lim := 4294967295.0
  Else
  Begin
    If Not JxToNum(JxArg(Argc, Argv, 1)^, Lim) Then Exit;
    Lim := JxModU32(Lim);
  End;
  If Not JxToStr(X, Sep) Then Exit;
  A := JxNewArray(0);
  JxObjV(R, A);
  If Lim = 0 Then Exit;
  If X.K = JX_UNDEF Then
  Begin
    JxStrV(M, S);
    JxArrPush(A, M);
    Exit;
  End;
  Ls := JxSLen(S);
  If JxSLen(Sep) = 0 Then
  Begin
    P := 0;
    While (P < Ls) And (JxElNum(A) < Lim) Do
    Begin
      JxStrV(M, JxCharStr(JxSCh(S, P)));
      JxArrPush(A, M);
      Inc(P);
    End;
    Exit;
  End;
  P := 0;
  Repeat
    Q := JxStrFind(S, Sep, P);
    If Q < 0 Then Break;
    JxStrV(M, JxSubStr(S, P, Q - P));
    JxArrPush(A, M);
    If JxElNum(A) >= Lim Then Exit;
    P := Q + JxSLen(Sep);
  Until False;
  JxStrV(M, JxSubStr(S, P, Ls - P));
  JxArrPush(A, M);
End;

{ GetSubstitution : $$, $&, $`, $', $n, $nn, $<nom> }
Function JxGetSubst(Matched, Str : LongInt; Pos : LongInt; Caps : LongInt; NCaps : LongInt;
                    Var Groups : TJx; Rep : LongInt; Var R : LongInt) : Boolean;
Var I, N, C, D, Dg, Tl, E, G, S : LongInt; V : TJx;
Begin
  JxGetSubst := False;
  LxBufReset;
  N := JxSLen(Rep);
  Tl := Pos + JxSLen(Matched);
  I := 0;
  While I < N Do
  Begin
    C := JxSCh(Rep, I);
    If (C = 36) And (I + 1 < N) Then
    Begin
      D := JxSCh(Rep, I + 1);
      If D = 36 Then
      Begin
        LxBufAdd(36); I := I + 2; Continue;
      End;
      If D = 38 Then
      Begin
        For E := 0 To JxSLen(Matched) - 1 Do LxBufAdd(JxSCh(Matched, E));
        I := I + 2; Continue;
      End;
      If D = 96 Then
      Begin
        For E := 0 To Pos - 1 Do LxBufAdd(JxSCh(Str, E));
        I := I + 2; Continue;
      End;
      If D = 39 Then
      Begin
        For E := Tl To JxSLen(Str) - 1 Do LxBufAdd(JxSCh(Str, E));
        I := I + 2; Continue;
      End;
      If (D >= 48) And (D <= 57) Then
      Begin
        Dg := D - 48; E := 2;
        If (I + 2 < N) And (JxSCh(Rep, I + 2) >= 48) And (JxSCh(Rep, I + 2) <= 57) And
           (Dg * 10 + JxSCh(Rep, I + 2) - 48 >= 1) And (Dg * 10 + JxSCh(Rep, I + 2) - 48 <= NCaps) Then
        Begin
          Dg := Dg * 10 + JxSCh(Rep, I + 2) - 48; E := 3;
        End;
        If (Dg >= 1) And (Dg <= NCaps) Then
        Begin
          V := JxValAt(Caps, Dg - 1)^;
          If V.K = JX_STR Then
            For G := 0 To JxSLen(V.P) - 1 Do LxBufAdd(JxSCh(V.P, G));
          I := I + E;
          Continue;
        End;
      End;
      If (D = 60) And (Groups.K <> JX_UNDEF) Then
      Begin
        E := I + 2;
        While (E < N) And (JxSCh(Rep, E) <> 62) Do Inc(E);
        If E < N Then
        Begin
          S := LxBufStr;
          If Not JxGetVV(Groups, JxAtom(JxSubStr(Rep, I + 2, E - I - 2)), V) Then Exit;
          LxBufReset;
          For G := 0 To JxSLen(S) - 1 Do LxBufAdd(JxSCh(S, G));
          If V.K <> JX_UNDEF Then
          Begin
            If Not JxToStr(V, S) Then Exit;
            For G := 0 To JxSLen(S) - 1 Do LxBufAdd(JxSCh(S, G));
          End;
          I := E + 1;
          Continue;
        End;
      End;
    End;
    LxBufAdd(C);
    Inc(I);
  End;
  R := LxBufStr;
  JxGetSubst := True;
End;

{ replace / replaceAll (chaine) }
Procedure JxStrReplace(Argc, Argv : LongInt; Var This_, R : TJx; All : Boolean);
Var S, Pat, Rep, P, Q, Res, X, Caps, Last : LongInt; M, V, Fn, U, G : TJx; Fnc, B : Boolean;
    Args : Array[0..2] Of TJx; Fl : TJx; FlS : LongInt;
Begin
  If (This_.K = JX_UNDEF) Or (This_.K = JX_NULL) Then
  Begin
    JxThrowType('String.prototype.replace called on null or undefined');
    Exit;
  End;
  V := JxArg(Argc, Argv, 0)^;
  If V.K = JX_OBJ Then
  Begin
    If All Then
    Begin
      If Not JxIsRegExp(V, B) Then Exit;
      If B Then
      Begin
        If Not JxGetVV(V, JxAt[A_FLAGS], Fl) Then Exit;
        If (Fl.K = JX_UNDEF) Or (Fl.K = JX_NULL) Then
        Begin
          JxThrowType('flags is null or undefined');
          Exit;
        End;
        If Not JxToStr(Fl, FlS) Then Exit;
        If JxStrFind(FlS, JxCharStr(103), 0) < 0 Then
        Begin
          JxThrowType('replaceAll must be called with a global RegExp');
          Exit;
        End;
      End;
    End;
    If Not JxGetMethod(V, JxWks[JW_REPLACE], M) Then Exit;
    If M.K <> JX_UNDEF Then
    Begin
      Args[0] := This_; Args[1] := JxArg(Argc, Argv, 1)^;
      JxCallFn(M, V, 2, LongInt(@Args[0]), R);
      Exit;
    End;
  End;
  If Not JxToStr(This_, S) Then Exit;
  If Not JxToStr(V, Pat) Then Exit;
  Fn := JxArg(Argc, Argv, 1)^;
  Fnc := JxIsCallable(Fn);
  If Not Fnc Then
    If Not JxToStr(Fn, Rep) Then Exit;
  Res := JxAt[A_EMPTY];
  Last := 0;
  P := JxStrFind(S, Pat, 0);
  JxUndef(U); JxUndef(G);
  Caps := JxValsNew(0);
  While P >= 0 Do
  Begin
    Res := JxConcat(Res, JxSubStr(S, Last, P - Last));
    If Fnc Then
    Begin
      JxStrV(Args[0], Pat); JxNum(Args[1], P); JxStrV(Args[2], S);
      If Not JxCallFn(Fn, U, 3, LongInt(@Args[0]), M) Then Exit;
      If Not JxToStr(M, X) Then Exit;
    End
    Else If Not JxGetSubst(Pat, S, P, Caps, 0, G, Rep, X) Then Exit;
    Res := JxConcat(Res, X);
    Last := P + JxSLen(Pat);
    If Not All Then Break;
    If JxSLen(Pat) = 0 Then Q := P + 1 Else Q := P + JxSLen(Pat);
    If Q > JxSLen(S) Then Break;
    P := JxStrFind(S, Pat, Q);
  End;
  Res := JxConcat(Res, JxSubStr(S, Last, JxSLen(S) - Last));
  JxStrV(R, Res);
End;

Procedure NatStrReplace(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxStrReplace(Argc, Argv, This_, R, False);
End;

Procedure NatStrReplaceAll(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxStrReplace(Argc, Argv, This_, R, True);
End;

{ match, matchAll, search : delegation a l'expression rationnelle }
Procedure JxStrRegexOp(Argc, Argv : LongInt; Var This_, R : TJx; Sym : LongInt; All : Boolean);
Var V, M, Rx, Fl, F : TJx; S, FlS : LongInt; B : Boolean; A : Array[0..1] Of TJx;
Begin
  If (This_.K = JX_UNDEF) Or (This_.K = JX_NULL) Then
  Begin
    JxThrowType('String.prototype method called on null or undefined');
    Exit;
  End;
  V := JxArg(Argc, Argv, 0)^;
  If V.K = JX_OBJ Then
  Begin
    If All Then
    Begin
      If Not JxIsRegExp(V, B) Then Exit;
      If B Then
      Begin
        If Not JxGetVV(V, JxAt[A_FLAGS], Fl) Then Exit;
        If (Fl.K = JX_UNDEF) Or (Fl.K = JX_NULL) Then
        Begin
          JxThrowType('flags is null or undefined');
          Exit;
        End;
        If Not JxToStr(Fl, FlS) Then Exit;
        If JxStrFind(FlS, JxCharStr(103), 0) < 0 Then
        Begin
          JxThrowType('matchAll must be called with a global RegExp');
          Exit;
        End;
      End;
    End;
    If Not JxGetMethod(V, Sym, M) Then Exit;
    If M.K <> JX_UNDEF Then
    Begin
      JxCallFn(M, V, 1, LongInt(@This_), R);
      Exit;
    End;
  End;
  If Not JxToStr(This_, S) Then Exit;
  { RegExpCreate(V, flags) puis Invoke(rx, @@sym, S) }
  If V.K = JX_UNDEF Then JxStrV(A[0], JxAt[A_EMPTY]) Else A[0] := V;
  If All Then JxStrV(A[1], JxCharStr(103)) Else JxUndef(A[1]);
  F.K := JX_OBJ; F.P := JxIntr[JI_REGEXPCTOR]; F.N := 0;
  If Not JxConstruct(F, 2, LongInt(@A[0]), F, Rx) Then Exit;
  JxStrV(A[0], S);
  JxInvoke(Rx, Sym, 1, LongInt(@A[0]), R);
End;

Procedure NatStrMatch(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxStrRegexOp(Argc, Argv, This_, R, JxWks[JW_MATCH], False);
End;

Procedure NatStrMatchAll(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxStrRegexOp(Argc, Argv, This_, R, JxWks[JW_MATCHALL], True);
End;

Procedure NatStrSearch(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxStrRegexOp(Argc, Argv, This_, R, JxWks[JW_SEARCH], False);
End;

{ annexe B : methodes HTML }
Procedure JxStrHtml(Var This_, R : TJx; Tag, Attr : String; Var AV : TJx);
Var S, A, I, X : LongInt;
Begin
  If Not JxThisStr(This_, S) Then Exit;
  A := JxStrP('<' + Tag);
  If Attr <> '' Then
  Begin
    If Not JxToStr(AV, X) Then Exit;
    LxBufReset;
    For I := 0 To JxSLen(X) - 1 Do
      If JxSCh(X, I) = 34 Then
      Begin
        LxBufAdd(38); LxBufAdd(113); LxBufAdd(117); LxBufAdd(111); LxBufAdd(116); LxBufAdd(59);
      End
      Else LxBufAdd(JxSCh(X, I));
    A := JxCat3(A, JxStrP(' ' + Attr + '="'), LxBufStr);
    A := JxConcat(A, JxStrP('"'));
  End;
  A := JxConcat(A, JxStrP('>'));
  A := JxConcat(A, S);
  JxStrV(R, JxConcat(A, JxStrP('</' + Tag + '>')));
End;

Procedure NatStrAnchor(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxStrHtml(This_, R, 'a', 'name', JxArg(Argc, Argv, 0)^); End;
Procedure NatStrBig(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxStrHtml(This_, R, 'big', '', JxUndefV); End;
Procedure NatStrBlink(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxStrHtml(This_, R, 'blink', '', JxUndefV); End;
Procedure NatStrBold(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxStrHtml(This_, R, 'b', '', JxUndefV); End;
Procedure NatStrFixed(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxStrHtml(This_, R, 'tt', '', JxUndefV); End;
Procedure NatStrFontcolor(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxStrHtml(This_, R, 'font', 'color', JxArg(Argc, Argv, 0)^); End;
Procedure NatStrFontsize(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxStrHtml(This_, R, 'font', 'size', JxArg(Argc, Argv, 0)^); End;
Procedure NatStrItalics(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxStrHtml(This_, R, 'i', '', JxUndefV); End;
Procedure NatStrLink(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxStrHtml(This_, R, 'a', 'href', JxArg(Argc, Argv, 0)^); End;
Procedure NatStrSmall(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxStrHtml(This_, R, 'small', '', JxUndefV); End;
Procedure NatStrStrike(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxStrHtml(This_, R, 'strike', '', JxUndefV); End;
Procedure NatStrSub(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxStrHtml(This_, R, 'sub', '', JxUndefV); End;
Procedure NatStrSup(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxStrHtml(This_, R, 'sup', '', JxUndefV); End;

Procedure NatStrIter(Argc, Argv : LongInt; Var This_, R : TJx);
Var S : LongInt; V : TJx;
Begin
  If Not JxThisStr(This_, S) Then Exit;
  JxStrV(V, S);
  JxObjV(R, JxNewIter(JI_STRITERPROTO, V, IT_STRING, 0));
End;

Procedure NatStrIterNext(Argc, Argv : LongInt; Var This_, R : TJx);
Var I, S, P, W, C : LongInt; V : TJx;
Begin
  If (This_.K <> JX_OBJ) Or (JxCls(This_.P) <> JC_ITER) Or (Trunc(JxSlot(This_.P, 2)^.N) Div 16 <> IT_STRING) Then
  Begin
    JxThrowType('next method called on incompatible receiver');
    Exit;
  End;
  I := This_.P;
  If JxSlot(I, 0)^.K <> JX_STR Then
  Begin
    JxObjV(R, JxIterResult(JxUndefV, True));
    Exit;
  End;
  S := JxSlot(I, 0)^.P;
  P := Trunc(JxSlot(I, 1)^.N);
  If P >= JxSLen(S) Then
  Begin
    JxUndef(JxSlot(I, 0)^);
    JxObjV(R, JxIterResult(JxUndefV, True));
    Exit;
  End;
  C := JxCodePointAt(S, P, W);
  JxStrV(V, JxSubStr(S, P, W));
  JxNum(JxSlot(I, 1)^, P + W);
  JxObjV(R, JxIterResult(V, False));
End;

{ ==================================================================== }
{ Number                                                                 }
{ ==================================================================== }

Procedure NatNumberCtor(Argc, Argv : LongInt; Var This_, R : TJx);
Var D : Double; O : LongInt; P : TJx;
Begin
  D := 0;
  If Argc > 0 Then
  Begin
    If Not JxToNumeric(PJx(Argv)^, P) Then Exit;
    If P.K = JX_BIGINT Then D := JxBigToNum(P.P) Else D := P.N;
  End;
  If JxNewTgt.K = JX_UNDEF Then
  Begin
    JxNum(R, D);
    Exit;
  End;
  O := JxCreateFromCtor(JxNewTgt, JC_NUMBER, JI_NUMPROTO);
  If JxExc Then Exit;
  JxNum(JxSlot(O, 0)^, D);
  JxObjV(R, O);
End;

Function JxThisNum(Var T : TJx; Var D : Double) : Boolean;
Begin
  JxThisNum := True;
  If T.K = JX_NUM Then D := T.N
  Else If (T.K = JX_OBJ) And (JxCls(T.P) = JC_NUMBER) Then D := JxSlot(T.P, 0)^.N
  Else
  Begin
    JxThrowType('Number.prototype method called on incompatible receiver');
    JxThisNum := False;
  End;
End;

Procedure NatNumIsFinite(Argc, Argv : LongInt; Var This_, R : TJx);
Var V : PJx;
Begin
  V := JxArg(Argc, Argv, 0);
  JxBool(R, (V^.K = JX_NUM) And JxIsFinite(V^.N));
End;

Procedure NatNumIsNaN(Argc, Argv : LongInt; Var This_, R : TJx);
Var V : PJx;
Begin
  V := JxArg(Argc, Argv, 0);
  JxBool(R, (V^.K = JX_NUM) And JxIsNaN(V^.N));
End;

Procedure NatNumIsInteger(Argc, Argv : LongInt; Var This_, R : TJx);
Var V : PJx;
Begin
  V := JxArg(Argc, Argv, 0);
  JxBool(R, (V^.K = JX_NUM) And JxIsFinite(V^.N) And (JxTrunc(V^.N) = V^.N));
End;

Procedure NatNumIsSafeInteger(Argc, Argv : LongInt; Var This_, R : TJx);
Var V : PJx;
Begin
  V := JxArg(Argc, Argv, 0);
  JxBool(R, (V^.K = JX_NUM) And JxIsFinite(V^.N) And (JxTrunc(V^.N) = V^.N) And (Abs(V^.N) <= 9007199254740991.0));
End;

Procedure NatNumValueOf(Argc, Argv : LongInt; Var This_, R : TJx);
Var D : Double;
Begin
  If JxThisNum(This_, D) Then JxNum(R, D);
End;

{ chiffres decimaux exacts d'un double positif fini : JxExDig[0..JxExN-1],
  valeur = 0.d1d2... * 10^JxExK }
Var
  JxExDig : Array[0..1199] Of Byte;
  JxExN, JxExK : LongInt;

Procedure JxExactDigits(D : Double);
Var B : TJxBig; Mh, Ml, E, I, K, L, X : LongInt; S : String;
Begin
  JxDecomp(D, Mh, Ml, E);
  BigSetM(B, Mh, Ml);
  K := 0;
  If E >= 0 Then BigMul2k(B, E)
  Else
  Begin
    For I := 1 To -E Do BigMulS(B, 5);
    K := E;                         { valeur = B * 10^E }
  End;
  { chiffres de B (base 10000, poids faible d'abord) }
  JxExN := 0;
  For I := B.N - 1 DownTo 0 Do
  Begin
    X := B.D[I];
    If I = B.N - 1 Then
    Begin
      S := IStr(X);
      For L := 1 To Length(S) Do
      Begin
        JxExDig[JxExN] := Ord(S[L]) - 48; Inc(JxExN);
      End;
    End
    Else
    Begin
      JxExDig[JxExN] := X Div 1000; JxExDig[JxExN + 1] := (X Div 100) Mod 10;
      JxExDig[JxExN + 2] := (X Div 10) Mod 10; JxExDig[JxExN + 3] := X Mod 10;
      JxExN := JxExN + 4;
    End;
  End;
  JxExK := JxExN + K;
  { zeros de tete et de queue }
  I := 0;
  While (I < JxExN - 1) And (JxExDig[I] = 0) Do Inc(I);
  If I > 0 Then
  Begin
    For L := 0 To JxExN - I - 1 Do JxExDig[L] := JxExDig[L + I];
    JxExN := JxExN - I; JxExK := JxExK - I;
  End;
  While (JxExN > 1) And (JxExDig[JxExN - 1] = 0) Do Dec(JxExN);
End;

{ arrondi (moitie vers le haut) a P chiffres significatifs ; K ajuste }
Procedure JxExRound(P : LongInt);
Var I : LongInt; Up : Boolean;
Begin
  If P < 0 Then
  Begin
    JxExN := 0;
    Exit;
  End;
  If JxExN <= P Then
  Begin
    For I := JxExN To P - 1 Do JxExDig[I] := 0;
    JxExN := P;
    Exit;
  End;
  Up := JxExDig[P] >= 5;
  JxExN := P;
  If Up Then
  Begin
    I := P - 1;
    While (I >= 0) And (JxExDig[I] = 9) Do
    Begin
      JxExDig[I] := 0;
      Dec(I);
    End;
    If I >= 0 Then Inc(JxExDig[I])
    Else
    Begin
      For I := P - 1 DownTo 1 Do JxExDig[I] := JxExDig[I - 1];
      If P > 0 Then JxExDig[0] := 1;
      Inc(JxExK);
      If P = 0 Then
      Begin
        JxExDig[0] := 1; JxExN := 1;
      End;
    End;
  End;
End;

Procedure NatNumToFixed(Argc, Argv : LongInt; Var This_, R : TJx);
Var D, F : Double; Fd, I, P : LongInt; S : String; Neg : Boolean;
Begin
  If Not JxThisNum(This_, D) Then Exit;
  If Not JxToIntOrInf(JxArg(Argc, Argv, 0)^, F) Then Exit;
  If Not JxIsFinite(F) Or (F < 0) Or (F > 100) Then
  Begin
    JxThrowRange('toFixed() digits argument must be between 0 and 100');
    Exit;
  End;
  Fd := Trunc(F);
  If Not JxIsFinite(D) Then
  Begin
    JxStrV(R, JxStrP(JxNumToPStr(D)));
    Exit;
  End;
  If Abs(D) >= 1E21 Then
  Begin
    JxStrV(R, JxStrP(JxNumToPStr(D)));
    Exit;
  End;
  Neg := D < 0;
  If Neg Then D := -D;
  LxBufReset;
  If D = 0 Then
  Begin
    JxExN := 1; JxExDig[0] := 0; JxExK := 1;
  End
  Else
  Begin
    JxExactDigits(D);
    { arrondi a Fd decimales : chiffres significatifs = K + Fd }
    P := JxExK + Fd;
    If P < 0 Then
    Begin
      JxExN := 0; JxExK := 0;
    End
    Else JxExRound(P);
  End;
  If Neg And Not ((JxExN = 0) Or ((JxExN = 1) And (JxExDig[0] = 0))) Then LxBufAdd(45)
  Else If Neg Then
  Begin
    { -0.00 : le signe reste si la valeur n'est pas nulle }
    For I := 0 To JxExN - 1 Do If JxExDig[I] <> 0 Then
    Begin
      LxBufAdd(45);
      Break;
    End;
  End;
  { partie entiere }
  If JxExK <= 0 Then LxBufAdd(48)
  Else
    For I := 0 To JxExK - 1 Do
      If I < JxExN Then LxBufAdd(48 + JxExDig[I]) Else LxBufAdd(48);
  If Fd > 0 Then
  Begin
    LxBufAdd(46);
    For I := JxExK To JxExK + Fd - 1 Do
      If (I >= 0) And (I < JxExN) Then LxBufAdd(48 + JxExDig[I]) Else LxBufAdd(48);
  End;
  JxStrV(R, LxBufStr);
End;

Procedure NatNumToExponential(Argc, Argv : LongInt; Var This_, R : TJx);
Var D, F : Double; Fd, I, E : LongInt; Neg, Auto : Boolean; S : String;
Begin
  If Not JxThisNum(This_, D) Then Exit;
  If Not JxToIntOrInf(JxArg(Argc, Argv, 0)^, F) Then Exit;
  If Not JxIsFinite(D) Then
  Begin
    JxStrV(R, JxStrP(JxNumToPStr(D)));
    Exit;
  End;
  If Not JxIsFinite(F) Or (F < 0) Or (F > 100) Then
  Begin
    JxThrowRange('toExponential() argument must be between 0 and 100');
    Exit;
  End;
  Auto := JxArg(Argc, Argv, 0)^.K = JX_UNDEF;
  Fd := Trunc(F);
  Neg := D < 0;
  If Neg Then D := -D;
  LxBufReset;
  If Neg Then LxBufAdd(45);
  If D = 0 Then
  Begin
    JxExN := Fd + 1;
    For I := 0 To Fd Do JxExDig[I] := 0;
    JxExK := 1;
  End
  Else If Auto Then
  Begin
    JxShortest(D);
    JxExN := JxDigN;
    For I := 0 To JxDigN - 1 Do JxExDig[I] := JxDig[I];
    JxExK := JxDigK;
    Fd := JxExN - 1;
  End
  Else
  Begin
    JxExactDigits(D);
    JxExRound(Fd + 1);
  End;
  LxBufAdd(48 + JxExDig[0]);
  If Fd > 0 Then
  Begin
    LxBufAdd(46);
    For I := 1 To Fd Do
      If I < JxExN Then LxBufAdd(48 + JxExDig[I]) Else LxBufAdd(48);
  End;
  LxBufAdd(101);
  E := JxExK - 1;
  If D = 0 Then E := 0;
  If E >= 0 Then LxBufAdd(43) Else LxBufAdd(45);
  S := IStr(Abs(E));
  For I := 1 To Length(S) Do LxBufAdd(Ord(S[I]));
  JxStrV(R, LxBufStr);
End;

Procedure NatNumToPrecision(Argc, Argv : LongInt; Var This_, R : TJx);
Var D, F : Double; P, I, E : LongInt; Neg : Boolean; S : String;
Begin
  If Not JxThisNum(This_, D) Then Exit;
  If JxArg(Argc, Argv, 0)^.K = JX_UNDEF Then
  Begin
    JxStrV(R, JxStrP(JxNumToPStr(D)));
    Exit;
  End;
  If Not JxToIntOrInf(JxArg(Argc, Argv, 0)^, F) Then Exit;
  If Not JxIsFinite(D) Then
  Begin
    JxStrV(R, JxStrP(JxNumToPStr(D)));
    Exit;
  End;
  If Not JxIsFinite(F) Or (F < 1) Or (F > 100) Then
  Begin
    JxThrowRange('toPrecision() argument must be between 1 and 100');
    Exit;
  End;
  P := Trunc(F);
  Neg := D < 0;
  If Neg Then D := -D;
  LxBufReset;
  If Neg Then LxBufAdd(45);
  If D = 0 Then
  Begin
    JxExN := P;
    For I := 0 To P - 1 Do JxExDig[I] := 0;
    JxExK := 1;
  End
  Else
  Begin
    JxExactDigits(D);
    JxExRound(P);
  End;
  E := JxExK - 1;
  If D = 0 Then E := 0;
  If (E < -6) Or (E >= P) Then
  Begin
    LxBufAdd(48 + JxExDig[0]);
    If P > 1 Then
    Begin
      LxBufAdd(46);
      For I := 1 To P - 1 Do LxBufAdd(48 + JxExDig[I]);
    End;
    LxBufAdd(101);
    If E >= 0 Then LxBufAdd(43) Else LxBufAdd(45);
    S := IStr(Abs(E));
    For I := 1 To Length(S) Do LxBufAdd(Ord(S[I]));
  End
  Else If E >= 0 Then
  Begin
    For I := 0 To E Do LxBufAdd(48 + JxExDig[I]);
    If P > E + 1 Then
    Begin
      LxBufAdd(46);
      For I := E + 1 To P - 1 Do LxBufAdd(48 + JxExDig[I]);
    End;
  End
  Else
  Begin
    LxBufAdd(48); LxBufAdd(46);
    For I := 1 To -E - 1 Do LxBufAdd(48);
    For I := 0 To P - 1 Do LxBufAdd(48 + JxExDig[I]);
  End;
  JxStrV(R, LxBufStr);
End;

{ nombre -> chaine en base Radix (2..36) }
Function JxNumToRadix(D : Double; Radix : LongInt) : LongInt;
Var Neg : Boolean; IntP, Frac, Delta, Q : Double; Dig : Array[0..1100] Of Byte; N, I, K, Dg : LongInt;
    FracD : Array[0..1100] Of Byte; Nf : LongInt;
Begin
  If JxIsNaN(D) Then
  Begin
    JxNumToRadix := JxAt[A_NAN];
    Exit;
  End;
  If Not JxIsFinite(D) Then
  Begin
    If D > 0 Then JxNumToRadix := JxAt[A_INFINITY] Else JxNumToRadix := JxStrP('-Infinity');
    Exit;
  End;
  If D = 0 Then
  Begin
    JxNumToRadix := JxIdxKey(0);
    Exit;
  End;
  Neg := D < 0;
  If Neg Then D := -D;
  IntP := JxFloor(D);
  Frac := D - IntP;
  { partie fractionnaire : V8 (DoubleToRadixCString) }
  Delta := 0.5 * (JxNextUp(D) - D);
  If Delta < JxNextUp(0) Then Delta := JxNextUp(0);
  Nf := 0;
  If Frac >= Delta Then
  Begin
    Repeat
      Frac := Frac * Radix;
      Delta := Delta * Radix;
      Dg := Trunc(Frac);
      FracD[Nf] := Dg; Inc(Nf);
      Frac := Frac - Dg;
      If (Frac > 0.5) Or ((Frac = 0.5) And ((Dg And 1) = 1)) Then
      Begin
        If Frac + Delta > 1 Then
        Begin
          { arrondi vers le haut avec propagation }
          Repeat
            Dec(Nf);
            If Nf < 0 Then
            Begin
              IntP := IntP + 1;
              Nf := 0;
              Break;
            End;
            Dg := FracD[Nf] + 1;
            If Dg < Radix Then
            Begin
              FracD[Nf] := Dg;
              Inc(Nf);
              Break;
            End;
          Until False;
          Break;
        End;
      End;
    Until (Frac < Delta) Or (Nf >= 1100);
  End;
  { partie entiere }
  N := 0;
  While (IntP >= 1) And (N < 1100) Do
  Begin
    Q := JxFloor(IntP / Radix);
    Dg := Trunc(IntP - Q * Radix);
    If Dg < 0 Then Dg := 0;
    If Dg >= Radix Then Dg := Radix - 1;
    Dig[N] := Dg; Inc(N);
    IntP := Q;
  End;
  LxBufReset;
  If Neg Then LxBufAdd(45);
  If N = 0 Then LxBufAdd(48);
  For I := N - 1 DownTo 0 Do
    If Dig[I] < 10 Then LxBufAdd(48 + Dig[I]) Else LxBufAdd(87 + Dig[I]);
  If Nf > 0 Then
  Begin
    LxBufAdd(46);
    For I := 0 To Nf - 1 Do
      If FracD[I] < 10 Then LxBufAdd(48 + FracD[I]) Else LxBufAdd(87 + FracD[I]);
  End;
  JxNumToRadix := LxBufStr;
End;

Procedure NatNumToString(Argc, Argv : LongInt; Var This_, R : TJx);
Var D, Rd : Double;
Begin
  If Not JxThisNum(This_, D) Then Exit;
  Rd := 10;
  If JxArg(Argc, Argv, 0)^.K <> JX_UNDEF Then
    If Not JxToIntOrInf(JxArg(Argc, Argv, 0)^, Rd) Then Exit;
  If (Rd < 2) Or (Rd > 36) Then
  Begin
    JxThrowRange('toString() radix must be between 2 and 36');
    Exit;
  End;
  If Rd = 10 Then JxStrV(R, JxNumToStr(D)) Else JxStrV(R, JxNumToRadix(D, Trunc(Rd)));
End;

Procedure NatNumToLocale(Argc, Argv : LongInt; Var This_, R : TJx);
Var D : Double;
Begin
  If JxThisNum(This_, D) Then JxStrV(R, JxNumToStr(D));
End;

{ ==================================================================== }
{ Math                                                                   }
{ ==================================================================== }
Var JxRnd0, JxRnd1 : LongInt;

Function JxArgNum(Argc, Argv, I : LongInt; Var D : Double) : Boolean;
Begin
  JxArgNum := JxToNum(JxArg(Argc, Argv, I)^, D);
End;

Function JxArcTan2(Y, X : Double) : Double;
Var A : Double;
Begin
  If JxIsNaN(X) Or JxIsNaN(Y) Then
  Begin
    JxArcTan2 := JxNaN;
    Exit;
  End;
  If Y = 0 Then
  Begin
    If (X > 0) Or ((X = 0) And Not JxIsNegZero(X)) Then JxArcTan2 := Y
    Else If JxIsNegZero(Y) Then JxArcTan2 := -Pi Else JxArcTan2 := Pi;
    Exit;
  End;
  If X = 0 Then
  Begin
    If Y > 0 Then JxArcTan2 := Pi / 2 Else JxArcTan2 := -Pi / 2;
    Exit;
  End;
  If Not JxIsFinite(X) Then
  Begin
    If Not JxIsFinite(Y) Then
    Begin
      If X > 0 Then A := Pi / 4 Else A := 3 * Pi / 4;
      If Y < 0 Then A := -A;
      JxArcTan2 := A;
    End
    Else If X > 0 Then
    Begin
      If Y < 0 Then JxArcTan2 := JxMkD(LongInt($80000000), 0) Else JxArcTan2 := 0;
    End
    Else If Y < 0 Then JxArcTan2 := -Pi Else JxArcTan2 := Pi;
    Exit;
  End;
  If Not JxIsFinite(Y) Then
  Begin
    If Y > 0 Then JxArcTan2 := Pi / 2 Else JxArcTan2 := -Pi / 2;
    Exit;
  End;
  A := ArcTan(Y / X);
  If X < 0 Then
  Begin
    If Y >= 0 Then A := A + Pi Else A := A - Pi;
  End;
  JxArcTan2 := A;
End;

Function JxLog(X : Double) : Double;
Begin
  If JxIsNaN(X) Or (X < 0) Then JxLog := JxNaN
  Else If X = 0 Then JxLog := JxInf(True)
  Else If Not JxIsFinite(X) Then JxLog := X
  Else JxLog := Ln(X);
End;

Function JxExpD(X : Double) : Double;
Begin
  If JxIsNaN(X) Then JxExpD := X
  Else If Not JxIsFinite(X) Then
  Begin
    If X > 0 Then JxExpD := X Else JxExpD := 0;
  End
  Else If X > 709.8 Then JxExpD := JxInf(False)
  Else If X < -745.2 Then JxExpD := 0
  Else JxExpD := Exp(X);
End;

{ Mode : numero de la fonction a un argument }
Procedure JxMath1(Argc, Argv : LongInt; Var R : TJx; Mode : LongInt);
Var X, Y, T : Double; I : LongInt; Sg : Single;
Begin
  If Not JxArgNum(Argc, Argv, 0, X) Then Exit;
  Y := JxNaN;
  Case Mode Of
    0 : Y := Abs(X);
    1 : If JxIsNaN(X) Or Not JxIsFinite(X) Then Y := X Else
        Begin
          Y := JxFloor(X);
          If Y <> X Then Y := Y + 1;
          If (Y = 0) And (X < 0) Then Y := JxMkD(LongInt($80000000), 0);
        End;
    2 : If JxIsNaN(X) Or Not JxIsFinite(X) Then Y := X Else Y := JxFloor(X);
    3 : Y := JxTrunc(X);
    4 : If JxIsNaN(X) Or Not JxIsFinite(X) Or (X = 0) Then Y := X Else
        Begin
          Y := JxFloor(X);
          If X - Y >= 0.5 Then Y := Y + 1;
          If (Y = 0) And (X < 0) Then Y := JxMkD(LongInt($80000000), 0);
        End;
    5 : If JxIsNaN(X) Or (X = 0) Then Y := X Else If X > 0 Then Y := 1 Else Y := -1;
    6 : If JxIsNaN(X) Or (X < 0) Then Y := JxNaN Else If (X = 0) Or Not JxIsFinite(X) Then Y := X Else Y := Sqrt(X);
    7 : If JxIsNaN(X) Or (X = 0) Or Not JxIsFinite(X) Then Y := X Else
        Begin
          T := JxExpD(JxLog(Abs(X)) / 3);
          { correction (cubes exacts) }
          T := T - (T * T * T - Abs(X)) / (3 * T * T);
          If X < 0 Then Y := -T Else Y := T;
        End;
    8 : Y := JxExpD(X);
    9 : If (X = 0) Or JxIsNaN(X) Then Y := X Else If Abs(X) < 1E-5 Then Y := X + X * X / 2 + X * X * X / 6
        Else Y := JxExpD(X) - 1;
    10 : Y := JxLog(X);
    11 : If (X = 0) Or JxIsNaN(X) Then Y := X Else If X < -1 Then Y := JxNaN Else If X = -1 Then Y := JxInf(True)
         Else If Abs(X) < 1E-5 Then Y := X - X * X / 2 + X * X * X / 3 Else Y := JxLog(1 + X);
    12 : Begin
           Y := JxLog(X) / Ln(10);
           If JxIsFinite(Y) And (X > 0) Then
           Begin
             T := JxFloor(Y + 0.5);
             If (Abs(Y - T) < 1E-12) And (JxPow(10, T) = X) Then Y := T;
           End;
         End;
    13 : Begin
           Y := JxLog(X) / Ln(2);
           If JxIsFinite(Y) And (X > 0) Then
           Begin
             T := JxFloor(Y + 0.5);
             If (Abs(Y - T) < 1E-12) And (JxPow(2, T) = X) Then Y := T;
           End;
         End;
    14 : If JxIsFinite(X) Then Y := Sin(X);
    15 : If JxIsFinite(X) Then Y := Cos(X);
    16 : If JxIsFinite(X) Then Begin If X = 0 Then Y := X Else Y := Sin(X) / Cos(X); End;
    17 : If (X >= -1) And (X <= 1) Then
         Begin
           If X = 0 Then Y := X Else If X = 1 Then Y := Pi / 2 Else If X = -1 Then Y := -Pi / 2
           Else Y := ArcTan(X / Sqrt(1 - X * X));
         End;
    18 : If (X >= -1) And (X <= 1) Then
         Begin
           If X = 1 Then Y := 0 Else If X = -1 Then Y := Pi Else Y := Pi / 2 - ArcTan(X / Sqrt(1 - X * X));
         End;
    19 : If JxIsNaN(X) Or (X = 0) Then Y := X Else If Not JxIsFinite(X) Then
         Begin
           If X > 0 Then Y := Pi / 2 Else Y := -Pi / 2;
         End
         Else Y := ArcTan(X);
    20 : If (X = 0) Or JxIsNaN(X) Or Not JxIsFinite(X) Then Y := X
         Else If Abs(X) < 1E-5 Then Y := X + X * X * X / 6
         Else Y := (JxExpD(X) - JxExpD(-X)) / 2;
    21 : If JxIsNaN(X) Then Y := X Else If Not JxIsFinite(X) Then Y := JxInf(False)
         Else Y := (JxExpD(X) + JxExpD(-X)) / 2;
    22 : If (X = 0) Or JxIsNaN(X) Then Y := X Else If X > 20 Then Y := 1 Else If X < -20 Then Y := -1
         Else If Abs(X) < 1E-5 Then Y := X - X * X * X / 3
         Else Begin T := JxExpD(2 * X); Y := (T - 1) / (T + 1); End;
    23 : If (X = 0) Or JxIsNaN(X) Or Not JxIsFinite(X) Then Y := X
         Else If X < 0 Then Y := -JxLog(-X + Sqrt(X * X + 1)) Else Y := JxLog(X + Sqrt(X * X + 1));
    24 : If X < 1 Then Y := JxNaN Else If Not JxIsFinite(X) Then Y := X Else Y := JxLog(X + Sqrt(X * X - 1));
    25 : If (X = 0) Or JxIsNaN(X) Then Y := X Else If (X < -1) Or (X > 1) Then Y := JxNaN
         Else If X = 1 Then Y := JxInf(False) Else If X = -1 Then Y := JxInf(True)
         Else Y := 0.5 * JxLog((1 + X) / (1 - X));
    26 : Begin
           If JxIsNaN(X) Or Not JxIsFinite(X) Then Y := X
           Else
           Begin
             Sg := X;
             Y := Sg;
           End;
         End;
    27 : Begin
           I := JxD2U32(X);
           If I = 0 Then Y := 32
           Else
           Begin
             Y := 0;
             While (I And LongInt($80000000)) = 0 Do
             Begin
               I := I Shl 1;
               Y := Y + 1;
             End;
           End;
         End;
  End;
  JxNum(R, Y);
End;

Procedure NatMathAbs(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 0); End;
Procedure NatMathCeil(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 1); End;
Procedure NatMathFloor(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 2); End;
Procedure NatMathTrunc(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 3); End;
Procedure NatMathRound(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 4); End;
Procedure NatMathSign(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 5); End;
Procedure NatMathSqrt(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 6); End;
Procedure NatMathCbrt(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 7); End;
Procedure NatMathExp(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 8); End;
Procedure NatMathExpm1(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 9); End;
Procedure NatMathLog(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 10); End;
Procedure NatMathLog1p(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 11); End;
Procedure NatMathLog10(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 12); End;
Procedure NatMathLog2(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 13); End;
Procedure NatMathSin(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 14); End;
Procedure NatMathCos(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 15); End;
Procedure NatMathTan(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 16); End;
Procedure NatMathAsin(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 17); End;
Procedure NatMathAcos(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 18); End;
Procedure NatMathAtan(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 19); End;
Procedure NatMathSinh(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 20); End;
Procedure NatMathCosh(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 21); End;
Procedure NatMathTanh(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 22); End;
Procedure NatMathAsinh(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 23); End;
Procedure NatMathAcosh(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 24); End;
Procedure NatMathAtanh(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 25); End;
Procedure NatMathFround(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 26); End;
Procedure NatMathClz32(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMath1(Argc, Argv, R, 27); End;

Procedure NatMathAtan2(Argc, Argv : LongInt; Var This_, R : TJx);
Var Y, X : Double;
Begin
  If Not JxArgNum(Argc, Argv, 0, Y) Then Exit;
  If Not JxArgNum(Argc, Argv, 1, X) Then Exit;
  JxNum(R, JxArcTan2(Y, X));
End;

Procedure NatMathPow(Argc, Argv : LongInt; Var This_, R : TJx);
Var X, Y : Double;
Begin
  If Not JxArgNum(Argc, Argv, 0, X) Then Exit;
  If Not JxArgNum(Argc, Argv, 1, Y) Then Exit;
  JxNum(R, JxPow(X, Y));
End;

Procedure NatMathImul(Argc, Argv : LongInt; Var This_, R : TJx);
Var A, B : LongInt; X, Y, L, H : Double;
Begin
  If Not JxArgNum(Argc, Argv, 0, X) Then Exit;
  If Not JxArgNum(Argc, Argv, 1, Y) Then Exit;
  A := JxD2I32(X); B := JxD2I32(Y);
  { produit modulo 2^32 en deux moities de 16 bits }
  L := JxU32ToD(A And $FFFF) * JxU32ToD(B);
  H := JxU32ToD((A Shr 16) And $FFFF) * JxU32ToD(B);
  JxNum(R, JxD2I32(JxModU32(L) + JxModU32(JxModU32(H) * 65536.0)));
End;

Procedure JxMinMax(Argc, Argv : LongInt; Var R : TJx; IsMax : Boolean);
Var I : LongInt; D, Res : Double; NaN : Boolean;
Begin
  If IsMax Then Res := JxInf(True) Else Res := JxInf(False);
  NaN := False;
  For I := 0 To Argc - 1 Do
  Begin
    If Not JxToNum(PJx(Argv + I * 16)^, D) Then Exit;
    If JxIsNaN(D) Then NaN := True
    Else If IsMax Then
    Begin
      If (D > Res) Or ((D = 0) And (Res = 0) And Not JxIsNegZero(D)) Then Res := D;
    End
    Else If (D < Res) Or ((D = 0) And (Res = 0) And JxIsNegZero(D)) Then Res := D;
  End;
  If NaN Then Res := JxNaN;
  JxNum(R, Res);
End;

Procedure NatMathMax(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMinMax(Argc, Argv, R, True); End;
Procedure NatMathMin(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxMinMax(Argc, Argv, R, False); End;

Procedure NatMathHypot(Argc, Argv : LongInt; Var This_, R : TJx);
Var I : LongInt; D, M, S : Double; Inf, NaN : Boolean; Vals : Array[0..63] Of Double;
Begin
  M := 0; Inf := False; NaN := False;
  For I := 0 To Argc - 1 Do
  Begin
    If Not JxToNum(PJx(Argv + I * 16)^, D) Then Exit;
    If I < 64 Then Vals[I] := D;
    If Not JxIsFinite(D) And Not JxIsNaN(D) Then Inf := True;
    If JxIsNaN(D) Then NaN := True;
    If Abs(D) > M Then M := Abs(D);
  End;
  If Inf Then
  Begin
    JxNum(R, JxInf(False));
    Exit;
  End;
  If NaN Then
  Begin
    JxNum(R, JxNaN);
    Exit;
  End;
  If M = 0 Then
  Begin
    JxNum(R, 0);
    Exit;
  End;
  S := 0;
  For I := 0 To Argc - 1 Do
    If I < 64 Then S := S + (Vals[I] / M) * (Vals[I] / M);
  JxNum(R, M * Sqrt(S));
End;

Procedure NatMathRandom(Argc, Argv : LongInt; Var This_, R : TJx);
Var X : LongInt;
Begin
  { xorshift32 x 2 : 53 bits }
  X := JxRnd0;
  X := X Xor (X Shl 13); X := X Xor (X Shr 17); X := X Xor (X Shl 5);
  JxRnd0 := X;
  X := JxRnd1;
  X := X Xor (X Shl 13); X := X Xor (X Shr 17); X := X Xor (X Shl 5);
  JxRnd1 := X;
  JxNum(R, (JxU32ToD(JxRnd0) * 2097152.0 + (JxU32ToD(JxRnd1) / 2048.0)) / 9007199254740992.0);
  If R.N >= 1 Then R.N := 0.5;
End;

Procedure JxInitString;
Var Sp, F, Np, M, P : LongInt; V : TJx;
Begin
  JxUniCased := -1; JxUniCI := -1;
  { String }
  Sp := JxObjNew(JC_STRING, JxIntr[JI_OBJPROTO]);
  PJxL(Sp + JO_FL)^ := PJxL(Sp + JO_FL)^ Or JF_EXOTIC;
  JxStrV(JxSlot(Sp, 0)^, JxAt[A_EMPTY]);
  JxDefNum(Sp, JxAt[A_LENGTH], 0, 0);
  JxIntr[JI_STRPROTO] := Sp;
  F := JxMakeCtor('String', NatStringCtor, 1, Sp);
  JxIntr[JI_STRCTOR] := F;
  JxDefMethod(F, 'fromCharCode', NatStrFromCharCode, 1);
  JxDefMethod(F, 'fromCodePoint', NatStrFromCodePoint, 1);
  JxDefMethod(F, 'raw', NatStrRaw, 1);
  JxDefGlobal('String', F);
  JxDefMethod(Sp, 'at', NatStrAt, 1);
  JxDefMethod(Sp, 'charAt', NatStrCharAt, 1);
  JxDefMethod(Sp, 'charCodeAt', NatStrCharCodeAt, 1);
  JxDefMethod(Sp, 'codePointAt', NatStrCodePointAt, 1);
  JxDefMethod(Sp, 'concat', NatStrConcat, 1);
  JxDefMethod(Sp, 'endsWith', NatStrEndsWith, 1);
  JxDefMethod(Sp, 'includes', NatStrIncludes, 1);
  JxDefMethod(Sp, 'indexOf', NatStrIndexOf, 1);
  JxDefMethod(Sp, 'isWellFormed', NatStrIsWellFormed, 0);
  JxDefMethod(Sp, 'lastIndexOf', NatStrLastIndexOf, 1);
  JxDefMethod(Sp, 'localeCompare', NatStrLocaleCompare, 1);
  JxDefMethod(Sp, 'match', NatStrMatch, 1);
  JxDefMethod(Sp, 'matchAll', NatStrMatchAll, 1);
  JxDefMethod(Sp, 'normalize', NatStrNormalize, 0);
  JxDefMethod(Sp, 'padEnd', NatStrPadEnd, 1);
  JxDefMethod(Sp, 'padStart', NatStrPadStart, 1);
  JxDefMethod(Sp, 'repeat', NatStrRepeat, 1);
  JxDefMethod(Sp, 'replace', NatStrReplace, 2);
  JxDefMethod(Sp, 'replaceAll', NatStrReplaceAll, 2);
  JxDefMethod(Sp, 'search', NatStrSearch, 1);
  JxDefMethod(Sp, 'slice', NatStrSlice, 2);
  JxDefMethod(Sp, 'split', NatStrSplit, 2);
  JxDefMethod(Sp, 'startsWith', NatStrStartsWith, 1);
  JxDefMethod(Sp, 'substr', NatStrSubstr, 2);
  JxDefMethod(Sp, 'substring', NatStrSubstring, 2);
  JxDefMethod(Sp, 'toLocaleLowerCase', NatStrLower, 0);
  JxDefMethod(Sp, 'toLocaleUpperCase', NatStrUpper, 0);
  JxDefMethod(Sp, 'toLowerCase', NatStrLower, 0);
  JxDefMethod(Sp, 'toString', NatStrToString, 0);
  JxDefMethod(Sp, 'toUpperCase', NatStrUpper, 0);
  JxDefMethod(Sp, 'toWellFormed', NatStrToWellFormed, 0);
  JxDefMethod(Sp, 'trim', NatStrTrim, 0);
  M := JxDefMethod(Sp, 'trimEnd', NatStrTrimEnd, 0);
  JxDefObj(Sp, JxAtomP('trimRight'), M, JP_WC);
  M := JxDefMethod(Sp, 'trimStart', NatStrTrimStart, 0);
  JxDefObj(Sp, JxAtomP('trimLeft'), M, JP_WC);
  JxDefMethod(Sp, 'valueOf', NatStrToString, 0);
  JxDefMethodS(Sp, JxWks[JW_ITERATOR], NatStrIter, 0);
  JxDefMethod(Sp, 'anchor', NatStrAnchor, 1); JxDefMethod(Sp, 'big', NatStrBig, 0);
  JxDefMethod(Sp, 'blink', NatStrBlink, 0); JxDefMethod(Sp, 'bold', NatStrBold, 0);
  JxDefMethod(Sp, 'fixed', NatStrFixed, 0); JxDefMethod(Sp, 'fontcolor', NatStrFontcolor, 1);
  JxDefMethod(Sp, 'fontsize', NatStrFontsize, 1); JxDefMethod(Sp, 'italics', NatStrItalics, 0);
  JxDefMethod(Sp, 'link', NatStrLink, 1); JxDefMethod(Sp, 'small', NatStrSmall, 0);
  JxDefMethod(Sp, 'strike', NatStrStrike, 0); JxDefMethod(Sp, 'sub', NatStrSub, 0);
  JxDefMethod(Sp, 'sup', NatStrSup, 0);
  P := JxObjNew(JC_OBJECT, JxIntr[JI_ITERPROTO]);
  JxIntr[JI_STRITERPROTO] := P;
  JxDefMethod(P, 'next', NatStrIterNext, 0);
  JxDefStr(P, JxWks[JW_TOSTRINGTAG], JxAtomP('String Iterator'), JP_C);
  { Number }
  Np := JxObjNew(JC_NUMBER, JxIntr[JI_OBJPROTO]);
  JxNum(JxSlot(Np, 0)^, 0);
  JxIntr[JI_NUMPROTO] := Np;
  F := JxMakeCtor('Number', NatNumberCtor, 1, Np);
  JxIntr[JI_NUMCTOR] := F;
  JxDefNum(F, JxAtomP('EPSILON'), JxMkD($3CB00000, 0), 0);
  JxDefNum(F, JxAtomP('MAX_SAFE_INTEGER'), 9007199254740991.0, 0);
  JxDefNum(F, JxAtomP('MIN_SAFE_INTEGER'), -9007199254740991.0, 0);
  JxDefNum(F, JxAtomP('MAX_VALUE'), JxMkD($7FEFFFFF, LongInt($FFFFFFFF)), 0);
  JxDefNum(F, JxAtomP('MIN_VALUE'), JxMkD(0, 1), 0);
  JxDefNum(F, JxAt[A_NAN], JxNaN, 0);
  JxDefNum(F, JxAtomP('NEGATIVE_INFINITY'), JxInf(True), 0);
  JxDefNum(F, JxAtomP('POSITIVE_INFINITY'), JxInf(False), 0);
  JxDefMethod(F, 'isFinite', NatNumIsFinite, 1);
  JxDefMethod(F, 'isInteger', NatNumIsInteger, 1);
  JxDefMethod(F, 'isNaN', NatNumIsNaN, 1);
  JxDefMethod(F, 'isSafeInteger', NatNumIsSafeInteger, 1);
  JxGet(JxGlobal, JxAtomP('parseFloat'), V);
  JxDefData(F, JxAtomP('parseFloat'), V, JP_WC);
  JxGet(JxGlobal, JxAtomP('parseInt'), V);
  JxDefData(F, JxAtomP('parseInt'), V, JP_WC);
  JxDefGlobal('Number', F);
  JxDefMethod(Np, 'toExponential', NatNumToExponential, 1);
  JxDefMethod(Np, 'toFixed', NatNumToFixed, 1);
  JxDefMethod(Np, 'toLocaleString', NatNumToLocale, 0);
  JxDefMethod(Np, 'toPrecision', NatNumToPrecision, 1);
  JxDefMethod(Np, 'toString', NatNumToString, 1);
  JxDefMethod(Np, 'valueOf', NatNumValueOf, 0);
  { Math }
  M := JxNewObject;
  JxDefNum(M, JxAtomP('E'), Exp(1), 0);
  JxDefNum(M, JxAtomP('LN10'), Ln(10), 0);
  JxDefNum(M, JxAtomP('LN2'), Ln(2), 0);
  JxDefNum(M, JxAtomP('LOG10E'), 1 / Ln(10), 0);
  JxDefNum(M, JxAtomP('LOG2E'), 1 / Ln(2), 0);
  JxDefNum(M, JxAtomP('PI'), Pi, 0);
  JxDefNum(M, JxAtomP('SQRT1_2'), Sqrt(0.5), 0);
  JxDefNum(M, JxAtomP('SQRT2'), Sqrt(2), 0);
  JxDefStr(M, JxWks[JW_TOSTRINGTAG], JxAtomP('Math'), JP_C);
  JxDefMethod(M, 'abs', NatMathAbs, 1); JxDefMethod(M, 'acos', NatMathAcos, 1);
  JxDefMethod(M, 'acosh', NatMathAcosh, 1); JxDefMethod(M, 'asin', NatMathAsin, 1);
  JxDefMethod(M, 'asinh', NatMathAsinh, 1); JxDefMethod(M, 'atan', NatMathAtan, 1);
  JxDefMethod(M, 'atanh', NatMathAtanh, 1); JxDefMethod(M, 'atan2', NatMathAtan2, 2);
  JxDefMethod(M, 'cbrt', NatMathCbrt, 1); JxDefMethod(M, 'ceil', NatMathCeil, 1);
  JxDefMethod(M, 'clz32', NatMathClz32, 1); JxDefMethod(M, 'cos', NatMathCos, 1);
  JxDefMethod(M, 'cosh', NatMathCosh, 1); JxDefMethod(M, 'exp', NatMathExp, 1);
  JxDefMethod(M, 'expm1', NatMathExpm1, 1); JxDefMethod(M, 'floor', NatMathFloor, 1);
  JxDefMethod(M, 'fround', NatMathFround, 1); JxDefMethod(M, 'hypot', NatMathHypot, 2);
  JxDefMethod(M, 'imul', NatMathImul, 2); JxDefMethod(M, 'log', NatMathLog, 1);
  JxDefMethod(M, 'log1p', NatMathLog1p, 1); JxDefMethod(M, 'log10', NatMathLog10, 1);
  JxDefMethod(M, 'log2', NatMathLog2, 1); JxDefMethod(M, 'max', NatMathMax, 2);
  JxDefMethod(M, 'min', NatMathMin, 2); JxDefMethod(M, 'pow', NatMathPow, 2);
  JxDefMethod(M, 'random', NatMathRandom, 0); JxDefMethod(M, 'round', NatMathRound, 1);
  JxDefMethod(M, 'sign', NatMathSign, 1); JxDefMethod(M, 'sin', NatMathSin, 1);
  JxDefMethod(M, 'sinh', NatMathSinh, 1); JxDefMethod(M, 'sqrt', NatMathSqrt, 1);
  JxDefMethod(M, 'tan', NatMathTan, 1); JxDefMethod(M, 'tanh', NatMathTanh, 1);
  JxDefMethod(M, 'trunc', NatMathTrunc, 1);
  JxDefGlobal('Math', M);
  JxRnd0 := 123456789; JxRnd1 := 362436069;
End;
