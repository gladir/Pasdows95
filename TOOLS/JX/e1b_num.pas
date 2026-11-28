{ --- nombre -> chaine : chiffres les plus courts qui redonnent le meme
  double (Burger et Dybvig, sans approximation) --- }
Var
  JxDig : Array[0..40] Of Byte;
  JxDigN, JxDigK : LongInt;        { chiffres, exposant (valeur = 0.d1d2... * 10^K) }

Procedure JxShortest(D : Double);
Var R, S, Mp, Mm, T : TJxBig; Mh, Ml, E, K, Dg, Bits, X : LongInt; Even, Tc1, Tc2, Pow2 : Boolean;
Begin
  JxDecomp(D, Mh, Ml, E);
  Even := (Ml And 1) = 0;
  Pow2 := (Mh = $100000) And (Ml = 0) And (E > -1074);
  BigSetM(R, Mh, Ml);
  If E >= 0 Then
  Begin
    BigSet(Mp, 1); BigMul2k(Mp, E);
    Mm := Mp;
    If Pow2 Then
    Begin
      BigMul2k(R, E + 2); BigSet(S, 4); BigMul2k(Mp, 1);
    End
    Else
    Begin
      BigMul2k(R, E + 1); BigSet(S, 2);
    End;
  End
  Else
  Begin
    If Pow2 Then
    Begin
      BigMul2k(R, 2); BigSet(S, 1); BigMul2k(S, 2 - E); BigSet(Mp, 2); BigSet(Mm, 1);
    End
    Else
    Begin
      BigMul2k(R, 1); BigSet(S, 1); BigMul2k(S, 1 - E); BigSet(Mp, 1); BigSet(Mm, 1);
    End;
  End;
  { estimation de K = plafond(log10(D)) }
  X := Mh; Bits := 32;
  While X > 0 Do
  Begin
    Inc(Bits); X := X Shr 1;
  End;
  K := Trunc((E + Bits - 1) * 0.30102999566398114 + 0.99999);
  If K >= 0 Then BigMul10k(S, K)
  Else
  Begin
    BigMul10k(R, -K); BigMul10k(Mp, -K); BigMul10k(Mm, -K);
  End;
  { corrections de K }
  Repeat
    T := R; BigAdd(T, Mp);
    X := BigCmp(T, S);
    If (X > 0) Or (Even And (X = 0)) Then
    Begin
      BigMulS(S, 10); Inc(K);
    End
    Else Break;
  Until False;
  Repeat
    T := R; BigAdd(T, Mp); BigMulS(T, 10);
    X := BigCmp(T, S);
    If (X < 0) Or ((Not Even) And (X = 0)) Then
    Begin
      BigMulS(R, 10); BigMulS(Mp, 10); BigMulS(Mm, 10); Dec(K);
    End
    Else Break;
  Until False;
  JxDigK := K; JxDigN := 0;
  Repeat
    BigMulS(R, 10); BigMulS(Mp, 10); BigMulS(Mm, 10);
    Dg := BigDivSmall(R, S);
    X := BigCmp(R, Mm);
    Tc1 := (X < 0) Or (Even And (X = 0));
    T := R; BigAdd(T, Mp);
    X := BigCmp(T, S);
    Tc2 := (X > 0) Or (Even And (X = 0));
    If Not Tc1 And Not Tc2 Then
    Begin
      JxDig[JxDigN] := Dg; Inc(JxDigN);
      If JxDigN >= 40 Then Break;
      Continue;
    End;
    If Tc1 And Not Tc2 Then JxDig[JxDigN] := Dg
    Else If Tc2 And Not Tc1 Then JxDig[JxDigN] := Dg + 1
    Else
    Begin
      T := R; BigMulS(T, 2);
      X := BigCmp(T, S);
      { egalite : le chiffre pair }
      If (X < 0) Or ((X = 0) And Not Odd(Dg)) Then JxDig[JxDigN] := Dg Else JxDig[JxDigN] := Dg + 1;
    End;
    Inc(JxDigN);
    Break;
  Until False;
