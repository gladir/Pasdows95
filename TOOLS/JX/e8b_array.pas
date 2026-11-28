{ ==================================================================== }
{ Moteur Jx : Array, iterateurs, prototypes des generateurs             }
{ ==================================================================== }

Const
  IT_ARRAY = 0; IT_MAP = 1; IT_SET = 2; IT_STRING = 3; IT_REGEXP = 4;
  IK_KEYS = 0; IK_VALUES = 1; IK_ENTRIES = 2;

{ tableau dense ordinaire (chemins rapides) }
Function JxFastArr(O : LongInt) : Boolean;
Begin
  JxFastArr := (JxCls(O) = JC_ARRAY) And ((PJxL(O + JO_FL)^ And (JF_EXOTIC Or JF_SLOWARR)) = 0);
End;

Function JxHasIdx(O : LongInt; I : Double; Var B : Boolean) : Boolean;
Var N : LongInt;
Begin
  If JxFastArr(O) And (I < PJxL(O + JO_NEL)^) Then
  Begin
    N := Trunc(I);
    If JxEl(O, N)^.K <> JX_EMPTY Then
    Begin
      B := True;
      JxHasIdx := True;
      Exit;
    End;
  End;
  B := JxHasProp(O, JxNumKey(I));
  JxHasIdx := Not JxExc;
End;

{ Set(O, I, V, true) }
Function JxPutIdx(O : LongInt; I : Double; Var V : TJx) : Boolean;
Var N : LongInt;
Begin
  If JxFastArr(O) And (I < 2147483647.0) Then
  Begin
    N := Trunc(I);
    If (N < PJxL(O + JO_NEL)^) And (JxEl(O, N)^.K <> JX_EMPTY) Then
    Begin
      JxEl(O, N)^ := V;
      JxPutIdx := True;
      Exit;
    End;
  End;
  JxPutIdx := JxSetOrThrow(O, JxNumKey(I), V);
End;

