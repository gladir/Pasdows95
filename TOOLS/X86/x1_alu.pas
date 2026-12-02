{ ==================================================================== }
{ Emulateur x86 - x1 : drapeaux (calcul differe) et operations          }
{ ==================================================================== }
{ Les drapeaux arithmetiques (CF PF AF ZF SF OF) ne sont calcules qu'a
  la demande : la derniere operation garde son genre (XLOp), ses
  operandes, son resultat et sa taille. XFlags rend EFLAGS complet. }

Const
  LZ_NONE = 0; LZ_ADD = 1; LZ_ADC = 2; LZ_SUB = 3; LZ_SBB = 4; LZ_LOG = 5;
  LZ_INC = 6; LZ_DEC = 7; LZ_SHL = 8; LZ_SHR = 9; LZ_SAR = 10;

Var
  XLOp, XLRes, XLDst, XLSrc, XLSz, XLCin : LongInt;

Procedure XParityInit;
Var K, B, N : LongInt;
Begin
  For K := 0 To 255 Do
  Begin
    N := 0;
    For B := 0 To 7 Do If (K Shr B) And 1 <> 0 Then Inc(N);
    If (N And 1) = 0 Then XParity[K] := FL_PF Else XParity[K] := 0;
  End;
End;

{ drapeaux arithmetiques de la derniere operation -> XFl }
Procedure XFlagsSync;
Var F, M, S, R, D, Sr : LongInt;
Begin
  If XLOp = LZ_NONE Then Exit;
  M := XMask(XLSz); S := XSign(XLSz);
  R := XLRes And M; D := XLDst And M; Sr := XLSrc And M;
  F := XParity[R And $FF];
  If R = 0 Then F := F Or FL_ZF;
  If (R And S) <> 0 Then F := F Or FL_SF;
  Case XLOp Of
    LZ_ADD, LZ_ADC :
      Begin
        If XULt(R, D) Or ((XLOp = LZ_ADC) And (XLCin <> 0) And (R = D)) Then F := F Or FL_CF;
        If ((D Xor R) And (Sr Xor R) And S) <> 0 Then F := F Or FL_OF;
        F := F Or ((D Xor Sr Xor R) And FL_AF);
      End;
    LZ_SUB, LZ_SBB :
      Begin
        If XULt(D, Sr) Or ((XLOp = LZ_SBB) And (XLCin <> 0) And (D = Sr)) Then F := F Or FL_CF;
        If ((D Xor Sr) And (D Xor R) And S) <> 0 Then F := F Or FL_OF;
        F := F Or ((D Xor Sr Xor R) And FL_AF);
      End;
    LZ_LOG : ;
    LZ_INC :
      Begin
        F := F Or XLCin;
        If R = S Then F := F Or FL_OF;
        F := F Or ((D Xor 1 Xor R) And FL_AF);
      End;
    LZ_DEC :
      Begin
        F := F Or XLCin;
        If R = S - 1 Then F := F Or FL_OF;
        F := F Or ((D Xor 1 Xor R) And FL_AF);
      End;
    LZ_SHL :
      Begin
        F := F Or XLCin;
        If (((R And S) <> 0) Xor (XLCin <> 0)) Then F := F Or FL_OF;
      End;
    LZ_SHR :
      Begin
        F := F Or XLCin;
        If (D And S) <> 0 Then F := F Or FL_OF;
      End;
    LZ_SAR : F := F Or XLCin;
  End;
  XFl := (XFl And Not FL_ARITH) Or F;
  XLOp := LZ_NONE;
End;

Function XFlags : LongInt;
Begin
  XFlagsSync;
  XFlags := XFl;
End;

Function XCF : LongInt;
Begin
  If XLOp <> LZ_NONE Then XFlagsSync;
  XCF := XFl And 1;
End;

{ condition cc (0 O, 1 NO, 2 B, 3 AE, 4 E, 5 NE, 6 BE, 7 A, 8 S, 9 NS,
  A P, B NP, C L, D GE, E LE, F G) }