End;

{ Number::toString (base 10) }
Function JxNumToPStr(D : Double) : String;
Var S : String; K, N, I : LongInt; Neg : Boolean;
Begin
  If JxIsNaN(D) Then
  Begin
    JxNumToPStr := 'NaN';
    Exit;
  End;
  If D = 0 Then
  Begin
    JxNumToPStr := '0';
    Exit;
  End;
  If JxIsInf(D) Then
  Begin
    If D < 0 Then JxNumToPStr := '-Infinity' Else JxNumToPStr := 'Infinity';
    Exit;
  End;
  Neg := D < 0;
  If Neg Then D := -D;
  { entiers exacts : rapide }
  If (D < 1e15) And (JxTrunc(D) = D) Then
  Begin
    S := '';
    While D >= 1 Do
    Begin
      I := Trunc(D - JxFloor(D / 10) * 10 + 0.5);
      S := Chr(48 + I) + S;
      D := JxFloor(D / 10);
    End;
    If Neg Then S := '-' + S;
    JxNumToPStr := S;
    Exit;
  End;
  JxShortest(D);
  K := JxDigK; N := JxDigN;
  S := '';
  If (N <= K) And (K <= 21) Then
  Begin
    For I := 0 To N - 1 Do S := S + Chr(48 + JxDig[I]);
    For I := 1 To K - N Do S := S + '0';
  End
  Else If (0 < K) And (K <= 21) Then
  Begin
    For I := 0 To N - 1 Do
    Begin
      If I = K Then S := S + '.';
      S := S + Chr(48 + JxDig[I]);
    End;
  End
  Else If (-6 < K) And (K <= 0) Then
  Begin
    S := '0.';
    For I := 1 To -K Do S := S + '0';
    For I := 0 To N - 1 Do S := S + Chr(48 + JxDig[I]);
  End
  Else
  Begin
    S := Chr(48 + JxDig[0]);
    If N > 1 Then
    Begin
      S := S + '.';
      For I := 1 To N - 1 Do S := S + Chr(48 + JxDig[I]);
    End;
    S := S + 'e';
    If K - 1 >= 0 Then S := S + '+';
    S := S + IStr(K - 1);
  End;
  If Neg Then S := '-' + S;
  JxNumToPStr := S;
End;

{ --- chaine decimale -> double correctement arrondi : estimation, puis
  comparaisons exactes avec les milieux des doubles voisins --- }
Var
  JxDecD : Array[0..799] Of Byte;  { chiffres significatifs }
  JxDecN : LongInt;                { nombre de chiffres }
  JxDecE : LongInt;                { valeur = chiffres * 10^JxDecE }

{ double suivant / precedent (positifs) }
Function JxNextUp(D : Double) : Double;
Var Hi, Lo : LongInt;
Begin
  Hi := JxHi(D); Lo := JxLo(D);
  Lo := Lo + 1;
  If Lo = 0 Then Hi := Hi + 1;
  JxNextUp := JxMkD(Hi, Lo);
End;

Function JxNextDown(D : Double) : Double;
Var Hi, Lo : LongInt;
Begin
  Hi := JxHi(D); Lo := JxLo(D);
  If Lo = 0 Then Hi := Hi - 1;
  Lo := Lo - 1;
  JxNextDown := JxMkD(Hi, Lo);
End;

{ compare la valeur decimale exacte a A * 2^B (A grand entier) }
Function JxDecCmp(Var A : TJxBig; B : LongInt) : LongInt;
Var X, Y : TJxBig; K : LongInt;
Begin
  { X := chiffres }
  X.N := 0;
  For K := 0 To JxDecN - 1 Do
  Begin
    BigMulS(X, 10); BigAddS(X, JxDecD[K]);
  End;
  Y := A;
  If JxDecE >= 0 Then BigMul10k(X, JxDecE) Else BigMul10k(Y, -JxDecE);
  If B >= 0 Then BigMul2k(Y, B) Else BigMul2k(X, -B);
  JxDecCmp := BigCmp(X, Y);
