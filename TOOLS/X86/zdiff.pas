{ ==================================================================== }
{ Essai differentiel : instructions executees par le processeur de      }
{ l'hote et par l'emulateur (Linux i386, Free Pascal)                   }
{ ==================================================================== }

Function XHostIn(Port, Sz : LongInt) : LongInt; Begin XHostIn := 0; End;
Procedure XHostOut(Port, Sz, V : LongInt); Begin End;
Function XHostIoExit(Port : LongInt) : Boolean; Begin XHostIoExit := False; End;
Function XHostVgaRd(A : LongInt) : LongInt; Begin XHostVgaRd := 0; End;
Procedure XHostVgaWr(A, V : LongInt); Begin End;

Type
  TState = Array[0..8] Of LongInt;  { EAX ECX EDX EBX ESP EBP ESI EDI EFLAGS }

Var
  Stub : PXB;
  St : TState;
  EMem : Pointer;
  Seed : LongInt;
  NFail, NTest : LongInt;

Function Rnd : LongInt;
Begin
  Seed := Seed * 1103515245 + 12345;
  Rnd := (Seed Shr 8) And $FFFF;
End;

Function Rnd32 : LongInt;
Var V : LongInt;
Begin
  V := (Rnd Shl 16) Or Rnd;
  Case Rnd And 7 Of
    0 : V := 0;
    1 : V := -1;
    2 : V := LongInt($80000000);
    3 : V := $7FFFFFFF;
    4 : V := V And $FF;
    5 : V := V And $8080;
  End;
  Rnd32 := V;
End;

Procedure Emit(Var P : LongInt; B : LongInt);
Begin
  PXB(LongInt(Stub) + P)^ := B;
  Inc(P);
End;

Procedure EmitL(Var P : LongInt; V : LongInt);
Begin
  Emit(P, V); Emit(P, V Shr 8); Emit(P, V Shr 16); Emit(P, V Shr 24);
End;