Function XCond(C : LongInt) : Boolean;
Var F, M, R : LongInt; B : Boolean;
Begin
  { E / NE apres une operation : sans tout recalculer }
  If (XLOp <> LZ_NONE) And ((C = 4) Or (C = 5)) Then
  Begin
    M := XMask(XLSz);
    R := XLRes And M;
    If C = 4 Then XCond := R = 0 Else XCond := R <> 0;
    Exit;
  End;
  If (XLOp = LZ_SUB) And ((C = 2) Or (C = 3)) Then
  Begin
    M := XMask(XLSz);
    B := XULt(XLDst And M, XLSrc And M);
    If C = 2 Then XCond := B Else XCond := Not B;
    Exit;
  End;
  XFlagsSync;
  F := XFl;
  Case C Shr 1 Of
    0 : B := (F And FL_OF) <> 0;
    1 : B := (F And FL_CF) <> 0;
    2 : B := (F And FL_ZF) <> 0;
    3 : B := (F And (FL_CF Or FL_ZF)) <> 0;
    4 : B := (F And FL_SF) <> 0;
    5 : B := (F And FL_PF) <> 0;
    6 : B := ((F And FL_SF) <> 0) <> ((F And FL_OF) <> 0);
  Else
    B := ((F And FL_ZF) <> 0) Or (((F And FL_SF) <> 0) <> ((F And FL_OF) <> 0));
  End;
  If (C And 1) <> 0 Then B := Not B;
  XCond := B;
End;

{ operation du groupe 1 : 0 ADD, 1 OR, 2 ADC, 3 SBB, 4 AND, 5 SUB, 6 XOR,
  7 CMP ; rend le resultat (masque) }
Function XAlu(Op, D, S, Sz : LongInt) : LongInt;
Var R, C, M : LongInt;
Begin
  M := XMask(Sz);
  D := D And M; S := S And M;
  Case Op Of
    0 : Begin R := D + S; XLOp := LZ_ADD; End;
    1 : Begin R := D Or S; XLOp := LZ_LOG; End;
    2 : Begin C := XCF; R := D + S + C; XLOp := LZ_ADC; XLCin := C; End;
    3 : Begin C := XCF; R := D - S - C; XLOp := LZ_SBB; XLCin := C; End;
    4 : Begin R := D And S; XLOp := LZ_LOG; End;
    6 : Begin R := D Xor S; XLOp := LZ_LOG; End;
  Else
    Begin R := D - S; XLOp := LZ_SUB; End;
  End;
  R := R And M;
  XLRes := R; XLDst := D; XLSrc := S; XLSz := Sz;
  XAlu := R;
End;

Function XInc(D, Sz : LongInt) : LongInt;
Var C : LongInt;
Begin
  C := XCF;
  D := D And XMask(Sz);
  XLDst := D; XLSrc := 1; XLRes := (D + 1) And XMask(Sz); XLSz := Sz; XLCin := C; XLOp := LZ_INC;
  XInc := XLRes;
End;

Function XDec(D, Sz : LongInt) : LongInt;
Var C : LongInt;
Begin
  C := XCF;
  D := D And XMask(Sz);
  XLDst := D; XLSrc := 1; XLRes := (D - 1) And XMask(Sz); XLSz := Sz; XLCin := C; XLOp := LZ_DEC;
  XDec := XLRes;
End;

Function XNeg(D, Sz : LongInt) : LongInt;
Begin
  XNeg := XAlu(5, 0, D, Sz);
End;

