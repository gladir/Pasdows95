{ ==================================================================== }
{ Emulateur x86 (TOOLS/X86) - x0 : etat du processeur, memoire         }
{ ==================================================================== }
{ Processeur 80486/Pentium emule en Pascal pour Virtualisation (moteur
  logiciel de VIRTUAL.EXE : Windows 95 a 11, Pasdows). L'hote fournit la memoire physique de l'invite (un
  bloc contigu XMem de XMemSize octets) et les crochets XHost* (ports
  d'E/S, fenetre VGA A0000h-AFFFFh des modes planaires). Les sorties vers
  l'hote ont les codes de KrnVirt (VXE_*) et le cadre des registres de
  VIRTUAL.EXE (voir x5_run.pas).

  Registres generaux dans l'ordre du codage x86 : 0 EAX, 1 ECX, 2 EDX,
  3 EBX, 4 ESP, 5 EBP, 6 ESI, 7 EDI. Segments : 0 ES, 1 CS, 2 SS, 3 DS,
  4 FS, 5 GS. Cache de segment : base, limite, attributs (octet d'acces
  du descripteur, plus le quartet G/D/L/AVL en bits 8 a 11 : D = 400h,
  G = 800h). }

Const
  XES = 0; XCS = 1; XSS = 2; XDS = 3; XFS = 4; XGS = 5;
  XAX = 0; XCX = 1; XDX = 2; XBX = 3; XSP = 4; XBP = 5; XSI = 6; XDI = 7;
  FL_CF = $1; FL_PF = $4; FL_AF = $10; FL_ZF = $40; FL_SF = $80; FL_TF = $100;
  FL_IF = $200; FL_DF = $400; FL_OF = $800; FL_IOPL = $3000; FL_NT = $4000;
  FL_RF = $10000; FL_VM = $20000; FL_AC = $40000; FL_ID = $200000;
  FL_ARITH = $8D5;
  XA_D = $400;                      { segment de 32 bits (D/B) }
  XA_G = $800;
  { codes de sortie (KrnVirt) }
  XE_IO = 1; XE_HLT = 2; XE_INTR = 3; XE_SHUT = 4; XE_NPF = 5; XE_FAIL = 6;
  XE_EXC = 7; XE_OTHER = 8;
  XTLBN = 1024;                     { entrees du TLB (direct) }

Type
  PXB = ^Byte;
  PXW = ^Word;
  PXL = ^LongInt;
  PXD = ^Double;

Var
  XR : Array[0..7] Of LongInt;      { registres generaux }
  XIp, XFl, XCpl : LongInt;
  XSel, XBase, XLim, XAtt : Array[0..5] Of LongInt;
  XLdtSel, XLdtBase, XLdtLim : LongInt;
  XTrSel, XTrBase, XTrLim, XTrAtt : LongInt;
  XGdtBase, XGdtLim, XIdtBase, XIdtLim : LongInt;
  XCr0, XCr2, XCr3, XCr4 : LongInt;
  XDr : Array[0..7] Of LongInt;
  XTscLo, XTscHi : LongInt;         { compteur de temps (instructions) }
  XMsrSysCs, XMsrSysEsp, XMsrSysEip : LongInt;
  { memoire de l'invite }
  XMem, XMemSize : LongInt;
  XA20 : LongInt;                   { masque de l'adresse physique (A20) }
  XVgaTrap : Boolean;               { A0000h-AFFFFh servi par l'hote }
  { modes derives (mis a jour par XModes) }
  XPM, XV86, XPG, XCs32, XSs32 : Boolean;
  { exceptions de l'instruction en cours }
  XExc, XErr : LongInt;             { vecteur (-1 : aucune), code d'erreur }
  XErrOn : Boolean;
  XSysAcc : Boolean;                { acces du systeme (tables) : superviseur }
  { TLB : page lineaire -> page physique ; adresse dans l'hote si la page
    est de la memoire ordinaire (sinon 0) }
  XTlbTag, XTlbPh, XTlbHost, XTlbFl : Array[0..XTLBN - 1] Of LongInt;
  { sortie vers l'hote }
  XExit, XInfo1, XInfo2, XNext : LongInt;
  XParity : Array[0..255] Of Byte;
  XPages : LongInt;                 { compteurs }
  XInsCnt, XTlbMiss : LongInt;

{ crochets de l'hote }
Function XHostIn(Port, Sz : LongInt) : LongInt; Forward;
Procedure XHostOut(Port, Sz, V : LongInt); Forward;
Function XHostIoExit(Port : LongInt) : Boolean; Forward;
Function XHostVgaRd(A : LongInt) : LongInt; Forward;
Procedure XHostVgaWr(A, V : LongInt); Forward;

Procedure XFault(V, E : LongInt);
Begin
  If XExc >= 0 Then Exit;
  XExc := V; XErr := E; XErrOn := True;
End;

Procedure XFaultN(V : LongInt);
Begin
  If XExc >= 0 Then Exit;
  XExc := V; XErr := 0; XErrOn := False;
End;

Procedure XModes;
Begin
  XPM := (XCr0 And 1) <> 0;
  XV86 := XPM And ((XFl And FL_VM) <> 0);
  XPG := XPM And (XCr0 < 0);
  XCs32 := XPM And Not XV86 And ((XAtt[XCS] And XA_D) <> 0);
  XSs32 := XPM And Not XV86 And ((XAtt[XSS] And XA_D) <> 0);
End;

Procedure XTlbFlush;
Var K : LongInt;
Begin
  For K := 0 To XTLBN - 1 Do XTlbTag[K] := -1;
End;

{ --- memoire physique --- }
Function XPhRdB(A : LongInt) : LongInt;
Begin
  A := A And XA20;
  If (A >= 0) And (A < XMemSize) Then
  Begin
    If XVgaTrap And (A >= $A0000) And (A < $B0000) Then XPhRdB := XHostVgaRd(A)
    Else XPhRdB := PXB(XMem + A)^;
  End
  Else XPhRdB := $FF;
End;

Procedure XPhWrB(A, V : LongInt);
Begin
  A := A And XA20;
  If (A >= 0) And (A < XMemSize) Then
  Begin
    If XVgaTrap And (A >= $A0000) And (A < $B0000) Then XHostVgaWr(A, V And $FF)
    Else PXB(XMem + A)^ := V;
  End;
End;

Function XPhRdL(A : LongInt) : LongInt;
Begin
  A := A And XA20;
  If (A >= 0) And (A <= XMemSize - 4) And Not (XVgaTrap And (A >= $9FFFD) And (A < $B0000)) Then
    XPhRdL := PXL(XMem + A)^
  Else
    XPhRdL := XPhRdB(A) Or (XPhRdB(A + 1) Shl 8) Or (XPhRdB(A + 2) Shl 16) Or (XPhRdB(A + 3) Shl 24);
End;

Procedure XPhWrL(A, V : LongInt);
Begin
  A := A And XA20;
  If (A >= 0) And (A <= XMemSize - 4) And Not (XVgaTrap And (A >= $9FFFD) And (A < $B0000)) Then
    PXL(XMem + A)^ := V
  Else
  Begin
    XPhWrB(A, V); XPhWrB(A + 1, V Shr 8); XPhWrB(A + 2, V Shr 16); XPhWrB(A + 3, V Shr 24);
  End;
End;

{ adresse dans l'hote d'une page physique de memoire ordinaire, sinon 0 }
Function XHostPage(P : LongInt) : LongInt;
Begin
  XHostPage := 0;
  If (P < 0) Or (P > XMemSize - 4096) Then Exit;
  If XVgaTrap And (P >= $A0000) And (P < $B0000) Then Exit;
  XHostPage := XMem + P;
End;

{ --- pagination : parcours des tables (CR3), bits A et D, droits ;
  rend l'adresse physique de la page, ou -1 (faute #PF posee) --- }
Function XWalk(Lin : LongInt; Wr : Boolean) : LongInt;
Var Pa, Pde, Pta, Pte, Ph, Fl, Ec, I : LongInt; User, Big : Boolean;
Begin
  XWalk := -1;
  Inc(XTlbMiss);
  User := (XCpl = 3) And Not XSysAcc;
  Pa := (XCr3 And LongInt($FFFFF000)) + ((Lin Shr 22) And $3FF) * 4;
  Pde := XPhRdL(Pa);
  Ec := 0;
  If Wr Then Ec := Ec Or 2;
  If User Then Ec := Ec Or 4;
  If (Pde And 1) = 0 Then
  Begin
    XCr2 := Lin;
    XFault(14, Ec);
    Exit;
  End;
  Big := ((Pde And $80) <> 0) And ((XCr4 And $10) <> 0);
  If Big Then
  Begin
    Pte := Pde;
    Pta := -1;
    Ph := (Pde And LongInt($FFC00000)) + (Lin And $3FF000);
    Fl := Pde;
  End
  Else
  Begin
    Pta := (Pde And LongInt($FFFFF000)) + ((Lin Shr 12) And $3FF) * 4;
    Pte := XPhRdL(Pta);
    If (Pte And 1) = 0 Then
    Begin
      XCr2 := Lin;
      XFault(14, Ec);
      Exit;
    End;
    Ph := Pte And LongInt($FFFFF000);
    Fl := Pde And Pte;             { U/S et R/W : les deux niveaux }
  End;
  { droits }
  If User And ((Fl And 4) = 0) Then
  Begin
    XCr2 := Lin;
    XFault(14, Ec Or 1);
    Exit;
  End;
  If Wr And ((Fl And 2) = 0) And (User Or ((XCr0 And $10000) <> 0)) Then
  Begin
    XCr2 := Lin;
    XFault(14, Ec Or 1);
    Exit;
  End;
  { bits A (accede) et D (modifie) }
  If (Pde And $20) = 0 Then XPhWrL(Pa, Pde Or $20);
  If Big Then
  Begin
    If Wr And ((Pde And $40) = 0) Then XPhWrL(Pa, Pde Or $60);
    Pte := XPhRdL(Pa);
  End
  Else
  Begin
    I := $20;
    If Wr Then I := $60;
    If (Pte And I) <> I Then
    Begin
      Pte := Pte Or I;
      XPhWrL(Pta, Pte);
    End;
  End;
  { TLB : droits combines des deux niveaux ; ecriture permise par le TLB
    seulement si la page est deja marquee modifiee (bit D) }
  If Big Then
  Begin
    Pte := XPhRdL(Pa);
    Fl := Pte;
  End
  Else Fl := Pde And Pte;
  I := 0;
  If (Fl And 4) <> 0 Then I := I Or 1;                       { utilisateur : lecture }
  If (Pte And $40) <> 0 Then
  Begin
    If ((Fl And 4) <> 0) And ((Fl And 2) <> 0) Then I := I Or 2;     { utilisateur : ecriture }
    If ((Fl And 2) <> 0) Or ((XCr0 And $10000) = 0) Then I := I Or 4; { superviseur : ecriture }
  End;
  Fl := I;
  I := (Lin Shr 12) And (XTLBN - 1);
  XTlbTag[I] := (Lin Shr 12) And $FFFFF;
  XTlbPh[I] := Ph;
  XTlbHost[I] := XHostPage(Ph And XA20);
  XTlbFl[I] := Fl;
  XWalk := Ph;
End;

{ adresse lineaire -> physique (-1 : faute) }
Function XTrans(Lin : LongInt; Wr : Boolean) : LongInt;
Var I, F : LongInt; User : Boolean;
Begin
  If Not XPG Then
  Begin
    XTrans := Lin;
    Exit;
  End;
  I := (Lin Shr 12) And (XTLBN - 1);
  If XTlbTag[I] = ((Lin Shr 12) And $FFFFF) Then
  Begin
    F := XTlbFl[I];
    User := (XCpl = 3) And Not XSysAcc;
    If Wr Then
    Begin
      If User Then
      Begin
        If (F And 2) <> 0 Then
        Begin
          XTrans := XTlbPh[I] + (Lin And $FFF);
          Exit;
        End;
      End
      Else If (F And 4) <> 0 Then
      Begin
        XTrans := XTlbPh[I] + (Lin And $FFF);
        Exit;
      End;
    End
    Else If Not User Or ((F And 1) <> 0) Then
    Begin
      XTrans := XTlbPh[I] + (Lin And $FFF);
      Exit;
    End;
  End;
  I := XWalk(Lin, Wr);
  If I = -1 Then XTrans := -1 Else XTrans := I + (Lin And $FFF);
End;

{ --- acces lineaires --- }
Function XLRdB(Lin : LongInt) : LongInt;
Var I, H : LongInt;
Begin
  If XPG Then
  Begin
    I := (Lin Shr 12) And (XTLBN - 1);
    If (XTlbTag[I] = ((Lin Shr 12) And $FFFFF)) And ((XCpl <> 3) Or XSysAcc Or ((XTlbFl[I] And 1) <> 0)) Then
    Begin
      H := XTlbHost[I];
      If H <> 0 Then XLRdB := PXB(H + (Lin And $FFF))^
      Else XLRdB := XPhRdB(XTlbPh[I] + (Lin And $FFF));
      Exit;
    End;
    I := XTrans(Lin, False);
    If I = -1 Then XLRdB := 0 Else XLRdB := XPhRdB(I);
    Exit;
  End;
  Lin := Lin And XA20;
  If (Lin >= 0) And (Lin < XMemSize) And (Not XVgaTrap Or (Lin < $A0000) Or (Lin >= $B0000)) Then XLRdB := PXB(XMem + Lin)^
  Else XLRdB := XPhRdB(Lin);
End;

Procedure XLWrB(Lin, V : LongInt);
Var I, H : LongInt;
Begin
  If XPG Then
  Begin
    I := (Lin Shr 12) And (XTLBN - 1);
    If XTlbTag[I] = ((Lin Shr 12) And $FFFFF) Then
    Begin
      H := XTlbFl[I];
      If ((XCpl = 3) And Not XSysAcc And ((H And 2) <> 0)) Or (((XCpl <> 3) Or XSysAcc) And ((H And 4) <> 0)) Then
      Begin
        H := XTlbHost[I];
        If H <> 0 Then PXB(H + (Lin And $FFF))^ := V
        Else XPhWrB(XTlbPh[I] + (Lin And $FFF), V);
        Exit;
      End;
    End;
    I := XTrans(Lin, True);
    If I <> -1 Then XPhWrB(I, V);
    Exit;
  End;
  Lin := Lin And XA20;
  If (Lin >= 0) And (Lin < XMemSize) And (Not XVgaTrap Or (Lin < $A0000) Or (Lin >= $B0000)) Then PXB(XMem + Lin)^ := V
  Else XPhWrB(Lin, V);
End;

Function XLRdW(Lin : LongInt) : LongInt;
Var I, H : LongInt;
Begin
  If (Lin And $FFF) = $FFF Then
  Begin
    I := XLRdB(Lin);
    If XExc >= 0 Then Begin XLRdW := 0; Exit; End;
    XLRdW := I Or (XLRdB(Lin + 1) Shl 8);
    Exit;
  End;
  If XPG Then
  Begin
    I := (Lin Shr 12) And (XTLBN - 1);
    If (XTlbTag[I] = ((Lin Shr 12) And $FFFFF)) And ((XCpl <> 3) Or XSysAcc Or ((XTlbFl[I] And 1) <> 0)) Then
    Begin
      H := XTlbHost[I];
      If H <> 0 Then
      Begin
        XLRdW := PXW(H + (Lin And $FFF))^;
        Exit;
      End;
    End;
    I := XTrans(Lin, False);
    If I = -1 Then Begin XLRdW := 0; Exit; End;
    XLRdW := XPhRdB(I) Or (XPhRdB(I + 1) Shl 8);
    Exit;
  End;
  Lin := Lin And XA20;
  If (Lin >= 0) And (Lin < XMemSize - 1) And (Not XVgaTrap Or (Lin < $9FFFF) Or (Lin >= $B0000)) Then XLRdW := PXW(XMem + Lin)^
  Else XLRdW := XPhRdB(Lin) Or (XPhRdB(Lin + 1) Shl 8);
End;

Procedure XLWrW(Lin, V : LongInt);
Var I, H, P2 : LongInt;
Begin
  If (Lin And $FFF) = $FFF Then
  Begin
    { a cheval sur deux pages : les deux traduites avant d'ecrire }
    If XPG Then
    Begin
      I := XTrans(Lin, True);
      If I = -1 Then Exit;
      P2 := XTrans(Lin + 1, True);
      If P2 = -1 Then Exit;
      XPhWrB(I, V); XPhWrB(P2, V Shr 8);
      Exit;
    End;
    XLWrB(Lin, V); XLWrB(Lin + 1, V Shr 8);
    Exit;
  End;
  If XPG Then
  Begin
    I := (Lin Shr 12) And (XTLBN - 1);
    If XTlbTag[I] = ((Lin Shr 12) And $FFFFF) Then
    Begin
      H := XTlbFl[I];
      If ((XCpl = 3) And Not XSysAcc And ((H And 2) <> 0)) Or (((XCpl <> 3) Or XSysAcc) And ((H And 4) <> 0)) Then
      Begin
        H := XTlbHost[I];
        If H <> 0 Then
        Begin
          PXW(H + (Lin And $FFF))^ := V;
          Exit;
        End;
      End;
    End;
    I := XTrans(Lin, True);
    If I = -1 Then Exit;
    XPhWrB(I, V); XPhWrB(I + 1, V Shr 8);
    Exit;
  End;
  Lin := Lin And XA20;
  If (Lin >= 0) And (Lin < XMemSize - 1) And (Not XVgaTrap Or (Lin < $9FFFF) Or (Lin >= $B0000)) Then PXW(XMem + Lin)^ := V
  Else Begin XPhWrB(Lin, V); XPhWrB(Lin + 1, V Shr 8); End;
End;

Function XLRdL(Lin : LongInt) : LongInt;
Var I, H : LongInt;
Begin
  If (Lin And $FFF) > $FFC Then
  Begin
    I := XLRdW(Lin);
    If XExc >= 0 Then Begin XLRdL := 0; Exit; End;
    XLRdL := I Or (XLRdW(Lin + 2) Shl 16);
    Exit;
  End;
  If XPG Then
  Begin
    I := (Lin Shr 12) And (XTLBN - 1);
    If (XTlbTag[I] = ((Lin Shr 12) And $FFFFF)) And ((XCpl <> 3) Or XSysAcc Or ((XTlbFl[I] And 1) <> 0)) Then
    Begin
      H := XTlbHost[I];
      If H <> 0 Then
      Begin
        XLRdL := PXL(H + (Lin And $FFF))^;
        Exit;
      End;
    End;
    I := XTrans(Lin, False);
    If I = -1 Then Begin XLRdL := 0; Exit; End;
    XLRdL := XPhRdL(I);
    Exit;
  End;
  Lin := Lin And XA20;
  If (Lin >= 0) And (Lin < XMemSize - 3) And (Not XVgaTrap Or (Lin < $9FFFD) Or (Lin >= $B0000)) Then XLRdL := PXL(XMem + Lin)^
  Else XLRdL := XPhRdL(Lin);
End;

Procedure XLWrL(Lin, V : LongInt);
Var I, H, P2 : LongInt;
Begin
  If (Lin And $FFF) > $FFC Then
  Begin
    If XPG Then
    Begin
      I := XTrans(Lin, True);
      If I = -1 Then Exit;
      P2 := XTrans(Lin + 3, True);
      If P2 = -1 Then Exit;
      { octets de la premiere page, puis de la seconde }
      H := 0;
      While H < 4 Do
      Begin
        If ((Lin + H) And $FFF) >= (Lin And $FFF) Then XPhWrB(I + H, V Shr (H * 8))
        Else XPhWrB((P2 And LongInt($FFFFF000)) + ((Lin + H) And $FFF), V Shr (H * 8));
        Inc(H);
      End;
      Exit;
    End;
    XLWrW(Lin, V); XLWrW(Lin + 2, V Shr 16);
    Exit;
  End;
  If XPG Then
  Begin
    I := (Lin Shr 12) And (XTLBN - 1);
    If XTlbTag[I] = ((Lin Shr 12) And $FFFFF) Then
    Begin
      H := XTlbFl[I];
      If ((XCpl = 3) And Not XSysAcc And ((H And 2) <> 0)) Or (((XCpl <> 3) Or XSysAcc) And ((H And 4) <> 0)) Then
      Begin
        H := XTlbHost[I];
        If H <> 0 Then
        Begin
          PXL(H + (Lin And $FFF))^ := V;
          Exit;
        End;
      End;
    End;
    I := XTrans(Lin, True);
    If I = -1 Then Exit;
    XPhWrL(I, V);
    Exit;
  End;
  Lin := Lin And XA20;
  If (Lin >= 0) And (Lin < XMemSize - 3) And (Not XVgaTrap Or (Lin < $9FFFD) Or (Lin >= $B0000)) Then PXL(XMem + Lin)^ := V
  Else XPhWrL(Lin, V);
End;

{ verification d'ecriture (instructions a plusieurs ecritures) }
Function XLWrOk(Lin, N : LongInt) : Boolean;
Begin
  XLWrOk := True;
  If Not XPG Then Exit;
  If XTrans(Lin, True) = -1 Then Begin XLWrOk := False; Exit; End;
  If ((Lin + N - 1) Xor Lin) And LongInt($FFFFF000) <> 0 Then
    If XTrans(Lin + N - 1, True) = -1 Then XLWrOk := False;
End;

{ --- acces par segment (sans controle des limites) --- }
Function XRdB(S, O : LongInt) : LongInt;
Begin
  XRdB := XLRdB(XBase[S] + O);
End;

Function XRdW(S, O : LongInt) : LongInt;
Begin
  XRdW := XLRdW(XBase[S] + O);
End;

Function XRdL(S, O : LongInt) : LongInt;
Begin
  XRdL := XLRdL(XBase[S] + O);
End;

Procedure XWrB(S, O, V : LongInt);
Begin
  XLWrB(XBase[S] + O, V);
End;

Procedure XWrW(S, O, V : LongInt);
Begin
  XLWrW(XBase[S] + O, V);
End;

Procedure XWrL(S, O, V : LongInt);
Begin
  XLWrL(XBase[S] + O, V);
End;

{ lecture de taille Sz (1, 2, 4) }
Function XRdSz(S, O, Sz : LongInt) : LongInt;
Begin
  If Sz = 4 Then XRdSz := XLRdL(XBase[S] + O)
  Else If Sz = 2 Then XRdSz := XLRdW(XBase[S] + O)
  Else XRdSz := XLRdB(XBase[S] + O);
End;

Procedure XWrSz(S, O, Sz, V : LongInt);
Begin
  If Sz = 4 Then XLWrL(XBase[S] + O, V)
  Else If Sz = 2 Then XLWrW(XBase[S] + O, V)
  Else XLWrB(XBase[S] + O, V);
End;

{ --- registres de 8 et 16 bits --- }
Function XGetR8(N : LongInt) : LongInt;
Begin
  If N < 4 Then XGetR8 := XR[N] And $FF Else XGetR8 := (XR[N - 4] Shr 8) And $FF;
End;

Procedure XSetR8(N, V : LongInt);
Begin
  If N < 4 Then XR[N] := (XR[N] And LongInt($FFFFFF00)) Or (V And $FF)
  Else XR[N - 4] := (XR[N - 4] And LongInt($FFFF00FF)) Or ((V And $FF) Shl 8);
End;

Function XGetReg(N, Sz : LongInt) : LongInt;
Begin
  If Sz = 4 Then XGetReg := XR[N]
  Else If Sz = 2 Then XGetReg := XR[N] And $FFFF
  Else If N < 4 Then XGetReg := XR[N] And $FF
  Else XGetReg := (XR[N - 4] Shr 8) And $FF;
End;

Procedure XSetReg(N, Sz, V : LongInt);
Begin
  If Sz = 4 Then XR[N] := V
  Else If Sz = 2 Then XR[N] := (XR[N] And LongInt($FFFF0000)) Or (V And $FFFF)
  Else XSetR8(N, V);
End;

Function XMask(Sz : LongInt) : LongInt;
Begin
  If Sz = 4 Then XMask := -1 Else If Sz = 2 Then XMask := $FFFF Else XMask := $FF;
End;

Function XSign(Sz : LongInt) : LongInt;
Begin
  If Sz = 4 Then XSign := LongInt($80000000) Else If Sz = 2 Then XSign := $8000 Else XSign := $80;
End;

{ extension de signe d'une valeur de Sz octets }
Function XSx(V, Sz : LongInt) : LongInt;
Begin
  If Sz = 1 Then
  Begin
    V := V And $FF;
    If V >= $80 Then V := V - $100;
  End
  Else If Sz = 2 Then
  Begin
    V := V And $FFFF;
    If V >= $8000 Then V := V - $10000;
  End;
  XSx := V;
End;

{ comparaison non signee de 32 bits : A < B }
Function XULt(A, B : LongInt) : Boolean;
Begin
  XULt := (A Xor LongInt($80000000)) < (B Xor LongInt($80000000));
End;
