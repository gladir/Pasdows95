{ ==================================================================== }
{ Moteur Jx : operations abstraites (conversions, egalites)             }
{ ==================================================================== }

Var
  JxChStr : LongInt;               { chaines d'un caractere 0..255 (atomes) }

Function JxCharStr(C : LongInt) : LongInt;
Var P : LongInt;
Begin
  JxCharStr := 0;
  If (C >= 0) And (C < 256) Then
  Begin
    P := PJxL(JxChStr + C * 4)^;
    If P = 0 Then
    Begin
      P := JxStrNew(1);
      JxSSet(P, 0, C);
      P := JxAtom(P);
      PJxL(JxChStr + C * 4)^ := P;
    End;
    JxCharStr := P;
  End
  Else
  Begin
    P := JxStrNew(1);
    JxSSet(P, 0, C);
    JxCharStr := P;
  End;
End;

Function JxNumToStr(D : Double) : LongInt;
Begin
  JxNumToStr := 0;
  If (D >= 0) And (D < 1024) And (D = Int(D)) And Not JxIsNegZero(D) Then JxNumToStr := JxIdxKey(Trunc(D))
  Else JxNumToStr := JxStrP(JxNumToPStr(D));
End;

Function JxIsWs(C : LongInt) : Boolean;
Begin
  JxIsWs := (C = 9) Or (C = 10) Or (C = 11) Or (C = 12) Or (C = 13) Or (C = 32) Or (C = 160) Or
            (C = $1680) Or ((C >= $2000) And (C <= $200A)) Or (C = $2028) Or (C = $2029) Or
            (C = $202F) Or (C = $205F) Or (C = $3000) Or (C = $FEFF);
End;

{ chiffres d'une base puissance de deux -> double correctement arrondi }
Function JxPow2Radix(P, I0, I1, Bits : LongInt) : Double;
Var M, R : Double; Ex, I, B, D, C : LongInt; Rb, Sticky, Full : Boolean;
Begin
  JxPow2Radix := 0;
  M := 0; Ex := 0; Rb := False; Sticky := False; Full := False;
  For I := I0 To I1 - 1 Do
  Begin
    C := JxSCh(P, I);
    If (C >= 48) And (C <= 57) Then D := C - 48
    Else If (C >= 97) And (C <= 122) Then D := C - 87
    Else D := C - 55;
    For B := Bits - 1 DownTo 0 Do
    Begin
      If Not Full Then
      Begin
        M := M * 2 + ((D Shr B) And 1);
        If M >= 4503599627370496.0 Then Full := True;
      End
      Else
      Begin
        If Ex = 0 Then Rb := ((D Shr B) And 1) <> 0
        Else If ((D Shr B) And 1) <> 0 Then Sticky := True;
        Inc(Ex);
      End;
    End;
  End;
  If Rb And (Sticky Or (M - 2 * JxFloor(M / 2) <> 0)) Then M := M + 1;
  R := M;
  While Ex > 0 Do
  Begin
    R := R * 2;
    Dec(Ex);
  End;
  JxPow2Radix := R;
End;

{ chiffres decimaux [I0, I1) de P (point et exposant) -> double ;
  False si la syntaxe est invalide }
Function JxDecParse(P, I0, I1 : LongInt; Var R : Double) : Boolean;
Var I, C, Ex, Sg, NDig : LongInt; SeenDot, Any, Trail : Boolean;
Begin
  JxDecParse := False;
  JxDecN := 0; JxDecE := 0; SeenDot := False; Any := False; Trail := False; NDig := 0;
  I := I0;
  While I < I1 Do
  Begin
    C := JxSCh(P, I);
    If (C >= 48) And (C <= 57) Then
    Begin
      Any := True;
      If (JxDecN > 0) Or (C <> 48) Then
      Begin
        If JxDecN < 780 Then
        Begin
          JxDecD[JxDecN] := C - 48; Inc(JxDecN);
          If SeenDot Then Dec(JxDecE);
        End
        Else
        Begin
          If C <> 48 Then Trail := True;
          If Not SeenDot Then Inc(JxDecE);
        End;
      End
      Else If SeenDot Then Dec(JxDecE);
    End
    Else If (C = 46) And Not SeenDot Then SeenDot := True
    Else Break;
    Inc(I);
  End;
  If Not Any Then Exit;
  If Trail Then
  Begin
    JxDecD[JxDecN] := 1; Inc(JxDecN); Dec(JxDecE);
  End;
  If (I < I1) And ((JxSCh(P, I) = 101) Or (JxSCh(P, I) = 69)) Then
  Begin
    Inc(I);
    Sg := 1;
    If (I < I1) And (JxSCh(P, I) = 43) Then Inc(I)
    Else If (I < I1) And (JxSCh(P, I) = 45) Then
    Begin
      Sg := -1; Inc(I);
    End;
    If I >= I1 Then Exit;
    Ex := 0;
    While I < I1 Do
    Begin
      C := JxSCh(P, I);
      If (C < 48) Or (C > 57) Then Break;
      If Ex < 100000 Then Ex := Ex * 10 + C - 48;
      Inc(I);
      Inc(NDig);
    End;
    If NDig = 0 Then Exit;
    JxDecE := JxDecE + Sg * Ex;
  End;
  If I <> I1 Then Exit;
  { retirer les zeros de queue }
  While (JxDecN > 0) And (JxDecD[JxDecN - 1] = 0) Do
  Begin
    Dec(JxDecN); Inc(JxDecE);
  End;
  R := JxDecToDouble;
  JxDecParse := True;
End;

{ StringToNumber }
Function JxStrToNum(P : LongInt) : Double;
Var I0, I1, C, Bits, I : LongInt; Neg : Boolean; R : Double;
Begin
  JxStrToNum := 0;
  I0 := 0; I1 := JxSLen(P);
  While (I0 < I1) And JxIsWs(JxSCh(P, I0)) Do Inc(I0);
  While (I1 > I0) And JxIsWs(JxSCh(P, I1 - 1)) Do Dec(I1);
  JxStrToNum := 0;
  If I0 = I1 Then Exit;
  JxStrToNum := JxNaN;
  { 0x 0o 0b }
  If (I1 - I0 > 2) And (JxSCh(P, I0) = 48) Then
  Begin
    C := JxSCh(P, I0 + 1) Or 32;
    Bits := 0;
    If C = 120 Then Bits := 4 Else If C = 111 Then Bits := 3 Else If C = 98 Then Bits := 1;
    If Bits > 0 Then
    Begin
      For I := I0 + 2 To I1 - 1 Do
      Begin
        C := JxSCh(P, I);
        If Bits = 4 Then
        Begin
          If Not (((C >= 48) And (C <= 57)) Or ((C Or 32) >= 97) And ((C Or 32) <= 102)) Then Exit;
        End
        Else If Bits = 3 Then
        Begin
          If (C < 48) Or (C > 55) Then Exit;
        End
        Else If (C < 48) Or (C > 49) Then Exit;
      End;
      JxStrToNum := JxPow2Radix(P, I0 + 2, I1, Bits);
      Exit;
    End;
  End;
  Neg := False;
  C := JxSCh(P, I0);
  If (C = 43) Or (C = 45) Then
  Begin
    Neg := C = 45;
    Inc(I0);
  End;
  If (I1 - I0 = 8) And (JxSCh(P, I0) = 73) Then
  Begin
    { Infinity }
    If (JxSCh(P, I0 + 1) = 110) And (JxSCh(P, I0 + 2) = 102) And (JxSCh(P, I0 + 3) = 105) And
       (JxSCh(P, I0 + 4) = 110) And (JxSCh(P, I0 + 5) = 105) And (JxSCh(P, I0 + 6) = 116) And
       (JxSCh(P, I0 + 7) = 121) Then JxStrToNum := JxInf(Neg);
    Exit;
  End;
  If JxDecParse(P, I0, I1, R) Then
  Begin
    If Neg Then R := -R;
    JxStrToNum := R;
  End;
End;

Function JxToBool(Var V : TJx) : Boolean;
Begin
  JxToBool := False;
  Case V.K Of
    JX_BOOL : JxToBool := V.N <> 0;
    JX_NUM : JxToBool := (V.N <> 0) And Not JxIsNaN(V.N);
    JX_STR : JxToBool := JxSLen(V.P) > 0;
    JX_SYM : JxToBool := True;
    JX_OBJ : JxToBool := (PJxL(V.P + JO_FL)^ And JF_HTMLDDA) = 0;
    JX_BIGINT : JxToBool := PJxL(V.P + 4)^ <> 0;
  Else
    JxToBool := False;
  End;
End;

Function JxTypeOfAtom(Var V : TJx) : LongInt;
Begin
  JxTypeOfAtom := 0;
  Case V.K Of
    JX_UNDEF : JxTypeOfAtom := JxAt[A_UNDEFINED];
    JX_NULL : JxTypeOfAtom := JxAt[A_OBJECT];
    JX_BOOL : JxTypeOfAtom := JxAt[A_BOOLEAN];
    JX_NUM : JxTypeOfAtom := JxAt[A_NUMBER];
    JX_STR : JxTypeOfAtom := JxAt[A_STRING];
    JX_SYM : JxTypeOfAtom := JxAt[A_SYMBOL];
    JX_BIGINT : JxTypeOfAtom := JxAt[A_BIGINT];
    JX_OBJ :
      If (PJxL(V.P + JO_FL)^ And JF_HTMLDDA) <> 0 Then JxTypeOfAtom := JxAt[A_UNDEFINED]
      Else If (PJxL(V.P + JO_FL)^ And JF_CALL) <> 0 Then JxTypeOfAtom := JxAt[A_FUNCTION]
      Else JxTypeOfAtom := JxAt[A_OBJECT];
  Else
    JxTypeOfAtom := JxAt[A_UNDEFINED];
  End;
End;

{ prototype des primitives }
Function JxPrimProto(Var V : TJx) : LongInt;
Begin
  JxPrimProto := 0;
  Case V.K Of
    JX_BOOL : JxPrimProto := JxIntr[JI_BOOLPROTO];
    JX_NUM : JxPrimProto := JxIntr[JI_NUMPROTO];
    JX_STR : JxPrimProto := JxIntr[JI_STRPROTO];
    JX_SYM : JxPrimProto := JxIntr[JI_SYMPROTO];
    JX_BIGINT : JxPrimProto := JxIntr[JI_BIGINTPROTO];
  Else
    JxPrimProto := 0;
  End;
End;

Function JxBaseName(Var V : TJx) : String;
Begin
  If V.K = JX_NULL Then JxBaseName := 'null' Else JxBaseName := 'undefined';
End;

{ GetV : R := V[K] (V quelconque) }
Function JxGetVV(Var V : TJx; K : LongInt; Var R : TJx) : Boolean;
Var I : LongInt;
Begin
  JxGetVV := False;
  If V.K = JX_OBJ Then
  Begin
    JxGetVV := JxGetV(V.P, K, V, R);
    Exit;
  End;
  JxGetVV := False;
  If V.K = JX_STR Then
  Begin
    If K = JxAt[A_LENGTH] Then
    Begin
      JxNum(R, JxSLen(V.P));
      JxGetVV := True;
      Exit;
    End;
    I := JxKeyIdx(K);
    If (I >= 0) And (I < JxSLen(V.P)) Then
    Begin
      JxStrV(R, JxCharStr(JxSCh(V.P, I)));
      JxGetVV := True;
      Exit;
    End;
  End;
  If (V.K = JX_UNDEF) Or (V.K = JX_NULL) Then
  Begin
    JxThrowType('Cannot read properties of ' + JxBaseName(V) + ' (reading ''' + JxKeyPStr(K) + ''')');
    Exit;
  End;
  JxGetVV := JxGetV(JxPrimProto(V), K, V, R);
End;

{ PutValue sur une base quelconque ; Strict : exception si echec }
Function JxSetVV(Var B : TJx; K : LongInt; Var V : TJx; Strict : Boolean) : Boolean;
Var Ok : Boolean;
Begin
  JxSetVV := False;
  If B.K = JX_OBJ Then Ok := JxSetV(B.P, K, V, B)
  Else If (B.K = JX_UNDEF) Or (B.K = JX_NULL) Then
  Begin
    JxThrowType('Cannot set properties of ' + JxBaseName(B) + ' (setting ''' + JxKeyPStr(K) + ''')');
    Exit;
  End
  Else Ok := JxSetV(JxPrimProto(B), K, V, B);
  If JxExc Then Exit;
  If Not Ok And Strict Then
  Begin
    If B.K = JX_OBJ Then
      JxThrowType('Cannot assign to read only property ''' + JxKeyPStr(K) + ''' of object')
    Else
      JxThrowType('Cannot create property ''' + JxKeyPStr(K) + ''' on primitive');
    Exit;
  End;
  JxSetVV := True;
End;

{ GetMethod : F := V[K] (undefined/null -> undefined) ; False si exception }
Function JxGetMethod(Var V : TJx; K : LongInt; Var F : TJx) : Boolean;
Begin
  JxGetMethod := False;
  If Not JxGetVV(V, K, F) Then Exit;
  If (F.K = JX_UNDEF) Or (F.K = JX_NULL) Then
  Begin
    JxUndef(F);
    JxGetMethod := True;
    Exit;
  End;
  If Not JxIsCallable(F) Then
  Begin
    JxThrowType(JxKeyPStr(K) + ' is not a function');
    Exit;
  End;
  JxGetMethod := True;
End;

{ Invoke : R := V[K](args) }
Function JxInvoke(Var V : TJx; K, Argc, Argv : LongInt; Var R : TJx) : Boolean;
Var F : TJx;
Begin
  JxInvoke := False;
  If Not JxGetVV(V, K, F) Then Exit;
  If Not JxIsCallable(F) Then
  Begin
    JxThrowType(JxKeyPStr(K) + ' is not a function');
    Exit;
  End;
  JxCall(F, V, Argc, Argv, R);
  JxInvoke := Not JxExc;
End;

{ ToPrimitive ; Hint : 0 default, 1 number, 2 string }
Function JxToPrim(Var V : TJx; Hint : LongInt; Var R : TJx) : Boolean;
Var F, H, T : TJx; K, Pass : LongInt;
Begin
  JxToPrim := False;
  If V.K <> JX_OBJ Then
  Begin
    R := V;
    JxToPrim := True;
    Exit;
  End;
  T := V;
  If Not JxGetMethod(T, JxWks[JW_TOPRIMITIVE], F) Then Exit;
  If F.K <> JX_UNDEF Then
  Begin
    If Hint = 1 Then JxStrV(H, JxAt[A_NUMBER])
    Else If Hint = 2 Then JxStrV(H, JxAt[A_STRING])
    Else JxStrV(H, JxAt[A_DEFAULT]);
    JxCall(F, T, 1, LongInt(@H), R);
    If JxExc Then Exit;
    If R.K = JX_OBJ Then
    Begin
      JxThrowType('Cannot convert object to primitive value');
      Exit;
    End;
    JxToPrim := True;
    Exit;
  End;
  For Pass := 0 To 1 Do
  Begin
    If (Hint = 2) = (Pass = 0) Then K := JxAt[A_TOSTRING] Else K := JxAt[A_VALUEOF];
    If Not JxGetVV(T, K, F) Then Exit;
    If JxIsCallable(F) Then
    Begin
      JxCall(F, T, 0, 0, R);
      If JxExc Then Exit;
      If R.K <> JX_OBJ Then
      Begin
        JxToPrim := True;
        Exit;
      End;
    End;
  End;
  JxThrowType('Cannot convert object to primitive value');
End;

Function JxToNum(Var V : TJx; Var D : Double) : Boolean;
Var P : TJx;
Begin
  JxToNum := True;
  Case V.K Of
    JX_NUM : D := V.N;
    JX_UNDEF : D := JxNaN;
    JX_NULL : D := 0;
    JX_BOOL : D := V.N;
    JX_STR : D := JxStrToNum(V.P);
    JX_SYM :
      Begin
        JxThrowType('Cannot convert a Symbol value to a number');
        JxToNum := False;
      End;
    JX_BIGINT :
      Begin
        JxThrowType('Cannot convert a BigInt value to a number');
        JxToNum := False;
      End;
    JX_OBJ :
      Begin
        JxToNum := False;
        If Not JxToPrim(V, 1, P) Then Exit;
        JxToNum := JxToNum(P, D);
      End;
  Else
    D := JxNaN;
  End;
End;

{ ToString : S := chaine }
Function JxToStr(Var V : TJx; Var S : LongInt) : Boolean; Forward;
Function JxBigToStr(P, Radix : LongInt) : LongInt; Forward;
Function JxBigCmp(A, B : LongInt) : LongInt; Forward;
Function JxBigToNum(P : LongInt) : Double; Forward;

Function JxToStr(Var V : TJx; Var S : LongInt) : Boolean;
Var P : TJx;
Begin
  JxToStr := True;
  Case V.K Of
    JX_STR : S := V.P;
    JX_NUM : S := JxNumToStr(V.N);
    JX_UNDEF : S := JxAt[A_UNDEFINED];
    JX_NULL : S := JxAt[A_NULL];
    JX_BOOL : If V.N <> 0 Then S := JxAt[A_TRUE] Else S := JxAt[A_FALSE];
    JX_BIGINT : S := JxBigToStr(V.P, 10);
    JX_SYM :
      Begin
        JxThrowType('Cannot convert a Symbol value to a string');
        JxToStr := False;
      End;
    JX_OBJ :
      Begin
        JxToStr := False;
        If Not JxToPrim(V, 2, P) Then Exit;
        JxToStr := JxToStr(P, S);
      End;
  Else
    S := JxAt[A_EMPTY];
  End;
End;

{ ToPropertyKey : atome ou symbole }
Function JxToKey(Var V : TJx; Var K : LongInt) : Boolean;
Var P : TJx; S : LongInt;
Begin
  JxToKey := True;
  Case V.K Of
    JX_STR : K := JxAtom(V.P);
    JX_NUM : K := JxNumKey(V.N);
    JX_SYM : K := V.P;
  Else
    JxToKey := False;
    If Not JxToPrim(V, 2, P) Then Exit;
    If P.K = JX_SYM Then K := P.P
    Else
    Begin
      If Not JxToStr(P, S) Then Exit;
      K := JxAtom(S);
    End;
    JxToKey := True;
  End;
End;

{ ToObject ; False (TypeError) pour undefined et null }
Function JxPrimWrap(Cls, ProtoI : LongInt; Var V : TJx) : LongInt;
Var O : LongInt; X : TJx;
Begin
  JxPrimWrap := 0;
  O := JxObjNew(Cls, JxIntr[ProtoI]);
  JxSlot(O, 0)^ := V;
  If Cls = JC_STRING Then
  Begin
    PJxL(O + JO_FL)^ := PJxL(O + JO_FL)^ Or JF_EXOTIC;
    JxNum(X, JxSLen(V.P));
    JxPropAdd(O, JxAt[A_LENGTH], 0, X);
  End;
  JxPrimWrap := O;
End;

Function JxToObj(Var V : TJx; Var O : LongInt) : Boolean;
Begin
  JxToObj := True;
  Case V.K Of
    JX_OBJ : O := V.P;
    JX_BOOL : O := JxPrimWrap(JC_BOOLEAN, JI_BOOLPROTO, V);
    JX_NUM : O := JxPrimWrap(JC_NUMBER, JI_NUMPROTO, V);
    JX_STR : O := JxPrimWrap(JC_STRING, JI_STRPROTO, V);
    JX_SYM : O := JxPrimWrap(JC_SYMBOL, JI_SYMPROTO, V);
    JX_BIGINT : O := JxPrimWrap(JC_BIGINTOBJ, JI_BIGINTPROTO, V);
  Else
    JxThrowType('Cannot convert undefined or null to object');
    JxToObj := False;
  End;
End;

{ ToIntegerOrInfinity }
Function JxToIntOrInf(Var V : TJx; Var D : Double) : Boolean;
Begin
  JxToIntOrInf := JxToNum(V, D);
  If JxIsNaN(D) Then D := 0
  Else If JxIsFinite(D) Then
  Begin
    D := JxTrunc(D);
    If D = 0 Then D := 0;          { -0 -> +0 }
  End;
End;

Function JxToLength(Var V : TJx; Var D : Double) : Boolean;
Begin
  JxToLength := JxToIntOrInf(V, D);
  If D <= 0 Then D := 0
  Else If D > 9007199254740991.0 Then D := 9007199254740991.0;
End;

{ ToIndex : RangeError si hors de [0, 2^53-1] }
Function JxToIndex(Var V : TJx; Var D : Double) : Boolean;
Begin
  JxToIndex := False;
  If V.K = JX_UNDEF Then
  Begin
    D := 0;
    JxToIndex := True;
    Exit;
  End;
  If Not JxToIntOrInf(V, D) Then Exit;
  If (D < 0) Or (D > 9007199254740991.0) Then
  Begin
    JxThrowRange('Invalid index');
    Exit;
  End;
  JxToIndex := True;
End;

{ double -> entier modulo 2^32 (valeur dans [0, 2^32)) }
Function JxModU32(D : Double) : Double;
Var T : Double;
Begin
  JxModU32 := 0;
  If Not JxIsFinite(D) Then
  Begin
    JxModU32 := 0;
    Exit;
  End;
  T := JxTrunc(D);
  T := T - JxFloor(T / 4294967296.0) * 4294967296.0;
  If T = 0 Then T := 0;
  JxModU32 := T;
End;

Function JxD2I32(D : Double) : LongInt;
Var T : Double;
Begin
  JxD2I32 := 0;
  If (D > -2147483648.0) And (D < 2147483648.0) Then
  Begin
    If D <> D Then JxD2I32 := 0 Else JxD2I32 := Trunc(D);
    Exit;
  End;
  T := JxModU32(D);
  If T >= 2147483648.0 Then T := T - 4294967296.0;
  JxD2I32 := Trunc(T);
End;

{ uint32 dans un LongInt (bits) }
Function JxD2U32(D : Double) : LongInt;
Begin
  JxD2U32 := JxD2I32(D);
End;

Function JxU32ToD(L : LongInt) : Double;
Begin
  JxU32ToD := 0;
  If L < 0 Then JxU32ToD := L + 4294967296.0 Else JxU32ToD := L;
End;

Function JxToI32(Var V : TJx; Var I : LongInt) : Boolean;
Var D : Double;
Begin
  JxToI32 := False;
  If V.K = JX_NUM Then
  Begin
    I := JxD2I32(V.N);
    JxToI32 := True;
    Exit;
  End;
  JxToI32 := JxToNum(V, D);
  I := JxD2I32(D);
End;

Function JxSameValue(Var A, B : TJx) : Boolean;
Begin
  JxSameValue := False;
  If A.K <> B.K Then Exit;
  Case A.K Of
    JX_UNDEF, JX_NULL, JX_EMPTY : JxSameValue := True;
    JX_BOOL : JxSameValue := A.N = B.N;
    JX_NUM :
      If JxIsNaN(A.N) Then JxSameValue := JxIsNaN(B.N)
      Else JxSameValue := (A.N = B.N) And (JxIsNegZero(A.N) = JxIsNegZero(B.N));
    JX_STR : JxSameValue := JxStrEq(A.P, B.P);
    JX_BIGINT : JxSameValue := JxBigCmp(A.P, B.P) = 0;
  Else
    JxSameValue := A.P = B.P;
  End;
End;

Function JxSameValueZero(Var A, B : TJx) : Boolean;
Begin
  JxSameValueZero := False;
  If (A.K = JX_NUM) And (B.K = JX_NUM) Then
    JxSameValueZero := (A.N = B.N) Or (JxIsNaN(A.N) And JxIsNaN(B.N))
  Else JxSameValueZero := JxSameValue(A, B);
End;

Function JxStrictEq(Var A, B : TJx) : Boolean;
Begin
  JxStrictEq := False;
  If (A.K = JX_NUM) And (B.K = JX_NUM) Then JxStrictEq := A.N = B.N
  Else JxStrictEq := JxSameValue(A, B);
End;

Function JxBigFromNumCmp(B : LongInt; D : Double) : LongInt; Forward;
Function JxStrToBig(S : LongInt; Var R : TJx) : Boolean; Forward;

{ == ; False si exception (Eq : resultat) }
Function JxLooseEq(Var A, B : TJx; Var Eq : Boolean) : Boolean;
Var P, X, Y : TJx; D : Double;
Begin
  JxLooseEq := True;
  Eq := False;
  If A.K = B.K Then
  Begin
    Eq := JxStrictEq(A, B);
    Exit;
  End;
  If ((A.K = JX_UNDEF) Or (A.K = JX_NULL)) And ((B.K = JX_UNDEF) Or (B.K = JX_NULL)) Then
  Begin
    Eq := True;
    Exit;
  End;
  { document.all }
  If ((A.K = JX_OBJ) And ((PJxL(A.P + JO_FL)^ And JF_HTMLDDA) <> 0) And ((B.K = JX_UNDEF) Or (B.K = JX_NULL))) Or
     ((B.K = JX_OBJ) And ((PJxL(B.P + JO_FL)^ And JF_HTMLDDA) <> 0) And ((A.K = JX_UNDEF) Or (A.K = JX_NULL))) Then
  Begin
    Eq := True;
    Exit;
  End;
  If (A.K = JX_NUM) And (B.K = JX_STR) Then
  Begin
    Eq := A.N = JxStrToNum(B.P);
    Exit;
  End;
  If (A.K = JX_STR) And (B.K = JX_NUM) Then
  Begin
    Eq := JxStrToNum(A.P) = B.N;
    Exit;
  End;
  If (A.K = JX_BIGINT) And (B.K = JX_STR) Then
  Begin
    If JxStrToBig(B.P, X) Then Eq := JxBigCmp(A.P, X.P) = 0;
    Exit;
  End;
  If (A.K = JX_STR) And (B.K = JX_BIGINT) Then
  Begin
    JxLooseEq := JxLooseEq(B, A, Eq);
    Exit;
  End;
  If A.K = JX_BOOL Then
  Begin
    JxNum(X, A.N);
    JxLooseEq := JxLooseEq(X, B, Eq);
    Exit;
  End;
  If B.K = JX_BOOL Then
  Begin
    JxNum(Y, B.N);
    JxLooseEq := JxLooseEq(A, Y, Eq);
    Exit;
  End;
  If (B.K = JX_OBJ) And ((A.K = JX_NUM) Or (A.K = JX_STR) Or (A.K = JX_BIGINT) Or (A.K = JX_SYM)) Then
  Begin
    JxLooseEq := False;
    If Not JxToPrim(B, 0, P) Then Exit;
    JxLooseEq := JxLooseEq(A, P, Eq);
    Exit;
  End;
  If (A.K = JX_OBJ) And ((B.K = JX_NUM) Or (B.K = JX_STR) Or (B.K = JX_BIGINT) Or (B.K = JX_SYM)) Then
  Begin
    JxLooseEq := False;
    If Not JxToPrim(A, 0, P) Then Exit;
    JxLooseEq := JxLooseEq(P, B, Eq);
    Exit;
  End;
  If (A.K = JX_BIGINT) And (B.K = JX_NUM) Then
  Begin
    D := B.N;
    If JxIsFinite(D) Then Eq := JxBigFromNumCmp(A.P, D) = 0;
    Exit;
  End;
  If (A.K = JX_NUM) And (B.K = JX_BIGINT) Then
  Begin
    D := A.N;
    If JxIsFinite(D) Then Eq := JxBigFromNumCmp(B.P, D) = 0;
    Exit;
  End;
End;

{ IsArray (Proxy : la cible) }
Function JxIsArrayO(O : LongInt) : Boolean;
Begin
  JxIsArrayO := False;
  While JxCls(O) = JC_PROXY Do
  Begin
    If JxSlot(O, 0)^.K <> JX_OBJ Then
    Begin
      JxThrowType('Cannot perform IsArray on a revoked proxy');
      Exit;
    End;
    O := JxSlot(O, 0)^.P;
  End;
  JxIsArrayO := JxCls(O) = JC_ARRAY;
End;

Function JxIsArrayV(Var V : TJx) : Boolean;
Begin
  JxIsArrayV := False;
  If V.K <> JX_OBJ Then JxIsArrayV := False Else JxIsArrayV := JxIsArrayO(V.P);
End;

{ LengthOfArrayLike }
Function JxLenOf(O : LongInt; Var D : Double) : Boolean;
Var V : TJx;
Begin
  JxLenOf := False;
  If (JxCls(O) = JC_ARRAY) And ((PJxL(O + JO_FL)^ And JF_EXOTIC) = 0) Then
  Begin
    D := JxArrLen(O);
    JxLenOf := True;
    Exit;
  End;
  JxLenOf := False;
  If Not JxGet(O, JxAt[A_LENGTH], V) Then Exit;
  JxLenOf := JxToLength(V, D);
End;

{ O[I] (I entier >= 0) }
Function JxGetIdx(O : LongInt; I : Double; Var R : TJx) : Boolean;
Var N : LongInt;
Begin
  JxGetIdx := False;
  If (JxCls(O) = JC_ARRAY) And ((PJxL(O + JO_FL)^ And JF_EXOTIC) = 0) And (I < 2147483647.0) Then
  Begin
    N := Trunc(I);
    If (N < PJxL(O + JO_NEL)^) And (JxEl(O, N)^.K <> JX_EMPTY) Then
    Begin
      R := JxEl(O, N)^;
      JxGetIdx := True;
      Exit;
    End;
  End;
  JxGetIdx := JxGet(O, JxNumKey(I), R);
End;

Function JxSetIdx(O : LongInt; I : Double; Var V : TJx) : Boolean;
Begin
  JxSetIdx := JxSetOrThrow(O, JxNumKey(I), V);
End;

{ chaine de K : chaine d'une cle (symboles : leur description) }
Function JxKeyToStr(K : LongInt) : LongInt;
Begin
  JxKeyToStr := 0;
  If JxIsSymKey(K) Then JxKeyToStr := PJxL(K + 4)^ Else JxKeyToStr := K;
End;

{ concatenation de chaines Pascal et du moteur }
Function JxCat3(A, B, C : LongInt) : LongInt;
Begin
  JxCat3 := JxConcat(JxConcat(A, B), C);
End;

{ OrdinaryHasInstance }
Function JxOrdHasInstance(Var C, O : TJx; Var R : Boolean) : Boolean;
Var P : TJx; Q, B : LongInt;
Begin
  JxOrdHasInstance := True;
  R := False;
  If Not JxIsCallable(C) Then Exit;
  If JxCls(C.P) = JC_BOUND Then
  Begin
    { cible liee }
    P := JxSlot(C.P, 0)^;
    JxOrdHasInstance := False;
    { InstanceofOperator(O, cible) : simplifie en OrdinaryHasInstance }
    JxOrdHasInstance := JxOrdHasInstance(P, O, R);
    Exit;
  End;
  If O.K <> JX_OBJ Then Exit;
  JxOrdHasInstance := False;
  If Not JxGet(C.P, JxAt[A_PROTOTYPE], P) Then Exit;
  If P.K <> JX_OBJ Then
  Begin
    JxThrowType('Function has non-object prototype in instanceof check');
    Exit;
  End;
  Q := O.P;
  Repeat
    Q := JxGetProtoOf(Q);
    If JxExc Then Exit;
    If Q = 0 Then Break;
    If Q = P.P Then
    Begin
      R := True;
      Break;
    End;
  Until False;
  JxOrdHasInstance := True;
End;

{ CreateListFromArrayLike -> VALS }
Function JxListFromArrayLike(Var V : TJx; Var L : LongInt) : Boolean;
Var D : Double; N, I : LongInt;
Begin
  JxListFromArrayLike := False;
  If V.K <> JX_OBJ Then
  Begin
    JxThrowType('CreateListFromArrayLike called on non-object');
    Exit;
  End;
  If Not JxLenOf(V.P, D) Then Exit;
  If D > 10000000 Then
  Begin
    JxThrowRange('Too many arguments');
    Exit;
  End;
  N := Trunc(D);
  L := JxValsNew(N);
  For I := 0 To N - 1 Do
    If Not JxGetIdx(V.P, I, JxValAt(L, I)^) Then Exit;
  JxListFromArrayLike := True;
End;
