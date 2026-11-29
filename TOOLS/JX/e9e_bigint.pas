{ ==================================================================== }
{ Moteur Jx : BigInt (precision arbitraire)                              }
{ cellule JT_BIG : [4] nombre de membres  [8] signe (1 negatif)          }
{                  [12 + 4 i] membres de 15 bits, poids faible d'abord   }
{ ==================================================================== }

Const
  BG_B = 32768; BG_MASK = 32767; BG_BITS = 15;
  BG_MAXN = 70000;                     { environ un million de bits }

Function BgN(P : LongInt) : LongInt; Begin BgN := PJxL(P + 4)^; End;
Function BgNeg(P : LongInt) : Boolean; Begin BgNeg := PJxL(P + 8)^ <> 0; End;
Function BgA(P, I : LongInt) : PJxL; Begin BgA := PJxL(P + 12 + I * 4); End;
Function BgL(P, I : LongInt) : LongInt;
Begin
  If I < PJxL(P + 4)^ Then BgL := PJxL(P + 12 + I * 4)^ Else BgL := 0;
End;

Function BgNew(N : LongInt) : LongInt;
Var P, I : LongInt;
Begin
  If N < 0 Then N := 0;
  P := JxGcAlloc(12 + N * 4, JT_BIG);
  PJxL(P + 4)^ := N; PJxL(P + 8)^ := 0;
  For I := 0 To N - 1 Do PJxL(P + 12 + I * 4)^ := 0;
  BgNew := P;
End;

Procedure BgNorm(P : LongInt);
Var N : LongInt;
Begin
  N := PJxL(P + 4)^;
  While (N > 0) And (PJxL(P + 12 + (N - 1) * 4)^ = 0) Do Dec(N);
  PJxL(P + 4)^ := N;
  If N = 0 Then PJxL(P + 8)^ := 0;
End;

Function BgTooBig(N : LongInt) : Boolean;
Begin
  BgTooBig := N > BG_MAXN;
  If N > BG_MAXN Then JxThrowRange('Maximum BigInt size exceeded');
End;

Function BgFromInt(V : LongInt) : LongInt;
Var P, I : LongInt; Neg : Boolean; D : Double;
Begin
  Neg := V < 0;
  D := Abs(V * 1.0);
  P := BgNew(3);
  For I := 0 To 2 Do
  Begin
    BgA(P, I)^ := Trunc(D - JxFloor(D / BG_B) * BG_B);
    D := JxFloor(D / BG_B);
  End;
  If Neg Then PJxL(P + 8)^ := 1;
  BgNorm(P);
  BgFromInt := P;
End;

{ nombre entier (deja verifie) vers BigInt }
Function BgFromDouble(D : Double) : LongInt;
Var P, N, I : LongInt; X : Double;
Begin
  X := Abs(D); N := 0;
  While X >= 1 Do
  Begin
    X := JxFloor(X / BG_B);
    Inc(N);
  End;
  P := BgNew(N);
  X := Abs(D);
  For I := 0 To N - 1 Do
  Begin
    BgA(P, I)^ := Trunc(X - JxFloor(X / BG_B) * BG_B);
    X := JxFloor(X / BG_B);
  End;
  If D < 0 Then PJxL(P + 8)^ := 1;
  BgNorm(P);
  BgFromDouble := P;
End;

Function BgCopy(A : LongInt; Extra : LongInt) : LongInt;
Var P, I : LongInt;
Begin
  P := BgNew(BgN(A) + Extra);
  For I := 0 To BgN(A) - 1 Do BgA(P, I)^ := BgA(A, I)^;
  PJxL(P + 8)^ := PJxL(A + 8)^;
  BgCopy := P;
End;

Procedure JxBigV(Var R : TJx; P : LongInt);
Begin
  R.K := JX_BIGINT; R.P := P; R.N := 0;
End;

{ --- comparaisons --- }
Function BgMagCmp(A, B : LongInt) : LongInt;
Var I : LongInt;
Begin
  BgMagCmp := 0;
  If BgN(A) <> BgN(B) Then
  Begin
    If BgN(A) < BgN(B) Then BgMagCmp := -1 Else BgMagCmp := 1;
    Exit;
  End;
  For I := BgN(A) - 1 DownTo 0 Do
    If BgA(A, I)^ <> BgA(B, I)^ Then
    Begin
      If BgA(A, I)^ < BgA(B, I)^ Then BgMagCmp := -1 Else BgMagCmp := 1;
      Exit;
    End;
End;

Function JxBigCmp(A, B : LongInt) : LongInt;
Var C : LongInt;
Begin
  If BgNeg(A) <> BgNeg(B) Then
  Begin
    If BgNeg(A) Then JxBigCmp := -1 Else JxBigCmp := 1;
    Exit;
  End;
  C := BgMagCmp(A, B);
  If BgNeg(A) Then C := -C;
  JxBigCmp := C;
End;

{ --- magnitudes --- }
Function BgMagAdd(A, B : LongInt) : LongInt;
Var P, I, N, C, T : LongInt;
Begin
  N := BgN(A);
  If BgN(B) > N Then N := BgN(B);
  P := BgNew(N + 1);
  C := 0;
  For I := 0 To N - 1 Do
  Begin
    T := BgL(A, I) + BgL(B, I) + C;
    BgA(P, I)^ := T And BG_MASK;
    C := T Shr BG_BITS;
  End;
  BgA(P, N)^ := C;
  BgNorm(P);
  BgMagAdd := P;
End;

{ |A| - |B| avec |A| >= |B| }
Function BgMagSub(A, B : LongInt) : LongInt;
Var P, I, Br, T : LongInt;
Begin
  P := BgNew(BgN(A));
  Br := 0;
  For I := 0 To BgN(A) - 1 Do
  Begin
    T := BgL(A, I) - BgL(B, I) - Br;
    If T < 0 Then
    Begin
      T := T + BG_B; Br := 1;
    End
    Else Br := 0;
    BgA(P, I)^ := T;
  End;
  BgNorm(P);
  BgMagSub := P;
End;

Function BgAddS(A, B : LongInt; NegB : Boolean) : LongInt;
Var P : LongInt; Na : Boolean;
Begin
  Na := BgNeg(A);
  If Na = NegB Then
  Begin
    P := BgMagAdd(A, B);
    If Na And (BgN(P) > 0) Then PJxL(P + 8)^ := 1;
  End
  Else If BgMagCmp(A, B) >= 0 Then
  Begin
    P := BgMagSub(A, B);
    If Na And (BgN(P) > 0) Then PJxL(P + 8)^ := 1;
  End
  Else
  Begin
    P := BgMagSub(B, A);
    If NegB And (BgN(P) > 0) Then PJxL(P + 8)^ := 1;
  End;
  BgAddS := P;
End;

Function BgMul(A, B : LongInt) : LongInt;
Var P, I, J, C, T, Ai : LongInt;
Begin
  BgMul := 0;
  If (BgN(A) = 0) Or (BgN(B) = 0) Then
  Begin
    BgMul := BgNew(0);
    Exit;
  End;
  If BgTooBig(BgN(A) + BgN(B)) Then Exit;
  P := BgNew(BgN(A) + BgN(B));
  For I := 0 To BgN(A) - 1 Do
  Begin
    Ai := BgA(A, I)^;
    If Ai = 0 Then Continue;
    C := 0;
    For J := 0 To BgN(B) - 1 Do
    Begin
      T := Ai * BgA(B, J)^ + BgA(P, I + J)^ + C;
      BgA(P, I + J)^ := T And BG_MASK;
      C := T Shr BG_BITS;
    End;
    J := I + BgN(B);
    While C <> 0 Do
    Begin
      T := BgA(P, J)^ + C;
      BgA(P, J)^ := T And BG_MASK;
      C := T Shr BG_BITS;
      Inc(J);
    End;
  End;
  If BgNeg(A) <> BgNeg(B) Then PJxL(P + 8)^ := 1;
  BgNorm(P);
  BgMul := P;
End;

{ division d'une magnitude par un petit entier (< 2^15) : en place, reste }
Function BgDivSmallInPlace(P, D : LongInt) : LongInt;
Var I, R, T : LongInt;
Begin
  R := 0;
  For I := BgN(P) - 1 DownTo 0 Do
  Begin
    T := R * BG_B + BgA(P, I)^;
    BgA(P, I)^ := T Div D;
    R := T Mod D;
  End;
  BgNorm(P);
  BgDivSmallInPlace := R;
End;

{ multiplie en place par M et ajoute A (M, A < 2^15) ; la place doit suffire }
Procedure BgMulAddInPlace(P, M, A : LongInt);
Var I, C, T : LongInt;
Begin
  C := A;
  For I := 0 To BgN(P) - 1 Do
  Begin
    T := BgA(P, I)^ * M + C;
    BgA(P, I)^ := T And BG_MASK;
    C := T Shr BG_BITS;
  End;
  If C <> 0 Then
  Begin
    BgA(P, BgN(P))^ := C;
    PJxL(P + 4)^ := BgN(P) + 1;
  End;
End;

{ division euclidienne tronquee des magnitudes (Knuth D) : Q et R }
Procedure BgDivMod(A, B : LongInt; Var Q, R : LongInt);
Var N, M, S, J, I, Qh, Rh, Num, Br, T, P, C, U, V, Vt, Vt2 : LongInt; Neg : Boolean;
Begin
  N := BgN(B);
  If BgMagCmp(A, B) < 0 Then
  Begin
    Q := BgNew(0);
    R := BgCopy(A, 0);
    Exit;
  End;
  If N = 1 Then
  Begin
    Q := BgCopy(A, 0);
    PJxL(Q + 8)^ := 0;
    T := BgDivSmallInPlace(Q, BgA(B, 0)^);
    R := BgFromInt(T);
  End
  Else
  Begin
    M := BgN(A) - N;
    { normalisation : bit 14 du membre de tete du diviseur }
    S := 0;
    T := BgA(B, N - 1)^;
    While T < BG_B Div 2 Do
    Begin
      T := T Shl 1;
      Inc(S);
    End;
    V := BgNew(N);
    C := 0;
    For I := 0 To N - 1 Do
    Begin
      T := (BgA(B, I)^ Shl S) Or C;
      BgA(V, I)^ := T And BG_MASK;
      C := T Shr BG_BITS;
    End;
    U := BgNew(BgN(A) + 1);
    C := 0;
    For I := 0 To BgN(A) - 1 Do
    Begin
      T := (BgA(A, I)^ Shl S) Or C;
      BgA(U, I)^ := T And BG_MASK;
      C := T Shr BG_BITS;
    End;
    BgA(U, BgN(A))^ := C;
    Q := BgNew(M + 1);
    Vt := BgA(V, N - 1)^; Vt2 := BgA(V, N - 2)^;
    For J := M DownTo 0 Do
    Begin
      Num := BgA(U, J + N)^ * BG_B + BgA(U, J + N - 1)^;
      Qh := Num Div Vt; Rh := Num Mod Vt;
      While (Qh >= BG_B) Or (Qh * Vt2 > Rh * BG_B + BgA(U, J + N - 2)^) Do
      Begin
        Dec(Qh);
        Rh := Rh + Vt;
        If Rh >= BG_B Then Break;
      End;
      { U[j..j+n] -= Qh * V }
      Br := 0; C := 0;
      For I := 0 To N - 1 Do
      Begin
        P := Qh * BgA(V, I)^ + C;
        C := P Shr BG_BITS;
        T := BgA(U, I + J)^ - (P And BG_MASK) - Br;
        If T < 0 Then
        Begin
          T := T + BG_B; Br := 1;
        End
        Else Br := 0;
        BgA(U, I + J)^ := T;
      End;
      T := BgA(U, J + N)^ - C - Br;
      Neg := T < 0;
      If Neg Then T := T + BG_B;
      BgA(U, J + N)^ := T;
      If Neg Then
      Begin
        Dec(Qh);
        C := 0;
        For I := 0 To N - 1 Do
        Begin
          T := BgA(U, I + J)^ + BgA(V, I)^ + C;
          BgA(U, I + J)^ := T And BG_MASK;
          C := T Shr BG_BITS;
        End;
        BgA(U, J + N)^ := (BgA(U, J + N)^ + C) And BG_MASK;
      End;
      BgA(Q, J)^ := Qh;
    End;
    BgNorm(Q);
    { reste : U >> S }
    R := BgNew(N);
    For I := 0 To N - 1 Do
      BgA(R, I)^ := ((BgA(U, I)^ Shr S) Or (BgL(U, I + 1) Shl (BG_BITS - S))) And BG_MASK;
    BgNorm(R);
  End;
  If (BgNeg(A) <> BgNeg(B)) And (BgN(Q) > 0) Then PJxL(Q + 8)^ := 1 Else PJxL(Q + 8)^ := 0;
  If BgNeg(A) And (BgN(R) > 0) Then PJxL(R + 8)^ := 1 Else PJxL(R + 8)^ := 0;
End;

Function BgBitLen(P : LongInt) : LongInt;
Var T, B : LongInt;
Begin
  If BgN(P) = 0 Then
  Begin
    BgBitLen := 0;
    Exit;
  End;
  T := BgA(P, BgN(P) - 1)^; B := 0;
  While T <> 0 Do
  Begin
    T := T Shr 1;
    Inc(B);
  End;
  BgBitLen := (BgN(P) - 1) * BG_BITS + B;
End;

Function BgBit(P, I : LongInt) : LongInt;
Begin
  BgBit := (BgL(P, I Div BG_BITS) Shr (I Mod BG_BITS)) And 1;
End;

{ magnitude decalee a gauche de K bits }
Function BgShlMag(A, K : LongInt) : LongInt;
Var P, W, B, I, T, C : LongInt;
Begin
  BgShlMag := 0;
  W := K Div BG_BITS; B := K Mod BG_BITS;
  If BgTooBig(BgN(A) + W + 1) Then Exit;
  P := BgNew(BgN(A) + W + 1);
  C := 0;
  For I := 0 To BgN(A) - 1 Do
  Begin
    T := (BgA(A, I)^ Shl B) Or C;
    BgA(P, I + W)^ := T And BG_MASK;
    C := T Shr BG_BITS;
  End;
  BgA(P, BgN(A) + W)^ := C;
  PJxL(P + 8)^ := PJxL(A + 8)^;
  BgNorm(P);
  BgShlMag := P;
End;

{ magnitude decalee a droite de K bits (troncature), et indicateur de bits perdus }
Function BgShrMag(A, K : LongInt; Var Lost : Boolean) : LongInt;
Var P, W, B, I, N : LongInt;
Begin
  W := K Div BG_BITS; B := K Mod BG_BITS;
  Lost := False;
  For I := 0 To W - 1 Do
    If BgL(A, I) <> 0 Then Lost := True;
  If (B > 0) And ((BgL(A, W) And ((1 Shl B) - 1)) <> 0) Then Lost := True;
  N := BgN(A) - W;
  If N < 0 Then N := 0;
  P := BgNew(N);
  For I := 0 To N - 1 Do
    BgA(P, I)^ := ((BgL(A, I + W) Shr B) Or (BgL(A, I + W + 1) Shl (BG_BITS - B))) And BG_MASK;
  PJxL(P + 8)^ := PJxL(A + 8)^;
  BgNorm(P);
  BgShrMag := P;
End;

{ --- conversions --- }
Function JxBigToNum(P : LongInt) : Double;
Var Nb, I, Sh : LongInt; M, R : Double; G, St : Boolean;
Begin
  Nb := BgBitLen(P);
  If Nb <= 53 Then
  Begin
    M := 0;
    For I := BgN(P) - 1 DownTo 0 Do M := M * BG_B + BgA(P, I)^;
  End
  Else
  Begin
    { 53 bits de tete, garde et collant ; arrondi au pair }
    M := 0;
    For I := Nb - 1 DownTo Nb - 53 Do M := M * 2 + BgBit(P, I);
    G := BgBit(P, Nb - 54) = 1;
    St := False;
    For I := 0 To Nb - 55 Do
      If BgBit(P, I) = 1 Then
      Begin
        St := True;
        Break;
      End;
    If G And (St Or (M - JxFloor(M / 2) * 2 = 1)) Then M := M + 1;
    Sh := Nb - 53;
    R := 1;
    For I := 1 To Sh Do
    Begin
      R := R * 2;
      If R > 1.0E308 Then Break;
    End;
    M := M * R;
    If Sh > 1100 Then M := JxInf(False);
  End;
  If BgNeg(P) Then M := -M;
  JxBigToNum := M;
End;

Function JxStrRev(S : LongInt) : LongInt;
Var R, I, N : LongInt;
Begin
  N := JxSLen(S);
  R := JxStrNew(N);
  For I := 0 To N - 1 Do JxSSet(R, I, JxSCh(S, N - 1 - I));
  JxStrRev := R;
End;

Function JxBigToStr(P, Radix : LongInt) : LongInt;
Var W, Chunk, K, R, I, D, Nd : LongInt; Digits : String;
Begin
  If BgN(P) = 0 Then
  Begin
    JxBigToStr := JxStrP('0');
    Exit;
  End;
  Chunk := Radix; K := 1;
  While Chunk * Radix < BG_B Do
  Begin
    Chunk := Chunk * Radix;
    Inc(K);
  End;
  W := BgCopy(P, 0);
  PJxL(W + 8)^ := 0;
  LxBufReset;
  Digits := '0123456789abcdefghijklmnopqrstuvwxyz';
  Nd := 0;
  While BgN(W) > 0 Do
  Begin
    R := BgDivSmallInPlace(W, Chunk);
    For I := 1 To K Do
    Begin
      If (BgN(W) = 0) And (R = 0) Then Break;
      D := R Mod Radix; R := R Div Radix;
      LxBufAdd(Ord(Digits[D + 1]));
      Inc(Nd);
    End;
  End;
  If BgNeg(P) Then LxBufAdd(45);
  { inversion }
  JxBigToStr := JxStrRev(LxBufStr);
End;

{ StringToBigInt : False si la syntaxe est invalide }
Function JxStrToBig(S : LongInt; Var R : TJx) : Boolean;
Var A, B, Radix, C, D, P, I : LongInt; Neg : Boolean;
Begin
  JxStrToBig := False;
  A := 0; B := JxSLen(S);
  While (A < B) And JxIsWs(JxSCh(S, A)) Do Inc(A);
  While (B > A) And JxIsWs(JxSCh(S, B - 1)) Do Dec(B);
  Neg := False; Radix := 10;
  If A = B Then
  Begin
    JxBigV(R, BgNew(0));
    JxStrToBig := True;
    Exit;
  End;
  If (B - A > 2) And (JxSCh(S, A) = 48) And (JxSCh(S, A + 1) In [66, 98, 79, 111, 88, 120]) Then
  Begin
    C := JxSCh(S, A + 1);
    If (C = 66) Or (C = 98) Then Radix := 2
    Else If (C = 79) Or (C = 111) Then Radix := 8
    Else Radix := 16;
    A := A + 2;
  End
  Else If (JxSCh(S, A) = 43) Or (JxSCh(S, A) = 45) Then
  Begin
    Neg := JxSCh(S, A) = 45;
    Inc(A);
    If A = B Then Exit;
  End;
  If BgTooBig((B - A) Div 3 + 2) Then
  Begin
    JxExc := False;
    Exit;
  End;
  P := BgNew((B - A) Div 3 + 2);
  PJxL(P + 4)^ := 0;
  For I := A To B - 1 Do
  Begin
    C := JxSCh(S, I);
    If (C >= 48) And (C <= 57) Then D := C - 48
    Else If (C >= 97) And (C <= 122) Then D := C - 87
    Else If (C >= 65) And (C <= 90) Then D := C - 55
    Else Exit;
    If D >= Radix Then Exit;
    BgMulAddInPlace(P, Radix, D);
  End;
  BgNorm(P);
  If Neg And (BgN(P) > 0) Then PJxL(P + 8)^ := 1;
  JxBigV(R, P);
  JxStrToBig := True;
End;

{ comparaison BigInt / nombre fini : signe de B - D }
Function JxBigFromNumCmp(B : LongInt; D : Double) : LongInt;
Var F : Double; C : LongInt;
Begin
  F := JxFloor(D);
  C := JxBigCmp(B, BgFromDouble(F));
  If (C = 0) And (D <> F) Then C := -1;
  JxBigFromNumCmp := C;
End;

Function JxBigCmpNum(B : LongInt; D : Double) : LongInt;
Begin
  If Not JxIsFinite(D) Then
  Begin
    If D > 0 Then JxBigCmpNum := -1 Else JxBigCmpNum := 1;
    Exit;
  End;
  JxBigCmpNum := JxBigFromNumCmp(B, D);
End;

{ --- complement a deux pour les operations bit a bit --- }
{ X en N membres complement a deux (dans une nouvelle cellule non normalisee) }
Function BgTwos(X, N : LongInt) : LongInt;
Var P, I, C, T : LongInt;
Begin
  P := BgNew(N);
  For I := 0 To N - 1 Do BgA(P, I)^ := BgL(X, I);
  If BgNeg(X) Then
  Begin
    C := 1;
    For I := 0 To N - 1 Do
    Begin
      T := (BgA(P, I)^ Xor BG_MASK) + C;
      BgA(P, I)^ := T And BG_MASK;
      C := T Shr BG_BITS;
    End;
  End;
  BgTwos := P;
End;

{ complement a deux (N membres, bit 14 du dernier = signe) vers BigInt }
Procedure BgFromTwos(P : LongInt);
Var N, I, C, T : LongInt;
Begin
  N := BgN(P);
  If (N > 0) And ((BgA(P, N - 1)^ And (BG_B Div 2)) <> 0) Then
  Begin
    C := 1;
    For I := 0 To N - 1 Do
    Begin
      T := (BgA(P, I)^ Xor BG_MASK) + C;
      BgA(P, I)^ := T And BG_MASK;
      C := T Shr BG_BITS;
    End;
    PJxL(P + 8)^ := 1;
  End;
  BgNorm(P);
End;

Function BgBitOp(Op, A, B : LongInt) : LongInt;
Var N, I, X, Y, P : LongInt;
Begin
  N := BgN(A);
  If BgN(B) > N Then N := BgN(B);
  Inc(N);
  X := BgTwos(A, N); Y := BgTwos(B, N);
  P := BgNew(N);
  For I := 0 To N - 1 Do
    Case Op Of
      OP_BAND : BgA(P, I)^ := BgA(X, I)^ And BgA(Y, I)^;
      OP_BOR : BgA(P, I)^ := BgA(X, I)^ Or BgA(Y, I)^;
    Else
      BgA(P, I)^ := BgA(X, I)^ Xor BgA(Y, I)^;
    End;
  BgFromTwos(P);
  BgBitOp := P;
End;

{ x mod 2^Bits (non negatif) ; 0 si impossible (exception) }
Function BgModPow2(X : LongInt; Bits : Double) : LongInt;
Var N, I, P, Kb : LongInt;
Begin
  BgModPow2 := 0;
  If Bits = 0 Then
  Begin
    BgModPow2 := BgNew(0);
    Exit;
  End;
  If (Not BgNeg(X)) And (Bits >= BgBitLen(X)) Then
  Begin
    BgModPow2 := BgCopy(X, 0);
    Exit;
  End;
  If Bits > BG_MAXN * BG_BITS Then
  Begin
    JxThrowRange('Maximum BigInt size exceeded');
    Exit;
  End;
  Kb := Trunc(Bits);
  N := (Kb + BG_BITS - 1) Div BG_BITS;
  P := BgTwos(X, N + 1);
  PJxL(P + 4)^ := N;
  If Kb Mod BG_BITS <> 0 Then BgA(P, N - 1)^ := BgA(P, N - 1)^ And ((1 Shl (Kb Mod BG_BITS)) - 1);
  PJxL(P + 8)^ := 0;
  BgNorm(P);
  BgModPow2 := P;
End;

{ 2^K }
Function BgPow2(K : LongInt) : LongInt;
Var P : LongInt;
Begin
  P := BgNew(K Div BG_BITS + 1);
  BgA(P, K Div BG_BITS)^ := 1 Shl (K Mod BG_BITS);
  BgPow2 := P;
End;

Function BgShift(A : LongInt; K : Double; Left : Boolean) : LongInt;
Var P : LongInt; Lost : Boolean;
Begin
  BgShift := 0;
  If K < 0 Then
  Begin
    K := -K;
    Left := Not Left;
  End;
  If Left Then
  Begin
    If BgN(A) = 0 Then
    Begin
      BgShift := BgNew(0);
      Exit;
    End;
    If K > BG_MAXN * BG_BITS Then
    Begin
      JxThrowRange('Maximum BigInt size exceeded');
      Exit;
    End;
    BgShift := BgShlMag(A, Trunc(K));
  End
  Else
  Begin
    If K > BgBitLen(A) Then
    Begin
      If BgNeg(A) Then BgShift := BgFromInt(-1) Else BgShift := BgNew(0);
      Exit;
    End;
    P := BgShrMag(A, Trunc(K), Lost);
    { arrondi vers moins l'infini pour les negatifs }
    If BgNeg(A) And Lost Then P := BgAddS(P, BgFromInt(1), True);
    If BgNeg(A) And (BgN(P) = 0) Then P := BgFromInt(-1);
    BgShift := P;
  End;
End;

Function JxBigBinary(Op : LongInt; Var A, B, R : TJx) : Boolean;
Var X, Y, P, Q, Rm, E, I : LongInt; K : Double;
Begin
  JxBigBinary := False;
  X := A.P; Y := B.P;
  Case Op Of
    OP_ADD : P := BgAddS(X, Y, BgNeg(Y));
    OP_SUB : P := BgAddS(X, Y, Not BgNeg(Y) And (BgN(Y) > 0));
    OP_MUL : P := BgMul(X, Y);
    OP_DIV, OP_MOD :
      Begin
        If BgN(Y) = 0 Then
        Begin
          JxThrowRange('Division by zero');
          Exit;
        End;
        BgDivMod(X, Y, Q, Rm);
        If Op = OP_DIV Then P := Q Else P := Rm;
      End;
    OP_POW :
      Begin
        If BgNeg(Y) Then
        Begin
          JxThrowRange('Exponent must be non-negative');
          Exit;
        End;
        If BgN(Y) = 0 Then P := BgFromInt(1)
        Else If (BgN(X) = 0) Or ((BgN(X) = 1) And (BgA(X, 0)^ = 1)) Then
        Begin
          P := BgCopy(X, 0);
          If BgNeg(X) And (BgA(Y, 0)^ And 1 = 0) Then PJxL(P + 8)^ := 0;
        End
        Else
        Begin
          If (BgN(Y) > 2) Or (BgBitLen(X) * JxBigToNum(Y) > BG_MAXN * BG_BITS) Then
          Begin
            JxThrowRange('Maximum BigInt size exceeded');
            Exit;
          End;
          E := Trunc(JxBigToNum(Y));
          P := BgFromInt(1); Q := X;
          While E > 0 Do
          Begin
            If (E And 1) <> 0 Then P := BgMul(P, Q);
            If JxExc Then Exit;
            E := E Shr 1;
            If E > 0 Then Q := BgMul(Q, Q);
            If JxExc Then Exit;
          End;
        End;
      End;
    OP_SHL, OP_SAR :
      Begin
        K := JxBigToNum(Y);
        P := BgShift(X, K, Op = OP_SHL);
        If JxExc Then Exit;
      End;
    OP_SHR :
      Begin
        JxThrowType('BigInts have no unsigned right shift, use >> instead');
        Exit;
      End;
    OP_BAND, OP_BOR, OP_BXOR : P := BgBitOp(Op, X, Y);
  Else
    JxThrowType('Invalid BigInt operation');
    Exit;
  End;
  If JxExc Or (P = 0) Then Exit;
  JxBigV(R, P);
  JxBigBinary := True;
End;

Function JxBigUnary(Op : LongInt; Var A, R : TJx) : Boolean;
Var P : LongInt;
Begin
  JxBigUnary := False;
  Case Op Of
    OP_INC : P := BgAddS(A.P, BgFromInt(1), False);
    OP_DEC : P := BgAddS(A.P, BgFromInt(1), True);
    OP_NEG :
      Begin
        P := BgCopy(A.P, 0);
        If BgN(P) > 0 Then PJxL(P + 8)^ := 1 - PJxL(P + 8)^;
      End;
    OP_BNOT :
      Begin
        { ~x = -x - 1 }
        P := BgCopy(A.P, 0);
        If BgN(P) > 0 Then PJxL(P + 8)^ := 1 - PJxL(P + 8)^;
        P := BgAddS(P, BgFromInt(1), True);
      End;
  Else
    JxThrowType('Invalid BigInt operation');
    Exit;
  End;
  JxBigV(R, P);
  JxBigUnary := True;
End;

{ ToBigInt }
Function JxToBigInt(Var V : TJx; Var R : TJx) : Boolean;
Var P : TJx;
Begin
  JxToBigInt := False;
  If Not JxToPrim(V, 1, P) Then Exit;
  Case P.K Of
    JX_BIGINT : R := P;
    JX_BOOL : JxBigV(R, BgFromInt(Trunc(P.N)));
    JX_STR :
      If Not JxStrToBig(P.P, R) Then
      Begin
        JxThrowSyntax('Cannot convert ' + JxPStr(P.P) + ' to a BigInt');
        Exit;
      End;
    JX_UNDEF, JX_NULL :
      Begin
        JxThrowType('Cannot convert ' + JxPStr(JxTypeOfAtom(P)) + ' to a BigInt');
        Exit;
      End;
    JX_NUM :
      Begin
        JxThrowType('Cannot convert a Number to a BigInt');
        Exit;
      End;
  Else
    JxThrowType('Cannot convert a Symbol value to a BigInt');
    Exit;
  End;
  JxToBigInt := True;
End;

{ 64 bits (complement a deux) : Lo, Hi }
Procedure JxBigTo64(P : LongInt; Var Lo, Hi : LongInt);
Var M, I, B : LongInt;
Begin
  M := BgModPow2(P, 64);
  Lo := 0; Hi := 0;
  For I := 0 To 31 Do
    If BgBit(M, I) = 1 Then Lo := Lo Or (LongInt(1) Shl I);
  For I := 0 To 31 Do
    If BgBit(M, I + 32) = 1 Then Hi := Hi Or (LongInt(1) Shl I);
End;

Function JxBigFrom64(Lo, Hi : LongInt; Signed : Boolean) : LongInt;
Var P, I, Bt : LongInt; Neg : Boolean;
Begin
  Neg := Signed And (Hi < 0);
  P := BgNew(5);
  For I := 0 To 63 Do
  Begin
    If I < 32 Then Bt := (Lo Shr I) And 1 Else Bt := (Hi Shr (I - 32)) And 1;
    If Bt = 1 Then BgA(P, I Div BG_BITS)^ := BgA(P, I Div BG_BITS)^ Or (1 Shl (I Mod BG_BITS));
  End;
  BgNorm(P);
  If Neg Then P := BgAddS(P, BgPow2(64), True);
  JxBigFrom64 := P;
End;

{ --- objet BigInt --- }
Function JxThisBig(Var T : TJx; Var P : LongInt) : Boolean;
Begin
  JxThisBig := True;
  If T.K = JX_BIGINT Then P := T.P
  Else If (T.K = JX_OBJ) And (JxCls(T.P) = JC_BIGINTOBJ) Then P := JxSlot(T.P, 0)^.P
  Else
  Begin
    JxThrowType('BigInt.prototype method called on incompatible receiver');
    JxThisBig := False;
  End;
End;

Procedure NatBigIntCtor(Argc, Argv : LongInt; Var This_, R : TJx);
Var P : TJx;
Begin
  If JxNewTgt.K <> JX_UNDEF Then
  Begin
    JxThrowType('BigInt is not a constructor');
    Exit;
  End;
  If Not JxToPrim(JxArg(Argc, Argv, 0)^, 1, P) Then Exit;
  If P.K = JX_NUM Then
  Begin
    If Not JxIsFinite(P.N) Or (JxTrunc(P.N) <> P.N) Then
    Begin
      JxThrowRange('The number ' + JxPStr(JxNumToStr(P.N)) + ' cannot be converted to a BigInt because it is not an integer');
      Exit;
    End;
    JxBigV(R, BgFromDouble(P.N));
    Exit;
  End;
  JxToBigInt(P, R);
End;

Procedure NatBigToString(Argc, Argv : LongInt; Var This_, R : TJx);
Var P : LongInt; D : Double;
Begin
  If Not JxThisBig(This_, P) Then Exit;
  D := 10;
  If JxArg(Argc, Argv, 0)^.K <> JX_UNDEF Then
  Begin
    If Not JxToIntOrInf(JxArg(Argc, Argv, 0)^, D) Then Exit;
    If (D < 2) Or (D > 36) Then
    Begin
      JxThrowRange('toString() radix must be between 2 and 36');
      Exit;
    End;
  End;
  JxStrV(R, JxBigToStr(P, Trunc(D)));
End;

Procedure NatBigValueOf(Argc, Argv : LongInt; Var This_, R : TJx);
Var P : LongInt;
Begin
  If JxThisBig(This_, P) Then JxBigV(R, P);
End;

Procedure JxBigAsN(Argc, Argv : LongInt; Var R : TJx; Signed : Boolean);
Var Bits : Double; B : TJx; M, H : LongInt;
Begin
  If Not JxToIndex(JxArg(Argc, Argv, 0)^, Bits) Then Exit;
  If Not JxToBigInt(JxArg(Argc, Argv, 1)^, B) Then Exit;
  M := BgModPow2(B.P, Bits);
  If M = 0 Then Exit;
  If Signed And (Bits > 0) And (BgBitLen(M) >= Bits) Then
  Begin
    { m >= 2^(bits-1) : m - 2^bits }
    H := BgPow2(Trunc(Bits));
    M := BgAddS(M, H, True);
  End;
  JxBigV(R, M);
End;

Procedure NatBigAsIntN(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxBigAsN(Argc, Argv, R, True); End;
Procedure NatBigAsUintN(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxBigAsN(Argc, Argv, R, False); End;

Procedure JxInitBigInt;
Var P, F : LongInt;
Begin
  P := JxObjNew(JC_OBJECT, JxIntr[JI_OBJPROTO]);
  JxIntr[JI_BIGINTPROTO] := P;
  F := JxMakeCtor('BigInt', NatBigIntCtor, 1, P);
  JxIntr[JI_BIGINTCTOR] := F;
  JxDefGlobal('BigInt', F);
  JxDefMethod(F, 'asIntN', NatBigAsIntN, 2);
  JxDefMethod(F, 'asUintN', NatBigAsUintN, 2);
  JxDefMethod(P, 'toLocaleString', NatBigToString, 0);
  JxDefMethod(P, 'toString', NatBigToString, 0);
  JxDefMethod(P, 'valueOf', NatBigValueOf, 0);
  JxDefStr(P, JxWks[JW_TOSTRINGTAG], JxAtomP('BigInt'), JP_C);
End;