Function JxDelIdx(O : LongInt; I : Double) : Boolean;
Var Ok : Boolean;
Begin
  Ok := JxDelete(O, JxNumKey(I));
  JxDelIdx := Ok;
  If Not Ok And Not JxExc Then JxThrowType('Cannot delete property ''' + JxNumToPStr(I) + '''');
End;

Function JxSetLen(O : LongInt; D : Double) : Boolean;
Var V : TJx;
Begin
  JxNum(V, D);
  JxSetLen := JxSetOrThrow(O, JxAt[A_LENGTH], V);
End;

{ CreateDataPropertyOrThrow a l'indice I }
Function JxDefIdx(O : LongInt; I : Double; Var V : TJx) : Boolean;
Var N : LongInt;
Begin
  If JxFastArr(O) And (I = PJxL(O + JO_NEL)^) And (JxArrLen(O) = I) And ((PJxL(O + JO_FL)^ And (JF_EXT Or JF_LENRO)) = JF_EXT) Then
  Begin
    JxArrPush(O, V);
    JxDefIdx := True;
    Exit;
  End;
  JxDefIdx := JxCreateDataOrThrow(O, JxNumKey(I), V);
End;

{ ArraySpeciesCreate }
Function JxSpeciesArr(O : LongInt; Len : Double; Var R : LongInt) : Boolean;
Var C, S, NT, X : TJx; A : TJx;
Begin
  JxSpeciesArr := False;
  If Not JxIsArrayO(O) Then
  Begin
    If JxExc Then Exit;
    If Len > 4294967295.0 Then
    Begin
      JxThrowRange('Invalid array length');
      Exit;
    End;
    R := JxNewArray(0);
    JxSetArrLenF(R, Len);
    JxSpeciesArr := True;
    Exit;
  End;
  If Not JxGet(O, JxAt[A_CONSTRUCTOR], C) Then Exit;
  If (C.K = JX_OBJ) And ((PJxL(C.P + JO_FL)^ And JF_CTOR) <> 0) And (C.P <> JxIntr[JI_ARRAYCTOR]) Then
  Begin
    { constructeur d'un autre domaine : non gere (un seul domaine) }
  End;
  If C.K = JX_OBJ Then
  Begin
    If Not JxGet(C.P, JxWks[JW_SPECIES], S) Then Exit;
    If S.K = JX_NULL Then JxUndef(C) Else C := S;
  End;
  If C.K = JX_UNDEF Then
  Begin
    If Len > 4294967295.0 Then
    Begin
      JxThrowRange('Invalid array length');
      Exit;
    End;
    R := JxNewArray(0);
    JxSetArrLenF(R, Len);
    JxSpeciesArr := True;
    Exit;
  End;
  If Not JxIsCtor(C) Then
  Begin
    JxThrowType('object.constructor[Symbol.species] is not a constructor');
    Exit;
  End;
  JxNum(A, Len);
  If Not JxConstruct(C, 1, LongInt(@A), C, X) Then Exit;
  If X.K <> JX_OBJ Then
  Begin
    JxThrowType('species constructor did not return an object');
    Exit;
  End;
  R := X.P;
  JxSpeciesArr := True;
End;

{ ToObject(this) et longueur }
Function JxThisArr(Var T : TJx; Var O : LongInt; Var Len : Double) : Boolean;
Begin
  JxThisArr := False;
  If Not JxToObj(T, O) Then Exit;
  JxThisArr := JxLenOf(O, Len);
End;

Function JxCallbackArg(Argc, Argv : LongInt; Var F : TJx) : Boolean;
Begin
  F := JxArg(Argc, Argv, 0)^;
  JxCallbackArg := JxIsCallable(F);
  If Not JxIsCallable(F) Then JxThrowType(JxNotFnMsg(F));
End;

{ indice relatif (debut / fin) : ToIntegerOrInfinity puis bornes }
Function JxRelIdx(Var V : TJx; Len, Def : Double; Var D : Double) : Boolean;
Begin
  JxRelIdx := True;
  If V.K = JX_UNDEF Then
  Begin
    D := Def;
    Exit;
  End;
  JxRelIdx := False;
  If Not JxToIntOrInf(V, D) Then Exit;
  If D < 0 Then
  Begin
    D := Len + D;
    If D < 0 Then D := 0;
  End
  Else If D > Len Then D := Len;
  JxRelIdx := True;
End;

{ ==================================================================== }

Procedure NatArrayCtor(Argc, Argv : LongInt; Var This_, R : TJx);
Var A, P, I : LongInt; NT : TJx; V : PJx; D : Double;
Begin
  If JxNewTgt.K = JX_OBJ Then NT := JxNewTgt Else JxObjV(NT, JxCurFn);
  P := JxProtoFromCtor(NT, JI_ARRPROTO);
  If JxExc Then Exit;
  A := JxNewArray(0);
  PJxL(A + JO_PROTO)^ := P;
  If Argc = 1 Then
  Begin
    V := JxArg(Argc, Argv, 0);
    If V^.K = JX_NUM Then
    Begin
      D := V^.N;
      If (D < 0) Or (D > 4294967295.0) Or (D <> JxTrunc(D)) Or JxIsNaN(D) Then
      Begin
        JxThrowRange('Invalid array length');
        Exit;
      End;
      If D <= 100000 Then JxElSetNum(A, Trunc(D));
      JxSetArrLenF(A, D);
    End
    Else JxArrPush(A, V^);
  End
  Else
    For I := 0 To Argc - 1 Do JxArrPush(A, PJx(Argv + I * 16)^);
  JxObjV(R, A);
End;

Procedure NatArrIsArray(Argc, Argv : LongInt; Var This_, R : TJx);
Var B : Boolean;
Begin
  B := JxIsArrayV(JxArg(Argc, Argv, 0)^);
  If Not JxExc Then JxBool(R, B);
End;

{ nouvel objet par le constructeur this (Array.of, Array.from) }
Function JxCtorThis(Var T : TJx; Argc : LongInt; Var Len : TJx; Var O : LongInt) : Boolean;
Var X : TJx;
Begin
  JxCtorThis := False;
  If JxIsCtor(T) Then
  Begin
    If Argc > 0 Then
    Begin
      If Not JxConstruct(T, 1, LongInt(@Len), T, X) Then Exit;
    End
    Else If Not JxConstruct(T, 0, 0, T, X) Then Exit;
    If X.K <> JX_OBJ Then
    Begin
      JxThrowType('constructor did not return an object');
      Exit;
    End;
    O := X.P;
  End
  Else O := JxNewArray(0);
  JxCtorThis := True;
End;

Procedure NatArrOf(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, I : LongInt; L : TJx;
Begin
  JxNum(L, Argc);
  If Not JxCtorThis(This_, 1, L, O) Then Exit;
  For I := 0 To Argc - 1 Do
    If Not JxCreateDataOrThrow(O, JxIdxKey(I), PJx(Argv + I * 16)^) Then Exit;
  If Not JxSetLen(O, Argc) Then Exit;
  JxObjV(R, O);
End;

Procedure NatArrFrom(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, Src : LongInt; F, T, M, It, Nx, V, X, L, Ix : TJx; I, Len : Double; Done, Mapping : Boolean;
    A : Array[0..1] Of TJx;
Begin
  F := JxArg(Argc, Argv, 1)^; T := JxArg(Argc, Argv, 2)^;
  Mapping := F.K <> JX_UNDEF;
  If Mapping And Not JxIsCallable(F) Then
  Begin
    JxThrowType('Array.from: mapper is not a function');
    Exit;
  End;
  V := JxArg(Argc, Argv, 0)^;
  If Not JxGetMethod(V, JxWks[JW_ITERATOR], M) Then Exit;
  If M.K <> JX_UNDEF Then
  Begin
    If Not JxCtorThis(This_, 0, L, O) Then Exit;
    If Not JxCallFn(M, V, 0, 0, It) Then Exit;
    If It.K <> JX_OBJ Then
    Begin
      JxThrowType('Result of the Symbol.iterator method is not an object');
      Exit;
    End;
    If Not JxGet(It.P, JxAt[A_NEXT], Nx) Then Exit;
    I := 0;
    Repeat
      If Not JxIterStep(It, Nx, Done, X) Then Exit;
      If Done Then Break;
      If Mapping Then
      Begin
        A[0] := X; JxNum(A[1], I);
        If Not JxCallFn(F, T, 2, LongInt(@A[0]), X) Then
        Begin
          JxIterClose(It, True);
          Exit;
        End;
      End;
      If Not JxCreateDataOrThrow(O, JxNumKey(I), X) Then
      Begin
        JxIterClose(It, True);
        Exit;
      End;
      I := I + 1;
    Until False;
    If Not JxSetLen(O, I) Then Exit;
    JxObjV(R, O);
    Exit;
  End;
  If Not JxToObj(V, Src) Then Exit;
  If Not JxLenOf(Src, Len) Then Exit;
  JxNum(L, Len);
  If Not JxCtorThis(This_, 1, L, O) Then Exit;
  I := 0;
  While I < Len Do
  Begin
    If Not JxGetIdx(Src, I, X) Then Exit;
    If Mapping Then
    Begin
      A[0] := X; JxNum(A[1], I);
      If Not JxCallFn(F, T, 2, LongInt(@A[0]), X) Then Exit;
    End;
    If Not JxCreateDataOrThrow(O, JxNumKey(I), X) Then Exit;
    I := I + 1;
  End;
  If Not JxSetLen(O, Len) Then Exit;
  JxObjV(R, O);
End;

Procedure NatGetSpecies(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  R := This_;
End;

{ --- prototype --- }
Procedure NatArrPush(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, I : LongInt; Len : Double;
Begin
  If Not JxThisArr(This_, O, Len) Then Exit;
  If Len + Argc > 9007199254740991.0 Then
  Begin
    JxThrowType('Pushing too many elements');
    Exit;
  End;
  If JxFastArr(O) And (Len = PJxL(O + JO_NEL)^) And ((PJxL(O + JO_FL)^ And (JF_EXT Or JF_LENRO)) = JF_EXT) Then
  Begin
    For I := 0 To Argc - 1 Do JxArrPush(O, PJx(Argv + I * 16)^);
    JxNum(R, JxArrLen(O));
    Exit;
  End;
  For I := 0 To Argc - 1 Do
  Begin
    If Not JxPutIdx(O, Len, PJx(Argv + I * 16)^) Then Exit;
    Len := Len + 1;
  End;
  If Not JxSetLen(O, Len) Then Exit;
  JxNum(R, Len);
End;

Procedure NatArrPop(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : LongInt; Len : Double;
Begin
  If Not JxThisArr(This_, O, Len) Then Exit;
  If Len = 0 Then
  Begin
    JxSetLen(O, 0);
    Exit;
  End;
  If Not JxGetIdx(O, Len - 1, R) Then Exit;
  If Not JxDelIdx(O, Len - 1) Then Exit;
  JxSetLen(O, Len - 1);
End;

Procedure NatArrShift(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, N, I : LongInt; Len, K : Double; V : TJx; B : Boolean;
Begin
  If Not JxThisArr(This_, O, Len) Then Exit;
  If Len = 0 Then
  Begin
    JxSetLen(O, 0);
    Exit;
  End;
  If Not JxGetIdx(O, 0, R) Then Exit;
  N := PJxL(O + JO_NEL)^;
  If JxFastArr(O) And (Len = N) And ((PJxL(O + JO_FL)^ And JF_LENRO) = 0) Then
  Begin
    { decalage direct }
    For I := 1 To N - 1 Do JxEl(O, I - 1)^ := JxEl(O, I)^;
    JxEl(O, N - 1)^.K := JX_EMPTY;
    PJxL(O + JO_NEL)^ := N - 1;
    JxSetArrLenF(O, N - 1);
    Exit;
  End;
  K := 1;
  While K < Len Do
  Begin
    If Not JxHasIdx(O, K, B) Then Exit;
    If B Then
    Begin
      If Not JxGetIdx(O, K, V) Then Exit;
      If Not JxPutIdx(O, K - 1, V) Then Exit;
    End
    Else If Not JxDelIdx(O, K - 1) Then Exit;
    K := K + 1;
  End;
  If Not JxDelIdx(O, Len - 1) Then Exit;
  JxSetLen(O, Len - 1);
End;

Procedure NatArrUnshift(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, I : LongInt; Len, K : Double; V : TJx; B : Boolean;
Begin
  If Not JxThisArr(This_, O, Len) Then Exit;
  If Argc > 0 Then
  Begin
    If Len + Argc > 9007199254740991.0 Then
    Begin
      JxThrowType('Unshift: too many elements');
      Exit;
    End;
    K := Len;
    While K > 0 Do
    Begin
      If Not JxHasIdx(O, K - 1, B) Then Exit;
      If B Then
      Begin
        If Not JxGetIdx(O, K - 1, V) Then Exit;
        If Not JxPutIdx(O, K - 1 + Argc, V) Then Exit;
      End
      Else If Not JxDelIdx(O, K - 1 + Argc) Then Exit;
      K := K - 1;
    End;
    For I := 0 To Argc - 1 Do
      If Not JxPutIdx(O, I, PJx(Argv + I * 16)^) Then Exit;
  End;
  If Not JxSetLen(O, Len + Argc) Then Exit;
  JxNum(R, Len + Argc);
End;

Procedure NatArrSlice(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, A : LongInt; Len, K, Fin, N : Double; V : TJx; B : Boolean;
Begin
  If Not JxThisArr(This_, O, Len) Then Exit;
  If Not JxRelIdx(JxArg(Argc, Argv, 0)^, Len, 0, K) Then Exit;
  If Not JxRelIdx(JxArg(Argc, Argv, 1)^, Len, Len, Fin) Then Exit;
  If Fin > K Then N := Fin - K Else N := 0;
  If Not JxSpeciesArr(O, N, A) Then Exit;
  N := 0;
  While K < Fin Do
  Begin
    If Not JxHasIdx(O, K, B) Then Exit;
    If B Then
    Begin
      If Not JxGetIdx(O, K, V) Then Exit;
      If Not JxCreateDataOrThrow(A, JxNumKey(N), V) Then Exit;
    End;
    K := K + 1; N := N + 1;
  End;
  If Not JxSetLen(A, N) Then Exit;
  JxObjV(R, A);
End;

Procedure NatArrSplice(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, A, I, Items : LongInt; Len, St, Dc, K, From, To_ : Double; V : TJx; B : Boolean;
Begin
  If Not JxThisArr(This_, O, Len) Then Exit;
  If Not JxRelIdx(JxArg(Argc, Argv, 0)^, Len, 0, St) Then Exit;
  Items := 0;
  If Argc = 0 Then Dc := 0
  Else If Argc = 1 Then Dc := Len - St
  Else
  Begin
    Items := Argc - 2;
    If Not JxToIntOrInf(PJx(Argv + 16)^, Dc) Then Exit;
    If Dc < 0 Then Dc := 0;
    If Dc > Len - St Then Dc := Len - St;
  End;
  If Len + Items - Dc > 9007199254740991.0 Then
  Begin
    JxThrowType('Splice: too many elements');
    Exit;
  End;
  If Not JxSpeciesArr(O, Dc, A) Then Exit;
  K := 0;
  While K < Dc Do
  Begin
    If Not JxHasIdx(O, St + K, B) Then Exit;
    If B Then
    Begin
      If Not JxGetIdx(O, St + K, V) Then Exit;
      If Not JxCreateDataOrThrow(A, JxNumKey(K), V) Then Exit;
    End;
    K := K + 1;
  End;
  If Not JxSetLen(A, Dc) Then Exit;
  If Items < Dc Then
  Begin
    K := St;
    While K < Len - Dc Do
    Begin
      From := K + Dc; To_ := K + Items;
      If Not JxHasIdx(O, From, B) Then Exit;
      If B Then
      Begin
        If Not JxGetIdx(O, From, V) Then Exit;
        If Not JxPutIdx(O, To_, V) Then Exit;
      End
      Else If Not JxDelIdx(O, To_) Then Exit;
      K := K + 1;
    End;
    K := Len;
    While K > Len - Dc + Items Do
    Begin
      If Not JxDelIdx(O, K - 1) Then Exit;
      K := K - 1;
    End;
  End
  Else If Items > Dc Then
  Begin
    K := Len - Dc;
    While K > St Do
    Begin
      From := K + Dc - 1; To_ := K + Items - 1;
      If Not JxHasIdx(O, From, B) Then Exit;
      If B Then
      Begin
        If Not JxGetIdx(O, From, V) Then Exit;
        If Not JxPutIdx(O, To_, V) Then Exit;
      End
      Else If Not JxDelIdx(O, To_) Then Exit;
      K := K - 1;
    End;
  End;
  For I := 0 To Items - 1 Do
    If Not JxPutIdx(O, St + I, PJx(Argv + (I + 2) * 16)^) Then Exit;
  If Not JxSetLen(O, Len - Dc + Items) Then Exit;
  JxObjV(R, A);
End;

{ IsConcatSpreadable }
Function JxSpreadable(Var V : TJx; Var B : Boolean) : Boolean;
Var S : TJx;
Begin
  JxSpreadable := True;
  B := False;
  If V.K <> JX_OBJ Then Exit;
  JxSpreadable := False;
  If Not JxGet(V.P, JxWks[JW_ISCONCATSPREADABLE], S) Then Exit;
  If S.K <> JX_UNDEF Then B := JxToBool(S) Else B := JxIsArrayO(V.P);
  JxSpreadable := Not JxExc;
End;

Procedure NatArrConcat(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, A, I : LongInt; N, K, Len : Double; E, V : TJx; Sp, B : Boolean;
Begin
  If Not JxToObj(This_, O) Then Exit;
  If Not JxSpeciesArr(O, 0, A) Then Exit;
  N := 0;
  For I := -1 To Argc - 1 Do
  Begin
    If I < 0 Then JxObjV(E, O) Else E := PJx(Argv + I * 16)^;
    If Not JxSpreadable(E, Sp) Then Exit;
    If Sp Then
    Begin
      If Not JxLenOf(E.P, Len) Then Exit;
      If N + Len > 9007199254740991.0 Then
      Begin
        JxThrowType('Concat: too many elements');
        Exit;
      End;
      K := 0;
      While K < Len Do
      Begin
        If Not JxHasIdx(E.P, K, B) Then Exit;
        If B Then
        Begin
          If Not JxGetIdx(E.P, K, V) Then Exit;
          If Not JxCreateDataOrThrow(A, JxNumKey(N), V) Then Exit;
        End;
        K := K + 1; N := N + 1;
      End;
    End
    Else
    Begin
      If N >= 9007199254740991.0 Then
      Begin
        JxThrowType('Concat: too many elements');
        Exit;
      End;
      If Not JxCreateDataOrThrow(A, JxNumKey(N), E) Then Exit;
      N := N + 1;
    End;
  End;
  If Not JxSetLen(A, N) Then Exit;
  JxObjV(R, A);
End;

Procedure NatArrJoin(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, Sep, S, X : LongInt; Len, K : Double; V : TJx;
Begin
  If Not JxThisArr(This_, O, Len) Then Exit;
  If JxArg(Argc, Argv, 0)^.K = JX_UNDEF Then Sep := JxCharStr(44)
  Else If Not JxToStr(JxArg(Argc, Argv, 0)^, Sep) Then Exit;
  LxBufReset;
  K := 0;
  S := JxAt[A_EMPTY];
  While K < Len Do
  Begin
    If K > 0 Then S := JxConcat(S, Sep);
    If Not JxGetIdx(O, K, V) Then Exit;
    If (V.K <> JX_UNDEF) And (V.K <> JX_NULL) Then
    Begin
      If Not JxToStr(V, X) Then Exit;
      S := JxConcat(S, X);
    End;
    K := K + 1;
  End;
  JxStrV(R, S);
End;

Procedure NatArrToString(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : LongInt; F, T : TJx;
Begin
  If Not JxToObj(This_, O) Then Exit;
  If Not JxGet(O, JxAt[A_JOIN], F) Then Exit;
  JxObjV(T, O);
  If JxIsCallable(F) Then JxCallFn(F, T, 0, 0, R)
  Else NatObjProtoToString(0, 0, T, R);
End;

Procedure NatArrToLocale(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, S, X : LongInt; Len, K : Double; V, Y : TJx;
Begin
  If Not JxThisArr(This_, O, Len) Then Exit;
  S := JxAt[A_EMPTY];
  K := 0;
  While K < Len Do
  Begin
    If K > 0 Then S := JxConcat(S, JxCharStr(44));
    If Not JxGetIdx(O, K, V) Then Exit;
    If (V.K <> JX_UNDEF) And (V.K <> JX_NULL) Then
    Begin
      If Not JxInvoke(V, JxAtomP('toLocaleString'), 0, 0, Y) Then Exit;
      If Not JxToStr(Y, X) Then Exit;
      S := JxConcat(S, X);
    End;
    K := K + 1;
  End;
  JxStrV(R, S);
End;

Procedure NatArrReverse(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : LongInt; Len, Lo, Hi : Double; A, B : TJx; La, Lb : Boolean;
Begin
  If Not JxThisArr(This_, O, Len) Then Exit;
  Lo := 0; Hi := Len - 1;
  While Lo < Hi Do
  Begin
    If Not JxHasIdx(O, Lo, La) Then Exit;
    If La Then If Not JxGetIdx(O, Lo, A) Then Exit;
    If Not JxHasIdx(O, Hi, Lb) Then Exit;
    If Lb Then If Not JxGetIdx(O, Hi, B) Then Exit;
    If La And Lb Then
    Begin
      If Not JxPutIdx(O, Lo, B) Then Exit;
      If Not JxPutIdx(O, Hi, A) Then Exit;
    End
    Else If Lb Then
    Begin
      If Not JxPutIdx(O, Lo, B) Then Exit;
      If Not JxDelIdx(O, Hi) Then Exit;
    End
    Else If La Then
    Begin
      If Not JxDelIdx(O, Lo) Then Exit;
      If Not JxPutIdx(O, Hi, A) Then Exit;
    End;
    Lo := Lo + 1; Hi := Hi - 1;
  End;
  JxObjV(R, O);
End;

{ indexOf / lastIndexOf / includes }
Procedure JxArrSearch(Argc, Argv : LongInt; Var This_, R : TJx; Mode : LongInt);
Var O : LongInt; Len, K : Double; V, X : TJx; B : Boolean;
Begin
  If Not JxThisArr(This_, O, Len) Then Exit;
  If Mode = 2 Then JxBool(R, False) Else JxNum(R, -1);
  If Len = 0 Then Exit;
  X := JxArg(Argc, Argv, 0)^;
  If Mode = 1 Then
  Begin
    If Argc > 1 Then
    Begin
      If Not JxToIntOrInf(PJx(Argv + 16)^, K) Then Exit;
      If K >= 0 Then
      Begin
        If K > Len - 1 Then K := Len - 1;
      End
      Else K := Len + K;
    End
    Else K := Len - 1;
    While K >= 0 Do
    Begin
      If Not JxHasIdx(O, K, B) Then Exit;
      If B Then
      Begin
        If Not JxGetIdx(O, K, V) Then Exit;
        If JxStrictEq(V, X) Then
        Begin
          JxNum(R, K);
          Exit;
        End;
      End;
      K := K - 1;
    End;
    Exit;
  End;
  If Not JxToIntOrInf(JxArg(Argc, Argv, 1)^, K) Then Exit;
  If K >= Len Then Exit;
  If K < 0 Then
  Begin
    K := Len + K;
    If K < 0 Then K := 0;
  End;
  While K < Len Do
  Begin
    If Mode = 2 Then
    Begin
      If Not JxGetIdx(O, K, V) Then Exit;
      If JxSameValueZero(V, X) Then
      Begin
        JxBool(R, True);
        Exit;
      End;
    End
    Else
    Begin
      If Not JxHasIdx(O, K, B) Then Exit;
      If B Then
      Begin
        If Not JxGetIdx(O, K, V) Then Exit;
        If JxStrictEq(V, X) Then
        Begin
          JxNum(R, K);
          Exit;
        End;
      End;
    End;
    K := K + 1;
  End;
End;

Procedure NatArrIndexOf(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxArrSearch(Argc, Argv, This_, R, 0);
End;

Procedure NatArrLastIndexOf(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxArrSearch(Argc, Argv, This_, R, 1);
End;

Procedure NatArrIncludes(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxArrSearch(Argc, Argv, This_, R, 2);
End;

{ iterations avec rappel : Mode 0 forEach, 1 map, 2 filter, 3 some, 4 every }
Procedure JxArrIter(Argc, Argv : LongInt; Var This_, R : TJx; Mode : LongInt);
Var O, A : LongInt; Len, K, N : Double; F, T, V, X, OV : TJx; B : Boolean; Args : Array[0..2] Of TJx;
Begin
  If Not JxThisArr(This_, O, Len) Then Exit;
  If Not JxCallbackArg(Argc, Argv, F) Then Exit;
  T := JxArg(Argc, Argv, 1)^;
  A := 0;
  If Mode = 1 Then
  Begin
    If Not JxSpeciesArr(O, Len, A) Then Exit;
  End
  Else If Mode = 2 Then
    If Not JxSpeciesArr(O, 0, A) Then Exit;
  JxObjV(OV, O);
  K := 0; N := 0;
  While K < Len Do
  Begin
    If Not JxHasIdx(O, K, B) Then Exit;
    If B Then
    Begin
      If Not JxGetIdx(O, K, V) Then Exit;
      Args[0] := V; JxNum(Args[1], K); Args[2] := OV;
      If Not JxCallFn(F, T, 3, LongInt(@Args[0]), X) Then Exit;
      Case Mode Of
        1 : If Not JxCreateDataOrThrow(A, JxNumKey(K), X) Then Exit;
        2 :
          If JxToBool(X) Then
          Begin
            If Not JxCreateDataOrThrow(A, JxNumKey(N), V) Then Exit;
            N := N + 1;
          End;
        3 :
          If JxToBool(X) Then
          Begin
            JxBool(R, True);
            Exit;
          End;
        4 :
          If Not JxToBool(X) Then
          Begin
            JxBool(R, False);
            Exit;
          End;
      End;
    End;
    K := K + 1;
  End;
  Case Mode Of
    1, 2 : JxObjV(R, A);
    3 : JxBool(R, False);
    4 : JxBool(R, True);
  End;
End;

Procedure NatArrForEach(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxArrIter(Argc, Argv, This_, R, 0);
End;

Procedure NatArrMap(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxArrIter(Argc, Argv, This_, R, 1);
End;

Procedure NatArrFilter(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxArrIter(Argc, Argv, This_, R, 2);
End;

Procedure NatArrSome(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxArrIter(Argc, Argv, This_, R, 3);
End;

Procedure NatArrEvery(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxArrIter(Argc, Argv, This_, R, 4);
End;

{ find / findIndex / findLast / findLastIndex }
Procedure JxArrFind(Argc, Argv : LongInt; Var This_, R : TJx; Last, Index : Boolean);
Var O : LongInt; Len, K : Double; F, T, V, X, OV : TJx; Args : Array[0..2] Of TJx;
Begin
  If Not JxThisArr(This_, O, Len) Then Exit;
  If Not JxCallbackArg(Argc, Argv, F) Then Exit;
  T := JxArg(Argc, Argv, 1)^;
  JxObjV(OV, O);
  If Last Then K := Len - 1 Else K := 0;
  While (Last And (K >= 0)) Or (Not Last And (K < Len)) Do
  Begin
    If Not JxGetIdx(O, K, V) Then Exit;
    Args[0] := V; JxNum(Args[1], K); Args[2] := OV;
    If Not JxCallFn(F, T, 3, LongInt(@Args[0]), X) Then Exit;
    If JxToBool(X) Then
    Begin
      If Index Then JxNum(R, K) Else R := V;
      Exit;
    End;
    If Last Then K := K - 1 Else K := K + 1;
  End;
  If Index Then JxNum(R, -1);
End;

Procedure NatArrFind(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxArrFind(Argc, Argv, This_, R, False, False);
End;

Procedure NatArrFindIndex(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxArrFind(Argc, Argv, This_, R, False, True);
End;

Procedure NatArrFindLast(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxArrFind(Argc, Argv, This_, R, True, False);
End;

Procedure NatArrFindLastIndex(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxArrFind(Argc, Argv, This_, R, True, True);
End;

Procedure JxArrReduce(Argc, Argv : LongInt; Var This_, R : TJx; Right : Boolean);
Var O : LongInt; Len, K : Double; F, Acc, V, X, OV, U : TJx; B, Found : Boolean; Args : Array[0..3] Of TJx;
Begin
  If Not JxThisArr(This_, O, Len) Then Exit;
  If Not JxCallbackArg(Argc, Argv, F) Then Exit;
  If Right Then K := Len - 1 Else K := 0;
  If Argc >= 2 Then Acc := PJx(Argv + 16)^
  Else
  Begin
    Found := False;
    While (Right And (K >= 0)) Or (Not Right And (K < Len)) Do
    Begin
      If Not JxHasIdx(O, K, B) Then Exit;
      If B Then
      Begin
        If Not JxGetIdx(O, K, Acc) Then Exit;
        Found := True;
      End;
      If Right Then K := K - 1 Else K := K + 1;
      If Found Then Break;
    End;
    If Not Found Then
    Begin
      JxThrowType('Reduce of empty array with no initial value');
      Exit;
    End;
  End;
  JxObjV(OV, O);
  JxUndef(U);
  While (Right And (K >= 0)) Or (Not Right And (K < Len)) Do
  Begin
    If Not JxHasIdx(O, K, B) Then Exit;
    If B Then
    Begin
      If Not JxGetIdx(O, K, V) Then Exit;
      Args[0] := Acc; Args[1] := V; JxNum(Args[2], K); Args[3] := OV;
      If Not JxCallFn(F, U, 4, LongInt(@Args[0]), X) Then Exit;
      Acc := X;
    End;
    If Right Then K := K - 1 Else K := K + 1;
  End;
  R := Acc;
End;

Procedure NatArrReduce(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxArrReduce(Argc, Argv, This_, R, False);
End;

Procedure NatArrReduceRight(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxArrReduce(Argc, Argv, This_, R, True);
End;

Procedure NatArrFill(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : LongInt; Len, K, Fin : Double; V : TJx;
Begin
  If Not JxThisArr(This_, O, Len) Then Exit;
  V := JxArg(Argc, Argv, 0)^;
  If Not JxRelIdx(JxArg(Argc, Argv, 1)^, Len, 0, K) Then Exit;
  If Not JxRelIdx(JxArg(Argc, Argv, 2)^, Len, Len, Fin) Then Exit;
  While K < Fin Do
  Begin
    If Not JxPutIdx(O, K, V) Then Exit;
    K := K + 1;
  End;
  JxObjV(R, O);
End;

Procedure NatArrCopyWithin(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : LongInt; Len, To_, From, Fin, Cnt, Dir : Double; V : TJx; B : Boolean;
Begin
  If Not JxThisArr(This_, O, Len) Then Exit;
  If Not JxRelIdx(JxArg(Argc, Argv, 0)^, Len, 0, To_) Then Exit;
  If Not JxRelIdx(JxArg(Argc, Argv, 1)^, Len, 0, From) Then Exit;
  If Not JxRelIdx(JxArg(Argc, Argv, 2)^, Len, Len, Fin) Then Exit;
  Cnt := Fin - From;
  If Len - To_ < Cnt Then Cnt := Len - To_;
  If (From < To_) And (To_ < From + Cnt) Then
  Begin
    Dir := -1; From := From + Cnt - 1; To_ := To_ + Cnt - 1;
  End
  Else Dir := 1;
  While Cnt > 0 Do
  Begin
    If Not JxHasIdx(O, From, B) Then Exit;
    If B Then
    Begin
      If Not JxGetIdx(O, From, V) Then Exit;
      If Not JxPutIdx(O, To_, V) Then Exit;
    End
    Else If Not JxDelIdx(O, To_) Then Exit;
    From := From + Dir; To_ := To_ + Dir; Cnt := Cnt - 1;
  End;
  JxObjV(R, O);
End;

Procedure NatArrAt(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : LongInt; Len, K : Double;
Begin
  If Not JxThisArr(This_, O, Len) Then Exit;
  If Not JxToIntOrInf(JxArg(Argc, Argv, 0)^, K) Then Exit;
  If K < 0 Then K := Len + K;
  If (K < 0) Or (K >= Len) Then Exit;
  JxGetIdx(O, K, R);
End;

{ FlattenIntoArray }
Function JxFlatten(Tgt, Src : LongInt; SrcLen : Double; Var Idx : Double; Depth : Double;
                   Var F, T : TJx; Mapping : Boolean) : Boolean;
Var K, L : Double; V, X, SV : TJx; B, Sp : Boolean; Args : Array[0..2] Of TJx;
Begin
  JxFlatten := False;
  JxObjV(SV, Src);
  K := 0;
  While K < SrcLen Do
  Begin
    If Not JxHasIdx(Src, K, B) Then Exit;
    If B Then
    Begin
      If Not JxGetIdx(Src, K, V) Then Exit;
      If Mapping Then
      Begin
        Args[0] := V; JxNum(Args[1], K); Args[2] := SV;
        If Not JxCallFn(F, T, 3, LongInt(@Args[0]), X) Then Exit;
        V := X;
      End;
      Sp := False;
      If Depth > 0 Then
      Begin
        Sp := JxIsArrayV(V);
        If JxExc Then Exit;
      End;
      If Sp Then
      Begin
        If Not JxLenOf(V.P, L) Then Exit;
        If Not JxFlatten(Tgt, V.P, L, Idx, Depth - 1, F, T, False) Then Exit;
      End
      Else
      Begin
        If Idx >= 9007199254740991.0 Then
        Begin
          JxThrowType('Flat: too many elements');
          Exit;
        End;
        If Not JxCreateDataOrThrow(Tgt, JxNumKey(Idx), V) Then Exit;
        Idx := Idx + 1;
      End;
    End;
    K := K + 1;
  End;
  JxFlatten := True;
End;

Procedure NatArrFlat(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, A : LongInt; Len, D, Idx : Double; U : TJx;
Begin
  If Not JxThisArr(This_, O, Len) Then Exit;
  D := 1;
  If JxArg(Argc, Argv, 0)^.K <> JX_UNDEF Then
  Begin
    If Not JxToIntOrInf(JxArg(Argc, Argv, 0)^, D) Then Exit;
    If D < 0 Then D := 0;
  End;
  If Not JxSpeciesArr(O, 0, A) Then Exit;
  Idx := 0; JxUndef(U);
  If JxFlatten(A, O, Len, Idx, D, U, U, False) Then JxObjV(R, A);
End;

Procedure NatArrFlatMap(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, A : LongInt; Len, Idx : Double; F, T : TJx;
Begin
  If Not JxThisArr(This_, O, Len) Then Exit;
  If Not JxCallbackArg(Argc, Argv, F) Then Exit;
  T := JxArg(Argc, Argv, 1)^;
  If Not JxSpeciesArr(O, 0, A) Then Exit;
  Idx := 0;
  If JxFlatten(A, O, Len, Idx, 1, F, T, True) Then JxObjV(R, A);
End;

{ --- tri (fusion stable) --- }
Var JxSortCmp : TJx;

Function JxSortLess(Var A, B : TJx; Var Res : Double) : Boolean;
Var X, U : TJx; Sa, Sb : LongInt; Args : Array[0..1] Of TJx; D : Double;
Begin
  JxSortLess := False;
  If (A.K = JX_UNDEF) And (B.K = JX_UNDEF) Then
  Begin
    Res := 0;
    JxSortLess := True;
    Exit;
  End;
  If A.K = JX_UNDEF Then
  Begin
    Res := 1;
    JxSortLess := True;
    Exit;
  End;
  If B.K = JX_UNDEF Then
  Begin
    Res := -1;
    JxSortLess := True;
    Exit;
  End;
  If JxSortCmp.K <> JX_UNDEF Then
  Begin
    Args[0] := A; Args[1] := B;
    JxUndef(U);
    If Not JxCallFn(JxSortCmp, U, 2, LongInt(@Args[0]), X) Then Exit;
    If Not JxToNum(X, D) Then Exit;
    If JxIsNaN(D) Then D := 0;
    Res := D;
    JxSortLess := True;
    Exit;
  End;
  If (A.K = JX_NUM) And (B.K = JX_NUM) And (A.N = Int(A.N)) And (B.N = Int(B.N)) And
     (A.N >= 0) And (B.N >= 0) And (A.N < 1E15) And (B.N < 1E15) Then
  Begin
    { meme ordre que les chaines pour les entiers positifs : comparaison des textes }
  End;
  If Not JxToStr(A, Sa) Then Exit;
  If Not JxToStr(B, Sb) Then Exit;
  Res := JxStrCmp(Sa, Sb);
  JxSortLess := True;
End;

{ trie les N valeurs de L (VALS) ; Tmp : VALS de travail }
Function JxMergeSort(L, Tmp, N : LongInt) : Boolean;
Var W, I, Lo, Mid, Hi, A, B, K : LongInt; Res : Double;
Begin
  JxMergeSort := False;
  W := 1;
  While W < N Do
  Begin
    Lo := 0;
    While Lo < N Do
    Begin
      Mid := Lo + W; If Mid > N Then Mid := N;
      Hi := Lo + 2 * W; If Hi > N Then Hi := N;
      A := Lo; B := Mid; K := Lo;
      While (A < Mid) And (B < Hi) Do
      Begin
        If Not JxSortLess(JxValAt(L, B)^, JxValAt(L, A)^, Res) Then Exit;
        If Res < 0 Then
        Begin
          JxValAt(Tmp, K)^ := JxValAt(L, B)^; Inc(B);
        End
        Else
        Begin
          JxValAt(Tmp, K)^ := JxValAt(L, A)^; Inc(A);
        End;
        Inc(K);
      End;
      While A < Mid Do
      Begin
        JxValAt(Tmp, K)^ := JxValAt(L, A)^; Inc(A); Inc(K);
      End;
      While B < Hi Do
      Begin
        JxValAt(Tmp, K)^ := JxValAt(L, B)^; Inc(B); Inc(K);
      End;
      Lo := Lo + 2 * W;
    End;
    For I := 0 To N - 1 Do JxValAt(L, I)^ := JxValAt(Tmp, I)^;
    W := W * 2;
  End;
  JxMergeSort := True;
End;

{ valeurs triees de O (trous retires si SkipHoles) -> VALS ; Count : nombre }
Function JxSortValues(O : LongInt; Len : Double; SkipHoles : Boolean; Var L, Count : LongInt) : Boolean;
Var K : Double; N, Cap, Nw : LongInt; V : TJx; B : Boolean;
Begin
  JxSortValues := False;
  If Len > 50000000 Then
  Begin
    JxThrowRange('Array too large to sort');
    Exit;
  End;
  Cap := 16;
  If Len < 1000000 Then Cap := Trunc(Len) + 1;
  L := JxValsNew(Cap);
  N := 0; K := 0;
  While K < Len Do
  Begin
    If SkipHoles Then
    Begin
      If Not JxHasIdx(O, K, B) Then Exit;
    End
    Else B := True;
    If B Then
    Begin
      If Not JxGetIdx(O, K, V) Then Exit;
      If N >= JxValsCap(L) Then
      Begin
        Nw := JxValsNew(JxValsCap(L) * 2);
        JxCopy(L + 8, Nw + 8, N * 16);
        L := Nw;
      End;
      JxValAt(L, N)^ := V;
      Inc(N);
    End;
    K := K + 1;
  End;
  If Not JxMergeSort(L, JxValsNew(N), N) Then Exit;
  Count := N;
  JxSortValues := True;
End;

Procedure NatArrSort(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, L, N, I : LongInt; Len, K : Double; Save : TJx;
Begin
  Save := JxSortCmp;
  JxSortCmp := JxArg(Argc, Argv, 0)^;
  If (JxSortCmp.K <> JX_UNDEF) And Not JxIsCallable(JxSortCmp) Then
  Begin
    JxThrowType('The comparison function must be either a function or undefined');
    JxSortCmp := Save;
    Exit;
  End;
  If JxThisArr(This_, O, Len) Then
    If JxSortValues(O, Len, True, L, N) Then
    Begin
      For I := 0 To N - 1 Do
        If Not JxPutIdx(O, I, JxValAt(L, I)^) Then
        Begin
          JxSortCmp := Save;
          Exit;
        End;
      K := N;
      While K < Len Do
      Begin
        If Not JxDelIdx(O, K) Then Break;
        K := K + 1;
      End;
      If Not JxExc Then JxObjV(R, O);
    End;
  JxSortCmp := Save;
End;

Procedure NatArrToSorted(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, L, N, I, A : LongInt; Len : Double; Save : TJx;
Begin
  Save := JxSortCmp;
  JxSortCmp := JxArg(Argc, Argv, 0)^;
  If (JxSortCmp.K <> JX_UNDEF) And Not JxIsCallable(JxSortCmp) Then
  Begin
    JxThrowType('The comparison function must be either a function or undefined');
    JxSortCmp := Save;
    Exit;
  End;
  If JxThisArr(This_, O, Len) Then
  Begin
    If Len > 4294967295.0 Then JxThrowRange('Invalid array length')
    Else If JxSortValues(O, Len, False, L, N) Then
    Begin
      A := JxNewArray(0);
      For I := 0 To N - 1 Do JxArrPush(A, JxValAt(L, I)^);
      JxObjV(R, A);
    End;
  End;
  JxSortCmp := Save;
End;

Procedure NatArrToReversed(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, A : LongInt; Len, K : Double; V : TJx;
Begin
  If Not JxThisArr(This_, O, Len) Then Exit;
  If Len > 4294967295.0 Then
  Begin
    JxThrowRange('Invalid array length');
    Exit;
  End;
  A := JxNewArray(0);
  K := Len - 1;
  While K >= 0 Do
  Begin
    If Not JxGetIdx(O, K, V) Then Exit;
    JxArrPush(A, V);
    K := K - 1;
  End;
  JxObjV(R, A);
End;

Procedure NatArrWith(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, A : LongInt; Len, K, Ri : Double; V : TJx;
Begin
  If Not JxThisArr(This_, O, Len) Then Exit;
  If Not JxToIntOrInf(JxArg(Argc, Argv, 0)^, Ri) Then Exit;
  If Ri < 0 Then Ri := Len + Ri;
  If (Ri >= Len) Or (Ri < 0) Then
  Begin
    JxThrowRange('Invalid index');
    Exit;
  End;
  If Len > 4294967295.0 Then
  Begin
    JxThrowRange('Invalid array length');
    Exit;
  End;
  A := JxNewArray(0);
  K := 0;
  While K < Len Do
  Begin
    If K = Ri Then V := JxArg(Argc, Argv, 1)^
    Else If Not JxGetIdx(O, K, V) Then Exit;
    JxArrPush(A, V);
    K := K + 1;
  End;
  JxObjV(R, A);
End;

Procedure NatArrToSpliced(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, A, I, Items : LongInt; Len, St, Sk, K, NewLen : Double; V : TJx;
Begin
  If Not JxThisArr(This_, O, Len) Then Exit;
  If Not JxRelIdx(JxArg(Argc, Argv, 0)^, Len, 0, St) Then Exit;
  Items := 0;
  If Argc = 0 Then Sk := 0
  Else If Argc = 1 Then Sk := Len - St
  Else
  Begin
    Items := Argc - 2;
    If Not JxToIntOrInf(PJx(Argv + 16)^, Sk) Then Exit;
    If Sk < 0 Then Sk := 0;
    If Sk > Len - St Then Sk := Len - St;
  End;
  NewLen := Len + Items - Sk;
  If NewLen > 9007199254740991.0 Then
  Begin
    JxThrowType('Invalid array length');
    Exit;
  End;
  If NewLen > 4294967295.0 Then
  Begin
    JxThrowRange('Invalid array length');
    Exit;
  End;
  A := JxNewArray(0);
  K := 0;
  While K < St Do
  Begin
    If Not JxGetIdx(O, K, V) Then Exit;
    JxArrPush(A, V);
    K := K + 1;
  End;
  For I := 0 To Items - 1 Do JxArrPush(A, PJx(Argv + (I + 2) * 16)^);
  K := St + Sk;
  While K < Len Do
  Begin
    If Not JxGetIdx(O, K, V) Then Exit;
    JxArrPush(A, V);
    K := K + 1;
  End;
  JxObjV(R, A);
End;

{ ==================================================================== }
{ Iterateurs                                                             }
{ ==================================================================== }

Function JxNewIter(ProtoI : LongInt; Var Src : TJx; Typ, Kind : LongInt) : LongInt;
Var I : LongInt;
Begin
  I := JxObjNew(JC_ITER, JxIntr[ProtoI]);
  JxSlot(I, 0)^ := Src;
  JxNum(JxSlot(I, 1)^, 0);
  JxNum(JxSlot(I, 2)^, Typ * 16 + Kind);
  JxNewIter := I;
End;

Procedure JxArrMakeIter(Var This_, R : TJx; Kind : LongInt);
Var O : LongInt; V : TJx;
Begin
  If Not JxToObj(This_, O) Then Exit;
  JxObjV(V, O);
  JxObjV(R, JxNewIter(JI_ARRITERPROTO, V, IT_ARRAY, Kind));
End;

Procedure NatArrValues(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxArrMakeIter(This_, R, IK_VALUES);
End;

Procedure NatArrKeys(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxArrMakeIter(This_, R, IK_KEYS);
End;

Procedure NatArrEntries(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxArrMakeIter(This_, R, IK_ENTRIES);
End;

Function JxTypedLen(O : LongInt; Var Len : Double) : Boolean; Forward;

Procedure NatArrIterNext(Argc, Argv : LongInt; Var This_, R : TJx);
Var I, O, Kind, E : LongInt; Idx, Len : Double; V, K : TJx;
Begin
  If (This_.K <> JX_OBJ) Or (JxCls(This_.P) <> JC_ITER) Or (Trunc(JxSlot(This_.P, 2)^.N) Div 16 <> IT_ARRAY) Then
  Begin
    JxThrowType('next method called on incompatible receiver');
    Exit;
  End;
  I := This_.P;
  If JxSlot(I, 0)^.K <> JX_OBJ Then
  Begin
    JxObjV(R, JxIterResult(JxUndefV, True));
    Exit;
  End;
  O := JxSlot(I, 0)^.P;
  Idx := JxSlot(I, 1)^.N;
  Kind := Trunc(JxSlot(I, 2)^.N) Mod 16;
  If JxCls(O) = JC_TYPEDARRAY Then
  Begin
    If Not JxTypedLen(O, Len) Then Exit;
  End
  Else If Not JxLenOf(O, Len) Then Exit;
  If Idx >= Len Then
  Begin
    JxUndef(JxSlot(I, 0)^);
    JxObjV(R, JxIterResult(JxUndefV, True));
    Exit;
  End;
  JxNum(JxSlot(I, 1)^, Idx + 1);
  JxNum(K, Idx);
  If Kind = IK_KEYS Then
  Begin
    JxObjV(R, JxIterResult(K, False));
    Exit;
  End;
  If Not JxGetIdx(O, Idx, V) Then Exit;
  If Kind = IK_VALUES Then JxObjV(R, JxIterResult(V, False))
  Else
  Begin
    E := JxNewArray(0);
    JxArrPush(E, K); JxArrPush(E, V);
    JxObjV(K, E);
    JxObjV(R, JxIterResult(K, False));
  End;
End;

Procedure NatIterSelf(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  R := This_;
End;

Procedure NatGenNext(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxGenResume(This_, GM_NEXT, JxArg(Argc, Argv, 0)^, R);
End;

Procedure NatGenReturn(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxGenResume(This_, GM_RETURN, JxArg(Argc, Argv, 0)^, R);
End;

Procedure NatGenThrow(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxGenResume(This_, GM_THROW, JxArg(Argc, Argv, 0)^, R);
End;

Procedure NatAGenNext(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxAsyncGenEnqueue(This_, GM_NEXT, JxArg(Argc, Argv, 0)^, R);
End;

Procedure NatAGenReturn(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxAsyncGenEnqueue(This_, GM_RETURN, JxArg(Argc, Argv, 0)^, R);
End;

Procedure NatAGenThrow(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxAsyncGenEnqueue(This_, GM_THROW, JxArg(Argc, Argv, 0)^, R);
End;

Procedure JxInitArray;
Var Ap, F, P, U, Ip, Gfp, Gp, Afp, Agfp, Agp, Aip, Fc : LongInt; V : TJx;
Begin
  Ap := JxIntr[JI_ARRPROTO];
  F := JxMakeCtor('Array', NatArrayCtor, 1, Ap);
  JxIntr[JI_ARRAYCTOR] := F;
  JxDefMethod(F, 'isArray', NatArrIsArray, 1);
  JxDefMethod(F, 'of', NatArrOf, 0);
  JxDefMethod(F, 'from', NatArrFrom, 1);
  JxDefGetterK(F, JxWks[JW_SPECIES], NatGetSpecies);
  JxDefGlobal('Array', F);
  JxDefMethod(Ap, 'at', NatArrAt, 1);
  JxDefMethod(Ap, 'concat', NatArrConcat, 1);
  JxDefMethod(Ap, 'copyWithin', NatArrCopyWithin, 2);
  JxDefMethod(Ap, 'entries', NatArrEntries, 0);
  JxDefMethod(Ap, 'every', NatArrEvery, 1);
  JxDefMethod(Ap, 'fill', NatArrFill, 1);
  JxDefMethod(Ap, 'filter', NatArrFilter, 1);
  JxDefMethod(Ap, 'find', NatArrFind, 1);
  JxDefMethod(Ap, 'findIndex', NatArrFindIndex, 1);
  JxDefMethod(Ap, 'findLast', NatArrFindLast, 1);
  JxDefMethod(Ap, 'findLastIndex', NatArrFindLastIndex, 1);
  JxDefMethod(Ap, 'flat', NatArrFlat, 0);
  JxDefMethod(Ap, 'flatMap', NatArrFlatMap, 1);
  JxDefMethod(Ap, 'forEach', NatArrForEach, 1);
  JxDefMethod(Ap, 'includes', NatArrIncludes, 1);
  JxDefMethod(Ap, 'indexOf', NatArrIndexOf, 1);
  JxDefMethod(Ap, 'join', NatArrJoin, 1);
  JxDefMethod(Ap, 'keys', NatArrKeys, 0);
  JxDefMethod(Ap, 'lastIndexOf', NatArrLastIndexOf, 1);
  JxDefMethod(Ap, 'map', NatArrMap, 1);
  JxDefMethod(Ap, 'pop', NatArrPop, 0);
  JxDefMethod(Ap, 'push', NatArrPush, 1);
  JxDefMethod(Ap, 'reduce', NatArrReduce, 1);
  JxDefMethod(Ap, 'reduceRight', NatArrReduceRight, 1);
  JxDefMethod(Ap, 'reverse', NatArrReverse, 0);
  JxDefMethod(Ap, 'shift', NatArrShift, 0);
  JxDefMethod(Ap, 'slice', NatArrSlice, 2);
  JxDefMethod(Ap, 'some', NatArrSome, 1);
  JxDefMethod(Ap, 'sort', NatArrSort, 1);
  JxDefMethod(Ap, 'splice', NatArrSplice, 2);
  JxDefMethod(Ap, 'toLocaleString', NatArrToLocale, 0);
  JxDefMethod(Ap, 'toReversed', NatArrToReversed, 0);
  JxDefMethod(Ap, 'toSorted', NatArrToSorted, 1);
  JxDefMethod(Ap, 'toSpliced', NatArrToSpliced, 2);
  JxDefMethod(Ap, 'toString', NatArrToString, 0);
  JxDefMethod(Ap, 'unshift', NatArrUnshift, 1);
  JxIntr[JI_ARRVALUES] := JxDefMethod(Ap, 'values', NatArrValues, 0);
  JxDefMethod(Ap, 'with', NatArrWith, 2);
  JxDefObj(Ap, JxWks[JW_ITERATOR], JxIntr[JI_ARRVALUES], JP_WC);
  U := JxObjNew(JC_OBJECT, 0);
  JxBool(V, True);
  JxDefData(U, JxAtomP('at'), V, JP_WEC); JxDefData(U, JxAtomP('copyWithin'), V, JP_WEC);
  JxDefData(U, JxAtomP('entries'), V, JP_WEC); JxDefData(U, JxAtomP('fill'), V, JP_WEC);
  JxDefData(U, JxAtomP('find'), V, JP_WEC); JxDefData(U, JxAtomP('findIndex'), V, JP_WEC);
  JxDefData(U, JxAtomP('findLast'), V, JP_WEC); JxDefData(U, JxAtomP('findLastIndex'), V, JP_WEC);
  JxDefData(U, JxAtomP('flat'), V, JP_WEC); JxDefData(U, JxAtomP('flatMap'), V, JP_WEC);
  JxDefData(U, JxAtomP('includes'), V, JP_WEC); JxDefData(U, JxAtomP('keys'), V, JP_WEC);
  JxDefData(U, JxAtomP('toReversed'), V, JP_WEC); JxDefData(U, JxAtomP('toSorted'), V, JP_WEC);
  JxDefData(U, JxAtomP('toSpliced'), V, JP_WEC); JxDefData(U, JxAtomP('values'), V, JP_WEC);
  JxDefObj(Ap, JxWks[JW_UNSCOPABLES], U, JP_C);
  { %IteratorPrototype% et %ArrayIteratorPrototype% }
  Ip := JxObjNew(JC_OBJECT, JxIntr[JI_OBJPROTO]);
  JxIntr[JI_ITERPROTO] := Ip;
  JxDefMethodS(Ip, JxWks[JW_ITERATOR], NatIterSelf, 0);
  P := JxObjNew(JC_OBJECT, Ip);
  JxIntr[JI_ARRITERPROTO] := P;
  JxDefMethod(P, 'next', NatArrIterNext, 0);
  JxDefStr(P, JxWks[JW_TOSTRINGTAG], JxAtomP('Array Iterator'), JP_C);
  { generateurs }
  Gfp := JxObjNew(JC_OBJECT, JxIntr[JI_FUNCPROTO]);
  JxIntr[JI_GENFUNCPROTO] := Gfp;
  Gp := JxObjNew(JC_OBJECT, Ip);
  JxIntr[JI_GENPROTO] := Gp;
  JxDefObj(Gfp, JxAt[A_PROTOTYPE], Gp, JP_C);
  JxDefObj(Gp, JxAt[A_CONSTRUCTOR], Gfp, JP_C);
  JxDefStr(Gfp, JxWks[JW_TOSTRINGTAG], JxAtomP('GeneratorFunction'), JP_C);
  JxDefStr(Gp, JxWks[JW_TOSTRINGTAG], JxAtomP('Generator'), JP_C);
  JxDefMethod(Gp, 'next', NatGenNext, 1);
  JxDefMethod(Gp, 'return', NatGenReturn, 1);
  JxDefMethod(Gp, 'throw', NatGenThrow, 1);
  Fc := JxNewNative(JxNatReg(NatGenFunctionCtor), JxAtomP('GeneratorFunction'), 1, True);
  PJxL(Fc + JO_PROTO)^ := JxIntr[JI_FUNCCTOR];
  JxDefObj(Fc, JxAt[A_PROTOTYPE], Gfp, 0);
  JxDefObj(Gfp, JxAt[A_CONSTRUCTOR], Fc, JP_C);
  { async }
  Afp := JxObjNew(JC_OBJECT, JxIntr[JI_FUNCPROTO]);
  JxIntr[JI_ASYNCFUNCPROTO] := Afp;
  JxDefStr(Afp, JxWks[JW_TOSTRINGTAG], JxAtomP('AsyncFunction'), JP_C);
  Fc := JxNewNative(JxNatReg(NatAsyncFunctionCtor), JxAtomP('AsyncFunction'), 1, True);
  PJxL(Fc + JO_PROTO)^ := JxIntr[JI_FUNCCTOR];
  JxDefObj(Fc, JxAt[A_PROTOTYPE], Afp, 0);
  JxDefObj(Afp, JxAt[A_CONSTRUCTOR], Fc, JP_C);
  Aip := JxObjNew(JC_OBJECT, JxIntr[JI_OBJPROTO]);
  JxIntr[JI_ASYNCITERPROTO] := Aip;
  JxDefMethodS(Aip, JxWks[JW_ASYNCITERATOR], NatIterSelf, 0);
  Agfp := JxObjNew(JC_OBJECT, JxIntr[JI_FUNCPROTO]);
  JxIntr[JI_ASYNCGENFUNCPROTO] := Agfp;
  Agp := JxObjNew(JC_OBJECT, Aip);
  JxIntr[JI_ASYNCGENPROTO] := Agp;
  JxDefObj(Agfp, JxAt[A_PROTOTYPE], Agp, JP_C);
  JxDefObj(Agp, JxAt[A_CONSTRUCTOR], Agfp, JP_C);
  JxDefStr(Agfp, JxWks[JW_TOSTRINGTAG], JxAtomP('AsyncGeneratorFunction'), JP_C);
  JxDefStr(Agp, JxWks[JW_TOSTRINGTAG], JxAtomP('AsyncGenerator'), JP_C);
  JxDefMethod(Agp, 'next', NatAGenNext, 1);
  JxDefMethod(Agp, 'return', NatAGenReturn, 1);
  JxDefMethod(Agp, 'throw', NatAGenThrow, 1);
  Fc := JxNewNative(JxNatReg(NatAsyncGenFunctionCtor), JxAtomP('AsyncGeneratorFunction'), 1, True);
  PJxL(Fc + JO_PROTO)^ := JxIntr[JI_FUNCCTOR];
  JxDefObj(Fc, JxAt[A_PROTOTYPE], Agfp, 0);
  JxDefObj(Agfp, JxAt[A_CONSTRUCTOR], Fc, JP_C);
End;
