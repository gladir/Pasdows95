{$IFNDEF JXHOST}
Program Jx;
{$ENDIF}
{ Moteur Jx. Seul, c'est le programme d'essai (zmain.pas) ; insere dans
  un autre programme (le navigateur, par SPLICE.py), JXHOST y est defini
  et l'hote fournit PByteP, VirtualAlloc (WPC) et IStr. }
{$IFDEF FPC}
{$asmmode intel}
{$R-,S-,I-,Q-}
{$ENDIF}
{$IFNDEF JXHOST}
Type PByteP = ^Byte;
{$ENDIF}

{$IFDEF WPC}
{ WPC : GetMem prend une taille de 16 bits ; memoire par VirtualAlloc
  (alignee sur 64 Ko, comme le veut le tas, et mise a zero) }
{$IFNDEF JXHOST}
Function VirtualAlloc(A, N, T, P : LongInt) : LongInt; stdcall;
  external 'kernel32.dll' name 'VirtualAlloc';
{$ENDIF}

Function JxMemAlloc(N : LongInt) : LongInt;
Var A : LongInt;
Begin
  A := VirtualAlloc(0, N + 65536, $3000, 4);
  If A <> 0 Then A := (A + 65535) And Not 65535;
  JxMemAlloc := A;
End;
{$ELSE}
Function JxMemAlloc(N : LongInt) : LongInt;
Var P : Pointer; A : LongInt;
Begin
  GetMem(P, N + 65536);
  If P = Nil Then
  Begin
    JxMemAlloc := 0;
    Exit;
  End;
  A := (LongInt(P) + 65535) And Not 65535;
  FillChar(PByteP(A)^, N, 0);
  JxMemAlloc := A;
End;

{$ENDIF}

{$IFNDEF JXHOST}
Function IStr(V : LongInt) : String;
Var S : String;
Begin
  Str(V, S);
  IStr := S;
End;
{$ENDIF}
