{ --- chaines : [0] entete, [4] longueur, [8] hachage (0 : a calculer),
  [12] drapeaux (1 : atome, 2 : indice de tableau calcule, 4 : est un
  indice), [16] valeur de l'indice, [20..] unites UTF-16 --- }
Const
  JXS_HDR = 20;

Function JxStrNew(Len : LongInt) : LongInt;
Var P : LongInt;
Begin
  JxStrNew := 0;
  If Len < 0 Then Len := 0;
  P := JxGcAlloc(JXS_HDR + Len * 2, JT_STR);
  If P <> 0 Then PJxL(P + 4)^ := Len;
  JxStrNew := P;
End;

Function JxSLen(P : LongInt) : LongInt;
Begin
  JxSLen := 0;
  If P = 0 Then JxSLen := 0 Else JxSLen := PJxL(P + 4)^;
End;

Function JxSCh(P, I : LongInt) : LongInt;
Begin
  JxSCh := PJxW(P + JXS_HDR + I * 2)^;
End;

Procedure JxSSet(P, I, C : LongInt);
Begin
  PJxW(P + JXS_HDR + I * 2)^ := C And $FFFF;
End;

{ chaine Pascal (octets Latin-1) -> chaine du moteur }
Function JxStrP(S : String) : LongInt;
Var P, K : LongInt;
Begin
  JxStrP := 0;
  P := JxStrNew(Length(S));
  If P <> 0 Then
    For K := 1 To Length(S) Do JxSSet(P, K - 1, Ord(S[K]));
  JxStrP := P;
End;

{ chaine du moteur -> chaine Pascal (tronquee a 255, hors Latin-1 : ?) }
Function JxPStr(P : LongInt) : String;
Var S : String; K, N, C : LongInt;
Begin
  S := '';
  N := JxSLen(P);
  If N > 255 Then N := 255;
  For K := 0 To N - 1 Do
  Begin
    C := JxSCh(P, K);
    If C > 255 Then C := 63;
    S := S + Chr(C);
  End;
  JxPStr := S;
End;

Function JxStrEq(A, B : LongInt) : Boolean;
Var N, K : LongInt;
Begin
  JxStrEq := True;
  If A = B Then Exit;
  JxStrEq := False;
  N := JxSLen(A);
  If N <> JxSLen(B) Then Exit;
  For K := 0 To N - 1 Do
    If JxSCh(A, K) <> JxSCh(B, K) Then Exit;
  JxStrEq := True;
End;

Function JxStrEqP(A : LongInt; S : String) : Boolean;
Var K : LongInt;
Begin
  JxStrEqP := False;
  If JxSLen(A) <> Length(S) Then Exit;
  For K := 1 To Length(S) Do
    If JxSCh(A, K - 1) <> Ord(S[K]) Then Exit;
  JxStrEqP := True;
End;

{ comparaison par unites de code : -1, 0, 1 }
Function JxStrCmp(A, B : LongInt) : LongInt;
Var N, K, X, Y : LongInt;
Begin
  JxStrCmp := 0;
  N := JxSLen(A);
  If JxSLen(B) < N Then N := JxSLen(B);
  For K := 0 To N - 1 Do
  Begin
    X := JxSCh(A, K); Y := JxSCh(B, K);
    If X <> Y Then
    Begin
      If X < Y Then JxStrCmp := -1 Else JxStrCmp := 1;
      Exit;
    End;
  End;
  If JxSLen(A) < JxSLen(B) Then JxStrCmp := -1
  Else If JxSLen(A) > JxSLen(B) Then JxStrCmp := 1
  Else JxStrCmp := 0;
End;

Function JxStrHash(P : LongInt) : LongInt;
Var H, K, N : LongInt;
Begin
  JxStrHash := 0;
  H := PJxL(P + 8)^;
  If H <> 0 Then
  Begin
    JxStrHash := H;
    Exit;
  End;
  H := 5381;
  N := JxSLen(P);
  For K := 0 To N - 1 Do H := ((H Shl 5) + H) Xor JxSCh(P, K);
  H := H And $7FFFFFFF;
  If H = 0 Then H := 1;
  PJxL(P + 8)^ := H;
  JxStrHash := H;
End;

Function JxConcat(A, B : LongInt) : LongInt;
Var P, La, Lb : LongInt;
Begin
  JxConcat := 0;
  La := JxSLen(A); Lb := JxSLen(B);
  If Lb = 0 Then
  Begin
    JxConcat := A;
    Exit;
  End;
  If La = 0 Then
  Begin
    JxConcat := B;
    Exit;
  End;
  P := JxStrNew(La + Lb);
  If P <> 0 Then
  Begin
    JxCopy(A + JXS_HDR, P + JXS_HDR, La * 2);
    JxCopy(B + JXS_HDR, P + JXS_HDR + La * 2, Lb * 2);
  End;
  JxConcat := P;
End;

Function JxSubStr(A, I, N : LongInt) : LongInt;
Var P : LongInt;
Begin
  JxSubStr := 0;
  If I < 0 Then I := 0;
  If I > JxSLen(A) Then I := JxSLen(A);
  If N > JxSLen(A) - I Then N := JxSLen(A) - I;
  If N < 0 Then N := 0;
  If (I = 0) And (N = JxSLen(A)) Then
  Begin
    JxSubStr := A;
    Exit;
  End;
  P := JxStrNew(N);
  If P <> 0 Then JxCopy(A + JXS_HDR + I * 2, P + JXS_HDR, N * 2);
  JxSubStr := P;
End;

{ indice de tableau canonique (0 .. 2^32 - 2) ; [16] : valeur (non
  signee), drapeaux 4 : indice, 8 : indice >= 2^31 }
Procedure JxStrIdxCalc(P : LongInt);
Var F, N, K, C : LongInt; V : Double; Ok : Boolean;
Begin
  F := PJxL(P + 12)^;
  If (F And 2) <> 0 Then Exit;
  N := JxSLen(P);
  Ok := False; V := 0;
  If (N >= 1) And (N <= 10) Then
  Begin
    C := JxSCh(P, 0);
    If (C = 48) And (N = 1) Then Ok := True
    Else If (C >= 49) And (C <= 57) Then
    Begin
      Ok := True;
      For K := 0 To N - 1 Do
      Begin
        C := JxSCh(P, K);
        If (C < 48) Or (C > 57) Then
        Begin
          Ok := False;
          Break;
        End;
        V := V * 10 + (C - 48);
      End;
      If V > 4294967294.0 Then Ok := False;
    End;
  End;
  F := F Or 2;
  If Ok Then
  Begin
    F := F Or 4;
    If V >= 2147483648.0 Then
    Begin
      F := F Or 8;
      PJxL(P + 16)^ := LongInt(Trunc(V - 4294967296.0));
    End
    Else PJxL(P + 16)^ := Trunc(V);
  End;
  PJxL(P + 12)^ := F;
End;

{ indice < 2^31, -1 sinon }
Function JxStrIndex(P : LongInt) : LongInt;
Begin
  JxStrIndex := 0;
  JxStrIdxCalc(P);
  If (PJxL(P + 12)^ And 12) = 4 Then JxStrIndex := PJxL(P + 16)^ Else JxStrIndex := -1;
End;

{ indice de tableau (jusqu'a 2^32 - 2), -1 sinon }
Function JxStrIndexD(P : LongInt) : Double;
Var F : LongInt;
Begin
  JxStrIndexD := 0;
  JxStrIdxCalc(P);
  F := PJxL(P + 12)^;
  If (F And 4) = 0 Then JxStrIndexD := -1
  Else If (F And 8) <> 0 Then JxStrIndexD := PJxL(P + 16)^ + 4294967296.0
  Else JxStrIndexD := PJxL(P + 16)^;
End;

{ --- atomes : chaines uniques (cles des proprietes) --- }
Var
  JxAtTab, JxAtCap, JxAtN : LongInt;

Procedure JxAtGrow;
Var Old, OldCap, K, P, H, I : LongInt;
Begin
  Old := JxAtTab; OldCap := JxAtCap;
  If JxAtCap = 0 Then JxAtCap := 4096 Else JxAtCap := JxAtCap * 2;
  JxAtTab := JxRawAlloc(JxAtCap * 4);
  For K := 0 To OldCap - 1 Do
  Begin
    P := PJxL(Old + K * 4)^;
    If P <> 0 Then
    Begin
      H := JxStrHash(P);
      I := H And (JxAtCap - 1);
      While PJxL(JxAtTab + I * 4)^ <> 0 Do I := (I + 1) And (JxAtCap - 1);
      PJxL(JxAtTab + I * 4)^ := P;
    End;
  End;
  JxRawFree(Old);
End;

{ chaine -> son atome (la meme adresse pour un meme texte) }
Function JxAtom(P : LongInt) : LongInt;
Var H, I, Q : LongInt;
Begin
  JxAtom := 0;
  If (PJxL(P + 12)^ And 1) <> 0 Then
  Begin
    JxAtom := P;
    Exit;
  End;
  If (JxAtN + 1) * 2 >= JxAtCap Then JxAtGrow;
  H := JxStrHash(P);
  I := H And (JxAtCap - 1);
  Repeat
    Q := PJxL(JxAtTab + I * 4)^;
    If Q = 0 Then Break;
    If (PJxL(Q + 8)^ = H) And JxStrEq(Q, P) Then
    Begin
      JxAtom := Q;
      Exit;
    End;
    I := (I + 1) And (JxAtCap - 1);
  Until False;
  PJxL(P + 12)^ := PJxL(P + 12)^ Or 1;
  PJxL(P)^ := PJxL(P)^ Or JH_PIN;
  PJxL(JxAtTab + I * 4)^ := P;
  Inc(JxAtN);
  JxAtom := P;
End;

Function JxAtomP(S : String) : LongInt;
Begin
  JxAtomP := JxAtom(JxStrP(S));
End;

{ --- valeurs --- }
Procedure JxUndef(Var V : TJx);
Begin
  V.K := JX_UNDEF; V.N := 0; V.P := 0;
End;

Procedure JxNull(Var V : TJx);
Begin
  V.K := JX_NULL; V.N := 0; V.P := 0;
End;

Procedure JxBool(Var V : TJx; B : Boolean);
Begin
  V.K := JX_BOOL; V.P := 0;
  If B Then V.N := 1 Else V.N := 0;
End;

Procedure JxNum(Var V : TJx; D : Double);
Begin
  V.K := JX_NUM; V.N := D; V.P := 0;
End;

Procedure JxStrV(Var V : TJx; P : LongInt);
Begin
  V.K := JX_STR; V.N := 0; V.P := P;
End;

Procedure JxObjV(Var V : TJx; P : LongInt);
Begin
  V.K := JX_OBJ; V.N := 0; V.P := P;
End;

{ --- nombres IEEE 754 --- }
Function JxHi(D : Double) : LongInt;
Begin
  JxHi := PJxL(LongInt(@D) + 4)^;
End;

Function JxLo(D : Double) : LongInt;
Begin
  JxLo := PJxL(LongInt(@D))^;
End;

Function JxMkD(Hi, Lo : LongInt) : Double;
Var D : Double;
Begin
  JxMkD := 0;
  PJxL(LongInt(@D))^ := Lo; PJxL(LongInt(@D) + 4)^ := Hi;
  JxMkD := D;
End;

Function JxIsNaN(D : Double) : Boolean;
Begin
  JxIsNaN := ((JxHi(D) And $7FF00000) = $7FF00000) And (((JxHi(D) And $FFFFF) <> 0) Or (JxLo(D) <> 0));
End;

Function JxIsInf(D : Double) : Boolean;
Begin
  JxIsInf := ((JxHi(D) And $7FFFFFFF) = $7FF00000) And (JxLo(D) = 0);
End;

Function JxIsFinite(D : Double) : Boolean;
Begin
  JxIsFinite := (JxHi(D) And $7FF00000) <> $7FF00000;
End;

Function JxNaN : Double;
Begin
  JxNaN := JxMkD($7FF80000, 0);
End;

Function JxInf(Neg : Boolean) : Double;
Begin
  JxInf := 0;
  If Neg Then JxInf := JxMkD(LongInt($FFF00000), 0) Else JxInf := JxMkD($7FF00000, 0);
End;

Function JxIsNegZero(D : Double) : Boolean;
Begin
  JxIsNegZero := (JxHi(D) = LongInt($80000000)) And (JxLo(D) = 0);
End;

{ partie entiere (vers zero) d'un double fini }
Function JxTrunc(D : Double) : Double;
Var E, Hi, Lo, Sh : LongInt;
Begin
  JxTrunc := D;
  If Not JxIsFinite(D) Then Exit;
  Hi := JxHi(D); Lo := JxLo(D);
  E := ((Hi Shr 20) And $7FF) - 1023;
  If E < 0 Then
  Begin
    JxTrunc := JxMkD(Hi And LongInt($80000000), 0);
    Exit;
  End;
  If E >= 52 Then Exit;
  If E < 20 Then
  Begin
    Sh := 20 - E;
    Hi := Hi And Not ((1 Shl Sh) - 1);
    Lo := 0;
  End
  Else
  Begin
    Sh := 52 - E;
    If Sh >= 32 Then Lo := 0 Else Lo := Lo And Not ((1 Shl Sh) - 1);
  End;
  JxTrunc := JxMkD(Hi, Lo);
End;

Function JxFloor(D : Double) : Double;
Var T : Double;
Begin
  JxFloor := 0;
  T := JxTrunc(D);
  If (T > D) Then T := T - 1;
  JxFloor := T;
End;

{ ==================================================================== }
{ Grands entiers (base 10000) pour les conversions exactes              }
{ ==================================================================== }
Const
  JXB_MAX = 400;                   { 1600 chiffres decimaux }

Type
  TJxBig = Record
    N : LongInt;                   { nombre de chiffres (base 10000) }
    D : Array[0..JXB_MAX - 1] Of LongInt;   { poids faible d'abord }
  End;

Procedure BigSet(Var A : TJxBig; V : LongInt);
Begin
  A.N := 0;
  While V > 0 Do
  Begin
    A.D[A.N] := V Mod 10000; V := V Div 10000;
    Inc(A.N);
  End;
End;

Procedure BigMulS(Var A : TJxBig; M : LongInt);   { M <= 100000 }
Var K, C, T : LongInt;
Begin
  C := 0;
  For K := 0 To A.N - 1 Do
  Begin
    T := A.D[K] * M + C;
    A.D[K] := T Mod 10000; C := T Div 10000;
  End;
  While (C > 0) And (A.N < JXB_MAX) Do
  Begin
    A.D[A.N] := C Mod 10000; C := C Div 10000;
    Inc(A.N);
  End;
End;

Procedure BigAddS(Var A : TJxBig; V : LongInt);
Var K, T : LongInt;
Begin
  K := 0;
  While (V > 0) And (K < JXB_MAX) Do
  Begin
    If K >= A.N Then
    Begin
      A.D[K] := 0; A.N := K + 1;
    End;
    T := A.D[K] + V;
    A.D[K] := T Mod 10000; V := T Div 10000;
    Inc(K);
  End;
End;

Procedure BigMul2k(Var A : TJxBig; K : LongInt);
Begin
  While K >= 13 Do
  Begin
    BigMulS(A, 8192); K := K - 13;
  End;
  If K > 0 Then BigMulS(A, 1 Shl K);
End;

Procedure BigMul10k(Var A : TJxBig; K : LongInt);
Begin
  While K >= 4 Do
  Begin
    BigMulS(A, 10000); K := K - 4;
  End;
  While K > 0 Do
  Begin
    BigMulS(A, 10); Dec(K);
  End;
End;

Function BigCmp(Var A, B : TJxBig) : LongInt;
Var K : LongInt;
Begin
  BigCmp := 0;
  If A.N <> B.N Then
  Begin
    If A.N < B.N Then BigCmp := -1 Else BigCmp := 1;
    Exit;
  End;
  For K := A.N - 1 DownTo 0 Do
    If A.D[K] <> B.D[K] Then
    Begin
      If A.D[K] < B.D[K] Then BigCmp := -1 Else BigCmp := 1;
      Exit;
    End;
  BigCmp := 0;
End;

Procedure BigAdd(Var A : TJxBig; Var B : TJxBig);   { A := A + B }
Var K, C, T, N : LongInt;
Begin
  N := A.N; If B.N > N Then N := B.N;
  C := 0;
  For K := 0 To N - 1 Do
  Begin
    T := C;
    If K < A.N Then T := T + A.D[K];
    If K < B.N Then T := T + B.D[K];
    A.D[K] := T Mod 10000; C := T Div 10000;
  End;
  A.N := N;
  If (C > 0) And (A.N < JXB_MAX) Then
  Begin
    A.D[A.N] := C; Inc(A.N);
  End;
End;

Procedure BigSub(Var A : TJxBig; Var B : TJxBig);   { A := A - B (A >= B) }
Var K, Br, T : LongInt;
Begin
  Br := 0;
  For K := 0 To A.N - 1 Do
  Begin
    T := A.D[K] - Br;
    If K < B.N Then T := T - B.D[K];
    If T < 0 Then
    Begin
      T := T + 10000; Br := 1;
    End
    Else Br := 0;
    A.D[K] := T;
  End;
  While (A.N > 0) And (A.D[A.N - 1] = 0) Do Dec(A.N);
End;

{ quotient (0..9 environ) de A / B par soustractions ; A := reste }
Function BigDivSmall(Var A : TJxBig; Var B : TJxBig) : LongInt;
Var Q : LongInt;
Begin
  BigDivSmall := 0;
  Q := 0;
  While BigCmp(A, B) >= 0 Do
  Begin
    BigSub(A, B);
    Inc(Q);
  End;
  BigDivSmall := Q;
End;

{ double fini > 0 -> mantisse (53 bits : Mh 21 bits, Ml 32 bits), exposant
  E (valeur = M * 2^E) }
Procedure JxDecomp(D : Double; Var Mh, Ml, E : LongInt);
Var Hi : LongInt;
Begin
  Hi := JxHi(D); Ml := JxLo(D);
  E := (Hi Shr 20) And $7FF;
  Mh := Hi And $FFFFF;
  If E = 0 Then E := -1074
  Else
  Begin
    Mh := Mh Or $100000;
    E := E - 1075;
  End;
End;

Procedure BigSetM(Var A : TJxBig; Mh, Ml : LongInt);
Begin
  { A := Mh * 2^32 + Ml (Ml non signe) }
  BigSet(A, Mh);
  BigMul2k(A, 16);
  BigAddS(A, (Ml Shr 16) And $FFFF);
  BigMul2k(A, 16);
  BigAddS(A, Ml And $FFFF);
End;

