Program Jx;
{$IFDEF FPC}
{$asmmode intel}
{$R-,S-,I-,Q-}
{$ENDIF}
Type PByteP = ^Byte;

{$IFDEF WPC}
{ WPC : GetMem prend une taille de 16 bits ; memoire par VirtualAlloc
  (alignee sur 64 Ko, mise a zero) }
Function VirtualAlloc(A, N, T, P : LongInt) : LongInt; stdcall;
  external 'kernel32.dll' name 'VirtualAlloc';

Function MemAlloc(N : LongInt) : LongInt;
Var A : LongInt;
Begin
  A := VirtualAlloc(0, N + 65536, $3000, 4);
  If A <> 0 Then A := (A + 65535) And Not 65535;
  MemAlloc := A;
End;
{$ELSE}
Function MemAlloc(N : LongInt) : LongInt;
Var P : Pointer; A : LongInt;
Begin
  GetMem(P, N + 65536);
  If P = Nil Then
  Begin
    MemAlloc := 0;
    Exit;
  End;
  A := (LongInt(P) + 65535) And Not 65535;
  FillChar(PByteP(A)^, N, 0);
  MemAlloc := A;
End;

{$ENDIF}

Function IStr(V : LongInt) : String;
Var S : String;
Begin
  Str(V, S);
  IStr := S;
End;
