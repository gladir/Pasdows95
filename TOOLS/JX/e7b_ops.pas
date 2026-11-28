{ ==================================================================== }
{ Moteur Jx : operateurs et operations du bytecode                      }
{ ==================================================================== }

Function JxBigBinary(Op : LongInt; Var A, B, R : TJx) : Boolean; Forward;
Function JxBigUnary(Op : LongInt; Var A, R : TJx) : Boolean; Forward;

{ reste exact (fmod) }
Function JxFMod(A, B : Double) : Double;
Var Neg : Boolean; X, Y, T : Double;
Begin
  If JxIsNaN(A) Or JxIsNaN(B) Or Not JxIsFinite(A) Or (B = 0) Then
  Begin
    JxFMod := JxNaN;
    Exit;
  End;
  If Not JxIsFinite(B) Then
  Begin
    JxFMod := A;
    Exit;
  End;
  If A = 0 Then
  Begin
    JxFMod := A;
    Exit;
  End;
  Neg := A < 0;
  X := Abs(A); Y := Abs(B);
  While X >= Y Do
  Begin
    T := Y;
    While T * 2 <= X Do
    Begin
      T := T * 2;
      If Not JxIsFinite(T * 2) Then Break;
    End;
    X := X - T;
  End;
  If Neg Then X := -X;
  If X = 0 Then
  Begin
    If Neg Then X := JxMkD(LongInt($80000000), 0) Else X := 0;
  End;
  JxFMod := X;
End;

Function JxPowI(X : Double; N : LongInt) : Double;
Var R : Double; Neg : Boolean;
Begin
  Neg := N < 0;
  If Neg Then N := -N;
  R := 1;
  While N > 0 Do
  Begin
    If (N And 1) <> 0 Then R := R * X;
    X := X * X;
    N := N Shr 1;
  End;
  If Neg Then R := 1 / R;
  JxPowI := R;
End;

Function JxPow(X, Y : Double) : Double;
Var Ay : Double;
Begin
  If JxIsNaN(Y) Then
  Begin
    JxPow := JxNaN;
    Exit;
  End;
  If Y = 0 Then
  Begin
    JxPow := 1;
    Exit;
  End;
  If JxIsNaN(X) Then
  Begin
    JxPow := JxNaN;
    Exit;
  End;
  Ay := Abs(Y);
  If Not JxIsFinite(Y) Then
  Begin
    If Abs(X) = 1 Then JxPow := JxNaN
    Else If (Abs(X) > 1) = (Y > 0) Then JxPow := JxInf(False)
    Else JxPow := 0;
    Exit;
  End;
  If Not JxIsFinite(X) Then
  Begin
    If X > 0 Then
    Begin
      If Y > 0 Then JxPow := X Else JxPow := 0;
    End
    Else
    Begin
      { -Infinity }
      If (Y = Int(Y)) And (JxFMod(Ay, 2) = 1) Then
      Begin
        If Y > 0 Then JxPow := X Else JxPow := JxMkD(LongInt($80000000), 0);
      End
      Else If Y > 0 Then JxPow := JxInf(False) Else JxPow := 0;
    End;
    Exit;
  End;
  If X = 0 Then
  Begin
    If JxIsNegZero(X) And (Y = Int(Y)) And (JxFMod(Ay, 2) = 1) Then
    Begin
      If Y > 0 Then JxPow := X Else JxPow := JxInf(True);
    End
    Else If Y > 0 Then JxPow := 0 Else JxPow := JxInf(False);
    Exit;
  End;
  If (Y = Int(Y)) And (Ay < 2147483647.0) Then
  Begin
    JxPow := JxPowI(X, Trunc(Y));
    Exit;
  End;
  If X < 0 Then
  Begin
    JxPow := JxNaN;
    Exit;
  End;
  If Y = 0.5 Then JxPow := Sqrt(X)
  Else JxPow := Exp(Y * Ln(X));
End;

{ ToNumeric : nombre ou BigInt }
Function JxToNumeric(Var V, R : TJx) : Boolean;
Var P : TJx; D : Double;
Begin
  JxToNumeric := True;
  If (V.K = JX_NUM) Or (V.K = JX_BIGINT) Then
  Begin
    R := V;
    Exit;
  End;
  JxToNumeric := False;
  If V.K = JX_OBJ Then
  Begin
    If Not JxToPrim(V, 1, P) Then Exit;
    If P.K = JX_BIGINT Then
    Begin
      R := P;
      JxToNumeric := True;
      Exit;
    End;
  End
  Else P := V;
  If Not JxToNum(P, D) Then Exit;
  JxNum(R, D);
  JxToNumeric := True;
End;

