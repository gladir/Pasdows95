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
  (mise a zero ; alignee sur 64 Ko, comme le veut le tas : c'est la
  granularite de VirtualAlloc sous Windows et sous Pasdows) }
{$IFNDEF JXHOST}
Function VirtualAlloc(A, N, T, P : LongInt) : LongInt; stdcall;
  external 'kernel32.dll' name 'VirtualAlloc';
{$ENDIF}
Function JxVirtualFree(A, N, T : LongInt) : LongInt; stdcall;
  external 'kernel32.dll' name 'VirtualFree';

Var
  JxMemOrig : LongInt;             { adresse rendue par le dernier JxMemAlloc }

Function JxMemAlloc(N : LongInt) : LongInt;
Var A, R : LongInt;
Begin
  A := VirtualAlloc(0, N, $3000, 4);
  If (A <> 0) And ((A And 65535) <> 0) Then
  Begin
    { granularite plus fine : 64 Ko de plus pour aligner }
    R := JxVirtualFree(A, 0, $8000);
    A := VirtualAlloc(0, N + 65536, $3000, 4);
    JxMemOrig := A;
    If A <> 0 Then A := (A + 65535) And Not 65535;
  End
  Else JxMemOrig := A;
  JxMemAlloc := A;
End;

{ rendre au systeme un bloc de JxMemAlloc (adresse JxMemOrig) }
Procedure JxMemFree(Orig : LongInt);
Var R : LongInt;
Begin
  If Orig <> 0 Then R := JxVirtualFree(Orig, 0, $8000);
End;
{$ELSE}
Var
  JxMemOrig : LongInt;

Function JxMemAlloc(N : LongInt) : LongInt;
Var P : Pointer; A : LongInt;
Begin
  JxMemOrig := 0;
  {$IFDEF FPC}
  ReturnNilIfGrowHeapFails := True;
  {$ENDIF}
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

{ banc d'essai : la memoire n'est pas rendue }
Procedure JxMemFree(Orig : LongInt);
Begin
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
