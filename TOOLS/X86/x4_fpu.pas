{ ==================================================================== }
{ Emulateur x86 - x4 : coprocesseur x87                                 }
{ ==================================================================== }
{ Les huit registres sont des Double (53 bits de mantisse au lieu de
  64) ; les formats de la memoire (reels de 32, 64 et 80 bits, entiers
  de 16, 32 et 64 bits, DCB) sont convertis exactement quand c'est
  possible. Les exceptions du x87 sont masquees (resultats NaN, infinis),
  comme le fait la configuration par defaut (mot de controle 037Fh). }

Var
  XFpR : Array[0..7] Of Double;     { registres physiques }
  XFpE : Array[0..7] Of Boolean;    { vide }
  XFpTop, XFpCw, XFpSw : LongInt;
  XFpTmp : Double;
  XFpLo, XFpHi : LongInt;           { echange 64 bits }

Function XDBits(Lo, Hi : LongInt) : Double;
Var D : Double;
Begin
  PXL(LongInt(@D))^ := Lo;
  PXL(LongInt(@D) + 4)^ := Hi;
  XDBits := D;
End;

Procedure XDSplit(D : Double);
Begin
  XFpTmp := D;
  XFpLo := PXL(LongInt(@XFpTmp))^;
  XFpHi := PXL(LongInt(@XFpTmp) + 4)^;
End;

Function XNan : Double;
Begin
  XNan := XDBits(0, LongInt($FFF80000));
End;

Function XIsNan(D : Double) : Boolean;
Begin
  XDSplit(D);
  XIsNan := ((XFpHi And $7FF00000) = $7FF00000) And (((XFpHi And $FFFFF) <> 0) Or (XFpLo <> 0));
End;

Procedure XFpInit;
Var K : LongInt;
Begin
  XFpCw := $37F; XFpSw := 0; XFpTop := 0;
  For K := 0 To 7 Do Begin XFpE[K] := True; XFpR[K] := 0; End;
End;

Function XSt(I : LongInt) : Double;
Begin
  XSt := XFpR[(XFpTop + I) And 7];
End;

Procedure XStSet(I : LongInt; D : Double);
Begin
  XFpR[(XFpTop + I) And 7] := D;
  XFpE[(XFpTop + I) And 7] := False;
End;

Procedure XFpPush(D : Double);
Begin
  XFpTop := (XFpTop - 1) And 7;
  If Not XFpE[XFpTop] Then
  Begin
    XFpSw := XFpSw Or $241;          { debordement de pile : IE, SF, C1 }
    D := XNan;
  End;
  XFpR[XFpTop] := D;
  XFpE[XFpTop] := False;
End;

Procedure XFpPop;
Begin
  XFpE[XFpTop] := True;
  XFpTop := (XFpTop + 1) And 7;
End;

{ --- conversions de la memoire --- }
Function XF32(V : LongInt) : Double;
Var Ex, Fr, Hi, Lo : LongInt;
Begin
  Ex := (V Shr 23) And $FF; Fr := V And $7FFFFF;
  If Ex = 0 Then
  Begin
    { zero ou denormal : valeur exacte par calcul }
    If Fr = 0 Then Hi := 0 Else
    Begin
      XFpTmp := Fr * 1.4012984643248170709E-45;
      If V < 0 Then XFpTmp := -XFpTmp;
      XF32 := XFpTmp;
      Exit;
    End;
    Lo := 0;
  End
  Else If Ex = $FF Then
  Begin
    Hi := $7FF00000 Or (Fr Shr 3); Lo := Fr Shl 29;
  End
  Else
  Begin
    Hi := ((Ex - 127 + 1023) Shl 20) Or (Fr Shr 3); Lo := Fr Shl 29;
  End;
  If V < 0 Then Hi := Hi Or LongInt($80000000);
  XF32 := XDBits(Lo, Hi);
End;

Function XToF32(D : Double) : LongInt;
Var S : Single;
Begin
  S := D;
  XToF32 := PXL(LongInt(@S))^;
End;

