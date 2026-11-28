Program Jx;
{$IFDEF FPC}
{$asmmode intel}
{$R-,S-,I-,Q-}
{$ENDIF}
Type PByteP = ^Byte;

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

Function IStr(V : LongInt) : String;
Var S : String;
Begin
  Str(V, S);
  IStr := S;
End;
