{ ==================================================================== }
{ Emulateur x86 - x2 : decodage et execution des instructions           }
{ ==================================================================== }

Var
  XOs32, XAs32 : Boolean;           { tailles d'operande et d'adresse }
  XOs : LongInt;                    { 2 ou 4 }
  XSegOv, XRep, XStartIp, XStartSp : LongInt;
  XMod, XRegF, XRm, XEaSeg, XEaOfs : LongInt;
  XTsc : LongInt;
  XHltReq : Boolean;

Procedure XFpuOp(B : LongInt); Forward;
Procedure XFpuWait; Forward;

{ --- lecture du flux d'instructions --- }
Function XFetchB : LongInt;
Begin
  XFetchB := XLRdB(XBase[XCS] + XIp);
  XIp := XIp + 1;
End;

Function XFetchW : LongInt;
Begin
  XFetchW := XLRdW(XBase[XCS] + XIp);
  XIp := XIp + 2;
End;

Function XFetchL : LongInt;
Begin
  XFetchL := XLRdL(XBase[XCS] + XIp);
  XIp := XIp + 4;
End;

{ immediat de la taille d'operande, etendu sur 32 bits }
Function XFetchV : LongInt;
Begin
  If XOs32 Then XFetchV := XFetchL Else XFetchV := XFetchW;
End;

Function XFetchSB : LongInt;
Var V : LongInt;
Begin
  V := XFetchB;
  If V >= $80 Then V := V - $100;
  XFetchSB := V;
End;

{ --- ModR/M et adresse effective --- }
Procedure XModRM;
Var M, Sib, B, I, Ofs, Seg : LongInt;
Begin
  M := XFetchB;
  XMod := (M Shr 6) And 3; XRegF := (M Shr 3) And 7; XRm := M And 7;
  If XMod = 3 Then Exit;
  Seg := XDS;
  If Not XAs32 Then
  Begin
    Case XRm Of
      0 : Ofs := XR[XBX] + XR[XSI];
      1 : Ofs := XR[XBX] + XR[XDI];
      2 : Begin Ofs := XR[XBP] + XR[XSI]; Seg := XSS; End;
      3 : Begin Ofs := XR[XBP] + XR[XDI]; Seg := XSS; End;
      4 : Ofs := XR[XSI];
      5 : Ofs := XR[XDI];
      6 : If XMod = 0 Then Ofs := 0 Else Begin Ofs := XR[XBP]; Seg := XSS; End;
    Else
      Ofs := XR[XBX];
    End;
    If XMod = 0 Then
    Begin
      If XRm = 6 Then Ofs := XFetchW;
    End
    Else If XMod = 1 Then Ofs := Ofs + XFetchSB
    Else Ofs := Ofs + XFetchW;
    Ofs := Ofs And $FFFF;
  End
  Else
  Begin
    If XRm = 4 Then
    Begin
      Sib := XFetchB;
      B := Sib And 7; I := (Sib Shr 3) And 7;
      If (B = 5) And (XMod = 0) Then Ofs := XFetchL
      Else
      Begin
        Ofs := XR[B];
        If (B = 4) Or (B = 5) Then Seg := XSS;
      End;
      If I <> 4 Then Ofs := Ofs + (XR[I] Shl ((Sib Shr 6) And 3));
    End
    Else If (XRm = 5) And (XMod = 0) Then Ofs := XFetchL
    Else
    Begin
      Ofs := XR[XRm];
      If XRm = 5 Then Seg := XSS;
    End;
    If XMod = 1 Then Ofs := Ofs + XFetchSB
    Else If XMod = 2 Then Ofs := Ofs + XFetchL;
  End;
  If XSegOv >= 0 Then Seg := XSegOv;
  XEaSeg := Seg; XEaOfs := Ofs;
End;

Function XGetRM(Sz : LongInt) : LongInt;
Begin
  If XMod = 3 Then XGetRM := XGetReg(XRm, Sz)
  Else XGetRM := XRdSz(XEaSeg, XEaOfs, Sz);
End;

Procedure XSetRM(Sz, V : LongInt);
Begin
  If XMod = 3 Then XSetReg(XRm, Sz, V)
  Else XWrSz(XEaSeg, XEaOfs, Sz, V);
End;

{ adresse effective + D (16 bits : dans le segment) }
Function XEaAt(D : LongInt) : LongInt;
Begin
  If XAs32 Then XEaAt := XEaOfs + D Else XEaAt := (XEaOfs + D) And $FFFF;
End;

{ --- saut relatif / absolu dans le segment de code --- }
Procedure XJump(T : LongInt);
Begin
  If XOs32 Then XIp := T Else XIp := T And $FFFF;
End;

{ --- instructions de chaine ---
  Op : A4 MOVS, A6 CMPS, AA STOS, AC LODS, AE SCAS, 6C INS, 6E OUTS }
Procedure XString(Op, Sz : LongInt);
Var Src, Cnt, N, Si, Di, St, V, W, AMask, Lim : LongInt; Rep : Boolean;
Begin
  If XSegOv >= 0 Then Src := XSegOv Else Src := XDS;
  If XAs32 Then AMask := -1 Else AMask := $FFFF;
  If (XFl And FL_DF) <> 0 Then St := -Sz Else St := Sz;
  Rep := XRep <> 0;
  If Rep Then
  Begin
    Cnt := XR[XCX] And AMask;
    If Cnt = 0 Then Exit;
  End
  Else Cnt := 1;
  { E/S : droits verifies une fois }
  If (Op = $6C) Or (Op = $6E) Then
    If Not XIoOk(XR[XDX] And $FFFF, Sz) Then Begin XFault(13, 0); Exit; End;
  Lim := 4096;
  N := 0;
  While (Cnt <> 0) And (N < Lim) Do
  Begin
    Si := XR[XSI] And AMask; Di := XR[XDI] And AMask;
    Case Op Of
      $A4 : Begin
              V := XRdSz(Src, Si, Sz);
              If XExc >= 0 Then Exit;
              XWrSz(XES, Di, Sz, V);
              If XExc >= 0 Then Exit;
              XR[XSI] := (XR[XSI] And Not AMask) Or ((Si + St) And AMask);
              XR[XDI] := (XR[XDI] And Not AMask) Or ((Di + St) And AMask);
            End;
      $A6 : Begin
              V := XRdSz(Src, Si, Sz);
              If XExc >= 0 Then Exit;
              W := XRdSz(XES, Di, Sz);
              If XExc >= 0 Then Exit;
              V := XAlu(7, V, W, Sz);
              XR[XSI] := (XR[XSI] And Not AMask) Or ((Si + St) And AMask);
              XR[XDI] := (XR[XDI] And Not AMask) Or ((Di + St) And AMask);
            End;
      $AA : Begin
              XWrSz(XES, Di, Sz, XR[XAX]);
              If XExc >= 0 Then Exit;
              XR[XDI] := (XR[XDI] And Not AMask) Or ((Di + St) And AMask);
            End;
      $AC : Begin
              V := XRdSz(Src, Si, Sz);
              If XExc >= 0 Then Exit;
              XSetReg(XAX, Sz, V);
              XR[XSI] := (XR[XSI] And Not AMask) Or ((Si + St) And AMask);
            End;
      $AE : Begin
              W := XRdSz(XES, Di, Sz);
              If XExc >= 0 Then Exit;
              V := XAlu(7, XR[XAX], W, Sz);
              XR[XDI] := (XR[XDI] And Not AMask) Or ((Di + St) And AMask);
            End;
      $6C : Begin
              If Not XLWrOk(XBase[XES] + Di, Sz) Then Exit;
              V := XHostIn(XR[XDX] And $FFFF, Sz);
              XWrSz(XES, Di, Sz, V);
              If XExc >= 0 Then Exit;
              XR[XDI] := (XR[XDI] And Not AMask) Or ((Di + St) And AMask);
            End;
      $6E : Begin
              V := XRdSz(Src, Si, Sz);
              If XExc >= 0 Then Exit;
              XHostOut(XR[XDX] And $FFFF, Sz, V);
              XR[XSI] := (XR[XSI] And Not AMask) Or ((Si + St) And AMask);
            End;
    End;
    Inc(N);
    If Rep Then
    Begin
      Cnt := (Cnt - 1) And AMask;
      XR[XCX] := (XR[XCX] And Not AMask) Or Cnt;
      If (Op = $A6) Or (Op = $AE) Then
      Begin
        If (XRep = $F3) And Not XCond(4) Then Exit;
        If (XRep = $F2) And XCond(4) Then Exit;
      End;
    End
    Else Cnt := 0;
  End;
  { REP inacheve : l'instruction reprend (interruptions entre-temps) }
  If Cnt <> 0 Then XIp := XStartIp;
End;

{ --- E/S --- }
Procedure XInOut(Port, Sz : LongInt; IsIn : Boolean);
Var V : LongInt;
Begin
  If Not XIoOk(Port, Sz) Then Begin XFault(13, 0); Exit; End;
  If XHostIoExit(Port) Then
  Begin
    { sortie vers l'hote (format IOIO de SVM) }
    V := (Port Shl 16) Or $80;
    If IsIn Then V := V Or 1;
    If Sz = 1 Then V := V Or $10 Else If Sz = 2 Then V := V Or $20 Else V := V Or $40;
    XExit := XE_IO; XInfo1 := V; XInfo2 := XIp; XNext := XIp;
    XIp := XStartIp;
    Exit;
  End;
  If IsIn Then
  Begin
    V := XHostIn(Port, Sz);
    XSetReg(XAX, Sz, V);
  End
  Else XHostOut(Port, Sz, XR[XAX]);
End;

{ --- instructions privilegiees --- }
Function XPriv : Boolean;
Begin
  XPriv := True;
  If XPM And ((XCpl <> 0) Or XV86) Then
  Begin
    XFault(13, 0);
    XPriv := False;
  End;
End;

{ IOPL suffisant pour CLI, STI, PUSHF... }
Function XIoplOk : Boolean;
Begin
  XIoplOk := True;
  If XPM And (XV86 And (((XFl Shr 12) And 3) <> 3) Or Not XV86 And (XCpl > ((XFl Shr 12) And 3))) Then
  Begin
    XFault(13, 0);
    XIoplOk := False;
  End;
End;

Procedure XSetCr0(V : LongInt);
Begin
  V := V Or $10;
  If ((V Xor XCr0) And LongInt($80010001)) <> 0 Then XTlbFlush;
  XCr0 := V;
  If (V And 1) = 0 Then XCpl := 0;
  XModes;
End;

{ ecriture de EFLAGS par POPF (Sz 2 ou 4) }
Procedure XPopf(V, Sz : LongInt);
Var Msk, Iopl : LongInt;
Begin
  XFlagsSync;
  Iopl := (XFl Shr 12) And 3;
  Msk := FL_ARITH Or FL_TF Or FL_DF Or FL_NT Or FL_AC Or FL_ID;
  If Not XPM Then Msk := Msk Or FL_IF Or FL_IOPL
  Else If XV86 Then Msk := Msk Or FL_IF
  Else
  Begin
    If XCpl = 0 Then Msk := Msk Or FL_IOPL;
    If XCpl <= Iopl Then Msk := Msk Or FL_IF;
  End;
  If Sz = 2 Then Msk := Msk And $FFFF;
  XFl := (XFl And Not Msk) Or (V And Msk) Or 2;
End;

{ CPUID : Pentium Pro sans APIC (FPU, PSE, TSC, MSR, CX8, CMOV) }
Procedure XCpuid;
Var L : LongInt;
Begin
  L := XR[XAX];
  If L = 0 Then
  Begin
    XR[XAX] := 1;
    XR[XBX] := $756E6547; XR[XDX] := $49656E69; XR[XCX] := $6C65746E;   { GenuineIntel }
  End
  Else If L = 1 Then
  Begin
    XR[XAX] := $611; XR[XBX] := 0; XR[XCX] := 0;
    XR[XDX] := $1 Or $8 Or $10 Or $20 Or $100 Or $8000;
  End
  Else If L = LongInt($80000000) Then
  Begin
    XR[XAX] := LongInt($80000000); XR[XBX] := 0; XR[XCX] := 0; XR[XDX] := 0;
  End
  Else
  Begin
    XR[XAX] := 0; XR[XBX] := 0; XR[XCX] := 0; XR[XDX] := 0;
  End;
End;

{ LAR / LSL / VERR / VERW : descripteur visible ? }
Function XDescVisible(Sel : LongInt; Var Ty : LongInt) : Boolean;
Var Dpl : LongInt;
Begin
  XDescVisible := False;
  If (Sel And $FFFC) = 0 Then Exit;
  If Not XDescRead(Sel) Then Exit;
  Ty := (XDHi Shr 8) And $1F;
  Dpl := (XDHi Shr 13) And 3;
  If ((Ty And $1C) <> $1C) And ((Dpl < XCpl) Or (Dpl < (Sel And 3))) Then Exit;
  XDescVisible := True;
End;

Procedure XSetZF(B : Boolean);
Begin
  XFlagsSync;
  If B Then XFl := XFl Or FL_ZF Else XFl := XFl And Not FL_ZF;
End;

{ --- instructions de deux octets (0F xx) --- }
Procedure XOp0F;
Var B, V, W, S, Sz, Ty, K, Ofs, Bit, Base, Hi, Lo : LongInt; C : Boolean;
Begin
  B := XFetchB;
  Sz := XOs;
  Case B Of
    $00 : Begin                                         { groupe 6 }
            If Not XPM Or XV86 Then Begin XFaultN(6); Exit; End;
            XModRM;
            Case XRegF Of
              0 : Begin If XMod = 3 Then XSetReg(XRm, Sz, XLdtSel) Else XSetRM(2, XLdtSel); End;
              1 : Begin If XMod = 3 Then XSetReg(XRm, Sz, XTrSel) Else XSetRM(2, XTrSel); End;
              2 : Begin                                 { LLDT }
                    If Not XPriv Then Exit;
                    V := XGetRM(2);
                    If XExc >= 0 Then Exit;
                    If (V And $FFFC) = 0 Then Begin XLdtSel := 0; XLdtBase := 0; XLdtLim := 0; Exit; End;
                    If (V And 4) <> 0 Then Begin XFault(13, V And $FFFC); Exit; End;
                    If Not XDescRead(V) Or (((XDHi Shr 8) And $1F) <> 2) Then Begin XFault(13, V And $FFFC); Exit; End;
                    If (XDHi And $8000) = 0 Then Begin XFault(11, V And $FFFC); Exit; End;
                    XLdtSel := V; XLdtBase := XDBase(XDLo, XDHi); XLdtLim := XDLimit(XDLo, XDHi);
                  End;
              3 : Begin                                 { LTR }
                    If Not XPriv Then Exit;
                    V := XGetRM(2);
                    If XExc >= 0 Then Exit;
                    If ((V And $FFFC) = 0) Or ((V And 4) <> 0) Then Begin XFault(13, V And $FFFC); Exit; End;
                    If Not XDescRead(V) Then Begin XFault(13, V And $FFFC); Exit; End;
                    Ty := (XDHi Shr 8) And $1F;
                    If (Ty <> 1) And (Ty <> 9) Then Begin XFault(13, V And $FFFC); Exit; End;
                    If (XDHi And $8000) = 0 Then Begin XFault(11, V And $FFFC); Exit; End;
                    XDHi := XDHi Or $200;
                    XDescWriteHi(V, XDHi);
                    XTrSel := V; XTrBase := XDBase(XDLo, XDHi); XTrLim := XDLimit(XDLo, XDHi);
                    XTrAtt := XDAtt(XDHi);
                  End;
              4, 5 :
                  Begin                                 { VERR / VERW }
                    V := XGetRM(2);
                    If XExc >= 0 Then Exit;
                    C := XDescVisible(V, Ty);
                    If XExc >= 0 Then Exit;
                    If C Then
                    Begin
                      If XRegF = 4 Then C := ((Ty And $10) <> 0) And (((Ty And 8) = 0) Or ((Ty And 2) <> 0))
                      Else C := (Ty And $1A) = $12;
                    End;
                    XSetZF(C);
                  End;
            Else
              XFaultN(6);
            End;
          End;
    $01 : Begin                                         { groupe 7 }
            XModRM;
            Case XRegF Of
              0, 1 :
                  Begin                                 { SGDT / SIDT }
                    If XMod = 3 Then Begin XFaultN(6); Exit; End;
                    If XRegF = 0 Then Begin V := XGdtLim; W := XGdtBase; End
                    Else Begin V := XIdtLim; W := XIdtBase; End;
                    If Not XOs32 Then W := W And $FFFFFF;
                    XWrW(XEaSeg, XEaOfs, V);
                    XWrL(XEaSeg, XEaAt(2), W);
                  End;
              2, 3 :
                  Begin                                 { LGDT / LIDT }
                    If XMod = 3 Then Begin XFaultN(6); Exit; End;
                    If Not XPriv Then Exit;
                    V := XRdW(XEaSeg, XEaOfs);
                    W := XRdL(XEaSeg, XEaAt(2));
                    If XExc >= 0 Then Exit;
                    If Not XOs32 Then W := W And $FFFFFF;
                    If XRegF = 2 Then Begin XGdtLim := V; XGdtBase := W; End
                    Else Begin XIdtLim := V; XIdtBase := W; End;
                  End;
              4 : Begin                                 { SMSW }
                    If XMod = 3 Then XSetReg(XRm, Sz, XCr0) Else XSetRM(2, XCr0);
                  End;
              6 : Begin                                 { LMSW }
                    If Not XPriv Then Exit;
                    V := XGetRM(2);
                    If XExc >= 0 Then Exit;
                    XSetCr0((XCr0 And Not $E) Or (V And $F) Or (XCr0 And 1));
                  End;
              7 : Begin                                 { INVLPG }
                    If XMod = 3 Then Begin XFaultN(6); Exit; End;
                    If Not XPriv Then Exit;
                    XTlbFlush;
                  End;
            Else
              XFaultN(6);
            End;
          End;
    $02, $03 :
          Begin                                         { LAR / LSL }
            If Not XPM Or XV86 Then Begin XFaultN(6); Exit; End;
            XModRM;
            V := XGetRM(2);
            If XExc >= 0 Then Exit;
            C := XDescVisible(V, Ty);
            If XExc >= 0 Then Exit;
            If C Then
            Begin
              If B = 2 Then C := Ty In [1, 2, 3, 4, 5, 9, $B, $C, $10..$1F]
              Else C := Ty In [1, 2, 3, 9, $B, $10..$1F];
            End;
            If C Then
            Begin
              If B = 2 Then W := XDHi And $00FFFF00 Else W := XDLimit(XDLo, XDHi);
              XSetReg(XRegF, Sz, W);
            End;
            XSetZF(C);
          End;
    $06 : Begin If XPriv Then XCr0 := XCr0 And Not 8; End;   { CLTS }
    $08, $09 : Begin If XPriv Then ; End;                     { INVD, WBINVD }
    $0B : XFaultN(6);                                          { UD2 }
    $0D, $18..$1F : XModRM;                                    { indications, NOP Ev }
    $20 : Begin                                                { MOV r32, CRn }
            XModRM;
            If Not XPriv Then Exit;
            Case XRegF Of
              0 : V := XCr0; 2 : V := XCr2; 3 : V := XCr3; 4 : V := XCr4;
            Else
              Begin XFaultN(6); Exit; End;
            End;
            XR[XRm] := V;
          End;
    $22 : Begin                                                { MOV CRn, r32 }
            XModRM;
            If Not XPriv Then Exit;
            V := XR[XRm];
            Case XRegF Of
              0 : XSetCr0(V);
              2 : XCr2 := V;
              3 : Begin XCr3 := V; XTlbFlush; End;
              4 : Begin XCr4 := V And $10; XTlbFlush; End;
            Else
              XFaultN(6);
            End;
          End;
    $21 : Begin XModRM; If XPriv Then XR[XRm] := XDr[XRegF]; End;
    $23 : Begin XModRM; If XPriv Then XDr[XRegF] := XR[XRm]; End;
    $24, $26 : Begin XModRM; If XPriv Then If B = $24 Then XR[XRm] := 0; End;  { registres de test }
    $30 : Begin                                                { WRMSR }
            If Not XPriv Then Exit;
            Case XR[XCX] Of
              $10 : Begin XTscLo := XR[XAX]; XTscHi := XR[XDX]; End;
              $174 : XMsrSysCs := XR[XAX];
              $175 : XMsrSysEsp := XR[XAX];
              $176 : XMsrSysEip := XR[XAX];
            End;
          End;
    $31 : Begin                                                { RDTSC }
            If XPM And (XCpl <> 0) And ((XCr4 And 4) <> 0) Then Begin XFault(13, 0); Exit; End;
            XR[XAX] := XTscLo; XR[XDX] := XTscHi;
          End;
    $32 : Begin                                                { RDMSR }
            If Not XPriv Then Exit;
            XR[XAX] := 0; XR[XDX] := 0;
            Case XR[XCX] Of
              $10 : Begin XR[XAX] := XTscLo; XR[XDX] := XTscHi; End;
              $174 : XR[XAX] := XMsrSysCs;
              $175 : XR[XAX] := XMsrSysEsp;
              $176 : XR[XAX] := XMsrSysEip;
            End;
          End;
    $40..$4F :
          Begin                                                { CMOVcc }
            XModRM;
            V := XGetRM(Sz);
            If XExc >= 0 Then Exit;
            If XCond(B And 15) Then XSetReg(XRegF, Sz, V)
            Else If Sz = 4 Then XR[XRegF] := XR[XRegF];
          End;
    $80..$8F :
          Begin                                                { Jcc rel16/32 }
            V := XFetchV;
            If XExc >= 0 Then Exit;
            If Not XOs32 Then V := XSx(V, 2);
            If XCond(B And 15) Then XJump(XIp + V);
          End;
    $90..$9F :
          Begin                                                { SETcc }
            XModRM;
            If XCond(B And 15) Then XSetRM(1, 1) Else XSetRM(1, 0);
          End;
    $A0 : XPush(XSel[XFS], Sz);
    $A1 : Begin V := XPop(Sz); If XExc < 0 Then If Not XLoadSeg(XFS, V) Then XR[XSP] := XStartSp; End;
    $A8 : XPush(XSel[XGS], Sz);
    $A9 : Begin V := XPop(Sz); If XExc < 0 Then If Not XLoadSeg(XGS, V) Then XR[XSP] := XStartSp; End;
    $A2 : XCpuid;
    $A3, $AB, $B3, $BB, $BA :
          Begin                                                { BT, BTS, BTR, BTC }
            XModRM;
            If B = $BA Then
            Begin
              Bit := XFetchB;
              K := XRegF - 4;
              If K < 0 Then Begin XFaultN(6); Exit; End;
              Bit := Bit And (Sz * 8 - 1);
              Ofs := 0;
            End
            Else
            Begin
              Case B Of $A3 : K := 0; $AB : K := 1; $B3 : K := 2; Else K := 3; End;
              Bit := XGetReg(XRegF, Sz);
              If XMod = 3 Then
              Begin
                Bit := Bit And (Sz * 8 - 1);
                Ofs := 0;
              End
              Else
              Begin
                If Sz = 2 Then Bit := XSx(Bit, 2);
                { decalage d'octets signe (Bit Div 8, arrondi vers le bas) }
                If Bit >= 0 Then Ofs := (Bit Shr 3) And Not (Sz - 1)
                Else Ofs := -((((-Bit) + Sz * 8 - 1) Div (Sz * 8)) * Sz);
                Bit := Bit And (Sz * 8 - 1);
              End;
            End;
            If XMod = 3 Then V := XGetReg(XRm, Sz)
            Else
            Begin
              XEaOfs := XEaAt(Ofs);
              V := XRdSz(XEaSeg, XEaOfs, Sz);
            End;
            If XExc >= 0 Then Exit;
            C := ((V Shr Bit) And 1) <> 0;
            XFlagsSync;
            If C Then XFl := XFl Or FL_CF Else XFl := XFl And Not FL_CF;
            Case K Of
              1 : V := V Or (1 Shl Bit);
              2 : V := V And Not (1 Shl Bit);
              3 : V := V Xor (1 Shl Bit);
            End;
            If K <> 0 Then XSetRM(Sz, V);
          End;
    $A4, $A5, $AC, $AD :
          Begin                                                { SHLD / SHRD }
            XModRM;
            V := XGetRM(Sz);
            If XExc >= 0 Then Exit;
            If (B = $A4) Or (B = $AC) Then S := XFetchB Else S := XR[XCX] And $FF;
            If (S And $1F) = 0 Then Exit;
            V := XShd(B < $A8, V, XGetReg(XRegF, Sz), S, Sz);
            XSetRM(Sz, V);
          End;
    $AF : Begin                                                { IMUL Gv, Ev }
            XModRM;
            V := XGetRM(Sz);
            If XExc >= 0 Then Exit;
            W := XGetReg(XRegF, Sz);
            If Sz = 4 Then
            Begin
              XSMul(W, V);
              XR[XRegF] := XLo;
              C := Not (((XHi = 0) And (XLo >= 0)) Or ((XHi = -1) And (XLo < 0)));
              XLogic(XLo, 4);
            End
            Else
            Begin
              V := XSx(V, 2) * XSx(W, 2);
              XSetReg(XRegF, 2, V);
              C := (V < -32768) Or (V > 32767);
              XLogic(V, 2);
            End;
            XSetCO(C, C);
          End;
    $B0, $B1 :
          Begin                                                { CMPXCHG }
            If B = $B0 Then Sz := 1;
            XModRM;
            V := XGetRM(Sz);
            If XExc >= 0 Then Exit;
            W := XAlu(7, XR[XAX], V, Sz);
            If XCond(4) Then XSetRM(Sz, XGetReg(XRegF, Sz))
            Else
            Begin
              XSetRM(Sz, V);
              If XExc >= 0 Then Exit;
              XSetReg(XAX, Sz, V);
            End;
          End;
    $B2, $B4, $B5 :
          Begin                                                { LSS / LFS / LGS }
            XModRM;
            If XMod = 3 Then Begin XFaultN(6); Exit; End;
            V := XRdSz(XEaSeg, XEaOfs, Sz);
            W := XRdW(XEaSeg, XEaAt(Sz));
            If XExc >= 0 Then Exit;
            If B = $B2 Then S := XSS Else If B = $B4 Then S := XFS Else S := XGS;
            If Not XLoadSeg(S, W) Then Exit;
            XSetReg(XRegF, Sz, V);
            If S = XSS Then XShadow := True;
          End;
    $B6, $B7, $BE, $BF :
          Begin                                                { MOVZX / MOVSX }
            XModRM;
            If (B And 1) = 0 Then V := XGetRM(1) Else V := XGetRM(2);
            If XExc >= 0 Then Exit;
            If B >= $BE Then
            Begin
              If (B And 1) = 0 Then V := XSx(V, 1) Else V := XSx(V, 2);
            End;
            XSetReg(XRegF, Sz, V);
          End;
    $BC, $BD :
          Begin                                                { BSF / BSR }
            XModRM;
            V := XGetRM(Sz);
            If XExc >= 0 Then Exit;
            If Sz = 2 Then V := V And $FFFF;
            If V = 0 Then
            Begin
              XSetZF(True);
              Exit;
            End;
            If B = $BC Then
            Begin
              K := 0;
              While ((V Shr K) And 1) = 0 Do Inc(K);
            End
            Else
            Begin
              K := Sz * 8 - 1;
              While ((V Shr K) And 1) = 0 Do Dec(K);
            End;
            XSetReg(XRegF, Sz, K);
            XLogic(1, 4);
            XSetZF(False);
          End;
    $C0, $C1 :
          Begin                                                { XADD }
            If B = $C0 Then Sz := 1;
            XModRM;
            V := XGetRM(Sz);
            If XExc >= 0 Then Exit;
            W := XGetReg(XRegF, Sz);
            S := XAlu(0, V, W, Sz);
            XSetRM(Sz, S);
            If XExc >= 0 Then Exit;
            XSetReg(XRegF, Sz, V);
          End;
    $C7 : Begin                                                { CMPXCHG8B }
            XModRM;
            If (XMod = 3) Or (XRegF <> 1) Then Begin XFaultN(6); Exit; End;
            Lo := XRdL(XEaSeg, XEaOfs);
            Hi := XRdL(XEaSeg, XEaAt(4));
            If XExc >= 0 Then Exit;
            If (Lo = XR[XAX]) And (Hi = XR[XDX]) Then
            Begin
              XWrL(XEaSeg, XEaOfs, XR[XBX]);
              XWrL(XEaSeg, XEaAt(4), XR[XCX]);
              If XExc >= 0 Then Exit;
              XSetZF(True);
            End
            Else
            Begin
              XWrL(XEaSeg, XEaOfs, Lo);
              XWrL(XEaSeg, XEaAt(4), Hi);
              If XExc >= 0 Then Exit;
              XR[XAX] := Lo; XR[XDX] := Hi;
              XSetZF(False);
            End;
          End;
    $C8..$CF :
          Begin                                                { BSWAP }
            V := XR[B And 7];
            XR[B And 7] := ((V Shr 24) And $FF) Or ((V Shr 8) And $FF00) Or ((V And $FF00) Shl 8) Or (V Shl 24);
          End;
  Else
    XFaultN(6);
  End;
End;

{ --- une instruction --- }
Procedure XStep;
Var B, Op, V, W, S, Sz, K, N, Sel, Ofs, T, Lv, Fp : LongInt; C, Pre : Boolean;
Begin
  XStartIp := XIp; XStartSp := XR[XSP];
  XSegOv := -1; XRep := 0;
  XOs32 := XCs32; XAs32 := XCs32;
  Pre := True;
  Repeat
    B := XFetchB;
    If XExc >= 0 Then Exit;
    Case B Of
      $26 : XSegOv := XES;
      $2E : XSegOv := XCS;
      $36 : XSegOv := XSS;
      $3E : XSegOv := XDS;
      $64 : XSegOv := XFS;
      $65 : XSegOv := XGS;
      $66 : XOs32 := Not XCs32;
      $67 : XAs32 := Not XCs32;
      $F0 : ;
      $F2, $F3 : XRep := B;
    Else
      Pre := False;
    End;
  Until Not Pre;
  If XOs32 Then XOs := 4 Else XOs := 2;
  Sz := XOs;
  Case B Of
    $00..$05, $08..$0D, $10..$15, $18..$1D, $20..$25, $28..$2D, $30..$35, $38..$3D :
      Begin
        Op := (B Shr 3) And 7;
        Case B And 7 Of
          0, 1 :
            Begin
              If (B And 1) = 0 Then Sz := 1;
              XModRM;
              V := XGetRM(Sz);
              If XExc >= 0 Then Exit;
              V := XAlu(Op, V, XGetReg(XRegF, Sz), Sz);
              If Op <> 7 Then XSetRM(Sz, V);
            End;
          2, 3 :
            Begin
              If (B And 1) = 0 Then Sz := 1;
              XModRM;
              V := XGetRM(Sz);
              If XExc >= 0 Then Exit;
              V := XAlu(Op, XGetReg(XRegF, Sz), V, Sz);
              If Op <> 7 Then XSetReg(XRegF, Sz, V);
            End;
          4 : Begin
                V := XFetchB;
                If XExc >= 0 Then Exit;
                V := XAlu(Op, XR[XAX], V, 1);
                If Op <> 7 Then XSetR8(0, V);
              End;
        Else
          Begin
            V := XFetchV;
            If XExc >= 0 Then Exit;
            V := XAlu(Op, XR[XAX], V, Sz);
            If Op <> 7 Then XSetReg(XAX, Sz, V);
          End;
        End;
      End;
    $06 : XPush(XSel[XES], Sz);
    $0E : XPush(XSel[XCS], Sz);
    $16 : XPush(XSel[XSS], Sz);
    $1E : XPush(XSel[XDS], Sz);
    $07, $17, $1F :
      Begin
        V := XPop(Sz);
        If XExc >= 0 Then Exit;
        If B = $07 Then S := XES Else If B = $17 Then S := XSS Else S := XDS;
        If Not XLoadSeg(S, V) Then Begin XR[XSP] := XStartSp; Exit; End;
        If S = XSS Then XShadow := True;
      End;
    $0F : XOp0F;
    $27, $2F :
      Begin                                             { DAA / DAS }
        XFlagsSync;
        V := XR[XAX] And $FF; W := V;
        C := (XFl And FL_CF) <> 0;
        K := XFl And FL_AF;
        XFl := XFl And Not (FL_CF Or FL_AF);
        If ((V And $F) > 9) Or (K <> 0) Then
        Begin
          If B = $27 Then V := V + 6 Else V := V - 6;
          { retenue ou emprunt de cette correction : CF aussi }
          If (V > $FF) Or (V < 0) Then XFl := XFl Or FL_CF;
          XFl := XFl Or FL_AF;
        End;
        If (W > $99) Or C Then
        Begin
          If B = $27 Then V := V + $60 Else V := V - $60;
          XFl := XFl Or FL_CF;
        End;
        V := V And $FF;
        XSetR8(0, V);
        T := XFl And (FL_CF Or FL_AF);
        XLogic(V, 1);
        XFlagsSync;
        XFl := XFl Or T;
      End;
    $37, $3F :
      Begin                                             { AAA / AAS }
        XFlagsSync;
        If ((XR[XAX] And $F) > 9) Or ((XFl And FL_AF) <> 0) Then
        Begin
          If B = $37 Then
          Begin
            V := (XR[XAX] And $FFFF) + $106;
          End
          Else
          Begin
            { AX - 6 sur 16 bits, puis AH - 1 (comme le processeur) }
            V := ((XR[XAX] And $FFFF) - 6) And $FFFF;
            V := (V And $FF) Or (((((V Shr 8) And $FF) - 1) And $FF) Shl 8);
          End;
          XR[XAX] := (XR[XAX] And LongInt($FFFF0000)) Or (V And $FFFF);
          XFl := XFl Or FL_AF Or FL_CF;
        End
        Else XFl := XFl And Not (FL_AF Or FL_CF);
        XR[XAX] := XR[XAX] And LongInt($FFFFFF0F);
      End;
    $40..$47 : XSetReg(B And 7, Sz, XInc(XR[B And 7], Sz));
    $48..$4F : XSetReg(B And 7, Sz, XDec(XR[B And 7], Sz));
    $50..$57 : XPush(XR[B And 7], Sz);
    $58..$5F :
      Begin
        V := XPop(Sz);
        If XExc >= 0 Then Exit;
        XSetReg(B And 7, Sz, V);
      End;
    $60 : Begin                                         { PUSHA }
            T := XR[XSP];
            For K := 0 To 7 Do
            Begin
              If K = 4 Then XPush(T, Sz) Else XPush(XR[K], Sz);
              If XExc >= 0 Then Exit;
            End;
          End;
    $61 : Begin                                         { POPA }
            For K := 7 DownTo 0 Do
            Begin
              V := XPop(Sz);
              If XExc >= 0 Then Exit;
              If K <> 4 Then XSetReg(K, Sz, V);
            End;
          End;
    $62 : Begin                                         { BOUND }
            XModRM;
            If XMod = 3 Then Begin XFaultN(6); Exit; End;
            V := XRdSz(XEaSeg, XEaOfs, Sz); W := XRdSz(XEaSeg, XEaAt(Sz), Sz);
            If XExc >= 0 Then Exit;
            T := XSx(XGetReg(XRegF, Sz), Sz);
            If (T < XSx(V, Sz)) Or (T > XSx(W, Sz)) Then XFaultN(5);
          End;
    $63 : Begin                                         { ARPL }
            If Not XPM Or XV86 Then Begin XFaultN(6); Exit; End;
            XModRM;
            V := XGetRM(2);
            If XExc >= 0 Then Exit;
            W := XGetReg(XRegF, 2);
            If (V And 3) < (W And 3) Then
            Begin
              XSetRM(2, (V And $FFFC) Or (W And 3));
              XSetZF(True);
            End
            Else XSetZF(False);
          End;
    $68 : Begin V := XFetchV; If XExc < 0 Then XPush(V, Sz); End;
    $6A : Begin V := XFetchSB; If XExc < 0 Then XPush(V, Sz); End;
    $69, $6B :
      Begin                                             { IMUL Gv, Ev, I }
        XModRM;
        V := XGetRM(Sz);
        If XExc >= 0 Then Exit;
        If B = $6B Then W := XFetchSB Else W := XSx(XFetchV, Sz);
        If XExc >= 0 Then Exit;
        If Sz = 4 Then
        Begin
          XSMul(V, W);
          XR[XRegF] := XLo;
          C := Not (((XHi = 0) And (XLo >= 0)) Or ((XHi = -1) And (XLo < 0)));
          XLogic(XLo, 4);
        End
        Else
        Begin
          V := XSx(V, 2) * W;
          XSetReg(XRegF, 2, V);
          C := (V < -32768) Or (V > 32767);
          XLogic(V, 2);
        End;
        XSetCO(C, C);
      End;
    $6C : XString($6C, 1);
    $6D : XString($6C, Sz);
    $6E : XString($6E, 1);
    $6F : XString($6E, Sz);
    $70..$7F :
      Begin
        V := XFetchSB;
        If XExc >= 0 Then Exit;
        If XCond(B And 15) Then XJump(XIp + V);
      End;
    $80..$83 :
      Begin                                             { groupe 1 }
        If (B And 1) = 0 Then Sz := 1;
        XModRM;
        V := XGetRM(Sz);
        If XExc >= 0 Then Exit;
        If B = $81 Then W := XFetchV
        Else If B = $83 Then W := XFetchSB
        Else W := XFetchB;
        If XExc >= 0 Then Exit;
        V := XAlu(XRegF, V, W, Sz);
        If XRegF <> 7 Then XSetRM(Sz, V);
      End;
    $84, $85 :
      Begin                                             { TEST }
        If B = $84 Then Sz := 1;
        XModRM;
        V := XGetRM(Sz);
        If XExc >= 0 Then Exit;
        XLogic(V And XGetReg(XRegF, Sz), Sz);
      End;
    $86, $87 :
      Begin                                             { XCHG }
        If B = $86 Then Sz := 1;
        XModRM;
        V := XGetRM(Sz);
        If XExc >= 0 Then Exit;
        XSetRM(Sz, XGetReg(XRegF, Sz));
        If XExc >= 0 Then Exit;
        XSetReg(XRegF, Sz, V);
      End;
    $88..$8B :
      Begin                                             { MOV }
        If (B And 1) = 0 Then Sz := 1;
        XModRM;
        If (B And 2) = 0 Then XSetRM(Sz, XGetReg(XRegF, Sz))
        Else
        Begin
          V := XGetRM(Sz);
          If XExc >= 0 Then Exit;
          XSetReg(XRegF, Sz, V);
        End;
      End;
    $8C : Begin                                         { MOV Ew, Sreg }
            XModRM;
            If XRegF > 5 Then Begin XFaultN(6); Exit; End;
            If XMod = 3 Then XSetReg(XRm, Sz, XSel[XRegF]) Else XSetRM(2, XSel[XRegF]);
          End;
    $8D : Begin                                         { LEA }
            XModRM;
            If XMod = 3 Then Begin XFaultN(6); Exit; End;
            XSetReg(XRegF, Sz, XEaOfs);
          End;
    $8E : Begin                                         { MOV Sreg, Ew }
            XModRM;
            If (XRegF = XCS) Or (XRegF > 5) Then Begin XFaultN(6); Exit; End;
            V := XGetRM(2);
            If XExc >= 0 Then Exit;
            If XLoadSeg(XRegF, V) Then If XRegF = XSS Then XShadow := True;
          End;
    $8F : Begin                                         { POP Ev }
            V := XPop(Sz);
            If XExc >= 0 Then Exit;
            XModRM;
            If XExc >= 0 Then Exit;
            XSetRM(Sz, V);
          End;
    $90 : If XRep = $F3 Then ;                          { NOP, PAUSE }
    $91..$97 :
      Begin
        V := XGetReg(B And 7, Sz);
        XSetReg(B And 7, Sz, XR[XAX]);
        XSetReg(XAX, Sz, V);
      End;
    $98 : If XOs32 Then XR[XAX] := XSx(XR[XAX], 2)
          Else XR[XAX] := (XR[XAX] And LongInt($FFFF0000)) Or (XSx(XR[XAX], 1) And $FFFF);
    $99 : If XOs32 Then Begin If XR[XAX] < 0 Then XR[XDX] := -1 Else XR[XDX] := 0; End
          Else If (XR[XAX] And $8000) <> 0 Then XR[XDX] := XR[XDX] Or $FFFF
          Else XR[XDX] := XR[XDX] And LongInt($FFFF0000);
    $9A : Begin                                         { CALL ptr16:16/32 }
            Ofs := XFetchV; Sel := XFetchW;
            If XExc >= 0 Then Exit;
            XFarCall(Sel, Ofs, Sz);
          End;
    $9B : XFpuWait;
    $9C : Begin                                         { PUSHF }
            If XV86 And (((XFl Shr 12) And 3) <> 3) Then Begin XFault(13, 0); Exit; End;
            V := XFlags And Not (FL_VM Or FL_RF);
            XPush(V, Sz);
          End;
    $9D : Begin                                         { POPF }
            If XV86 And (((XFl Shr 12) And 3) <> 3) Then Begin XFault(13, 0); Exit; End;
            V := XPop(Sz);
            If XExc >= 0 Then Exit;
            XPopf(V, Sz);
          End;
    $9E : Begin                                         { SAHF }
            XFlagsSync;
            XFl := (XFl And Not $D5) Or ((XR[XAX] Shr 8) And $D5) Or 2;
          End;
    $9F : XSetR8(4, (XFlags And $D5) Or 2);             { LAHF }
    $A0..$A3 :
      Begin                                             { MOV accumulateur, moffs }
        If (B And 1) = 0 Then Sz := 1;
        If XAs32 Then Ofs := XFetchL Else Ofs := XFetchW;
        If XExc >= 0 Then Exit;
        If XSegOv >= 0 Then S := XSegOv Else S := XDS;
        If B < $A2 Then
        Begin
          V := XRdSz(S, Ofs, Sz);
          If XExc >= 0 Then Exit;
          XSetReg(XAX, Sz, V);
        End
        Else XWrSz(S, Ofs, Sz, XR[XAX]);
      End;
    $A4, $A6, $AA, $AC, $AE : XString(B, 1);
    $A5, $A7, $AB, $AD, $AF : XString(B - 1, Sz);
    $A8 : Begin V := XFetchB; If XExc < 0 Then XLogic(XR[XAX] And V, 1); End;
    $A9 : Begin V := XFetchV; If XExc < 0 Then XLogic(XR[XAX] And V, Sz); End;
    $B0..$B7 : Begin V := XFetchB; If XExc < 0 Then XSetR8(B And 7, V); End;
    $B8..$BF : Begin V := XFetchV; If XExc < 0 Then XSetReg(B And 7, Sz, V); End;
    $C0, $C1, $D0..$D3 :
      Begin                                             { groupe 2 }
        If (B And 1) = 0 Then Sz := 1;
        XModRM;
        V := XGetRM(Sz);
        If XExc >= 0 Then Exit;
        If B <= $C1 Then N := XFetchB Else If B <= $D1 Then N := 1 Else N := XR[XCX] And $FF;
        If XExc >= 0 Then Exit;
        If (N And $1F) = 0 Then Exit;
        V := XShift(XRegF, V, N, Sz);
        XSetRM(Sz, V);
      End;
    $C2, $C3 :
      Begin                                             { RET near }
        If B = $C2 Then N := XFetchW Else N := 0;
        V := XPop(Sz);
        If XExc >= 0 Then Exit;
        If XSs32 Then XR[XSP] := XR[XSP] + N
        Else XR[XSP] := (XR[XSP] And LongInt($FFFF0000)) Or ((XR[XSP] + N) And $FFFF);
        XJump(V);
      End;
    $C4, $C5 :
      Begin                                             { LES / LDS }
        XModRM;
        If XMod = 3 Then Begin XFaultN(6); Exit; End;
        V := XRdSz(XEaSeg, XEaOfs, Sz);
        W := XRdW(XEaSeg, XEaAt(Sz));
        If XExc >= 0 Then Exit;
        If B = $C4 Then S := XES Else S := XDS;
        If Not XLoadSeg(S, W) Then Exit;
        XSetReg(XRegF, Sz, V);
      End;
    $C6, $C7 :
      Begin                                             { MOV Ev, I }
        If B = $C6 Then Sz := 1;
        XModRM;
        If Sz = 1 Then V := XFetchB Else V := XFetchV;
        If XExc >= 0 Then Exit;
        XSetRM(Sz, V);
      End;
    $C8 : Begin                                         { ENTER }
            N := XFetchW; Lv := XFetchB And $1F;
            If XExc >= 0 Then Exit;
            XPush(XR[XBP], Sz);
            If XExc >= 0 Then Exit;
            Fp := XR[XSP];
            If Lv > 0 Then
            Begin
              T := XR[XBP];
              For K := 1 To Lv - 1 Do
              Begin
                If XSs32 Then T := T - Sz Else T := (T And LongInt($FFFF0000)) Or ((T - Sz) And $FFFF);
                If XSs32 Then V := XRdSz(XSS, T, Sz) Else V := XRdSz(XSS, T And $FFFF, Sz);
                If XExc >= 0 Then Exit;
                XPush(V, Sz);
                If XExc >= 0 Then Exit;
              End;
              XPush(Fp, Sz);
              If XExc >= 0 Then Exit;
            End;
            If XSs32 Then Begin XR[XBP] := Fp; XR[XSP] := XR[XSP] - N; End
            Else
            Begin
              XR[XBP] := (XR[XBP] And LongInt($FFFF0000)) Or (Fp And $FFFF);
              XR[XSP] := (XR[XSP] And LongInt($FFFF0000)) Or ((XR[XSP] - N) And $FFFF);
            End;
          End;
    $C9 : Begin                                         { LEAVE }
            T := XR[XSP];
            If XSs32 Then XR[XSP] := XR[XBP]
            Else XR[XSP] := (XR[XSP] And LongInt($FFFF0000)) Or (XR[XBP] And $FFFF);
            V := XPop(Sz);
            If XExc >= 0 Then Begin XR[XSP] := T; Exit; End;
            XSetReg(XBP, Sz, V);
          End;
    $CA, $CB :
      Begin                                             { RETF }
        If B = $CA Then N := XFetchW Else N := 0;
        If XExc >= 0 Then Exit;
        XFarRet(Sz, N);
      End;
    $CC, $CD, $CE :
      Begin                                             { INT3, INT n, INTO }
        If B = $CC Then N := 3
        Else If B = $CD Then N := XFetchB
        Else
        Begin
          If Not XCond(0) Then Exit;
          N := 4;
        End;
        If XExc >= 0 Then Exit;
        If XV86 And (((XFl Shr 12) And 3) <> 3) Then Begin XFault(13, 0); Exit; End;
        If XDeliver(N, 1, 0, False) Then ;
      End;
    $CF : XIret(Sz);
    $D4 : Begin                                         { AAM }
            N := XFetchB;
            If XExc >= 0 Then Exit;
            If N = 0 Then Begin XFaultN(0); Exit; End;
            V := XR[XAX] And $FF;
            W := ((V Div N) Shl 8) Or (V Mod N);
            XR[XAX] := (XR[XAX] And LongInt($FFFF0000)) Or W;
            XLogic(W, 1);
          End;
    $D5 : Begin                                         { AAD }
            N := XFetchB;
            If XExc >= 0 Then Exit;
            V := ((XR[XAX] And $FF) + ((XR[XAX] Shr 8) And $FF) * N) And $FF;
            XR[XAX] := (XR[XAX] And LongInt($FFFF0000)) Or V;
            XLogic(V, 1);
          End;
    $D6 : If XCF <> 0 Then XSetR8(0, $FF) Else XSetR8(0, 0);   { SALC }
    $D7 : Begin                                         { XLAT }
            If XSegOv >= 0 Then S := XSegOv Else S := XDS;
            If XAs32 Then Ofs := XR[XBX] + (XR[XAX] And $FF) Else Ofs := (XR[XBX] + (XR[XAX] And $FF)) And $FFFF;
            V := XRdB(S, Ofs);
            If XExc < 0 Then XSetR8(0, V);
          End;
    $D8..$DF : XFpuOp(B);
    $E0..$E3 :
      Begin                                             { LOOPNZ, LOOPZ, LOOP, JCXZ }
        V := XFetchSB;
        If XExc >= 0 Then Exit;
        If B = $E3 Then
        Begin
          If XAs32 Then C := XR[XCX] = 0 Else C := (XR[XCX] And $FFFF) = 0;
        End
        Else
        Begin
          If XAs32 Then Begin XR[XCX] := XR[XCX] - 1; C := XR[XCX] <> 0; End
          Else
          Begin
            XR[XCX] := (XR[XCX] And LongInt($FFFF0000)) Or ((XR[XCX] - 1) And $FFFF);
            C := (XR[XCX] And $FFFF) <> 0;
          End;
          If B = $E0 Then C := C And Not XCond(4)
          Else If B = $E1 Then C := C And XCond(4);
        End;
        If C Then XJump(XIp + V);
      End;
    $E4..$E7 :
      Begin
        N := XFetchB;
        If XExc >= 0 Then Exit;
        If (B And 1) = 0 Then Sz := 1;
        XInOut(N, Sz, B < $E6);
      End;
    $EC..$EF :
      Begin
        If (B And 1) = 0 Then Sz := 1;
        XInOut(XR[XDX] And $FFFF, Sz, B < $EE);
      End;
    $E8 : Begin                                         { CALL rel }
            V := XFetchV;
            If XExc >= 0 Then Exit;
            If Not XOs32 Then V := XSx(V, 2);
            XPush(XIp, Sz);
            If XExc >= 0 Then Exit;
            XJump(XIp + V);
          End;
    $E9 : Begin
            V := XFetchV;
            If XExc >= 0 Then Exit;
            If Not XOs32 Then V := XSx(V, 2);
            XJump(XIp + V);
          End;
    $EA : Begin                                         { JMP ptr }
            Ofs := XFetchV; Sel := XFetchW;
            If XExc >= 0 Then Exit;
            XFarJmp(Sel, Ofs);
          End;
    $EB : Begin
            V := XFetchSB;
            If XExc >= 0 Then Exit;
            XJump(XIp + V);
          End;
    $F1 : If XDeliver(1, 1, 0, False) Then ;            { ICEBP }
    $F4 : Begin                                         { HLT }
            If XPM And (XCpl <> 0) Then Begin XFault(13, 0); Exit; End;
            XHltReq := True;
          End;
    $F5 : Begin XFlagsSync; XFl := XFl Xor FL_CF; End;
    $F6, $F7 :
      Begin                                             { groupe 3 }
        If B = $F6 Then Sz := 1;
        XModRM;
        V := XGetRM(Sz);
        If XExc >= 0 Then Exit;
        Case XRegF Of
          0, 1 : Begin
                   If Sz = 1 Then W := XFetchB Else W := XFetchV;
                   If XExc < 0 Then XLogic(V And W, Sz);
                 End;
          2 : XSetRM(Sz, Not V);
          3 : XSetRM(Sz, XNeg(V, Sz));
          4 : Begin                                     { MUL }
                If Sz = 1 Then
                Begin
                  W := (XR[XAX] And $FF) * (V And $FF);
                  XR[XAX] := (XR[XAX] And LongInt($FFFF0000)) Or W;
                  C := W > $FF;
                  XLogic(W, 1);
                End
                Else If Sz = 2 Then
                Begin
                  XUMul(XR[XAX] And $FFFF, V And $FFFF);
                  W := XLo;
                  XR[XAX] := (XR[XAX] And LongInt($FFFF0000)) Or (W And $FFFF);
                  XR[XDX] := (XR[XDX] And LongInt($FFFF0000)) Or ((W Shr 16) And $FFFF);
                  C := (W And LongInt($FFFF0000)) <> 0;
                  XLogic(W, 2);
                End
                Else
                Begin
                  XUMul(XR[XAX], V);
                  XR[XAX] := XLo; XR[XDX] := XHi;
                  C := XHi <> 0;
                  XLogic(XLo, 4);
                End;
                XSetCO(C, C);
              End;
          5 : Begin                                     { IMUL }
                If Sz = 1 Then
                Begin
                  W := XSx(XR[XAX], 1) * XSx(V, 1);
                  XR[XAX] := (XR[XAX] And LongInt($FFFF0000)) Or (W And $FFFF);
                  C := (W < -128) Or (W > 127);
                  XLogic(W, 1);
                End
                Else If Sz = 2 Then
                Begin
                  W := XSx(XR[XAX], 2) * XSx(V, 2);
                  XR[XAX] := (XR[XAX] And LongInt($FFFF0000)) Or (W And $FFFF);
                  XR[XDX] := (XR[XDX] And LongInt($FFFF0000)) Or ((W Shr 16) And $FFFF);
                  C := (W < -32768) Or (W > 32767);
                  XLogic(W, 2);
                End
                Else
                Begin
                  XSMul(XR[XAX], V);
                  XR[XAX] := XLo; XR[XDX] := XHi;
                  C := Not (((XHi = 0) And (XLo >= 0)) Or ((XHi = -1) And (XLo < 0)));
                  XLogic(XLo, 4);
                End;
                XSetCO(C, C);
              End;
          6 : Begin                                     { DIV }
                If Sz = 1 Then
                Begin
                  V := V And $FF;
                  W := XR[XAX] And $FFFF;
                  If (V = 0) Or (W Div V > $FF) Then Begin XFaultN(0); Exit; End;
                  XR[XAX] := (XR[XAX] And LongInt($FFFF0000)) Or ((W Mod V) Shl 8) Or (W Div V);
                End
                Else If Sz = 2 Then
                Begin
                  V := V And $FFFF;
                  W := (XR[XAX] And $FFFF) Or ((XR[XDX] And $FFFF) Shl 16);
                  If Not XUDiv(0, W, V) Or XULt($FFFF, XLo) Then Begin XFaultN(0); Exit; End;
                  XR[XAX] := (XR[XAX] And LongInt($FFFF0000)) Or (XLo And $FFFF);
                  XR[XDX] := (XR[XDX] And LongInt($FFFF0000)) Or (XHi And $FFFF);
                End
                Else
                Begin
                  If Not XUDiv(XR[XDX], XR[XAX], V) Then Begin XFaultN(0); Exit; End;
                  XR[XAX] := XLo; XR[XDX] := XHi;
                End;
              End;
          7 : Begin                                     { IDIV }
                If Sz = 1 Then
                Begin
                  V := XSx(V, 1);
                  W := XSx(XR[XAX], 2);
                  If V = 0 Then Begin XFaultN(0); Exit; End;
                  T := W Div V;
                  If (T > 127) Or (T < -128) Then Begin XFaultN(0); Exit; End;
                  XR[XAX] := (XR[XAX] And LongInt($FFFF0000)) Or (((W Mod V) And $FF) Shl 8) Or (T And $FF);
                End
                Else If Sz = 2 Then
                Begin
                  V := XSx(V, 2);
                  W := (XR[XAX] And $FFFF) Or (XR[XDX] Shl 16);
                  If V = 0 Then Begin XFaultN(0); Exit; End;
                  If (W = LongInt($80000000)) And (V = -1) Then Begin XFaultN(0); Exit; End;
                  T := W Div V;
                  If (T > 32767) Or (T < -32768) Then Begin XFaultN(0); Exit; End;
                  XR[XAX] := (XR[XAX] And LongInt($FFFF0000)) Or (T And $FFFF);
                  XR[XDX] := (XR[XDX] And LongInt($FFFF0000)) Or ((W Mod V) And $FFFF);
                End
                Else
                Begin
                  If Not XSDiv(XR[XDX], XR[XAX], V) Then Begin XFaultN(0); Exit; End;
                  XR[XAX] := XLo; XR[XDX] := XHi;
                End;
              End;
        End;
      End;
    $F8 : Begin XFlagsSync; XFl := XFl And Not FL_CF; End;
    $F9 : Begin XFlagsSync; XFl := XFl Or FL_CF; End;
    $FA : If XIoplOk Then XFl := XFl And Not FL_IF;
    $FB : If XIoplOk Then
          Begin
            If (XFl And FL_IF) = 0 Then XShadow := True;
            XFl := XFl Or FL_IF;
          End;
    $FC : XFl := XFl And Not FL_DF;
    $FD : XFl := XFl Or FL_DF;
    $FE : Begin                                         { groupe 4 }
            XModRM;
            V := XGetRM(1);
            If XExc >= 0 Then Exit;
            If XRegF = 0 Then XSetRM(1, XInc(V, 1))
            Else If XRegF = 1 Then XSetRM(1, XDec(V, 1))
            Else XFaultN(6);
          End;
    $FF : Begin                                         { groupe 5 }
            XModRM;
            Case XRegF Of
              0, 1 :
                Begin
                  V := XGetRM(Sz);
                  If XExc >= 0 Then Exit;
                  If XRegF = 0 Then XSetRM(Sz, XInc(V, Sz)) Else XSetRM(Sz, XDec(V, Sz));
                End;
              2 : Begin                                 { CALL Ev }
                    V := XGetRM(Sz);
                    If XExc >= 0 Then Exit;
                    XPush(XIp, Sz);
                    If XExc >= 0 Then Exit;
                    XJump(V);
                  End;
              4 : Begin                                 { JMP Ev }
                    V := XGetRM(Sz);
                    If XExc >= 0 Then Exit;
                    XJump(V);
                  End;
              3, 5 :
                  Begin                                 { CALL / JMP m16:16/32 }
                    If XMod = 3 Then Begin XFaultN(6); Exit; End;
                    Ofs := XRdSz(XEaSeg, XEaOfs, Sz);
                    Sel := XRdW(XEaSeg, XEaAt(Sz));
                    If XExc >= 0 Then Exit;
                    If XRegF = 3 Then XFarCall(Sel, Ofs, Sz) Else XFarJmp(Sel, Ofs);
                  End;
              6 : Begin                                 { PUSH Ev }
                    V := XGetRM(Sz);
                    If XExc >= 0 Then Exit;
                    XPush(V, Sz);
                  End;
            Else
              XFaultN(6);
            End;
          End;
  Else
    XFaultN(6);
  End;
End;
