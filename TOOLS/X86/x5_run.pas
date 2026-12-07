{ ==================================================================== }
{ Emulateur x86 - x5 : execution d'une tranche (cadre de KrnVirt)       }
{ ==================================================================== }
{ XRun(cadre) suit le contrat de KrnVirt(2, cadre) d'OS2-Zero : les
  registres generaux, EIP et EFLAGS sont repris du cadre a chaque appel ;
  les segments seulement si le bit 0 de fSET est mis (mode reel : base =
  selecteur * 16) ; le bit 2 remet le processeur a zero. fIRQ (>= 0) est
  un vecteur a livrer des que l'invite l'accepte (IF = 1, hors de l'ombre
  de STI / MOV SS), puis remis a -1. La tranche se termine sur :
  - une E/S vers un port que l'hote veut traiter lui-meme (XHostIoExit :
    services du BIOS) : XE_IO, fINFO1 au format IOIO de SVM, fNEXT ;
  - HLT sans interruption a livrer : XE_HLT (fNEXT apres HLT) ;
  - la fin de la tranche (XSlice instructions) : XE_INTR ;
  - une triple faute : XE_SHUT. }

Const
  { indices du cadre (LongInt) }
  xfAX = 0; xfBX = 1; xfCX = 2; xfDX = 3; xfSI = 4; xfDI = 5; xfBP = 6; xfSP = 7;
  xfIP = 8; xfFL = 9; xfCS = 10; xfDS = 11; xfES = 12; xfSS = 13; xfFS = 14; xfGS = 15;
  xfCSB = 16; xfDSB = 17; xfESB = 18; xfSSB = 19; xfFSB = 20; xfGSB = 21;
  xfCR0 = 22; xfCR3 = 23; xfCR4 = 24; xfSET = 25; xfIRQ = 26; xfEXIT = 27;
  xfINFO1 = 28; xfINFO2 = 29; xfNEXT = 30; xfRAW = 31; xfCPL = 32; xfEFER = 33; xfCSA = 34;

