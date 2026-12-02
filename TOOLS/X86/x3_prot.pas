{ ==================================================================== }
{ Emulateur x86 - x3 : pile, segments, interruptions, mode protege      }
{ ==================================================================== }

Var
  XShadow : Boolean;                { pas d'interruption apres MOV SS / STI }
  XNested : LongInt;                { exceptions imbriquees (#DF, triple faute) }

{ --- pile --- }
Procedure XPush(V, Sz : LongInt);
Var Sp : LongInt;
Begin
  If XSs32 Then
  Begin
    Sp := XR[XSP] - Sz;
    If Sz = 4 Then XLWrL(XBase[XSS] + Sp, V) Else XLWrW(XBase[XSS] + Sp, V);
    If XExc < 0 Then XR[XSP] := Sp;
  End
  Else
  Begin
    Sp := (XR[XSP] - Sz) And $FFFF;
    If Sz = 4 Then XLWrL(XBase[XSS] + Sp, V) Else XLWrW(XBase[XSS] + Sp, V);
    If XExc < 0 Then XR[XSP] := (XR[XSP] And LongInt($FFFF0000)) Or Sp;
  End;
End;

Function XPop(Sz : LongInt) : LongInt;
Var V : LongInt;
Begin
  If XSs32 Then
  Begin
    If Sz = 4 Then V := XLRdL(XBase[XSS] + XR[XSP]) Else V := XLRdW(XBase[XSS] + XR[XSP]);
    If XExc < 0 Then XR[XSP] := XR[XSP] + Sz;
  End
  Else
  Begin
    If Sz = 4 Then V := XLRdL(XBase[XSS] + (XR[XSP] And $FFFF)) Else V := XLRdW(XBase[XSS] + (XR[XSP] And $FFFF));
    If XExc < 0 Then XR[XSP] := (XR[XSP] And LongInt($FFFF0000)) Or ((XR[XSP] + Sz) And $FFFF);
  End;
  XPop := V;
End;

{ lecture de la pile sans la depiler (decalage D) }
Function XPeek(D, Sz : LongInt) : LongInt;
Var A : LongInt;
Begin
  If XSs32 Then A := XR[XSP] + D Else A := (XR[XSP] + D) And $FFFF;
  If Sz = 4 Then XPeek := XLRdL(XBase[XSS] + A) Else XPeek := XLRdW(XBase[XSS] + A);
End;

{ --- descripteurs --- }
Var
  XDLo, XDHi : LongInt;             { dernier descripteur lu }

{ lit le descripteur du selecteur (GDT ou LDT) ; faux s'il est hors de
  la table }
Function XDescRead(Sel : LongInt) : Boolean;
Var B, L, I : LongInt;
Begin
  XDescRead := False;
  I := Sel And $FFF8;
  If (Sel And 4) <> 0 Then Begin B := XLdtBase; L := XLdtLim; End
  Else Begin B := XGdtBase; L := XGdtLim; End;
  If I + 7 > L Then Exit;
  XSysAcc := True;
  XDLo := XLRdL(B + I);
  XDHi := XLRdL(B + I + 4);
  XSysAcc := False;
  If XExc >= 0 Then Exit;
  XDescRead := True;
End;

Procedure XDescWriteHi(Sel, Hi : LongInt);
Var B : LongInt;
Begin
  If (Sel And 4) <> 0 Then B := XLdtBase Else B := XGdtBase;
  XSysAcc := True;
  XLWrL(B + (Sel And $FFF8) + 4, Hi);
  XSysAcc := False;
End;

Function XDBase(Lo, Hi : LongInt) : LongInt;
Begin
  XDBase := ((Lo Shr 16) And $FFFF) Or ((Hi And $FF) Shl 16) Or (Hi And LongInt($FF000000));
End;

Function XDLimit(Lo, Hi : LongInt) : LongInt;
Var L : LongInt;
Begin
  L := (Lo And $FFFF) Or (Hi And $F0000);
  If (Hi And $800000) <> 0 Then L := (L Shl 12) Or $FFF;
  XDLimit := L;
End;

Function XDAtt(Hi : LongInt) : LongInt;
Begin
  XDAtt := ((Hi Shr 8) And $FF) Or ((Hi Shr 12) And $F00);
End;

Procedure XSetSeg(S, Sel, Lo, Hi : LongInt);
Begin
  XSel[S] := Sel And $FFFF;
  XBase[S] := XDBase(Lo, Hi);
  XLim[S] := XDLimit(Lo, Hi);
  XAtt[S] := XDAtt(Hi);
  If (S = XCS) Or (S = XSS) Then XModes;
End;

{ segment en mode reel / V86 }
Procedure XSetReal(S, Sel : LongInt);
Begin
  XSel[S] := Sel And $FFFF;
  XBase[S] := (Sel And $FFFF) Shl 4;
  If XV86 Then
  Begin
    XLim[S] := $FFFF;
    If S = XCS Then XAtt[S] := $FB Else XAtt[S] := $F3;
  End;
  If (S = XCS) Or (S = XSS) Then XModes;
End;

{ chargement d'un registre de segment de donnees ou de pile (MOV, POP,
  LDS...) ; faux si une faute est posee }
Function XLoadSeg(S, Sel : LongInt) : Boolean;
Var Dpl, Rpl, Ty : LongInt;
Begin
  XLoadSeg := False;
  Sel := Sel And $FFFF;
  If Not XPM Or XV86 Then
  Begin
    XSetReal(S, Sel);
    XLoadSeg := True;
    Exit;
  End;
  If (Sel And $FFFC) = 0 Then
  Begin
    If S = XSS Then Begin XFault(13, 0); Exit; End;
    XSel[S] := Sel; XBase[S] := 0; XLim[S] := 0; XAtt[S] := 0;
    XLoadSeg := True;
    Exit;
  End;
  If Not XDescRead(Sel) Then
  Begin
    XFault(13, Sel And $FFFC);
    Exit;
  End;
  Ty := (XDHi Shr 8) And $1F;
  Dpl := (XDHi Shr 13) And 3; Rpl := Sel And 3;
  If S = XSS Then
  Begin
    { donnees inscriptibles, RPL = DPL = CPL }
    If ((Ty And $1A) <> $12) Or (Rpl <> XCpl) Or (Dpl <> XCpl) Then
    Begin
      XFault(13, Sel And $FFFC);
      Exit;
    End;
    If (XDHi And $8000) = 0 Then Begin XFault(12, Sel And $FFFC); Exit; End;
  End
  Else
  Begin
    { donnees, ou code lisible }
    If ((Ty And $10) = 0) Or ((Ty And $1A) = $18) Then
    Begin
      XFault(13, Sel And $FFFC);
      Exit;
    End;
    { donnees ou code non conforme : DPL >= CPL et RPL }
    If ((Ty And $1C) <> $1C) And ((Dpl < XCpl) Or (Dpl < Rpl)) Then
    Begin
      XFault(13, Sel And $FFFC);
      Exit;
    End;
    If (XDHi And $8000) = 0 Then Begin XFault(11, Sel And $FFFC); Exit; End;
  End;
  { bit A (accede) }
  If (XDHi And $100) = 0 Then
  Begin
    XDHi := XDHi Or $100;
    XDescWriteHi(Sel, XDHi);
  End;
  XSetSeg(S, Sel, XDLo, XDHi);
  XLoadSeg := XExc < 0;
End;

{ CS charge pour un transfert (descripteur deja lu dans XDLo/XDHi) }
Procedure XSetCS(Sel, NewCpl : LongInt);
Begin
  If (XDHi And $100) = 0 Then
  Begin
    XDHi := XDHi Or $100;
    XDescWriteHi(Sel, XDHi);
  End;
  XSetSeg(XCS, (Sel And $FFFC) Or NewCpl, XDLo, XDHi);
  XCpl := NewCpl;
  XModes;
End;

{ segments de donnees inaccessibles au nouveau CPL : nuls }
Procedure XNullOuter;
Var S, Dpl, Ty : LongInt;
Begin
  For S := 0 To 5 Do
    If (S <> XCS) And (S <> XSS) Then
    Begin
      Ty := XAtt[S] And $1F;
      Dpl := (XAtt[S] Shr 5) And 3;
      If ((XSel[S] And $FFFC) <> 0) And (((Ty And $18) = $10) Or ((Ty And $1C) = $18)) And (Dpl < XCpl) Then
      Begin
        XSel[S] := 0; XBase[S] := 0; XLim[S] := 0; XAtt[S] := 0;
      End;
    End;
End;

{ pile du niveau Dpl dans la TSS courante }
Procedure XTssStack(Dpl : LongInt; Var Ss, Esp : LongInt);
Begin
  XSysAcc := True;
  If (XTrAtt And 8) <> 0 Then
  Begin
    Esp := XLRdL(XTrBase + 4 + Dpl * 8);
    Ss := XLRdW(XTrBase + 8 + Dpl * 8);
  End
  Else
  Begin
    Esp := XLRdW(XTrBase + 2 + Dpl * 4);
    Ss := XLRdW(XTrBase + 4 + Dpl * 4);
  End;
  XSysAcc := False;
End;

{ charge SS pour un changement de niveau (pile de la TSS ou de l'IRET) }
Function XLoadSSFor(Sel, Cpl : LongInt) : Boolean;
Var Ty, Dpl : LongInt;
Begin
  XLoadSSFor := False;
  If (Sel And $FFFC) = 0 Then Begin XFault(10, 0); Exit; End;
  If Not XDescRead(Sel) Then Begin XFault(10, Sel And $FFFC); Exit; End;
  Ty := (XDHi Shr 8) And $1F;
  Dpl := (XDHi Shr 13) And 3;
  If ((Ty And $1A) <> $12) Or (Dpl <> Cpl) Or ((Sel And 3) <> Cpl) Then
  Begin
    XFault(10, Sel And $FFFC);
    Exit;
  End;
  If (XDHi And $8000) = 0 Then Begin XFault(12, Sel And $FFFC); Exit; End;
  If (XDHi And $100) = 0 Then
  Begin
    XDHi := XDHi Or $100;
    XDescWriteHi(Sel, XDHi);
  End;
  XSetSeg(XSS, Sel, XDLo, XDHi);
  XLoadSSFor := True;
End;

{ --- changement de tache (TSS de 32 bits ; 16 bits : registres de base) --- }
Function XTaskSwitch(Sel, Kind : LongInt) : Boolean;
{ Kind : 0 JMP, 1 CALL / interruption, 2 IRET }
Var Lo, Hi, NB, NL, OB, Ty, Ft, K, NCs, NSs, NEip, NFl, Ldt, Cr3, Sg : LongInt; Is32 : Boolean;
    Segs : Array[0..5] Of LongInt;
Begin
  XTaskSwitch := False;
  If Not XDescRead(Sel) Then Begin XFault(13, Sel And $FFFC); Exit; End;
  Lo := XDLo; Hi := XDHi;
  Ty := (Hi Shr 8) And $1F;
  If (Ty <> 1) And (Ty <> 3) And (Ty <> 9) And (Ty <> $B) Then Begin XFault(13, Sel And $FFFC); Exit; End;
  If (Hi And $8000) = 0 Then Begin XFault(11, Sel And $FFFC); Exit; End;
  NB := XDBase(Lo, Hi); NL := XDLimit(Lo, Hi);
  Is32 := (Ty And 8) <> 0;
  If (Is32 And (NL < $67)) Or (Not Is32 And (NL < $2B)) Then Begin XFault(10, Sel And $FFFC); Exit; End;
  XFlagsSync;
  Ft := XFl;
  If Kind = 2 Then Ft := Ft And Not FL_NT;
  { etat courant -> ancienne TSS }
  OB := XTrBase;
  XSysAcc := True;
  If (XTrAtt And 8) <> 0 Then
  Begin
    XLWrL(OB + $20, XIp); XLWrL(OB + $24, Ft);
    For K := 0 To 7 Do XLWrL(OB + $28 + K * 4, XR[K]);
    For K := 0 To 5 Do XLWrW(OB + $48 + K * 4, XSel[K]);
  End
  Else
  Begin
    XLWrW(OB + $0E, XIp); XLWrW(OB + $10, Ft);
    For K := 0 To 7 Do XLWrW(OB + $12 + K * 2, XR[K]);
    For K := 0 To 3 Do XLWrW(OB + $22 + K * 2, XSel[K]);
  End;
  XSysAcc := False;
  If XExc >= 0 Then Exit;
  { occupation : ancienne libre (JMP, IRET), nouvelle occupee }
  If (Kind = 0) Or (Kind = 2) Then
    If XDescRead(XTrSel) Then XDescWriteHi(XTrSel, XDHi And Not $200);
  If Kind = 1 Then
  Begin
    XSysAcc := True;
    XLWrW(NB, XTrSel);
    XSysAcc := False;
  End;
  If Kind <> 2 Then
  Begin
    Hi := Hi Or $200;
    XDescWriteHi(Sel, Hi);
  End;
  { nouvelle TSS -> etat }
  XSysAcc := True;
  If Is32 Then
  Begin
    Cr3 := XLRdL(NB + $1C);
    NEip := XLRdL(NB + $20); NFl := XLRdL(NB + $24);
    For K := 0 To 7 Do XR[K] := XLRdL(NB + $28 + K * 4);
    For K := 0 To 5 Do Segs[K] := XLRdW(NB + $48 + K * 4);
    Ldt := XLRdW(NB + $60);
  End
  Else
  Begin
    Cr3 := XCr3;
    NEip := XLRdW(NB + $0E); NFl := XLRdW(NB + $10) Or (XFl And LongInt($FFFF0000));
    For K := 0 To 7 Do XR[K] := (XR[K] And LongInt($FFFF0000)) Or XLRdW(NB + $12 + K * 2);
    For K := 0 To 3 Do Segs[K] := XLRdW(NB + $22 + K * 2);
    Segs[4] := 0; Segs[5] := 0;
    Ldt := XLRdW(NB + $2A);
  End;
  XSysAcc := False;
  If XExc >= 0 Then Exit;
  If Kind = 1 Then NFl := NFl Or FL_NT;
  XTrSel := Sel; XTrBase := NB; XTrLim := NL; XTrAtt := XDAtt(Hi);
  XCr0 := XCr0 Or 8;                            { TS }
  If Is32 And (Cr3 <> XCr3) And XPG Then
  Begin
    XCr3 := Cr3;
    XTlbFlush;
  End
  Else If Is32 Then XCr3 := Cr3;
  XLOp := 0;
  XFl := (NFl And $3F7FD7) Or 2;
  XIp := NEip;
  XModes;
  { LDT }
  If (Ldt And $FFFC) = 0 Then Begin XLdtSel := 0; XLdtBase := 0; XLdtLim := 0; End
  Else
  Begin
    If (Ldt And 4) <> 0 Then Begin XFault(10, Ldt And $FFFC); Exit; End;
    If Not XDescRead(Ldt) Or (((XDHi Shr 8) And $1F) <> 2) Then Begin XFault(10, Ldt And $FFFC); Exit; End;
    XLdtSel := Ldt; XLdtBase := XDBase(XDLo, XDHi); XLdtLim := XDLimit(XDLo, XDHi);
  End;
  { segments : V86 ou mode protege }
  If (XFl And FL_VM) <> 0 Then
  Begin
    XCpl := 3;
    XModes;
    For K := 0 To 5 Do XSetReal(K, Segs[K]);
  End
  Else
  Begin
    NCs := Segs[XCS];
    XCpl := NCs And 3;
    If Not XDescRead(NCs) Then Begin XFault(10, NCs And $FFFC); Exit; End;
    XSetSeg(XCS, NCs, XDLo, XDHi);
    NSs := Segs[XSS];
    If Not XLoadSSFor(NSs, XCpl) Then Exit;
    For K := 0 To 5 Do
      If (K <> XCS) And (K <> XSS) Then
      Begin
        Sg := Segs[K];
        If Not XLoadSeg(K, Sg) Then Exit;
      End;
  End;
  XModes;
  XTaskSwitch := True;
End;

{ --- livraison d'une interruption ou d'une exception ---
  Kind : 0 materielle (externe), 1 INT n / INT3 / INTO (logicielle),
  2 exception du processeur }
Function XDeliver(Vec, Kind, Err : LongInt; HasErr : Boolean) : Boolean;
Var Lo, Hi, Ty, Dpl, Sel, Ofs, NCpl, Ss, Esp, OSs, OEsp, Fl, Sz, Ext, CDpl : LongInt;
    FromV86, Gate32 : Boolean;
Begin
  XDeliver := False;
  XFlagsSync;
  If Not XPM Then
  Begin
    { mode reel : table des vecteurs }
    XPush(XFl And $FFFF, 2);
    XPush(XSel[XCS], 2);
    XPush(XIp And $FFFF, 2);
    If XExc >= 0 Then Exit;
    XFl := XFl And Not (FL_IF Or FL_TF Or FL_AC);
    Ofs := XLRdW(Vec * 4);
    Sel := XLRdW(Vec * 4 + 2);
    XSetReal(XCS, Sel);
    XIp := Ofs;
    XDeliver := True;
    Exit;
  End;
  If Kind = 0 Then Ext := 1 Else Ext := 0;
  If Vec * 8 + 7 > XIdtLim Then Begin XFault(13, Vec * 8 + 2 + Ext); Exit; End;
  XSysAcc := True;
  Lo := XLRdL(XIdtBase + Vec * 8);
  Hi := XLRdL(XIdtBase + Vec * 8 + 4);
  XSysAcc := False;
  If XExc >= 0 Then Exit;
  Ty := (Hi Shr 8) And $1F;
  Dpl := (Hi Shr 13) And 3;
  If (Ty <> 5) And (Ty <> 6) And (Ty <> 7) And (Ty <> $E) And (Ty <> $F) Then
  Begin
    XFault(13, Vec * 8 + 2 + Ext);
    Exit;
  End;
  { INT n : DPL de la porte >= CPL (V86 : IOPL deja verifie) }
  If (Kind = 1) And (Dpl < XCpl) Then Begin XFault(13, Vec * 8 + 2); Exit; End;
  If (Hi And $8000) = 0 Then Begin XFault(11, Vec * 8 + 2 + Ext); Exit; End;
  If Ty = 5 Then
  Begin
    { porte de tache }
    Sel := (Lo Shr 16) And $FFFF;
    If Not XTaskSwitch(Sel, 1) Then Exit;
    If HasErr Then
    Begin
      If XSs32 Then XPush(Err, 4) Else XPush(Err, 2);
    End;
    XDeliver := XExc < 0;
    Exit;
  End;
  Gate32 := (Ty And 8) <> 0;
  If Gate32 Then Sz := 4 Else Sz := 2;
  Sel := (Lo Shr 16) And $FFFF;
  Ofs := (Lo And $FFFF);
  If Gate32 Then Ofs := Ofs Or (Hi And LongInt($FFFF0000));
  If (Sel And $FFFC) = 0 Then Begin XFault(13, Ext); Exit; End;
  If Not XDescRead(Sel) Then Begin XFault(13, (Sel And $FFFC) + Ext); Exit; End;
  If ((XDHi Shr 11) And 3) <> 3 Then Begin XFault(13, (Sel And $FFFC) + Ext); Exit; End;  { pas du code }
  CDpl := (XDHi Shr 13) And 3;
  If CDpl > XCpl Then Begin XFault(13, (Sel And $FFFC) + Ext); Exit; End;
  If (XDHi And $8000) = 0 Then Begin XFault(11, (Sel And $FFFC) + Ext); Exit; End;
  FromV86 := XV86;
  Fl := XFl;
  If ((XDHi And $400) = 0) And (CDpl < XCpl) Then
  Begin
    { niveau plus privilegie : pile de la TSS }
    NCpl := CDpl;
    If FromV86 And (NCpl <> 0) Then Begin XFault(13, (Sel And $FFFC) + Ext); Exit; End;
    Lo := XDLo; Hi := XDHi;
    XTssStack(NCpl, Ss, Esp);
    If XExc >= 0 Then Exit;
    OSs := XSel[XSS]; OEsp := XR[XSP];
    If FromV86 Then
    Begin
      XFl := XFl And Not FL_VM;
      XModes;
    End;
    XCpl := NCpl;
    If Not XLoadSSFor(Ss, NCpl) Then Exit;
    XR[XSP] := Esp;
    XModes;
    If FromV86 Then
    Begin
      XPush(XSel[XGS], Sz); XPush(XSel[XFS], Sz); XPush(XSel[XDS], Sz); XPush(XSel[XES], Sz);
    End;
    XPush(OSs, Sz); XPush(OEsp, Sz);
    XPush(Fl, Sz); XPush(XSel[XCS], Sz); XPush(XIp, Sz);
    If HasErr Then XPush(Err, Sz);
    If XExc >= 0 Then Exit;
    XDLo := Lo; XDHi := Hi;
    XSetCS(Sel, NCpl);
    If FromV86 Then
      For Ty := 0 To 5 Do
        If (Ty <> XCS) And (Ty <> XSS) Then
        Begin
          XSel[Ty] := 0; XBase[Ty] := 0; XLim[Ty] := 0; XAtt[Ty] := 0;
        End;
  End
  Else
  Begin
    If FromV86 Then Begin XFault(13, (Sel And $FFFC) + Ext); Exit; End;
    Lo := XDLo; Hi := XDHi;
    XPush(Fl, Sz); XPush(XSel[XCS], Sz); XPush(XIp, Sz);
    If HasErr Then XPush(Err, Sz);
    If XExc >= 0 Then Exit;
    XDLo := Lo; XDHi := Hi;
    XSetCS(Sel, XCpl);
  End;
  XIp := Ofs;
  If Not Gate32 Then XIp := XIp And $FFFF;
  XFl := XFl And Not (FL_TF Or FL_NT Or FL_RF Or FL_VM);
  If (Ty And 1) = 0 Then XFl := XFl And Not FL_IF;
  XModes;
  XDeliver := True;
End;

{ --- droits d'E/S : IOPL, carte des ports de la TSS --- }
Function XIoOk(Port, Sz : LongInt) : Boolean;
Var Iom, W, K : LongInt;
Begin
  XIoOk := True;
  If Not XPM Then Exit;
  If Not XV86 And (XCpl <= ((XFl Shr 12) And 3)) Then Exit;
  XIoOk := False;
  If ((XTrAtt And $1F) <> 9) And ((XTrAtt And $1F) <> $B) Then Exit;
  If XTrLim < $67 Then Exit;
  XSysAcc := True;
  Iom := XLRdW(XTrBase + $66);
  If Iom + (Port Shr 3) + 1 > XTrLim Then Begin XSysAcc := False; Exit; End;
  W := XLRdW(XTrBase + Iom + (Port Shr 3));
  XSysAcc := False;
  For K := 0 To Sz - 1 Do
    If ((W Shr ((Port And 7) + K)) And 1) <> 0 Then Exit;
  XIoOk := True;
End;

{ --- transferts lointains --- }
{ saut lointain (JMP ptr / JMP m) }
Procedure XFarJmp(Sel, Ofs : LongInt);
Var Ty, Dpl, Rpl, GSel, GOfs : LongInt;
Begin
  Sel := Sel And $FFFF;
  If Not XPM Or XV86 Then
  Begin
    XSetReal(XCS, Sel);
    XIp := Ofs;
    Exit;
  End;
  If (Sel And $FFFC) = 0 Then Begin XFault(13, 0); Exit; End;
  If Not XDescRead(Sel) Then Begin XFault(13, Sel And $FFFC); Exit; End;
  Ty := (XDHi Shr 8) And $1F; Dpl := (XDHi Shr 13) And 3; Rpl := Sel And 3;
  If (Ty And $18) = $18 Then
  Begin
    { code : conforme (DPL <= CPL) ou non (RPL <= CPL, DPL = CPL) }
    If (Ty And 4) <> 0 Then
    Begin
      If Dpl > XCpl Then Begin XFault(13, Sel And $FFFC); Exit; End;
    End
    Else If (Rpl > XCpl) Or (Dpl <> XCpl) Then Begin XFault(13, Sel And $FFFC); Exit; End;
    If (XDHi And $8000) = 0 Then Begin XFault(11, Sel And $FFFC); Exit; End;
    XSetCS(Sel, XCpl);
    XIp := Ofs;
    Exit;
  End;
  Case Ty Of
    4, $C :
      Begin
        { porte d'appel : meme niveau seulement }
        If (Dpl < XCpl) Or (Dpl < Rpl) Then Begin XFault(13, Sel And $FFFC); Exit; End;
        If (XDHi And $8000) = 0 Then Begin XFault(11, Sel And $FFFC); Exit; End;
        GSel := (XDLo Shr 16) And $FFFF;
        GOfs := XDLo And $FFFF;
        If Ty = $C Then GOfs := GOfs Or (XDHi And LongInt($FFFF0000));
        If Not XDescRead(GSel) Then Begin XFault(13, GSel And $FFFC); Exit; End;
        If ((XDHi Shr 11) And 3) <> 3 Then Begin XFault(13, GSel And $FFFC); Exit; End;
        If (XDHi And $8000) = 0 Then Begin XFault(11, GSel And $FFFC); Exit; End;
        XSetCS(GSel, XCpl);
        XIp := GOfs;
      End;
    5 : Begin
          If Not XTaskSwitch((XDLo Shr 16) And $FFFF, 0) Then ;
        End;
    1, 9 : If Not XTaskSwitch(Sel, 0) Then ;
  Else
    XFault(13, Sel And $FFFC);
  End;
End;

{ appel lointain (CALL ptr / CALL m) ; Sz : 2 ou 4 }
Procedure XFarCall(Sel, Ofs, Sz : LongInt);
Var Ty, Dpl, Rpl, GSel, GOfs, Cnt, NCpl, Ss, Esp, OSs, OEsp, OBase, K, Gs_ : LongInt;
    Par : Array[0..31] Of LongInt;
Begin
  Sel := Sel And $FFFF;
  If Not XPM Or XV86 Then
  Begin
    XPush(XSel[XCS], Sz);
    XPush(XIp, Sz);
    If XExc >= 0 Then Exit;
    XSetReal(XCS, Sel);
    XIp := Ofs;
    Exit;
  End;
  If (Sel And $FFFC) = 0 Then Begin XFault(13, 0); Exit; End;
  If Not XDescRead(Sel) Then Begin XFault(13, Sel And $FFFC); Exit; End;
  Ty := (XDHi Shr 8) And $1F; Dpl := (XDHi Shr 13) And 3; Rpl := Sel And 3;
  If (Ty And $18) = $18 Then
  Begin
    If (Ty And 4) <> 0 Then
    Begin
      If Dpl > XCpl Then Begin XFault(13, Sel And $FFFC); Exit; End;
    End
    Else If (Rpl > XCpl) Or (Dpl <> XCpl) Then Begin XFault(13, Sel And $FFFC); Exit; End;
    If (XDHi And $8000) = 0 Then Begin XFault(11, Sel And $FFFC); Exit; End;
    GSel := XDLo; Gs_ := XDHi;
    XPush(XSel[XCS], Sz);
    XPush(XIp, Sz);
    If XExc >= 0 Then Exit;
    XDLo := GSel; XDHi := Gs_;
    XSetCS(Sel, XCpl);
    XIp := Ofs;
    Exit;
  End;
  Case Ty Of
    4, $C :
      Begin
        If (Dpl < XCpl) Or (Dpl < Rpl) Then Begin XFault(13, Sel And $FFFC); Exit; End;
        If (XDHi And $8000) = 0 Then Begin XFault(11, Sel And $FFFC); Exit; End;
        GSel := (XDLo Shr 16) And $FFFF;
        GOfs := XDLo And $FFFF;
        Cnt := XDHi And $1F;
        If Ty = $C Then Begin GOfs := GOfs Or (XDHi And LongInt($FFFF0000)); Sz := 4; End Else Sz := 2;
        If Not XDescRead(GSel) Then Begin XFault(13, GSel And $FFFC); Exit; End;
        If ((XDHi Shr 11) And 3) <> 3 Then Begin XFault(13, GSel And $FFFC); Exit; End;
        Dpl := (XDHi Shr 13) And 3;
        If Dpl > XCpl Then Begin XFault(13, GSel And $FFFC); Exit; End;
        If (XDHi And $8000) = 0 Then Begin XFault(11, GSel And $FFFC); Exit; End;
        If ((XDHi And $400) = 0) And (Dpl < XCpl) Then
        Begin
          { vers un niveau plus privilegie : nouvelle pile, parametres copies }
          NCpl := Dpl;
          GSel := GSel; K := XDLo; Gs_ := XDHi;
          OSs := XSel[XSS]; OEsp := XR[XSP]; OBase := XBase[XSS];
          For Rpl := 0 To Cnt - 1 Do
          Begin
            If XSs32 Then K := OEsp + Rpl * Sz Else K := (OEsp + Rpl * Sz) And $FFFF;
            If Sz = 4 Then Par[Rpl] := XLRdL(OBase + K) Else Par[Rpl] := XLRdW(OBase + K);
          End;
          If XExc >= 0 Then Exit;
          XTssStack(NCpl, Ss, Esp);
          If XExc >= 0 Then Exit;
          XCpl := NCpl;
          If Not XLoadSSFor(Ss, NCpl) Then Exit;
          XR[XSP] := Esp;
          XModes;
          XPush(OSs, Sz); XPush(OEsp, Sz);
          For Rpl := Cnt - 1 DownTo 0 Do XPush(Par[Rpl], Sz);
          XPush(XSel[XCS], Sz); XPush(XIp, Sz);
          If XExc >= 0 Then Exit;
          XDLo := K; XDHi := Gs_;
          XSetCS(GSel, NCpl);
        End
        Else
        Begin
          K := XDLo; Gs_ := XDHi;
          XPush(XSel[XCS], Sz); XPush(XIp, Sz);
          If XExc >= 0 Then Exit;
          XDLo := K; XDHi := Gs_;
          XSetCS(GSel, XCpl);
        End;
        XIp := GOfs;
      End;
    5 : If Not XTaskSwitch((XDLo Shr 16) And $FFFF, 1) Then ;
    1, 9 : If Not XTaskSwitch(Sel, 1) Then ;
  Else
    XFault(13, Sel And $FFFC);
  End;
End;

{ RETF [n] ; Sz : 2 ou 4 }
Procedure XFarRet(Sz, N : LongInt);
Var Ofs, Sel, Rpl, Ty, Dpl, Ss, Esp, Lo, Hi : LongInt;
Begin
  If Not XPM Or XV86 Then
  Begin
    Ofs := XPeek(0, Sz); Sel := XPeek(Sz, Sz);
    If XExc >= 0 Then Exit;
    If XSs32 Then XR[XSP] := XR[XSP] + 2 * Sz + N
    Else XR[XSP] := (XR[XSP] And LongInt($FFFF0000)) Or ((XR[XSP] + 2 * Sz + N) And $FFFF);
    XSetReal(XCS, Sel);
    If Sz = 2 Then XIp := Ofs And $FFFF Else XIp := Ofs;
    Exit;
  End;
  Ofs := XPeek(0, Sz); Sel := XPeek(Sz, Sz) And $FFFF;
  If XExc >= 0 Then Exit;
  Rpl := Sel And 3;
  If Rpl < XCpl Then Begin XFault(13, Sel And $FFFC); Exit; End;
  If (Sel And $FFFC) = 0 Then Begin XFault(13, 0); Exit; End;
  If Not XDescRead(Sel) Then Begin XFault(13, Sel And $FFFC); Exit; End;
  Ty := (XDHi Shr 8) And $1F; Dpl := (XDHi Shr 13) And 3;
  If (Ty And $18) <> $18 Then Begin XFault(13, Sel And $FFFC); Exit; End;
  If ((Ty And 4) <> 0) And (Dpl > Rpl) Then Begin XFault(13, Sel And $FFFC); Exit; End;
  If ((Ty And 4) = 0) And (Dpl <> Rpl) Then Begin XFault(13, Sel And $FFFC); Exit; End;
  If (XDHi And $8000) = 0 Then Begin XFault(11, Sel And $FFFC); Exit; End;
  Lo := XDLo; Hi := XDHi;
  If Rpl > XCpl Then
  Begin
    { retour vers un niveau moins privilegie : SS:ESP depiles }
    Esp := XPeek(2 * Sz + N, Sz); Ss := XPeek(3 * Sz + N, Sz) And $FFFF;
    If XExc >= 0 Then Exit;
    XDLo := Lo; XDHi := Hi;
    XSetCS(Sel, Rpl);
    If Not XLoadSSFor(Ss, Rpl) Then Exit;
    If Sz = 2 Then XR[XSP] := (XR[XSP] And LongInt($FFFF0000)) Or (Esp And $FFFF) Else XR[XSP] := Esp;
    If XSs32 Then XR[XSP] := Esp + N Else XR[XSP] := (XR[XSP] And LongInt($FFFF0000)) Or ((Esp + N) And $FFFF);
    XNullOuter;
  End
  Else
  Begin
    If XSs32 Then XR[XSP] := XR[XSP] + 2 * Sz + N
    Else XR[XSP] := (XR[XSP] And LongInt($FFFF0000)) Or ((XR[XSP] + 2 * Sz + N) And $FFFF);
    XDLo := Lo; XDHi := Hi;
    XSetCS(Sel, XCpl);
  End;
  If Sz = 2 Then XIp := Ofs And $FFFF Else XIp := Ofs;
End;

{ IRET ; Sz : 2 ou 4 }
Procedure XIret(Sz : LongInt);
Var Ofs, Sel, Fl, Rpl, Ty, Dpl, Ss, Esp, Lo, Hi, Msk, K, Iopl : LongInt; Sg : Array[0..3] Of LongInt;
Begin
  XFlagsSync;
  If Not XPM Then
  Begin
    Ofs := XPeek(0, Sz); Sel := XPeek(Sz, Sz); Fl := XPeek(2 * Sz, Sz);
    If XExc >= 0 Then Exit;
    If XSs32 Then XR[XSP] := XR[XSP] + 3 * Sz
    Else XR[XSP] := (XR[XSP] And LongInt($FFFF0000)) Or ((XR[XSP] + 3 * Sz) And $FFFF);
    XSetReal(XCS, Sel);
    If Sz = 2 Then
    Begin
      XIp := Ofs And $FFFF;
      XFl := (XFl And LongInt($FFFF0000)) Or (Fl And $7FD5) Or 2;
    End
    Else
    Begin
      XIp := Ofs;
      XFl := (Fl And $257FD5) Or (XFl And $1A0000) Or 2;
    End;
    XLOp := 0;
    Exit;
  End;
  If XV86 Then
  Begin
    { V86 : IOPL 3 exige (sinon le moniteur traite l'instruction) }
    If ((XFl Shr 12) And 3) <> 3 Then Begin XFault(13, 0); Exit; End;
    Ofs := XPeek(0, Sz); Sel := XPeek(Sz, Sz); Fl := XPeek(2 * Sz, Sz);
    If XExc >= 0 Then Exit;
    XR[XSP] := (XR[XSP] And LongInt($FFFF0000)) Or ((XR[XSP] + 3 * Sz) And $FFFF);
    XSetReal(XCS, Sel);
    If Sz = 2 Then
    Begin
      XIp := Ofs And $FFFF;
      XFl := (XFl And LongInt($FFFF3000)) Or (Fl And $4FD5) Or 2;
    End
    Else
    Begin
      XIp := Ofs;
      XFl := (XFl And $1B3000) Or (Fl And $244FD5) Or 2;
    End;
    XLOp := 0;
    Exit;
  End;
  If (XFl And FL_NT) <> 0 Then
  Begin
    { retour de tache imbriquee : lien de la TSS }
    XSysAcc := True;
    Sel := XLRdW(XTrBase);
    XSysAcc := False;
    If XTaskSwitch(Sel, 2) Then ;
    Exit;
  End;
  Ofs := XPeek(0, Sz); Sel := XPeek(Sz, Sz) And $FFFF; Fl := XPeek(2 * Sz, Sz);
  If XExc >= 0 Then Exit;
  If Sz = 2 Then Fl := (Fl And $FFFF) Or (XFl And LongInt($FFFF0000));
  If ((Fl And FL_VM) <> 0) And (XCpl = 0) And (Sz = 4) Then
  Begin
    { retour en mode V86 }
    Esp := XPeek(12, 4); Ss := XPeek(16, 4);
    For K := 0 To 3 Do Sg[K] := XPeek(20 + K * 4, 4);
    If XExc >= 0 Then Exit;
    XFl := (Fl And $3F7FD5) Or 2;
    XLOp := 0;
    XCpl := 3;
    XModes;
    XSetReal(XCS, Sel);
    XSetReal(XSS, Ss);
    XSetReal(XES, Sg[0]); XSetReal(XDS, Sg[1]); XSetReal(XFS, Sg[2]); XSetReal(XGS, Sg[3]);
    XR[XSP] := Esp;
    XIp := Ofs And $FFFF;
    XModes;
    Exit;
  End;
  Rpl := Sel And 3;
  If Rpl < XCpl Then Begin XFault(13, Sel And $FFFC); Exit; End;
  If (Sel And $FFFC) = 0 Then Begin XFault(13, 0); Exit; End;
  If Not XDescRead(Sel) Then Begin XFault(13, Sel And $FFFC); Exit; End;
  Ty := (XDHi Shr 8) And $1F; Dpl := (XDHi Shr 13) And 3;
  If (Ty And $18) <> $18 Then Begin XFault(13, Sel And $FFFC); Exit; End;
  If ((Ty And 4) <> 0) And (Dpl > Rpl) Then Begin XFault(13, Sel And $FFFC); Exit; End;
  If ((Ty And 4) = 0) And (Dpl <> Rpl) Then Begin XFault(13, Sel And $FFFC); Exit; End;
  If (XDHi And $8000) = 0 Then Begin XFault(11, Sel And $FFFC); Exit; End;
  Lo := XDLo; Hi := XDHi;
  { drapeaux modifiables selon le niveau }
  Iopl := (XFl Shr 12) And 3;
  Msk := FL_ARITH Or FL_TF Or FL_DF Or FL_NT Or FL_RF Or FL_AC Or FL_ID;
  If XCpl <= Iopl Then Msk := Msk Or FL_IF;
  If XCpl = 0 Then Msk := Msk Or FL_IOPL Or $180000;
  If Sz = 2 Then Msk := Msk And $FFFF;
  If Rpl > XCpl Then
  Begin
    Esp := XPeek(3 * Sz, Sz); Ss := XPeek(4 * Sz, Sz) And $FFFF;
    If XExc >= 0 Then Exit;
    XFl := (XFl And Not Msk) Or (Fl And Msk) Or 2;
    XLOp := 0;
    XDLo := Lo; XDHi := Hi;
    XSetCS(Sel, Rpl);
    If Not XLoadSSFor(Ss, Rpl) Then Exit;
    If Sz = 2 Then XR[XSP] := (XR[XSP] And LongInt($FFFF0000)) Or (Esp And $FFFF) Else XR[XSP] := Esp;
    XNullOuter;
  End
  Else
  Begin
    If XSs32 Then XR[XSP] := XR[XSP] + 3 * Sz
    Else XR[XSP] := (XR[XSP] And LongInt($FFFF0000)) Or ((XR[XSP] + 3 * Sz) And $FFFF);
    XFl := (XFl And Not Msk) Or (Fl And Msk) Or 2;
    XLOp := 0;
    XDLo := Lo; XDHi := Hi;
    XSetCS(Sel, XCpl);
  End;
  If Sz = 2 Then XIp := Ofs And $FFFF Else XIp := Ofs;
  XModes;
End;
