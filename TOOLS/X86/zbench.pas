{ ==================================================================== }
{ Banc d'essai de l'emulateur x86 (Linux, Free Pascal)                  }
{ ==================================================================== }
{ x86b image.bin [-at:adresse] [-cs:segment] [-ip:decalage] [-max:n] [-mem:Mo]
  charge une image brute dans la memoire de l'invite et l'execute en
  mode reel. Port E9h : caractere sur la sortie standard ; port F4h :
  fin (code = valeur ecrite) ; HLT avec IF = 0 : fin. }

Var
  BMem : Pointer;
  BFrame : Array[0..39] Of LongInt;
  BDone : Boolean;
  BCode : LongInt;

Function XHostIn(Port, Sz : LongInt) : LongInt;
Begin
  XHostIn := -1;
  If Sz = 1 Then XHostIn := $FF Else If Sz = 2 Then XHostIn := $FFFF;
End;

Procedure XHostOut(Port, Sz, V : LongInt);
Begin
  If Port = $E9 Then Write(Chr(V And $FF))
  Else If Port = $F4 Then
  Begin
    BDone := True;
    BCode := V And $FF;
  End;
End;

Function XHostIoExit(Port : LongInt) : Boolean;
Begin
  XHostIoExit := Port = $F4;
End;

Function XHostVgaRd(A : LongInt) : LongInt;
Begin
  XHostVgaRd := 0;
End;

Procedure XHostVgaWr(A, V : LongInt);
Begin
End;

Function SVal(S : String) : LongInt;
Var V, K, D : LongInt; Hex : Boolean;
Begin
  V := 0; Hex := False; K := 1;
  If (Length(S) > 2) And (S[1] = '0') And ((S[2] = 'x') Or (S[2] = 'X')) Then Begin Hex := True; K := 3; End;
  While K <= Length(S) Do
  Begin
    If Hex Then
    Begin
      D := Pos(UpCase(S[K]), '0123456789ABCDEF') - 1;
      If D < 0 Then Break;
      V := V * 16 + D;
    End
    Else
    Begin
      If (S[K] < '0') Or (S[K] > '9') Then Break;
      V := V * 10 + Ord(S[K]) - 48;
    End;
    Inc(K);
  End;
  SVal := V;
End;

Var
  F : File;
  Fn, A : String;
  At, Cs, Ip, Mx, MemMb, K, R, Got : LongInt;
  T0 : Double;
  Buf : Array[0..65535] Of Byte;

Begin
  If ParamCount < 1 Then
  Begin
    WriteLn('x86b image.bin [-at:adr] [-cs:seg] [-ip:ofs] [-max:n] [-mem:Mo]');
    Halt(1);
  End;
  Fn := ParamStr(1);
  At := $7C00; Cs := 0; Ip := $7C00; Mx := 100000000; MemMb := 16;
  For K := 2 To ParamCount Do
  Begin
    A := ParamStr(K);
    If Copy(A, 1, 4) = '-at:' Then At := SVal(Copy(A, 5, 20))
    Else If Copy(A, 1, 4) = '-cs:' Then Cs := SVal(Copy(A, 5, 20))
    Else If Copy(A, 1, 4) = '-ip:' Then Ip := SVal(Copy(A, 5, 20))
    Else If Copy(A, 1, 5) = '-max:' Then Mx := SVal(Copy(A, 6, 20))
    Else If Copy(A, 1, 5) = '-mem:' Then MemMb := SVal(Copy(A, 6, 20));
  End;
  GetMem(BMem, MemMb * 1048576);
  FillChar(BMem^, MemMb * 1048576, 0);
  XInit(LongInt(BMem), MemMb * 1048576);
  Assign(F, Fn);
  Reset(F, 1);
  K := At;
  Repeat
    BlockRead(F, Buf, SizeOf(Buf), Got);
    If Got > 0 Then Move(Buf, PXB(LongInt(BMem) + K)^, Got);
    K := K + Got;
  Until Got = 0;
  Close(F);
  For K := 0 To 39 Do BFrame[K] := 0;
  BFrame[xfCS] := Cs; BFrame[xfIP] := Ip; BFrame[xfSP] := $7000;
  BFrame[xfSET] := 5; BFrame[xfIRQ] := -1; BFrame[xfFL] := 2;
  BDone := False; BCode := 0;
  T0 := Now;
  While Not BDone And (XInsCnt < Mx) Do
  Begin
    R := XRun(LongInt(@BFrame));
    If R = XE_HLT Then
    Begin
      If (BFrame[xfFL] And FL_IF) = 0 Then Break;
      BFrame[xfIP] := BFrame[xfNEXT];
    End
    Else If R = XE_IO Then
    Begin
      If ((BFrame[xfINFO1] Shr 16) And $FFFF) = $F4 Then
      Begin
        BDone := True;
        BCode := BFrame[xfAX] And $FF;
      End;
      BFrame[xfIP] := BFrame[xfNEXT];
    End
    Else If R = XE_SHUT Then
    Begin
      WriteLn; WriteLn('*** triple faute a ', BFrame[xfCS], ':', BFrame[xfIP]);
      Break;
    End;
  End;
  T0 := (Now - T0) * 86400.0;
  WriteLn;
  For K := XExLogN - 8 To XExLogN - 1 Do
    If K >= 0 Then
      WriteLn('  exception ', XExLog[(K And 15) * 4], ' a ', IntToHex(XExLog[(K And 15) * 4 + 1], 4), ':',
              IntToHex(XExLog[(K And 15) * 4 + 2], 8), ' code ', IntToHex(XExLog[(K And 15) * 4 + 3], 4));
  WriteLn('instructions : ', XInsCnt, '  temps : ', T0:0:3, ' s  ', XInsCnt / (T0 + 0.000001) / 1E6:0:1, ' MIPS',
          '  exceptions : ', XExcCnt, '  code : ', BCode);
  Halt(BCode);
End.