Var
  XSlice : LongInt;                 { instructions par tranche }
  XReady : Boolean;
  XCnt : Array[0..15] Of LongInt;   { sorties par genre }
  XExcCnt, XIrqCnt : LongInt;
  { journal des dernieres exceptions : vecteur, CS, EIP, code d'erreur }
  XExLog : Array[0..63] Of LongInt;
  XExLogN : LongInt;
  { l'hote annule l'interruption en attente (fIRQ) pendant la tranche :
    l'invite a reprogramme le PIC, le vecteur calcule avant est perime }
  XIrqCancel : Boolean;

{ masque les exceptions du coprocesseur de l'hote (un calcul de
  l'invite peut donner l'infini ou NaN) }
Procedure XHostFpuQuiet;
Begin
  asm
    push 639
    fldcw word ptr [esp]
    pop eax
  end;
End;

{ remise a zero du processeur (mode reel, F000:FFF0 comme un 8086) }
Procedure XReset;
Var K : LongInt;
Begin
  For K := 0 To 7 Do XR[K] := 0;
  XR[XDX] := $611;
  XFl := 2; XLOp := 0;
  XCr0 := $10; XCr2 := 0; XCr3 := 0; XCr4 := 0;
  For K := 0 To 7 Do XDr[K] := 0;
  XCpl := 0;
  For K := 0 To 5 Do
  Begin
    XSel[K] := 0; XBase[K] := 0; XLim[K] := $FFFF; XAtt[K] := $93;
  End;
  XAtt[XCS] := $9B;
  XSel[XCS] := $F000; XBase[XCS] := $F0000; XIp := $FFF0;
  XGdtBase := 0; XGdtLim := $FFFF; XIdtBase := 0; XIdtLim := $3FF;
  XLdtSel := 0; XLdtBase := 0; XLdtLim := $FFFF;
  XTrSel := 0; XTrBase := 0; XTrLim := $FFFF; XTrAtt := $8B;
  XShadow := False; XNested := 0;
  XFpInit;
  XTlbFlush;
  XModes;
End;

{ premiere utilisation : tables }
Procedure XInit(Mem, Size : LongInt);
Begin
  XParityInit;
  XMem := Mem; XMemSize := Size;
  XA20 := -1;
  XVgaTrap := False;
  XExc := -1;
  XSlice := 20000;
  XReset;
  XReady := True;
End;

Procedure XSetA20(On : Boolean);
Begin
  If On Then XA20 := -1 Else XA20 := Not $100000;
  XTlbFlush;
End;

Procedure XSetVgaTrap(On : Boolean);
Begin
  If On = XVgaTrap Then Exit;
  XVgaTrap := On;
  XTlbFlush;
End;

{ livraison d'une exception (fautes imbriquees : #DF, puis triple faute) }
Procedure XRaise;
Var V, E : LongInt; H : Boolean;
Begin
  V := XExc; E := XErr; H := XErrOn;
  XExc := -1;
  Inc(XExcCnt);
  XExLog[(XExLogN And 15) * 4] := V; XExLog[(XExLogN And 15) * 4 + 1] := XSel[XCS];
  XExLog[(XExLogN And 15) * 4 + 2] := XIp; XExLog[(XExLogN And 15) * 4 + 3] := E;
  Inc(XExLogN);
  If XNested >= 2 Then
  Begin
    XExit := XE_SHUT;
    Exit;
  End;
  Inc(XNested);
  If XDeliver(V, 2, E, H) Then
  Begin
    XNested := 0;
    Exit;
  End;
  { faute pendant la livraison }
  XExc := -1;
  If V = 8 Then
  Begin
    XExit := XE_SHUT;
    Exit;
  End;
  Inc(XNested);
  If XDeliver(8, 2, 0, True) Then XNested := 0
  Else XExit := XE_SHUT;
  XExc := -1;
End;

Function XRun(F : LongInt) : LongInt;
Var N, Irq, Set_, Tf : LongInt; Real : Boolean;
Begin
  XHostFpuQuiet;
  Set_ := PXL(F + xfSET * 4)^;
  If (Set_ And 4) <> 0 Then XReset;
  XR[XAX] := PXL(F + xfAX * 4)^; XR[XCX] := PXL(F + xfCX * 4)^;
  XR[XDX] := PXL(F + xfDX * 4)^; XR[XBX] := PXL(F + xfBX * 4)^;
  XR[XSP] := PXL(F + xfSP * 4)^; XR[XBP] := PXL(F + xfBP * 4)^;
  XR[XSI] := PXL(F + xfSI * 4)^; XR[XDI] := PXL(F + xfDI * 4)^;
  XIp := PXL(F + xfIP * 4)^;
  XFl := (PXL(F + xfFL * 4)^ And $3F7FD7) Or 2;
  XLOp := 0;
  XModes;
  If (Set_ And 1) <> 0 Then
  Begin
    Real := Not XPM Or XV86;
    If Real Then
    Begin
      XSetReal(XES, PXL(F + xfES * 4)^); XSetReal(XCS, PXL(F + xfCS * 4)^);
      XSetReal(XSS, PXL(F + xfSS * 4)^); XSetReal(XDS, PXL(F + xfDS * 4)^);
      XSetReal(XFS, PXL(F + xfFS * 4)^); XSetReal(XGS, PXL(F + xfGS * 4)^);
    End;
  End;
  PXL(F + xfSET * 4)^ := 0;
  Irq := PXL(F + xfIRQ * 4)^;
  XExit := 0; XInfo1 := 0; XInfo2 := 0; XNext := 0;
  XHltReq := False;
  N := 0;
  XIrqCancel := False;
  While N < XSlice Do
  Begin
    If XIrqCancel Then
    Begin
      XIrqCancel := False;
      Irq := -1;
      PXL(F + xfIRQ * 4)^ := -1;
    End;
    { interruption de l'hote a livrer }
    If (Irq >= 0) And ((XFl And FL_IF) <> 0) And Not XShadow Then
    Begin
      Inc(XIrqCnt);
      If XDeliver(Irq, 0, 0, False) Then
      Begin
        Irq := -1;
        PXL(F + xfIRQ * 4)^ := -1;
        { l'hote accuse reception (cycle INTA du 8259A) avant que le
          gestionnaire de l'invite n'envoie sa fin d'interruption }
        XExit := XE_INTR;
        Break;
      End
      Else
      Begin
        XStartIp := XIp; XStartSp := XR[XSP];
        XRaise;
        If XExit <> 0 Then Break;
      End;
    End;
    XShadow := False;
    Tf := XFl And FL_TF;
    XStep;
    Inc(N);
    If XExc >= 0 Then
    Begin
      { faute : l'instruction est reprise apres le gestionnaire }
      XIp := XStartIp; XR[XSP] := XStartSp;
      XRaise;
      If XExit <> 0 Then Break;
      Continue;
    End;
    If Not XCs32 Then XIp := XIp And $FFFF;
    If XHltReq Then
    Begin
      XHltReq := False;
      If (Irq >= 0) And ((XFl And FL_IF) <> 0) Then Continue;
      XExit := XE_HLT; XNext := XIp; XIp := XStartIp;
      Break;
    End;
    If XExit <> 0 Then Break;
    { pas a pas (TF) : #DB apres l'instruction }
    If (Tf <> 0) And ((XFl And FL_TF) <> 0) Then
      If XDeliver(1, 2, 0, False) Then ;
  End;
  XTscLo := XTscLo + N * 4;
  If (XTscLo >= 0) And (XTscLo < N * 4) Then XTscHi := XTscHi + 1;
  XInsCnt := XInsCnt + N;
  If XExit = 0 Then XExit := XE_INTR;
  Inc(XCnt[XExit And 15]);
  { registres -> cadre }
  XFlagsSync;
  PXL(F + xfAX * 4)^ := XR[XAX]; PXL(F + xfCX * 4)^ := XR[XCX];
  PXL(F + xfDX * 4)^ := XR[XDX]; PXL(F + xfBX * 4)^ := XR[XBX];
  PXL(F + xfSP * 4)^ := XR[XSP]; PXL(F + xfBP * 4)^ := XR[XBP];
  PXL(F + xfSI * 4)^ := XR[XSI]; PXL(F + xfDI * 4)^ := XR[XDI];
  PXL(F + xfIP * 4)^ := XIp; PXL(F + xfFL * 4)^ := XFl;
  PXL(F + xfES * 4)^ := XSel[XES]; PXL(F + xfCS * 4)^ := XSel[XCS];
  PXL(F + xfSS * 4)^ := XSel[XSS]; PXL(F + xfDS * 4)^ := XSel[XDS];
  PXL(F + xfFS * 4)^ := XSel[XFS]; PXL(F + xfGS * 4)^ := XSel[XGS];
  PXL(F + xfESB * 4)^ := XBase[XES]; PXL(F + xfCSB * 4)^ := XBase[XCS];
  PXL(F + xfSSB * 4)^ := XBase[XSS]; PXL(F + xfDSB * 4)^ := XBase[XDS];
  PXL(F + xfFSB * 4)^ := XBase[XFS]; PXL(F + xfGSB * 4)^ := XBase[XGS];
  PXL(F + xfCR0 * 4)^ := XCr0; PXL(F + xfCR3 * 4)^ := XCr3; PXL(F + xfCR4 * 4)^ := XCr4;
  PXL(F + xfCPL * 4)^ := XCpl; PXL(F + xfEFER * 4)^ := 0;
  If (XAtt[XCS] And XA_D) <> 0 Then PXL(F + xfCSA * 4)^ := 1 Else PXL(F + xfCSA * 4)^ := 0;
  PXL(F + xfEXIT * 4)^ := XExit;
  PXL(F + xfINFO1 * 4)^ := XInfo1; PXL(F + xfINFO2 * 4)^ := XInfo2;
  PXL(F + xfNEXT * 4)^ := XNext; PXL(F + xfRAW * 4)^ := XExit;
  XRun := XExit;
End;