{ fabrique la souche native pour l'instruction Ins[0..N-1] }
Procedure BuildStub(Const Ins : Array Of Byte; N : LongInt);
Var P, K, A : LongInt;
Begin
  P := 0; A := LongInt(@St);
  Emit(P, $60);                                   { pushad }
  Emit(P, $BE); EmitL(P, A);                      { mov esi, St }
  Emit(P, $FF); Emit(P, $76); Emit(P, 32);        { push dword [esi+32] }
  Emit(P, $9D);                                   { popfd }
  Emit(P, $8B); Emit(P, $06);                     { mov eax,[esi] }
  Emit(P, $8B); Emit(P, $4E); Emit(P, 4);
  Emit(P, $8B); Emit(P, $56); Emit(P, 8);
  Emit(P, $8B); Emit(P, $5E); Emit(P, 12);
  Emit(P, $8B); Emit(P, $6E); Emit(P, 20);
  Emit(P, $8B); Emit(P, $7E); Emit(P, 28);
  Emit(P, $8B); Emit(P, $76); Emit(P, 24);        { mov esi,[esi+24] }
  For K := 0 To N - 1 Do Emit(P, Ins[K]);
  Emit(P, $9C);                                   { pushfd }
  Emit(P, $56);                                   { push esi }
  Emit(P, $BE); EmitL(P, A);
  Emit(P, $8F); Emit(P, $46); Emit(P, 24);        { pop dword [esi+24] }
  Emit(P, $8F); Emit(P, $46); Emit(P, 32);        { pop dword [esi+32] }
  Emit(P, $89); Emit(P, $06);
  Emit(P, $89); Emit(P, $4E); Emit(P, 4);
  Emit(P, $89); Emit(P, $56); Emit(P, 8);
  Emit(P, $89); Emit(P, $5E); Emit(P, 12);
  Emit(P, $89); Emit(P, $6E); Emit(P, 20);
  Emit(P, $89); Emit(P, $7E); Emit(P, 28);
  Emit(P, $61);                                   { popad }
  Emit(P, $C3);
End;

Procedure CallStub;
Var P : Pointer;
Begin
  P := Stub;
  asm
    mov eax,P
    call eax
  end;
End;

{ etat de l'emulateur : mode protege plat de 32 bits }
Procedure EmuFlat;
Var K : LongInt;
Begin
  XCr0 := $11; XCpl := 0;
  For K := 0 To 5 Do
  Begin
    XSel[K] := 8; XBase[K] := 0; XLim[K] := -1; XAtt[K] := $C93;
  End;
  XAtt[XCS] := $C9B;
  XFl := 2; XLOp := 0;
  XModes;
End;

Procedure Test(Const Name : String; Const Ins : Array Of Byte; N, Undef, Iter : LongInt);
Var K, I, R : LongInt; In_, Nat : TState; Bad : Boolean;
Begin
  BuildStub(Ins, N);
  For I := 1 To Iter Do
  Begin
    For K := 0 To 7 Do In_[K] := Rnd32;
    In_[4] := 0;
    In_[8] := (Rnd And $8D5) Or 2;
    { emulateur }
    EmuFlat;
    For K := 0 To 7 Do XR[K] := In_[K];
    XR[XSP] := $8000;
    XFl := In_[8];
    For K := 0 To N - 1 Do PXB(LongInt(EMem) + $1000 + K)^ := Ins[K];
    XIp := $1000; XExc := -1;
    XStep;
    If XExc >= 0 Then Continue;                   { #DE... : non compare }
    XFlagsSync;
    { processeur de l'hote }
    St := In_;
    CallStub;
    Nat := St;
    Inc(NTest);
    Bad := False;
    For K := 0 To 7 Do If (K <> 4) And (XR[K] <> Nat[K]) Then Bad := True;
    If ((XFl Xor Nat[8]) And FL_ARITH And Not Undef) <> 0 Then Bad := True;
    If Bad Then
    Begin
      Inc(NFail);
      If NFail < 4000 Then
      Begin
        Write(Name, ' : entree');
        For K := 0 To 8 Do Write(' ', IntToHex(In_[K], 8));
        WriteLn;
        Write('   hote   ');
        For K := 0 To 8 Do Write(' ', IntToHex(Nat[K], 8));
        WriteLn;
        Write('   emule  ');
        For K := 0 To 7 Do Write(' ', IntToHex(XR[K], 8));
        WriteLn(' ', IntToHex(XFl, 8));
      End;
    End;
  End;
End;

Const
  UA = FL_AF; UO = FL_OF; UAll = FL_ARITH;
  USZAP = FL_SF Or FL_ZF Or FL_AF Or FL_PF;

Var
  Op, Rg, Cc : LongInt;
  Nm : String;
  Ins : Array[0..15] Of Byte;

Begin
  Seed := 12345;
  Stub := PXB(fpmmap(Nil, 4096, PROT_READ Or PROT_WRITE Or PROT_EXEC, MAP_PRIVATE Or MAP_ANONYMOUS, -1, 0));
  GetMem(EMem, 1048576);
  FillChar(EMem^, 1048576, 0);
  XInit(LongInt(EMem), 1048576);
  { groupe 1 : r/m32, r32 ; r/m16 ; r/m8 }
  For Op := 0 To 7 Do
  Begin
    Ins[0] := Op * 8 + 1; Ins[1] := $D8; Test('alu32 ' + IntToStr(Op), Ins, 2, 0, 3000);
    Ins[0] := $66; Ins[1] := Op * 8 + 1; Ins[2] := $CA; Test('alu16 ' + IntToStr(Op), Ins, 3, 0, 3000);
    Ins[0] := Op * 8; Ins[1] := $E3; Test('alu8 ' + IntToStr(Op), Ins, 2, 0, 3000);
    Ins[0] := $83; Ins[1] := $C0 + Op * 8 + 1; Ins[2] := $85; Test('alu imm8 ' + IntToStr(Op), Ins, 3, 0, 2000);
  End;
  { INC / DEC / NEG / NOT }
  Ins[0] := $40; Test('inc', Ins, 1, 0, 2000);
  Ins[0] := $49; Test('dec', Ins, 1, 0, 2000);
  Ins[0] := $66; Ins[1] := $42; Test('inc16', Ins, 2, 0, 2000);
  Ins[0] := $FE; Ins[1] := $C7; Test('inc8 bh', Ins, 2, 0, 2000);
  Ins[0] := $F7; Ins[1] := $DA; Test('neg', Ins, 2, 0, 2000);
  Ins[0] := $F6; Ins[1] := $DC; Test('neg ah', Ins, 2, 0, 2000);
  Ins[0] := $F7; Ins[1] := $D1; Test('not', Ins, 2, 0, 2000);
  { decalages et rotations : par CL, par 1, immediats }
  For Op := 0 To 7 Do
  Begin
    If Op = 6 Then Continue;
    Ins[0] := $D3; Ins[1] := $C0 + Op * 8; Test('shift cl ' + IntToStr(Op), Ins, 2, UA Or UO, 3000);
    Ins[0] := $D1; Ins[1] := $C2 + Op * 8; Test('shift 1 ' + IntToStr(Op), Ins, 2, UA, 2000);
    Ins[0] := $66; Ins[1] := $D3; Ins[2] := $C3 + Op * 8; Test('shift16 cl ' + IntToStr(Op), Ins, 3, UA Or UO, 3000);
    Ins[0] := $D2; Ins[1] := $C4 + Op * 8; Test('shift8 cl ' + IntToStr(Op), Ins, 2, UA Or UO, 3000);
    Ins[0] := $C1; Ins[1] := $C6 + Op * 8; Ins[2] := 7; Test('shift imm7 ' + IntToStr(Op), Ins, 3, UA Or UO, 1000);
  End;
  { SHLD / SHRD }
  Ins[0] := $0F; Ins[1] := $A5; Ins[2] := $D8; Test('shld cl', Ins, 3, UA Or UO, 3000);
  Ins[0] := $0F; Ins[1] := $AD; Ins[2] := $D8; Test('shrd cl', Ins, 3, UA Or UO, 3000);
  Ins[0] := $0F; Ins[1] := $A4; Ins[2] := $D8; Ins[3] := 1; Test('shld 1', Ins, 4, UA, 2000);
  Ins[0] := $66; Ins[1] := $0F; Ins[2] := $AD; Ins[3] := $D8; Test('shrd16 cl', Ins, 4, UA Or UO, 3000);
  { MUL / IMUL / DIV / IDIV }
  Ins[0] := $F7; Ins[1] := $E3; Test('mul32', Ins, 2, USZAP, 3000);
  Ins[0] := $F7; Ins[1] := $EB; Test('imul32', Ins, 2, USZAP, 3000);
  Ins[0] := $66; Ins[1] := $F7; Ins[2] := $E3; Test('mul16', Ins, 3, USZAP, 3000);
  Ins[0] := $66; Ins[1] := $F7; Ins[2] := $EB; Test('imul16', Ins, 3, USZAP, 3000);
  Ins[0] := $F6; Ins[1] := $E3; Test('mul8', Ins, 2, USZAP, 3000);
  Ins[0] := $F6; Ins[1] := $EB; Test('imul8', Ins, 2, USZAP, 3000);
  Ins[0] := $0F; Ins[1] := $AF; Ins[2] := $C3; Test('imul r,r', Ins, 3, USZAP, 3000);
  Ins[0] := $69; Ins[1] := $C3; Ins[2] := $78; Ins[3] := $56; Ins[4] := $34; Ins[5] := $92; Test('imul r,r,i', Ins, 6, USZAP, 3000);
  Ins[0] := $66; Ins[1] := $6B; Ins[2] := $C3; Ins[3] := $F3; Test('imul16 r,r,i8', Ins, 4, USZAP, 3000);
  Ins[0] := $F7; Ins[1] := $F3; Test('div32', Ins, 2, UAll, 5000);
  Ins[0] := $F7; Ins[1] := $FB; Test('idiv32', Ins, 2, UAll, 5000);
  Ins[0] := $66; Ins[1] := $F7; Ins[2] := $F3; Test('div16', Ins, 3, UAll, 5000);
  Ins[0] := $66; Ins[1] := $F7; Ins[2] := $FB; Test('idiv16', Ins, 3, UAll, 5000);
  Ins[0] := $F6; Ins[1] := $F3; Test('div8', Ins, 2, UAll, 5000);
  Ins[0] := $F6; Ins[1] := $FB; Test('idiv8', Ins, 2, UAll, 5000);
  { bits }
  Ins[0] := $0F; Ins[1] := $A3; Ins[2] := $D8; Test('bt', Ins, 3, USZAP Or UO, 2000);
  Ins[0] := $0F; Ins[1] := $AB; Ins[2] := $D8; Test('bts', Ins, 3, USZAP Or UO, 2000);
  Ins[0] := $0F; Ins[1] := $B3; Ins[2] := $D8; Test('btr', Ins, 3, USZAP Or UO, 2000);
  Ins[0] := $0F; Ins[1] := $BB; Ins[2] := $D8; Test('btc', Ins, 3, USZAP Or UO, 2000);
  Ins[0] := $0F; Ins[1] := $BA; Ins[2] := $E0; Ins[3] := 13; Test('bt imm', Ins, 4, USZAP Or UO, 2000);
  Ins[0] := $0F; Ins[1] := $BC; Ins[2] := $C3; Test('bsf', Ins, 3, UAll And Not FL_ZF, 3000);
  Ins[0] := $0F; Ins[1] := $BD; Ins[2] := $C3; Test('bsr', Ins, 3, UAll And Not FL_ZF, 3000);
  Ins[0] := $0F; Ins[1] := $C8; Test('bswap', Ins, 2, 0, 1000);
  Ins[0] := $0F; Ins[1] := $C1; Ins[2] := $D8; Test('xadd', Ins, 3, 0, 2000);
  Ins[0] := $0F; Ins[1] := $B1; Ins[2] := $D8; Test('cmpxchg', Ins, 3, 0, 2000);
  Ins[0] := $0F; Ins[1] := $B6; Ins[2] := $C7; Test('movzx bh', Ins, 3, 0, 1000);
  Ins[0] := $0F; Ins[1] := $BF; Ins[2] := $C3; Test('movsx w', Ins, 3, 0, 1000);
  For Cc := 0 To 15 Do
  Begin
    Ins[0] := $0F; Ins[1] := $90 + Cc; Ins[2] := $C0; Test('setcc ' + IntToStr(Cc), Ins, 3, 0, 500);
    Ins[0] := $0F; Ins[1] := $40 + Cc; Ins[2] := $C3; Test('cmovcc ' + IntToStr(Cc), Ins, 3, 0, 500);
  End;
  { BCD et divers }
  Ins[0] := $27; Test('daa', Ins, 1, UO, 3000);
  Ins[0] := $2F; Test('das', Ins, 1, UO, 3000);
  Ins[0] := $37; Test('aaa', Ins, 1, UO Or FL_SF Or FL_ZF Or FL_PF, 3000);
  Ins[0] := $3F; Test('aas', Ins, 1, UO Or FL_SF Or FL_ZF Or FL_PF, 3000);
  Ins[0] := $D4; Ins[1] := 10; Test('aam', Ins, 2, UO Or UA Or FL_CF, 3000);
  Ins[0] := $D5; Ins[1] := 10; Test('aad', Ins, 2, UO Or UA Or FL_CF, 3000);
  Ins[0] := $98; Test('cwde', Ins, 1, 0, 500);
  Ins[0] := $99; Test('cdq', Ins, 1, 0, 500);
  Ins[0] := $66; Ins[1] := $98; Test('cbw', Ins, 2, 0, 500);
  Ins[0] := $9F; Test('lahf', Ins, 1, 0, 500);
  Ins[0] := $9E; Test('sahf', Ins, 1, 0, 500);
  Ins[0] := $F5; Test('cmc', Ins, 1, 0, 200);
  Ins[0] := $87; Ins[1] := $CA; Test('xchg', Ins, 2, 0, 200);
  Ins[0] := $8D; Ins[1] := $44; Ins[2] := $8B; Ins[3] := $10; Test('lea sib', Ins, 4, 0, 500);
  Ins[0] := $66; Ins[1] := $67; Ins[2] := $8D; Ins[3] := $40; Ins[4] := $7F; Test('lea16', Ins, 5, 0, 500);
  WriteLn('essais : ', NTest, '  echecs : ', NFail);
End.