Function JxAddV(Var A, B, R : TJx) : Boolean;
Var Pa, Pb, Na, Nb : TJx; Sa, Sb : LongInt;
Begin
  JxAddV := True;
  If (A.K = JX_NUM) And (B.K = JX_NUM) Then
  Begin
    JxNum(R, A.N + B.N);
    Exit;
  End;
  If (A.K = JX_STR) And (B.K = JX_STR) Then
  Begin
    JxStrV(R, JxConcat(A.P, B.P));
    Exit;
  End;
  JxAddV := False;
  If Not JxToPrim(A, 0, Pa) Then Exit;
  If Not JxToPrim(B, 0, Pb) Then Exit;
  If (Pa.K = JX_STR) Or (Pb.K = JX_STR) Then
  Begin
    If Not JxToStr(Pa, Sa) Then Exit;
    If Not JxToStr(Pb, Sb) Then Exit;
    JxStrV(R, JxConcat(Sa, Sb));
    JxAddV := True;
    Exit;
  End;
  If Not JxToNumeric(Pa, Na) Then Exit;
  If Not JxToNumeric(Pb, Nb) Then Exit;
  If (Na.K = JX_NUM) And (Nb.K = JX_NUM) Then
  Begin
    JxNum(R, Na.N + Nb.N);
    JxAddV := True;
  End
  Else If (Na.K = JX_BIGINT) And (Nb.K = JX_BIGINT) Then JxAddV := JxBigBinary(OP_ADD, Na, Nb, R)
  Else JxThrowType('Cannot mix BigInt and other types, use explicit conversions');
End;

Function JxShiftCnt(D : Double) : LongInt;
Begin
  JxShiftCnt := JxD2I32(D) And 31;
End;

{ operateurs numeriques (sauf +) }
Function JxArith(Op : LongInt; Var A, B, R : TJx) : Boolean;
Var Na, Nb : TJx; X, Y, D : Double; I, J : LongInt;
Begin
  JxArith := False;
  If (A.K = JX_NUM) And (B.K = JX_NUM) Then
  Begin
    Na := A; Nb := B;
  End
  Else
  Begin
    If Not JxToNumeric(A, Na) Then Exit;
    If Not JxToNumeric(B, Nb) Then Exit;
    If (Na.K = JX_BIGINT) Or (Nb.K = JX_BIGINT) Then
    Begin
      If Na.K <> Nb.K Then JxThrowType('Cannot mix BigInt and other types, use explicit conversions')
      Else JxArith := JxBigBinary(Op, Na, Nb, R);
      Exit;
    End;
  End;
  X := Na.N; Y := Nb.N;
  Case Op Of
    OP_SUB : D := X - Y;
    OP_MUL : D := X * Y;
    OP_DIV :
      If Y = 0 Then
      Begin
        If (X = 0) Or JxIsNaN(X) Then D := JxNaN
        Else D := JxInf((X < 0) <> JxIsNegZero(Y));
      End
      Else D := X / Y;
    OP_MOD : D := JxFMod(X, Y);
    OP_POW : D := JxPow(X, Y);
    OP_SHL : D := JxD2I32(JxU32ToD(JxD2I32(X) Shl JxShiftCnt(Y)));
    OP_SAR :
      Begin
        I := JxD2I32(X); J := JxShiftCnt(Y);
        If I >= 0 Then D := I Shr J
        Else D := -1 - ((-1 - I) Shr J);
      End;
    OP_SHR : D := JxU32ToD(JxD2U32(X) Shr JxShiftCnt(Y));
    OP_BAND : D := JxD2I32(X) And JxD2I32(Y);
    OP_BOR : D := JxD2I32(X) Or JxD2I32(Y);
    OP_BXOR : D := JxD2I32(X) Xor JxD2I32(Y);
  Else
    D := JxNaN;
  End;
  JxNum(R, D);
  JxArith := True;
End;

Function JxBigCmpNum(B : LongInt; D : Double) : LongInt; Forward;