{ drapeaux d'un resultat logique (TEST, etc.) }
Procedure XLogic(R, Sz : LongInt);
Begin
  XLRes := R And XMask(Sz); XLDst := 0; XLSrc := 0; XLSz := Sz; XLOp := LZ_LOG;
End;

{ fixe CF et OF (et garde les autres drapeaux) }
Procedure XSetCO(Cf, Of_ : Boolean);
Begin
  XFlagsSync;
  XFl := XFl And Not (FL_CF Or FL_OF);
  If Cf Then XFl := XFl Or FL_CF;
  If Of_ Then XFl := XFl Or FL_OF;
End;

{ groupe 2 : 0 ROL, 1 ROR, 2 RCL, 3 RCR, 4 SHL, 5 SHR, 6 SAL, 7 SAR }
Function XShift(Op, D, Cnt, Sz : LongInt) : LongInt;
Var M, S, Bits, R, C, K, Of_ : LongInt;
Begin
  M := XMask(Sz); S := XSign(Sz); Bits := Sz * 8;
  D := D And M;
  Cnt := Cnt And $1F;
  If Cnt = 0 Then
  Begin
    XShift := D;
    Exit;
  End;
  R := D;
  Case Op Of
    0 : Begin
          K := Cnt Mod Bits;
          If K <> 0 Then R := ((D Shl K) Or (D Shr (Bits - K))) And M;
          If Sz < 4 Then R := ((D Shl K) Or (D Shr (Bits - K))) And M;
          C := R And 1;
          XSetCO(C <> 0, (((R And S) <> 0) Xor (C <> 0)));
        End;
    1 : Begin
          K := Cnt Mod Bits;
          If K <> 0 Then R := ((D Shr K) Or (D Shl (Bits - K))) And M;
          C := Ord((R And S) <> 0);
          XSetCO(C <> 0, ((R And S) <> 0) Xor ((R And (S Shr 1)) <> 0));
        End;
    2 : Begin
          C := XCF;
          If Sz = 1 Then Cnt := Cnt Mod 9 Else If Sz = 2 Then Cnt := Cnt Mod 17;
          For K := 1 To Cnt Do
          Begin
            Of_ := Ord((R And S) <> 0);
            R := ((R Shl 1) Or C) And M;
            C := Of_;
          End;
          XSetCO(C <> 0, ((R And S) <> 0) Xor (C <> 0));
        End;
    3 : Begin
          C := XCF;
          If Sz = 1 Then Cnt := Cnt Mod 9 Else If Sz = 2 Then Cnt := Cnt Mod 17;
          Of_ := Ord(((R And S) <> 0) Xor (C <> 0));
          For K := 1 To Cnt Do
          Begin
            Of_ := R And 1;
            R := ((R Shr 1) And (M Shr 1));
            If C <> 0 Then R := R Or S;
            C := Of_;
          End;
          XSetCO(C <> 0, ((R And S) <> 0) Xor ((R And (S Shr 1)) <> 0));
        End;
    4, 6 :
        Begin
          If Cnt <= Bits Then C := Ord((D Shl (Cnt - 1)) And S <> 0) Else C := 0;
          If Cnt >= 32 Then R := 0 Else R := (D Shl Cnt) And M;
          XLRes := R; XLDst := D; XLSrc := Cnt; XLSz := Sz; XLCin := C; XLOp := LZ_SHL;
        End;
    5 : Begin
          If Cnt <= Bits Then C := (D Shr (Cnt - 1)) And 1 Else C := 0;
          If Cnt >= 32 Then R := 0 Else R := (D Shr Cnt) And M;
          XLRes := R; XLDst := D; XLSrc := Cnt; XLSz := Sz; XLCin := C; XLOp := LZ_SHR;
        End;
  Else
    Begin
      R := XSx(D, Sz);
      If Cnt >= Bits Then
      Begin
        If R < 0 Then Begin R := -1; C := 1; End Else Begin R := 0; C := 0; End;
      End
      Else
      Begin
        C := (R Shr (Cnt - 1)) And 1;
        If Cnt - 1 >= 31 Then C := Ord(R < 0);
        For K := 1 To Cnt Do
          If R < 0 Then R := (R Shr 1) Or LongInt($80000000) Else R := R Shr 1;
      End;
      R := R And M;
      XLRes := R; XLDst := D; XLSrc := Cnt; XLSz := Sz; XLCin := C; XLOp := LZ_SAR;
    End;
  End;
  XShift := R;
End;

{ decalages doubles SHLD / SHRD (16 bits : rotation de la paire de 32
  bits, comme le processeur quand le compte depasse 16) }
Function XShd(Left : Boolean; D, S, Cnt, Sz : LongInt) : LongInt;
Var R, C, K, M, Sg, T : LongInt;
Begin
  Cnt := Cnt And $1F;
  M := XMask(Sz); Sg := XSign(Sz);
  D := D And M; S := S And M;
  If Cnt = 0 Then Begin XShd := D; Exit; End;
  If Sz = 2 Then
  Begin
    If Left Then
    Begin
      T := (D Shl 16) Or S;
      C := (T Shr (32 - Cnt)) And 1;
      R := (T Shl Cnt) Or ((T Shr (32 - Cnt)) And ((1 Shl Cnt) - 1));
      R := (R Shr 16) And $FFFF;
    End
    Else
    Begin
      T := (S Shl 16) Or D;
      C := (T Shr (Cnt - 1)) And 1;
      R := ((T Shr Cnt) And ($7FFFFFFF Shr (Cnt - 1))) Or (T Shl (32 - Cnt));
      R := R And $FFFF;
    End;
  End
  Else
  Begin
    R := D; C := 0;
    For K := 1 To Cnt Do
    Begin
      If Left Then
      Begin
        C := Ord((R And Sg) <> 0);
        R := (R Shl 1) Or Ord((S And Sg) <> 0);
        S := S Shl 1;
      End
      Else
      Begin
        C := R And 1;
        R := (R Shr 1) And $7FFFFFFF;
        If (S And 1) <> 0 Then R := R Or Sg;
        S := (S Shr 1) And $7FFFFFFF;
      End;
    End;
  End;
  XLogic(R, Sz);
  XFlagsSync;
  XFl := XFl And Not (FL_CF Or FL_OF);
  If C <> 0 Then XFl := XFl Or FL_CF;
  If ((R Xor D) And Sg) <> 0 Then XFl := XFl Or FL_OF;
  XShd := R;
End;

{ --- multiplication et division de 64 bits sans entier de 64 bits --- }
Var
  XHi, XLo : LongInt;

{ XHi:XLo := A * B (non signes) }
Procedure XUMul(A, B : LongInt);
Var A0, A1, B0, B1, P00, P01, P10, P11, T : LongInt;
Begin
  A0 := A And $FFFF; A1 := (A Shr 16) And $FFFF;
  B0 := B And $FFFF; B1 := (B Shr 16) And $FFFF;
  P00 := A0 * B0; P01 := A0 * B1; P10 := A1 * B0; P11 := A1 * B1;
  T := ((P00 Shr 16) And $FFFF) + (P01 And $FFFF) + (P10 And $FFFF);
  XLo := (P00 And $FFFF) Or (T Shl 16);
  T := ((T Shr 16) And $FFFF) + ((P01 Shr 16) And $FFFF) + ((P10 Shr 16) And $FFFF) + (P11 And $FFFF);
  XHi := (T And $FFFF) Or ((((T Shr 16) And $FFFF) + ((P11 Shr 16) And $FFFF)) Shl 16);
End;

{ XHi:XLo := A * B (signes) }
Procedure XSMul(A, B : LongInt);
Var Neg : Boolean;
Begin
  Neg := (A < 0) <> (B < 0);
  If A < 0 Then A := -A;
  If B < 0 Then B := -B;
  XUMul(A, B);
  If Neg Then
  Begin
    XLo := Not XLo; XHi := Not XHi;
    XLo := XLo + 1;
    If XLo = 0 Then XHi := XHi + 1;
  End;
End;

{ XLo := quotient, XHi := reste de (Hi:Lo) / D non signes ; faux si
  division par zero ou quotient de plus de 32 bits }
Function XUDiv(Hi, Lo, D : LongInt) : Boolean;
Var Q, R, K, Cy : LongInt;
Begin
  XUDiv := False;
  If D = 0 Then Exit;
  If Not XULt(Hi, D) Then Exit;
  If (Hi = 0) And (Lo >= 0) And (D > 0) Then
  Begin
    XLo := Lo Div D; XHi := Lo Mod D;
    XUDiv := True;
    Exit;
  End;
  R := Hi; Q := 0;
  For K := 31 DownTo 0 Do
  Begin
    Cy := R And LongInt($80000000);
    R := (R Shl 1) Or ((Lo Shr K) And 1);
    Q := Q Shl 1;
    If (Cy <> 0) Or Not XULt(R, D) Then
    Begin
      R := R - D;
      Q := Q Or 1;
    End;
  End;
  XLo := Q; XHi := R;
  XUDiv := True;
End;

{ division signee de (Hi:Lo) par D }
Function XSDiv(Hi, Lo, D : LongInt) : Boolean;
Var NegN, NegD : Boolean;
Begin
  XSDiv := False;
  If D = 0 Then Exit;
  NegN := Hi < 0; NegD := D < 0;
  If NegN Then
  Begin
    Lo := Not Lo; Hi := Not Hi; Lo := Lo + 1;
    If Lo = 0 Then Hi := Hi + 1;
  End;
  If NegD Then D := -D;
  If Not XUDiv(Hi, Lo, D) Then Exit;
  { quotient dans les bornes signees }
  If NegN <> NegD Then
  Begin
    If XULt(LongInt($80000000), XLo) Then Exit;
    XLo := -XLo;
  End
  Else If XLo < 0 Then Exit;
  If NegN Then XHi := -XHi;
  XSDiv := True;
End;
