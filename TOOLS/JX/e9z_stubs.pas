{ --- provisoire : modules a venir (BigInt, RegExp, Proxy, exotiques) --- }

{$IFNDEF JXHOST}
{ objets de l'hote : sans hote (jx, jx.exe), rien de special }
Function JxHostGet(O, K : LongInt; Var R : TJx; Var Handled : Boolean) : Boolean; Begin JxHostGet := True; End;
Function JxHostSet(O, K : LongInt; Var V : TJx; Var Handled : Boolean) : Boolean; Begin JxHostSet := True; End;
{$ENDIF}