{ comparaison abstraite : Res 0 faux, 1 vrai, 2 indefini (NaN) ; A < B }
Function JxLess(Var A, B : TJx; LeftFirst : Boolean; Var Res : LongInt) : Boolean;
Var Pa, Pb, Na, Nb : TJx; C : LongInt;
Begin
  JxLess := False;
  If (A.K = JX_NUM) And (B.K = JX_NUM) Then
  Begin
    If JxIsNaN(A.N) Or JxIsNaN(B.N) Then Res := 2
    Else If A.N < B.N Then Res := 1 Else Res := 0;
    JxLess := True;
    Exit;
  End;
  If LeftFirst Then
  Begin
    If Not JxToPrim(A, 1, Pa) Then Exit;
    If Not JxToPrim(B, 1, Pb) Then Exit;
  End
  Else
  Begin
    If Not JxToPrim(B, 1, Pb) Then Exit;
    If Not JxToPrim(A, 1, Pa) Then Exit;
  End;
  If (Pa.K = JX_STR) And (Pb.K = JX_STR) Then
  Begin
    If JxStrCmp(Pa.P, Pb.P) < 0 Then Res := 1 Else Res := 0;
    JxLess := True;
    Exit;
  End;
  If (Pa.K = JX_BIGINT) And (Pb.K = JX_STR) Then
  Begin
    If Not JxStrToBig(Pb.P, Nb) Then Res := 2
    Else If JxBigCmp(Pa.P, Nb.P) < 0 Then Res := 1 Else Res := 0;
    JxLess := True;
    Exit;
  End;
  If (Pa.K = JX_STR) And (Pb.K = JX_BIGINT) Then
  Begin
    If Not JxStrToBig(Pa.P, Na) Then Res := 2
    Else If JxBigCmp(Na.P, Pb.P) < 0 Then Res := 1 Else Res := 0;
    JxLess := True;
    Exit;
  End;
  If Not JxToNumeric(Pa, Na) Then Exit;
  If Not JxToNumeric(Pb, Nb) Then Exit;
  If (Na.K = JX_NUM) And (Nb.K = JX_NUM) Then
  Begin
    If JxIsNaN(Na.N) Or JxIsNaN(Nb.N) Then Res := 2
    Else If Na.N < Nb.N Then Res := 1 Else Res := 0;
  End
  Else If (Na.K = JX_BIGINT) And (Nb.K = JX_BIGINT) Then
  Begin
    If JxBigCmp(Na.P, Nb.P) < 0 Then Res := 1 Else Res := 0;
  End
  Else If Na.K = JX_BIGINT Then
  Begin
    If JxIsNaN(Nb.N) Then Res := 2
    Else If JxBigCmpNum(Na.P, Nb.N) < 0 Then Res := 1 Else Res := 0;
  End
  Else
  Begin
    If JxIsNaN(Na.N) Then Res := 2
    Else If JxBigCmpNum(Nb.P, Na.N) > 0 Then Res := 1 Else Res := 0;
  End;
  JxLess := True;
End;

{ InstanceofOperator }
Function JxInstanceOf(Var V, C : TJx; Var B : Boolean) : Boolean;
Var H, R : TJx;
Begin
  JxInstanceOf := False;
  If C.K <> JX_OBJ Then
  Begin
    JxThrowType('Right-hand side of ''instanceof'' is not an object');
    Exit;
  End;
  If Not JxGetMethod(C, JxWks[JW_HASINSTANCE], H) Then Exit;
  If H.K <> JX_UNDEF Then
  Begin
    If Not JxCallFn(H, C, 1, LongInt(@V), R) Then Exit;
    B := JxToBool(R);
    JxInstanceOf := True;
    Exit;
  End;
  If Not JxIsCallable(C) Then
  Begin
    JxThrowType('Right-hand side of ''instanceof'' is not callable');
    Exit;
  End;
  JxInstanceOf := JxOrdHasInstance(C, V, B);
End;