{ reel de 80 bits a l'adresse lineaire A }
Function XF80(A : LongInt) : Double;
Var MLo, MHi, Ex, Sg, E, Hi, Lo : LongInt;
Begin
  MLo := XLRdL(A); MHi := XLRdL(A + 4); Ex := XLRdW(A + 8);
  Sg := Ex And $8000; Ex := Ex And $7FFF;
  If (Ex = 0) And (MLo = 0) And (MHi = 0) Then
  Begin
    If Sg <> 0 Then XF80 := XDBits(0, LongInt($80000000)) Else XF80 := 0;
    Exit;
  End;
  If Ex = $7FFF Then
  Begin
    If ((MHi And $7FFFFFFF) = 0) And (MLo = 0) Then Hi := $7FF00000 Else Hi := $7FF80000;
    If Sg <> 0 Then Hi := Hi Or LongInt($80000000);
    XF80 := XDBits(0, Hi);
    Exit;
  End;
  { normalisation (bit entier explicite) }
  While (MHi >= 0) And ((MHi <> 0) Or (MLo <> 0)) Do
  Begin
    MHi := (MHi Shl 1) Or ((MLo Shr 31) And 1);
    MLo := MLo Shl 1;
    Dec(Ex);
  End;
  E := Ex - 16383 + 1023;
  If E >= $7FF Then
  Begin
    Hi := $7FF00000;
    If Sg <> 0 Then Hi := Hi Or LongInt($80000000);
    XF80 := XDBits(0, Hi);
    Exit;
  End;
  If E <= 0 Then
  Begin
    XF80 := 0;
    Exit;
  End;
  { 52 bits de fraction : MHi bits 30..0 et MLo bits 31..11 }
  Hi := (E Shl 20) Or ((MHi Shr 11) And $FFFFF);
  Lo := (MHi Shl 21) Or ((MLo Shr 11) And $1FFFFF);
  If Sg <> 0 Then Hi := Hi Or LongInt($80000000);
  XF80 := XDBits(Lo, Hi);
End;

Procedure XToF80(A : LongInt; D : Double);
Var Hi, Lo, Ex, Sg, MHi, MLo : LongInt;
Begin
  XDSplit(D);
  Hi := XFpHi; Lo := XFpLo;
  Sg := 0;
  If Hi < 0 Then Sg := $8000;
  Ex := (Hi Shr 20) And $7FF;
  If (Ex = 0) And ((Hi And $FFFFF) = 0) And (Lo = 0) Then
  Begin
    MHi := 0; MLo := 0; Ex := 0;
  End
  Else If Ex = $7FF Then
  Begin
    MHi := LongInt($80000000) Or ((Hi And $FFFFF) Shl 11) Or ((Lo Shr 21) And $7FF);
    MLo := Lo Shl 11;
    Ex := $7FFF;
  End
  Else If Ex = 0 Then
  Begin
    { denormal du Double : normalise }
    MHi := ((Hi And $FFFFF) Shl 11) Or ((Lo Shr 21) And $7FF);
    MLo := Lo Shl 11;
    Ex := 1 - 1023 + 16383;
    While MHi >= 0 Do
    Begin
      MHi := (MHi Shl 1) Or ((MLo Shr 31) And 1);
      MLo := MLo Shl 1;
      Dec(Ex);
    End;
  End
  Else
  Begin
    MHi := LongInt($80000000) Or ((Hi And $FFFFF) Shl 11) Or ((Lo Shr 21) And $7FF);
    MLo := Lo Shl 11;
    Ex := Ex - 1023 + 16383;
  End;
  XLWrL(A, MLo); XLWrL(A + 4, MHi); XLWrW(A + 8, Ex Or Sg);
End;

{ partie entiere vers moins l'infini }
Function XFloor(D : Double) : Double;
Var T : Double;
Begin
  T := Int(D);
  If T > D Then T := T - 1;
  XFloor := T;
End;

{ arrondi selon le mot de controle (RC) }
Function XRound(D : Double) : Double;
Var F, R : Double;
Begin
  If XIsNan(D) Then Begin XRound := D; Exit; End;
  If (D > 4.5E15) Or (D < -4.5E15) Then Begin XRound := D; Exit; End;
  Case (XFpCw Shr 10) And 3 Of
    0 : Begin
          F := XFloor(D);
          R := D - F;
          If (R > 0.5) Or ((R = 0.5) And (Frac(F / 2) <> 0)) Then F := F + 1;
          XRound := F;
        End;
    1 : XRound := XFloor(D);
    2 : XRound := -XFloor(-D);
  Else
    XRound := Int(D);
  End;
End;

{ entier signe de 32 bits (indefini 80000000h hors bornes) }
Function XToI32(D : Double) : LongInt;
Begin
  D := XRound(D);
  If XIsNan(D) Or (D > 2147483647.0) Or (D < -2147483648.0) Then XToI32 := LongInt($80000000)
  Else XToI32 := Trunc(D);
End;

{ entier de 64 bits -> XFpLo, XFpHi }
Procedure XToI64(D : Double);
Var H, L : Double;
Begin
  D := XRound(D);
  If XIsNan(D) Or (D >= 9.2233720368547758E18) Or (D < -9.2233720368547758E18) Then
  Begin
    XFpLo := 0; XFpHi := LongInt($80000000);
    Exit;
  End;
  H := XFloor(D / 4294967296.0);
  L := D - H * 4294967296.0;
  If L >= 2147483648.0 Then L := L - 4294967296.0;
  XFpHi := Trunc(H);
  XFpLo := Trunc(L);
End;

Function XFromI64(Lo, Hi : LongInt) : Double;
Var L : Double;
Begin
  L := Lo;
  If Lo < 0 Then L := L + 4294967296.0;
  XFromI64 := Hi * 4294967296.0 + L;
End;

{ --- operations --- }
Function XArith(Op : LongInt; A, B : Double) : Double;
Begin
  Case Op Of
    0 : XArith := A + B;
    1 : XArith := A * B;
    4 : XArith := A - B;
    5 : XArith := B - A;
    6 : If B = 0 Then
        Begin
          If A = 0 Then XArith := XNan
          Else If (A < 0) <> (PXL(LongInt(@B) + 4)^ < 0) Then XArith := XDBits(0, LongInt($FFF00000))
          Else XArith := XDBits(0, $7FF00000);
          XFpSw := XFpSw Or 4;
        End
        Else XArith := A / B;
  Else
    If A = 0 Then
    Begin
      If B = 0 Then XArith := XNan
      Else If (B < 0) <> (PXL(LongInt(@A) + 4)^ < 0) Then XArith := XDBits(0, LongInt($FFF00000))
      Else XArith := XDBits(0, $7FF00000);
      XFpSw := XFpSw Or 4;
    End
    Else XArith := B / A;
  End;
End;

{ codes de condition d'une comparaison (C3 C2 C0) }
Procedure XFCom(A, B : Double);
Begin
  XFpSw := XFpSw And Not $4500;
  If XIsNan(A) Or XIsNan(B) Then XFpSw := XFpSw Or $4500
  Else If A < B Then XFpSw := XFpSw Or $100
  Else If A = B Then XFpSw := XFpSw Or $4000;
End;

{ FCOMI : ZF, PF, CF }
Procedure XFComI(A, B : Double);
Begin
  XFlagsSync;
  XFl := XFl And Not (FL_ZF Or FL_PF Or FL_CF Or FL_OF Or FL_SF Or FL_AF);
  If XIsNan(A) Or XIsNan(B) Then XFl := XFl Or FL_ZF Or FL_PF Or FL_CF
  Else If A < B Then XFl := XFl Or FL_CF
  Else If A = B Then XFl := XFl Or FL_ZF;
End;

Function XArcTan2(Y, X : Double) : Double;
Begin
  If X > 0 Then XArcTan2 := ArcTan(Y / X)
  Else If X < 0 Then
  Begin
    If Y >= 0 Then XArcTan2 := ArcTan(Y / X) + Pi Else XArcTan2 := ArcTan(Y / X) - Pi;
  End
  Else If Y > 0 Then XArcTan2 := Pi / 2
  Else If Y < 0 Then XArcTan2 := -Pi / 2
  Else XArcTan2 := 0;
End;

Function XLog2(D : Double) : Double;
Begin
  If XIsNan(D) Or (D < 0) Then XLog2 := XNan
  Else If D = 0 Then XLog2 := XDBits(0, LongInt($FFF00000))
  Else XLog2 := Ln(D) / Ln(2.0);
End;

{ mot d'etiquettes (2 bits par registre) }
Function XFpTags : LongInt;
Var K, T, D : LongInt;
Begin
  T := 0;
  For K := 0 To 7 Do
  Begin
    If XFpE[K] Then D := 3
    Else If XFpR[K] = 0 Then D := 1
    Else If XIsNan(XFpR[K]) Then D := 2
    Else D := 0;
    T := T Or (D Shl (K * 2));
  End;
  XFpTags := T;
End;

Function XFpStatus : LongInt;
Begin
  XFpStatus := (XFpSw And $C7FF) Or (XFpTop Shl 11);
End;

{ FNSTENV / FLDENV (Sz32 : format de 28 octets, sinon 14) }
Procedure XFpEnvSave(Seg, Ofs : LongInt; Sz32 : Boolean);
Begin
  If Sz32 Then
  Begin
    XWrL(Seg, Ofs, XFpCw Or LongInt($FFFF0000));
    XWrL(Seg, Ofs + 4, XFpStatus Or LongInt($FFFF0000));
    XWrL(Seg, Ofs + 8, XFpTags Or LongInt($FFFF0000));
    XWrL(Seg, Ofs + 12, 0); XWrL(Seg, Ofs + 16, 0);
    XWrL(Seg, Ofs + 20, 0); XWrL(Seg, Ofs + 24, LongInt($FFFF0000));
  End
  Else
  Begin
    XWrW(Seg, Ofs, XFpCw); XWrW(Seg, Ofs + 2, XFpStatus); XWrW(Seg, Ofs + 4, XFpTags);
    XWrW(Seg, Ofs + 6, 0); XWrW(Seg, Ofs + 8, 0); XWrW(Seg, Ofs + 10, 0); XWrW(Seg, Ofs + 12, 0);
  End;
End;

Procedure XFpEnvLoad(Seg, Ofs : LongInt; Sz32 : Boolean);
Var Cw, Sw, Tw, K : LongInt;
Begin
  If Sz32 Then
  Begin
    Cw := XRdL(Seg, Ofs); Sw := XRdL(Seg, Ofs + 4); Tw := XRdL(Seg, Ofs + 8);
  End
  Else
  Begin
    Cw := XRdW(Seg, Ofs); Sw := XRdW(Seg, Ofs + 2); Tw := XRdW(Seg, Ofs + 4);
  End;
  If XExc >= 0 Then Exit;
  XFpCw := Cw And $FFFF; XFpSw := Sw And $FFFF;
  XFpTop := (XFpSw Shr 11) And 7;
  For K := 0 To 7 Do XFpE[K] := ((Tw Shr (K * 2)) And 3) = 3;
End;

Procedure XFpuWait;
Begin
  If ((XCr0 And 8) <> 0) And ((XCr0 And 2) <> 0) Then XFaultN(7);
End;

{ --- instruction D8 a DF --- }
Procedure XFpuOp(B : LongInt);
Var Op, I, V, W, K, Lin, Sz : LongInt; D, E : Double; Sz32 : Boolean;
Begin
  If (XCr0 And $C) <> 0 Then
  Begin
    { EM (pas de coprocesseur) ou TS (changement de tache) : #NM }
    XFaultN(7);
    Exit;
  End;
  XModRM;
  If XExc >= 0 Then Exit;
  Op := XRegF;
  If XMod <> 3 Then
  Begin
    Lin := XBase[XEaSeg] + XEaOfs;
    Case B Of
      $D8, $DA, $DC, $DE :
        Begin
          Case B Of
            $D8 : D := XF32(XRdL(XEaSeg, XEaOfs));
            $DA : D := XRdL(XEaSeg, XEaOfs);
            $DC : D := XDBits(XRdL(XEaSeg, XEaOfs), XRdL(XEaSeg, XEaAt(4)));
          Else
            D := XSx(XRdW(XEaSeg, XEaOfs), 2);
          End;
          If XExc >= 0 Then Exit;
          If (Op = 2) Or (Op = 3) Then
          Begin
            XFCom(XSt(0), D);
            If Op = 3 Then XFpPop;
          End
          Else XStSet(0, XArith(Op, XSt(0), D));
        End;
      $D9 :
        Case Op Of
          0 : Begin
                V := XRdL(XEaSeg, XEaOfs);
                If XExc < 0 Then XFpPush(XF32(V));
              End;
          2, 3 :
              Begin
                XWrL(XEaSeg, XEaOfs, XToF32(XSt(0)));
                If (XExc < 0) And (Op = 3) Then XFpPop;
              End;
          4 : XFpEnvLoad(XEaSeg, XEaOfs, XOs32);
          5 : Begin
                V := XRdW(XEaSeg, XEaOfs);
                If XExc < 0 Then XFpCw := V;
              End;
          6 : XFpEnvSave(XEaSeg, XEaOfs, XOs32);
          7 : XWrW(XEaSeg, XEaOfs, XFpCw);
        Else
          XFaultN(6);
        End;
      $DB :
        Case Op Of
          0 : Begin
                V := XRdL(XEaSeg, XEaOfs);
                If XExc < 0 Then XFpPush(V);
              End;
          1, 2, 3 :
              Begin
                If Op = 1 Then
                Begin
                  K := XFpCw; XFpCw := XFpCw Or $C00;
                  V := XToI32(XSt(0));
                  XFpCw := K;
                End
                Else V := XToI32(XSt(0));
                XWrL(XEaSeg, XEaOfs, V);
                If (XExc < 0) And (Op <> 2) Then XFpPop;
              End;
          5 : Begin
                D := XF80(Lin);
                If XExc < 0 Then XFpPush(D);
              End;
          7 : Begin
                If Not XLWrOk(Lin, 10) Then Exit;
                XToF80(Lin, XSt(0));
                If XExc < 0 Then XFpPop;
              End;
        Else
          XFaultN(6);
        End;
      $DD :
        Case Op Of
          0 : Begin
                V := XRdL(XEaSeg, XEaOfs); W := XRdL(XEaSeg, XEaAt(4));
                If XExc < 0 Then XFpPush(XDBits(V, W));
              End;
          1, 2, 3 :
              Begin
                If Op = 1 Then
                Begin
                  K := XFpCw; XFpCw := XFpCw Or $C00;
                  XToI64(XSt(0));
                  XFpCw := K;
                End
                Else XDSplit(XSt(0));
                If Not XLWrOk(Lin, 8) Then Exit;
                XWrL(XEaSeg, XEaOfs, XFpLo); XWrL(XEaSeg, XEaAt(4), XFpHi);
                If (XExc < 0) And (Op <> 2) Then XFpPop;
              End;
          4 : Begin                                     { FRSTOR }
                XFpEnvLoad(XEaSeg, XEaOfs, XOs32);
                If XExc >= 0 Then Exit;
                If XOs32 Then K := 28 Else K := 14;
                For I := 0 To 7 Do
                Begin
                  D := XF80(XBase[XEaSeg] + XEaAt(K + I * 10));
                  If XExc >= 0 Then Exit;
                  XFpR[(XFpTop + I) And 7] := D;
                End;
              End;
          6 : Begin                                     { FNSAVE }
                If XOs32 Then K := 28 Else K := 14;
                If Not XLWrOk(Lin, K + 80) Then Exit;
                XFpEnvSave(XEaSeg, XEaOfs, XOs32);
                For I := 0 To 7 Do XToF80(XBase[XEaSeg] + XEaAt(K + I * 10), XSt(I));
                If XExc < 0 Then XFpInit;
              End;
          7 : XWrW(XEaSeg, XEaOfs, XFpStatus);
        Else
          XFaultN(6);
        End;
      $DF :
        Case Op Of
          0 : Begin
                V := XRdW(XEaSeg, XEaOfs);
                If XExc < 0 Then XFpPush(XSx(V, 2));
              End;
          1, 2, 3 :
              Begin
                If Op = 1 Then
                Begin
                  K := XFpCw; XFpCw := XFpCw Or $C00;
                  V := XToI32(XSt(0));
                  XFpCw := K;
                End
                Else V := XToI32(XSt(0));
                If (V > 32767) Or (V < -32768) Then V := $8000;
                XWrW(XEaSeg, XEaOfs, V);
                If (XExc < 0) And (Op <> 2) Then XFpPop;
              End;
          4 : Begin                                     { FBLD }
                D := 0; E := 1;
                For I := 0 To 8 Do
                Begin
                  V := XLRdB(Lin + I);
                  D := D + (V And 15) * E; E := E * 10;
                  D := D + ((V Shr 4) And 15) * E; E := E * 10;
                End;
                If (XLRdB(Lin + 9) And $80) <> 0 Then D := -D;
                If XExc < 0 Then XFpPush(D);
              End;
          5 : Begin
                V := XRdL(XEaSeg, XEaOfs); W := XRdL(XEaSeg, XEaAt(4));
                If XExc < 0 Then XFpPush(XFromI64(V, W));
              End;
          6 : Begin                                     { FBSTP }
                If Not XLWrOk(Lin, 10) Then Exit;
                D := XRound(XSt(0));
                If D < 0 Then Begin K := $80; D := -D; End Else K := 0;
                For I := 0 To 8 Do
                Begin
                  E := XFloor(D / 100);
                  V := Trunc(D - E * 100);
                  XLWrB(Lin + I, (V Mod 10) Or ((V Div 10) Shl 4));
                  D := E;
                End;
                XLWrB(Lin + 9, K);
                If XExc < 0 Then XFpPop;
              End;
          7 : Begin
                XToI64(XSt(0));
                If Not XLWrOk(Lin, 8) Then Exit;
                XWrL(XEaSeg, XEaOfs, XFpLo); XWrL(XEaSeg, XEaAt(4), XFpHi);
                If XExc < 0 Then XFpPop;
              End;
        Else
          XFaultN(6);
        End;
    End;
    Exit;
  End;
  { formes registre }
  I := XRm;
  Case B Of
    $D8 : If (Op = 2) Or (Op = 3) Then
          Begin
            XFCom(XSt(0), XSt(I));
            If Op = 3 Then XFpPop;
          End
          Else XStSet(0, XArith(Op, XSt(0), XSt(I)));
    $DC : If (Op = 2) Or (Op = 3) Then
          Begin
            XFCom(XSt(0), XSt(I));
            If Op = 3 Then XFpPop;
          End
          Else
          Begin
            If Op >= 4 Then Op := Op Xor 1;
            XStSet(I, XArith(Op, XSt(I), XSt(0)));
          End;
    $DE : If Op = 3 Then
          Begin
            If I = 1 Then
            Begin
              XFCom(XSt(0), XSt(1));
              XFpPop; XFpPop;
            End
            Else XFaultN(6);
          End
          Else If Op = 2 Then
          Begin
            XFCom(XSt(0), XSt(I));
            XFpPop;
          End
          Else
          Begin
            If Op >= 4 Then Op := Op Xor 1;
            XStSet(I, XArith(Op, XSt(I), XSt(0)));
            XFpPop;
          End;
    $D9 :
      Case Op Of
        0 : XFpPush(XSt(I));
        1 : Begin
              D := XSt(0); XStSet(0, XSt(I)); XStSet(I, D);
            End;
        2 : ;                                           { FNOP }
        3 : Begin XStSet(I, XSt(0)); XFpPop; End;       { FSTP1 (non documentee) }
        4 : Case I Of
              0 : XStSet(0, -XSt(0));
              1 : XStSet(0, Abs(XSt(0)));
              4 : XFCom(XSt(0), 0);
              5 : Begin                                 { FXAM }
                    XFpSw := XFpSw And Not $4700;
                    K := (XFpTop) And 7;
                    D := XSt(0);
                    XDSplit(D);
                    If XFpHi < 0 Then XFpSw := XFpSw Or $200;
                    If XFpE[K] Then XFpSw := XFpSw Or $4100
                    Else If XIsNan(D) Then XFpSw := XFpSw Or $100
                    Else If (XFpHi And $7FF00000) = $7FF00000 Then XFpSw := XFpSw Or $500
                    Else If D = 0 Then XFpSw := XFpSw Or $4000
                    Else If (XFpHi And $7FF00000) = 0 Then XFpSw := XFpSw Or $4400
                    Else XFpSw := XFpSw Or $400;
                  End;
            Else
              XFaultN(6);
            End;
        5 : Case I Of
              0 : XFpPush(1);
              1 : XFpPush(3.3219280948873623479);
              2 : XFpPush(1.4426950408889634074);
              3 : XFpPush(Pi);
              4 : XFpPush(0.30102999566398119521);
              5 : XFpPush(0.69314718055994530942);
              6 : XFpPush(0);
            Else
              XFaultN(6);
            End;
        6 : Case I Of
              0 : XStSet(0, Exp(XSt(0) * 0.69314718055994530942) - 1);           { F2XM1 }
              1 : Begin XStSet(1, XSt(1) * XLog2(XSt(0))); XFpPop; End;          { FYL2X }
              2 : Begin                                                           { FPTAN }
                    D := XSt(0);
                    XStSet(0, Sin(D) / Cos(D));
                    XFpPush(1);
                    XFpSw := XFpSw And Not $400;
                  End;
              3 : Begin XStSet(1, XArcTan2(XSt(1), XSt(0))); XFpPop; End;        { FPATAN }
              4 : Begin                                                           { FXTRACT }
                    D := XSt(0);
                    If D = 0 Then
                    Begin
                      XStSet(0, XDBits(0, LongInt($FFF00000)));
                      XFpPush(D);
                    End
                    Else
                    Begin
                      XDSplit(D);
                      K := ((XFpHi Shr 20) And $7FF) - 1023;
                      XStSet(0, K);
                      XFpPush(XDBits(XFpLo, (XFpHi And LongInt($800FFFFF)) Or $3FF00000));
                    End;
                  End;
              5 :
                  Begin                                                           { FPREM1 }
                    D := XSt(0); E := XSt(1);
                    If E = 0 Then XStSet(0, XNan)
                    Else
                    Begin
                      XFpTmp := D / E;
                      W := XFpCw; XFpCw := XFpCw And Not $C00;
                      XFpTmp := XRound(XFpTmp);
                      XFpCw := W;
                      XStSet(0, D - XFpTmp * E);
                      K := Trunc(Abs(XFpTmp) - XFloor(Abs(XFpTmp) / 8) * 8);
                      XFpSw := XFpSw And Not $4700;
                      If (K And 1) <> 0 Then XFpSw := XFpSw Or $200;
                      If (K And 2) <> 0 Then XFpSw := XFpSw Or $4000;
                      If (K And 4) <> 0 Then XFpSw := XFpSw Or $100;
                    End;
                  End;
              6 : XFpTop := (XFpTop - 1) And 7;
              7 : XFpTop := (XFpTop + 1) And 7;
            End;
        7 : Case I Of
              0 : Begin                                                           { FPREM }
                    D := XSt(0); E := XSt(1);
                    If E = 0 Then XStSet(0, XNan)
                    Else
                    Begin
                      XFpTmp := Int(D / E);
                      XStSet(0, D - XFpTmp * E);
                      K := Trunc(Abs(XFpTmp) - XFloor(Abs(XFpTmp) / 8) * 8);
                      XFpSw := XFpSw And Not $4700;
                      If (K And 1) <> 0 Then XFpSw := XFpSw Or $200;
                      If (K And 2) <> 0 Then XFpSw := XFpSw Or $4000;
                      If (K And 4) <> 0 Then XFpSw := XFpSw Or $100;
                    End;
                  End;
              1 : Begin XStSet(1, XSt(1) * XLog2(XSt(0) + 1)); XFpPop; End;      { FYL2XP1 }
              2 : If XSt(0) < 0 Then XStSet(0, XNan) Else XStSet(0, Sqrt(XSt(0)));
              3 : Begin                                                           { FSINCOS }
                    D := XSt(0);
                    XStSet(0, Sin(D));
                    XFpPush(Cos(D));
                    XFpSw := XFpSw And Not $400;
                  End;
              4 : XStSet(0, XRound(XSt(0)));
              5 : Begin                                                           { FSCALE }
                    D := XSt(1);
                    If (D > 3000) Then D := 3000 Else If D < -3000 Then D := -3000;
                    K := Trunc(D);
                    E := XSt(0);
                    While K > 0 Do Begin E := E * 2; Dec(K); End;
                    While K < 0 Do Begin E := E / 2; Inc(K); End;
                    XStSet(0, E);
                  End;
              6 : Begin XStSet(0, Sin(XSt(0))); XFpSw := XFpSw And Not $400; End;
              7 : Begin XStSet(0, Cos(XSt(0))); XFpSw := XFpSw And Not $400; End;
            End;
      End;
    $DA : If (Op = 5) And (I = 1) Then
          Begin
            XFCom(XSt(0), XSt(1));
            XFpPop; XFpPop;
          End
          Else If Op < 4 Then
          Begin
            { FCMOVB, FCMOVE, FCMOVBE, FCMOVU }
            Case Op Of
              0 : W := 2; 1 : W := 4; 2 : W := 6;
            Else
              W := $A;
            End;
            If XCond(W) Then XStSet(0, XSt(I));
          End
          Else XFaultN(6);
    $DB : If Op < 4 Then
          Begin
            Case Op Of
              0 : W := 3; 1 : W := 5; 2 : W := 7;
            Else
              W := $B;
            End;
            If XCond(W) Then XStSet(0, XSt(I));
          End
          Else If Op = 4 Then
          Begin
            Case I Of
              2 : XFpSw := XFpSw And $7F00;             { FNCLEX }
              3 : XFpInit;                              { FNINIT }
              0, 1, 4 : ;
            Else
              XFaultN(6);
            End;
          End
          Else If (Op = 5) Or (Op = 6) Then XFComI(XSt(0), XSt(I))
          Else XFaultN(6);
    $DD : Case Op Of
            0 : XFpE[(XFpTop + I) And 7] := True;       { FFREE }
            1 : Begin D := XSt(0); XStSet(0, XSt(I)); XStSet(I, D); End;
            2 : XStSet(I, XSt(0));
            3 : Begin XStSet(I, XSt(0)); XFpPop; End;
            4 : XFCom(XSt(0), XSt(I));
            5 : Begin XFCom(XSt(0), XSt(I)); XFpPop; End;
          Else
            XFaultN(6);
          End;
    $DF : If (Op = 4) And (I = 0) Then XSetReg(XAX, 2, XFpStatus)
          Else If (Op = 5) Or (Op = 6) Then
          Begin
            XFComI(XSt(0), XSt(I));
            XFpPop;
          End
          Else If Op = 0 Then
          Begin
            XFpE[(XFpTop + I) And 7] := True;
            XFpPop;
          End
          Else If (Op = 1) Then
          Begin
            D := XSt(0); XStSet(0, XSt(I)); XStSet(I, D);
          End
          Else If (Op = 2) Or (Op = 3) Then
          Begin
            XStSet(I, XSt(0)); XFpPop;
          End
          Else XFaultN(6);
  End;
End;