End;

Function JxDecToDouble : Double;
Var Z, Up, Dn : Double; K, Mh, Ml, E, C, Iter : LongInt; A : TJxBig; P10 : Double;
Begin
  JxDecToDouble := 0;
  If JxDecN = 0 Then Exit;
  If JxDecN + JxDecE > 310 Then
  Begin
    JxDecToDouble := JxInf(False);
    Exit;
  End;
  If JxDecN + JxDecE < -326 Then Exit;
  { estimation (17 premiers chiffres) }
  Z := 0;
  For K := 0 To JxDecN - 1 Do
    If K < 17 Then Z := Z * 10 + JxDecD[K];
  E := JxDecE;
  If JxDecN > 17 Then E := E + JxDecN - 17;
  { chemin exact : <= 15 chiffres, puissance de dix exacte }
  If (JxDecN <= 15) And (E >= -22) And (E <= 22) Then
  Begin
    P10 := 1;
    For K := 1 To Abs(E) Do P10 := P10 * 10;
    If E >= 0 Then JxDecToDouble := Z * P10 Else JxDecToDouble := Z / P10;
    Exit;
  End;
  While E > 0 Do
  Begin
    If E >= 22 Then
    Begin
      Z := Z * 1e22; E := E - 22;
    End
    Else
    Begin
      Z := Z * 10; Dec(E);
    End;
  End;
  While E < 0 Do
  Begin
    If E <= -22 Then
    Begin
      Z := Z / 1e22; E := E + 22;
    End
    Else
    Begin
      Z := Z / 10; Inc(E);
    End;
  End;
  If JxIsInf(Z) Then Z := JxMkD($7FEFFFFF, LongInt($FFFFFFFF));
  If Z = 0 Then Z := JxMkD(0, 1);
  { corrections exactes }
  Iter := 0;
  Repeat
    Inc(Iter);
    JxDecomp(Z, Mh, Ml, E);
    { milieu superieur : (2M + 1) * 2^(E - 1) }
    BigSetM(A, Mh, Ml); BigMulS(A, 2); BigAddS(A, 1);
    C := JxDecCmp(A, E - 1);
    If (C > 0) Or ((C = 0) And ((Ml And 1) = 1)) Then
    Begin
      Up := JxNextUp(Z);
      If JxIsInf(Up) Then
      Begin
        JxDecToDouble := Up;
        Exit;
      End;
      Z := Up;
      Continue;
    End;
    { milieu inferieur }
    If (Mh = $100000) And (Ml = 0) And (E > -1074) Then
    Begin
      BigSetM(A, Mh, Ml); BigMulS(A, 4);
      { 4M - 1 }
      A.D[0] := A.D[0] - 1;
      K := 0;
      While A.D[K] < 0 Do
      Begin
        A.D[K] := A.D[K] + 10000; Inc(K); A.D[K] := A.D[K] - 1;
      End;
      C := JxDecCmp(A, E - 2);
    End
    Else
    Begin
      BigSetM(A, Mh, Ml); BigMulS(A, 2);
      A.D[0] := A.D[0] - 1;
      K := 0;
      While A.D[K] < 0 Do
      Begin
        A.D[K] := A.D[K] + 10000; Inc(K); A.D[K] := A.D[K] - 1;
      End;
      While (A.N > 0) And (A.D[A.N - 1] = 0) Do Dec(A.N);
      C := JxDecCmp(A, E - 1);
    End;
    If (C < 0) Or ((C = 0) And ((Ml And 1) = 1)) Then
    Begin
      If (Mh = 0) And (Ml = 1) And (E = -1074) Then
      Begin
        { sous le plus petit denormal / 2 : zero }
        JxDecToDouble := 0;
        Exit;
      End;
      Dn := JxNextDown(Z);
      Z := Dn;
      Continue;
    End;
    Break;
  Until Iter > 4000;
  JxDecToDouble := Z;
End;