{ O[K] : base quelconque, cle quelconque }
Function JxGetKeyed(Var O, K, R : TJx) : Boolean;
Var I, Key : LongInt; D : Double;
Begin
  JxGetKeyed := False;
  If (O.K = JX_OBJ) And (K.K = JX_NUM) Then
  Begin
    D := K.N;
    If (JxCls(O.P) = JC_ARRAY) And (D >= 0) And (D < 2147483647.0) And ((PJxL(O.P + JO_FL)^ And JF_EXOTIC) = 0) Then
    Begin
      I := Trunc(D);
      If (I = D) And (I < PJxL(O.P + JO_NEL)^) And (JxEl(O.P, I)^.K <> JX_EMPTY) Then
      Begin
        R := JxEl(O.P, I)^;
        JxGetKeyed := True;
        Exit;
      End;
    End;
  End
  Else If (O.K = JX_STR) And (K.K = JX_NUM) Then
  Begin
    D := K.N;
    If (D >= 0) And (D < JxSLen(O.P)) And (D = Int(D)) Then
    Begin
      JxStrV(R, JxCharStr(JxSCh(O.P, Trunc(D))));
      JxGetKeyed := True;
      Exit;
    End;
  End;
  If (O.K = JX_UNDEF) Or (O.K = JX_NULL) Then
  Begin
    If (K.K = JX_STR) Or (K.K = JX_NUM) Then
    Begin
      If Not JxToKey(K, Key) Then Exit;
      JxThrowType('Cannot read properties of ' + JxBaseName(O) + ' (reading ''' + JxKeyPStr(Key) + ''')');
    End
    Else JxThrowType('Cannot read properties of ' + JxBaseName(O));
    Exit;
  End;
  If Not JxToKey(K, Key) Then Exit;
  JxGetKeyed := JxGetVV(O, Key, R);
End;

Function JxSetKeyed(Var O, K, V : TJx; Strict : Boolean) : Boolean;
Var I, Key : LongInt; D : Double;
Begin
  JxSetKeyed := False;
  If (O.K = JX_OBJ) And (K.K = JX_NUM) Then
  Begin
    D := K.N;
    If (JxCls(O.P) = JC_ARRAY) And (D >= 0) And (D < 2147483647.0) And
       ((PJxL(O.P + JO_FL)^ And (JF_EXOTIC Or JF_SLOWARR)) = 0) Then
    Begin
      I := Trunc(D);
      If (I = D) And (I < PJxL(O.P + JO_NEL)^) And (JxEl(O.P, I)^.K <> JX_EMPTY) Then
      Begin
        JxEl(O.P, I)^ := V;
        JxSetKeyed := True;
        Exit;
      End;
    End;
  End;
  If (O.K = JX_UNDEF) Or (O.K = JX_NULL) Then
  Begin
    JxThrowType('Cannot set properties of ' + JxBaseName(O));
    Exit;
  End;
  If Not JxToKey(K, Key) Then Exit;
  JxSetKeyed := JxSetVV(O, Key, V, Strict);
End;

{ --- for-in : objet enumerateur (JC_FORIN) : S1 objet courant, S2 VALS
  des cles, S3 indice ; les cles deja vues sont dans un objet --- }
Function JxForInNew(Var V : TJx; Var R : TJx) : Boolean;
Var E, O, L, Seen, I, N, K, C : LongInt; D : TJxDesc; Keys : LongInt; T : TJx;
Begin
  JxForInNew := False;
  E := JxObjNew(JC_FORIN, 0);
  JxObjV(R, E);
  If (V.K = JX_UNDEF) Or (V.K = JX_NULL) Then
  Begin
    JxSlot(E, 1)^.K := JX_INTERNAL; JxSlot(E, 1)^.P := JxValsNew(0);
    JxForInNew := True;
    Exit;
  End;
  If Not JxToObj(V, O) Then Exit;
  { liste complete des cles (chaine de prototypes), sans doublons }
  Seen := JxObjNew(JC_OBJECT, 0);
  L := JxValsNew(16); C := 0;
  While O <> 0 Do
  Begin
    Keys := JxOwnKeys(O);
    If JxExc Then Exit;
    For I := 0 To JxValsCap(Keys) - 1 Do
    Begin
      If JxValAt(Keys, I)^.K <> JX_STR Then Continue;
      K := JxValAt(Keys, I)^.P;
      If JxOwnEnt(Seen, K) <> 0 Then Continue;
      JxUndef(T);
      JxPropAdd(Seen, K, 0, T);
      If Not JxGetOwn(O, K, D) Then
      Begin
        If JxExc Then Exit;
        Continue;
      End;
      If (D.A And JP_E) = 0 Then Continue;
      If C >= JxValsCap(L) Then
      Begin
        N := JxValsNew(C * 2);
        JxCopy(L + 8, N + 8, C * 16);
        L := N;
      End;
      { objet proprietaire : verifie a l'iteration }
      JxStrV(JxValAt(L, C)^, K);
      JxValAt(L, C)^.N := O;
      Inc(C);
    End;
    O := JxGetProtoOf(O);
    If JxExc Then Exit;
  End;
  PJxL(L + 4)^ := C;
  JxSlot(E, 1)^.K := JX_INTERNAL; JxSlot(E, 1)^.P := L;
  JxNum(JxSlot(E, 2)^, 0);
  JxForInNew := True;
End;

{ cle suivante ; False : fin (ou exception) }
Function JxForInNext(E : LongInt; Var K : TJx) : Boolean;
Var L, I, O : LongInt; D : TJxDesc;
Begin
  JxForInNext := False;
  L := JxSlot(E, 1)^.P;
  I := Trunc(JxSlot(E, 2)^.N);
  While I < JxValsCap(L) Do
  Begin
    K := JxValAt(L, I)^;
    Inc(I);
    JxNum(JxSlot(E, 2)^, I);
    { proprietes supprimees pendant l'iteration : sautees }
    O := Trunc(K.N);
    K.N := 0;
    If JxGetOwn(O, K.P, D) Then
    Begin
      JxForInNext := True;
      Exit;
    End;
    If JxExc Then Exit;
  End;
End;

{ --- iterateurs --- }
Function JxGetIterator(Var V : TJx; Var It, Nx : TJx) : Boolean;
Var M : TJx;
Begin
  JxGetIterator := False;
  If Not JxGetMethod(V, JxWks[JW_ITERATOR], M) Then Exit;
  If M.K = JX_UNDEF Then
  Begin
    JxThrowType('object is not iterable');
    Exit;
  End;
  If Not JxCallFn(M, V, 0, 0, It) Then Exit;
  If It.K <> JX_OBJ Then
  Begin
    JxThrowType('Result of the Symbol.iterator method is not an object');
    Exit;
  End;
  If Not JxGet(It.P, JxAt[A_NEXT], Nx) Then Exit;
  JxGetIterator := True;
End;

{ IteratorStep : Done, ou Value }
Function JxIterStep(Var It, Nx : TJx; Var Done : Boolean; Var Value : TJx) : Boolean;
Var Res, D : TJx;
Begin
  JxIterStep := False;
  If Not JxCallFn(Nx, It, 0, 0, Res) Then Exit;
  If Res.K <> JX_OBJ Then
  Begin
    JxThrowType('Iterator result is not an object');
    Exit;
  End;
  If Not JxGet(Res.P, JxAt[A_DONE], D) Then Exit;
  Done := JxToBool(D);
  If Not Done Then
    If Not JxGet(Res.P, JxAt[A_VALUE], Value) Then Exit;
  JxIterStep := True;
End;

{ IteratorClose ; Throwing : completion par exception (erreurs ignorees) }
Function JxIterClose(Var It : TJx; Throwing : Boolean) : Boolean;
Var M, R : TJx; SaveE : Boolean; SaveV : TJx;
Begin
  JxIterClose := False;
  If It.K <> JX_OBJ Then
  Begin
    JxIterClose := True;
    Exit;
  End;
  If Throwing Then
  Begin
    SaveE := JxExc; SaveV := JxExcV;
    JxExc := False;
    If JxGetMethod(It, JxAt[A_RETURN], M) Then
      If M.K <> JX_UNDEF Then JxCallFn(M, It, 0, 0, R);
    JxExc := SaveE; JxExcV := SaveV;
    JxIterClose := True;
    Exit;
  End;
  If Not JxGetMethod(It, JxAt[A_RETURN], M) Then Exit;
  If M.K = JX_UNDEF Then
  Begin
    JxIterClose := True;
    Exit;
  End;
  If Not JxCallFn(M, It, 0, 0, R) Then Exit;
  If R.K <> JX_OBJ Then
  Begin
    JxThrowType('Iterator result is not an object');
    Exit;
  End;
  JxIterClose := True;
End;

{ objet resultat (value, done) }
Function JxIterResult(Var V : TJx; Done : Boolean) : LongInt;
Var O : LongInt; B : TJx;
Begin
  O := JxNewObject;
  JxPropAdd(O, JxAt[A_VALUE], JP_WEC, V);
  JxBool(B, Done);
  JxPropAdd(O, JxAt[A_DONE], JP_WEC, B);
  JxIterResult := O;
End;

{ ajoute les elements d'un iterable a la fin d'un tableau }
Function JxSpreadInto(A : LongInt; Var V : TJx) : Boolean;
Var It, Nx, X : TJx; Done : Boolean;
Begin
  JxSpreadInto := False;
  If Not JxGetIterator(V, It, Nx) Then Exit;
  Repeat
    If Not JxIterStep(It, Nx, Done, X) Then Exit;
    If Done Then Break;
    JxArrPush(A, X);
  Until False;
  JxSpreadInto := True;
End;

{ CopyDataProperties (Excl : VALS de cles ou 0) }
Function JxCopyData(Dst : LongInt; Var Src : TJx; Excl : LongInt) : Boolean;
Var O, Keys, I, J, K : LongInt; D : TJxDesc; V : TJx; Skip : Boolean;
Begin
  JxCopyData := False;
  If (Src.K = JX_UNDEF) Or (Src.K = JX_NULL) Then
  Begin
    JxCopyData := True;
    Exit;
  End;
  If Not JxToObj(Src, O) Then Exit;
  Keys := JxOwnKeys(O);
  If JxExc Then Exit;
  For I := 0 To JxValsCap(Keys) - 1 Do
  Begin
    K := JxValAt(Keys, I)^.P;
    Skip := False;
    If Excl <> 0 Then
      For J := 0 To JxElNum(Excl) - 1 Do
        If JxEl(Excl, J)^.P = K Then Skip := True;
    If Skip Then Continue;
    If Not JxGetOwn(O, K, D) Then
    Begin
      If JxExc Then Exit;
      Continue;
    End;
    If (D.A And JP_E) = 0 Then Continue;
    If Not JxGet(O, K, V) Then Exit;
    JxCreateData(Dst, K, V);
    If JxExc Then Exit;
  End;
  JxCopyData := True;
End;

{ objet gabarit : [cuits..., bruts..., n] -> tableau gele avec raw gele }
Function JxTemplateObj(L : LongInt) : LongInt;
Var N, I, A, Rw : LongInt;
Begin
  N := Trunc(JxValAt(L, JxValsCap(L) - 1)^.N);
  A := JxNewArray(0);
  Rw := JxNewArray(0);
  For I := 0 To N - 1 Do
  Begin
    JxArrPush(A, JxValAt(L, I)^);
    JxArrPush(Rw, JxValAt(L, N + I)^);
  End;
  { gel : tableaux lents, proprietes non ecrivables ni configurables }
  JxArrSlow(A); JxArrSlow(Rw);
  For I := 0 To PJxL(A + JO_NPROP)^ - 1 Do
    If PJxL(JxPEnt(A, I))^ <> 0 Then PJxL(JxPEnt(A, I) + 4)^ := JP_E;
  For I := 0 To PJxL(Rw + JO_NPROP)^ - 1 Do
    If PJxL(JxPEnt(Rw, I))^ <> 0 Then PJxL(JxPEnt(Rw, I) + 4)^ := JP_E;
  JxDefObj(A, JxAt[A_RAW], Rw, 0);
  PJxL(A + JO_FL)^ := (PJxL(A + JO_FL)^ And Not JF_EXT) Or JF_LENRO;
  PJxL(Rw + JO_FL)^ := (PJxL(Rw + JO_FL)^ And Not JF_EXT) Or JF_LENRO;
  JxTemplateObj := A;
End;

{ GlobalDeclarationInstantiation : D = VALS [nom, genre, code]... }
Function JxGlobalDecl(D, Fi : LongInt) : Boolean;
Var N, I, K, Nm, G, Lex, E, F : LongInt; Dsc : TJxDesc; V : TJx;
Begin
  JxGlobalDecl := False;
  N := JxValsCap(D) Div 3;
  G := JxGlobal; Lex := JxIntr[JI_GLOBALLEX];
  { verifications }
  For I := 0 To N - 1 Do
  Begin
    Nm := JxValAt(D, 3 * I)^.P;
    K := Trunc(JxValAt(D, 3 * I + 1)^.N);
    If JxOwnEnt(Lex, Nm) <> 0 Then
    Begin
      JxThrowSyntax('Identifier ''' + JxPStr(Nm) + ''' has already been declared');
      Exit;
    End;
    If K >= 2 Then
    Begin
      { propriete globale non configurable du meme nom }
      If JxGetOwn(G, Nm, Dsc) Then
        If (Dsc.A And JP_C) = 0 Then
        Begin
          JxThrowSyntax('Identifier ''' + JxPStr(Nm) + ''' has already been declared');
          Exit;
        End;
      If JxExc Then Exit;
    End
    Else If K = 1 Then
    Begin
      If JxGetOwn(G, Nm, Dsc) Then
      Begin
        If ((Dsc.A And JP_C) = 0) And Not (((Dsc.Fl And JD_GET) = 0) And ((Dsc.A And (JP_W Or JP_E)) = (JP_W Or JP_E))) Then
        Begin
          JxThrowType('Cannot redefine property: ' + JxPStr(Nm));
          Exit;
        End;
      End
      Else
      Begin
        If JxExc Then Exit;
        If Not JxIsExtensible(G) Then
        Begin
          JxThrowType('Cannot define global function ' + JxPStr(Nm));
          Exit;
        End;
      End;
    End
    Else
    Begin
      If Not JxHasOwn(G, Nm) Then
      Begin
        If JxExc Then Exit;
        If Not JxIsExtensible(G) Then
        Begin
          JxThrowType('Cannot define global variable ' + JxPStr(Nm));
          Exit;
        End;
      End;
    End;
  End;
  { creation }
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
        Dsc.Fl := JD_VALUE Or JD_W Or JD_E Or JD_C; Dsc.A := JP_W Or JP_E; Dsc.V := V;
      End;
      If Not JxDefineOrThrow(G, Nm, Dsc) Then Exit;
    End
    Else If K = 0 Then
    Begin
      If Not JxHasOwn(G, Nm) Then
      Begin
        Dsc.Fl := JD_VALUE Or JD_W Or JD_E Or JD_C; Dsc.A := JP_W Or JP_E; JxUndef(Dsc.V);
        If Not JxDefineOrThrow(G, Nm, Dsc) Then Exit;
      End;
    End
    Else
    Begin
      V.K := JX_EMPTY; V.P := 0; V.N := 0;
      If K = 3 Then E := JxPropAdd(Lex, Nm, 0, V) Else E := JxPropAdd(Lex, Nm, JP_W, V);
    End;
  End;
  JxGlobalDecl := True;
End;

{ initialisation d'une declaration lexicale globale }
Procedure JxGlobalLexInit(Nm : LongInt; Var V : TJx);
Var E : LongInt;
Begin
  E := JxOwnEnt(JxIntr[JI_GLOBALLEX], Nm);
  If E = 0 Then E := JxPropAdd(JxIntr[JI_GLOBALLEX], Nm, JP_W, V)
  Else PJx(E + 8)^ := V;
End;

{ --- classes --- }

{ [heritage] -> constructeur et prototype }
Function JxClassDef(Var Her : TJx; Code, Name, Fi : LongInt; Var Ctor, Proto : TJx) : Boolean;
Var ProtoParent, CtorParent, F, P : LongInt; PP : TJx;
Begin
  JxClassDef := False;
  ProtoParent := JxIntr[JI_OBJPROTO]; CtorParent := JxIntr[JI_FUNCPROTO];
  If Her.K <> JX_EMPTY Then
  Begin
    If Her.K = JX_NULL Then ProtoParent := 0
    Else
    Begin
      If Not JxIsCtor(Her) Then
      Begin
        JxThrowType('Class extends value is not a constructor or null');
        Exit;
      End;
      If (Her.K = JX_OBJ) And (JxCls(Her.P) = JC_FUNCTION) And
         ((PJxL(JxSlot(Her.P, 0)^.P + JK_FL)^ And CF_GEN) <> 0) Then
      Begin
        JxThrowType('Class extends value is not a constructor or null');
        Exit;
      End;
      If Not JxGet(Her.P, JxAt[A_PROTOTYPE], PP) Then Exit;
      If PP.K = JX_NULL Then ProtoParent := 0
      Else If PP.K = JX_OBJ Then ProtoParent := PP.P
      Else
      Begin
        JxThrowType('Class extends value does not have valid prototype property');
        Exit;
      End;
      CtorParent := Her.P;
    End;
  End;
  P := JxObjNew(JC_OBJECT, ProtoParent);
  F := JxMakeFunction(Code, JxFr[Fi].Env, Fi);
  PJxL(F + JO_PROTO)^ := CtorParent;
  { nom : propriete name avant prototype (ordre des cles) }
  If (PJxL(Code + JK_NAME)^ = 0) And (Name <> 0) Then JxSetFnName(F, Name, '');
  JxObjV(JxSlot(F, 2)^, P);
  JxDefObj(F, JxAt[A_PROTOTYPE], P, 0);
  JxDefObj(P, JxAt[A_CONSTRUCTOR], F, JP_WC);
  JxObjV(Ctor, F); JxObjV(Proto, P);
  JxClassDef := True;
End;

{ liste d'elements (champs, methodes privees, blocs) d'une classe : VALS
  de triplets [drapeaux, cle, fonction] dans une propriete interne }
Procedure JxClassElemAdd(Ctor, Fl : LongInt; Var Key, Fn : TJx);
Var Sym, E, L, N, Nw : LongInt; V : TJx;
Begin
  If (Fl And 1) <> 0 Then Sym := JxSymStaticFields Else Sym := JxSymFields;
  E := JxOwnEnt(Ctor, Sym);
  If E = 0 Then
  Begin
    V.K := JX_INTERNAL; V.N := 0; V.P := JxValsNew(12);
    JxValAt(V.P, 0)^.N := 0;
    E := JxPropAdd(Ctor, Sym, 0, V);
  End;
  L := PJx(E + 8)^.P;
  N := Trunc(JxValAt(L, 0)^.N);
  If 1 + (N + 1) * 3 > JxValsCap(L) Then
  Begin
    Nw := JxValsNew(JxValsCap(L) * 2 + 3);
    JxCopy(L + 8, Nw + 8, JxValsCap(L) * 16);
    L := Nw;
    PJx(E + 8)^.P := L;
  End;
  JxNum(JxValAt(L, 1 + N * 3)^, Fl);
  JxValAt(L, 2 + N * 3)^ := Key;
  JxValAt(L, 3 + N * 3)^ := Fn;
  JxValAt(L, 0)^.N := N + 1;
End;

{ ajout d'un element prive (champ, methode, accesseur) a O }
Function JxPrivAdd(O : LongInt; Var Key, V : TJx; Kind : LongInt) : Boolean;
Var E, A : LongInt; X : TJx;
Begin
  JxPrivAdd := False;
  E := JxOwnEnt(O, Key.P);
  If (E <> 0) And Not ((Kind >= 2) And ((PJxL(E + 4)^ And JP_ACC) <> 0)) Then
  Begin
    JxThrowType('Cannot initialize private member twice on the same object');
    Exit;
  End;
  If Kind = 0 Then JxPropAdd(O, Key.P, JP_W, V)
  Else If Kind = 1 Then JxPropAdd(O, Key.P, 0, V)
  Else
  Begin
    If E = 0 Then
    Begin
      A := JxValsNew(2);
      X.K := JX_OBJ; X.N := 0; X.P := A;
      E := JxPropAdd(O, Key.P, JP_ACC, X);
    End;
    A := PJx(E + 8)^.P;
    If Kind = 2 Then JxValAt(A, 0)^ := V Else JxValAt(A, 1)^ := V;
  End;
  JxPrivAdd := True;
End;

{ execute la liste d'elements de Ctor (Sym) sur l'objet O }
Function JxRunElems(Ctor, Sym, O : LongInt) : Boolean;
Var E, L, N, I, Fl : LongInt; Key, Fn, V, T : TJx; Pass : LongInt;
Begin
  JxRunElems := False;
  E := JxOwnEnt(Ctor, Sym);
  If E = 0 Then
  Begin
    JxRunElems := True;
    Exit;
  End;
  L := PJx(E + 8)^.P;
  N := Trunc(JxValAt(L, 0)^.N);
  JxObjV(T, O);
  { methodes et accesseurs prives d'abord, puis champs et blocs dans l'ordre }
  For Pass := 0 To 1 Do
    For I := 0 To N - 1 Do
    Begin
      Fl := Trunc(JxValAt(L, 1 + I * 3)^.N);
      Key := JxValAt(L, 2 + I * 3)^;
      Fn := JxValAt(L, 3 + I * 3)^;
      If ((Fl And 6) <> 0) Then
      Begin
        If Pass = 0 Then
          If Not JxPrivAdd(O, Key, Fn, (Fl Shr 1) And 3) Then Exit;
        Continue;
      End;
      If Pass = 0 Then Continue;
      If (Fl And 16) <> 0 Then
      Begin
        { bloc statique }
        If Not JxCallFn(Fn, T, 0, 0, V) Then Exit;
        Continue;
      End;
      If Fn.K = JX_OBJ Then
      Begin
        If Not JxCallFn(Fn, T, 0, 0, V) Then Exit;
      End
      Else JxUndef(V);
      If (Fl And 8) <> 0 Then
      Begin
        If Not JxPrivAdd(O, Key, V, 0) Then Exit;
      End
      Else If Not JxCreateDataOrThrow(O, Key.P, V) Then Exit;
    End;
  JxRunElems := True;
End;

Var JxArgsMap : LongInt;          { parametres lies : VALS indice -> case }

{ arguments : objet de la trame Fi }
Procedure JxMakeArgsObj(Fi : LongInt; Var R : TJx);
Var O, I, N, NA, C, X, Env, Map, B : LongInt; V : TJx; Strict : Boolean;
Begin
  C := JxFr[Fi].Code;
  N := JxFr[Fi].Argc;
  NA := PJxL(C + JK_NARGS)^;
  O := JxObjNew(JC_ARGUMENTS, JxIntr[JI_OBJPROTO]);
  X := JxFr[Fi].Extra;
  For I := 0 To N - 1 Do
  Begin
    If I < NA Then V := JxV(JxFr[Fi].Bp + I)^
    Else V := JxValAt(X, I - NA)^;
    JxPropAdd(O, JxIdxKey(I), JP_WEC, V);
  End;
  JxDefNum(O, JxAt[A_LENGTH], N, JP_WC);
  JxObjV(V, JxIntr[JI_ARRVALUES]);
  JxDefData(O, JxWks[JW_ITERATOR], V, JP_WC);
  If (PJxL(C + JK_FL)^ And CF_MAPPED) <> 0 Then
  Begin
    JxObjV(V, JxFr[Fi].Fn);
    JxDefData(O, JxAt[A_CALLEE], V, JP_WC);
    { parametres lies : S1 environnement, S2 cases (VALS) }
    PJxL(O + JO_FL)^ := PJxL(O + JO_FL)^ Or JF_MAPPED Or JF_EXOTIC;
    JxSlot(O, 0)^.K := JX_INTERNAL; JxSlot(O, 0)^.P := JxFr[Fi].Env;
    Map := JxValsNew(N);
    For I := 0 To N - 1 Do
      If (JxArgsMap <> 0) And (I < JxValsCap(JxArgsMap)) Then JxValAt(Map, I)^ := JxValAt(JxArgsMap, I)^
      Else JxNum(JxValAt(Map, I)^, -1);
    JxSlot(O, 1)^.K := JX_INTERNAL; JxSlot(O, 1)^.P := Map;
  End
  Else
    JxDefAcc(O, JxAt[A_CALLEE], JxIntr[JI_THROWER], JxIntr[JI_THROWER], 0);
  JxObjV(R, O);
End;
