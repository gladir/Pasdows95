{ ==================================================================== }
{ Moteur Jx : expressions rationnelles (compilateur et automate a       }
{ retour arriere sur pile explicite)                                    }
{ ==================================================================== }

Const
  RX_CHAR = 1; RX_CHARI = 2; RX_ANY = 3; RX_ANYNL = 4; RX_CLASS = 5; RX_NCLASS = 6; RX_BOL = 7;
  RX_EOL = 8; RX_BOLM = 9; RX_EOLM = 10; RX_WORDB = 11; RX_NWORDB = 12; RX_SPLIT = 13; RX_JMP = 14;
  RX_SAVE = 15; RX_RESET = 16; RX_SETPOS = 17; RX_CHKPOS = 18; RX_LOOK = 19; RX_BACKREF = 20;
  RX_CNTINIT = 21; RX_CNTLOOP = 22; RX_CNTINC = 23; RX_MATCH = 24; RX_SUCCESS = 25; RX_FAIL = 26;
  RX_CHKPOS2 = 27;
  RX_BACK = 64;                    { variante arriere (assertion arriere) }
  { drapeaux }
  RF_D = 1; RF_G = 2; RF_I = 4; RF_M = 8; RF_S = 16; RF_U = 32; RF_V = 64; RF_Y = 128;
  { retour arriere }
  BT_BRANCH = 1; BT_CAP = 2; BT_REG = 3; BT_LOOKBASE = 4;

Var
  RxPat, RxLen, RxPos, RxFlags, RxNGroups, RxNRegs : LongInt;
  RxErr : Boolean;
  RxErrMsg : String;
  RxNames : LongInt;                   { VALS des noms des groupes (indice = groupe) }
  RxGroupIdx : LongInt;                { compteur de groupes pendant la compilation }
  RxUni : Boolean;                     { u ou v }
  RxNamedSeen : Boolean;
  { execution }
  RxCode, RxStr, RxSLen, RxIgnore : LongInt;
  RxCaps : Array[0..1023] Of LongInt;
  RxRegs : Array[0..255] Of LongInt;
  RxBt, RxBtN, RxBtCap : LongInt;
  RxSteps : LongInt;
  RxMulti, RxDotAll, RxUnicode, RxCaseI : Boolean;

Procedure RxError(Msg : String);
Begin
  If RxErr Then Exit;
  RxErr := True;
  RxErrMsg := 'Invalid regular expression: /' + JxPStr(RxPat) + '/: ' + Msg;
End;

Function RxPeek : LongInt;
Begin
  If RxPos < RxLen Then RxPeek := JxSCh(RxPat, RxPos) Else RxPeek := -1;
End;

Function RxPeekAt(I : LongInt) : LongInt;
Begin
  If I < RxLen Then RxPeekAt := JxSCh(RxPat, I) Else RxPeekAt := -1;
End;

{ caractere suivant du motif (point de code en mode u) }
Function RxNextCh : LongInt;
Var C, D : LongInt;
Begin
  C := JxSCh(RxPat, RxPos);
  Inc(RxPos);
  If RxUni And (C >= $D800) And (C <= $DBFF) And (RxPos < RxLen) Then
  Begin
    D := JxSCh(RxPat, RxPos);
    If (D >= $DC00) And (D <= $DFFF) Then
    Begin
      Inc(RxPos);
      C := $10000 + ((C - $D800) Shl 10) + (D - $DC00);
    End;
  End;
  RxNextCh := C;
End;

Function RxIsSyntax(C : LongInt) : Boolean;
Begin
  RxIsSyntax := (C = 94) Or (C = 36) Or (C = 92) Or (C = 46) Or (C = 42) Or (C = 43) Or (C = 63) Or
                (C = 40) Or (C = 41) Or (C = 91) Or (C = 93) Or (C = 123) Or (C = 125) Or (C = 124) Or
                (C = 47);
End;

Function RxIsWordCh(C : LongInt) : Boolean;
Begin
  RxIsWordCh := ((C >= 97) And (C <= 122)) Or ((C >= 65) And (C <= 90)) Or ((C >= 48) And (C <= 57)) Or (C = 95);
End;

{ Canonicalize (insensible a la casse) }
Function RxCanon(C : LongInt) : LongInt;
Var U, I, J, K : LongInt;
Begin
  If RxUnicode Then
  Begin
    RxCanon := UniFold(C);
    Exit;
  End;
  If C < 128 Then
  Begin
    If (C >= 97) And (C <= 122) Then RxCanon := C - 32 Else RxCanon := C;
    Exit;
  End;
  U := UniUpper(C);
  If UniSpecUp(C, I, J, K) > 0 Then U := C;
  { pas de passage du non-ASCII vers l'ASCII }
  If (U < 128) Then U := C;
  RxCanon := U;
End;

{ --- classes : liste de plages dans un tampon temporaire --- }
Var
  RcLo, RcHi : Array[0..16383] Of LongInt;
  RcN : LongInt;

Procedure RcAdd(Lo, Hi : LongInt);
Begin
  If RcN < 16384 Then
  Begin
    RcLo[RcN] := Lo; RcHi[RcN] := Hi;
    Inc(RcN);
  End;
End;

Procedure RcAddEsc(K : LongInt);
Begin
  Case K Of
    100 : RcAdd(48, 57);
    115 :
      Begin
        RcAdd(9, 13); RcAdd(32, 32); RcAdd($A0, $A0); RcAdd($1680, $1680); RcAdd($2000, $200A);
        RcAdd($2028, $2029); RcAdd($202F, $202F); RcAdd($205F, $205F); RcAdd($3000, $3000); RcAdd($FEFF, $FEFF);
      End;
    119 :
      Begin
        RcAdd(48, 57); RcAdd(65, 90); RcAdd(95, 95); RcAdd(97, 122);
        If RxUnicode And RxCaseI Then
        Begin
          RcAdd($17F, $17F); RcAdd($212A, $212A);
        End;
      End;
  End;
End;

{ complement des plages [Base, RcN) }
Var RcTLo, RcTHi : Array[0..16383] Of LongInt;

Procedure RcSortFrom(Base : LongInt);
Var I, J, L, H : LongInt;
Begin
  For I := Base + 1 To RcN - 1 Do
  Begin
    L := RcLo[I]; H := RcHi[I];
    J := I - 1;
    While (J >= Base) And (RcLo[J] > L) Do
    Begin
      RcLo[J + 1] := RcLo[J]; RcHi[J + 1] := RcHi[J];
      Dec(J);
    End;
    RcLo[J + 1] := L; RcHi[J + 1] := H;
  End;
End;

Procedure RcNegateFrom(Base : LongInt);
Var I, N, Prev : LongInt;
Begin
  RcSortFrom(Base);
  N := RcN - Base;
  For I := 0 To N - 1 Do
  Begin
    RcTLo[I] := RcLo[Base + I]; RcTHi[I] := RcHi[Base + I];
  End;
  RcN := Base;
  Prev := 0;
  For I := 0 To N - 1 Do
  Begin
    If RcTLo[I] > Prev Then RcAdd(Prev, RcTLo[I] - 1);
    If RcTHi[I] + 1 > Prev Then Prev := RcTHi[I] + 1;
  End;
  If Prev <= $10FFFF Then RcAdd(Prev, $10FFFF);
End;

{ \u... dans le motif ; -1 si invalide }
Function RxUnicodeEsc : LongInt;
Var V, H, N, Save, Lo : LongInt;
Begin
  RxUnicodeEsc := -1;
  If RxPeek = 123 Then
  Begin
    If Not RxUni Then Exit;
    Inc(RxPos);
    V := 0; N := 0;
    Repeat
      H := LxHexVal(RxPeek);
      If H < 0 Then Break;
      V := V * 16 + H;
      If V > $10FFFF Then Exit;
      Inc(N); Inc(RxPos);
    Until False;
    If (N = 0) Or (RxPeek <> 125) Then Exit;
    Inc(RxPos);
    RxUnicodeEsc := V;
    Exit;
  End;
  V := 0;
  For N := 0 To 3 Do
  Begin
    H := LxHexVal(RxPeek);
    If H < 0 Then Exit;
    V := V * 16 + H;
    Inc(RxPos);
  End;
  { paire de substitution 😀 en mode u }
  If RxUni And (V >= $D800) And (V <= $DBFF) And (RxPeek = 92) And (RxPeekAt(RxPos + 1) = 117) Then
  Begin
    Save := RxPos;
    RxPos := RxPos + 2;
    Lo := 0;
    For N := 0 To 3 Do
    Begin
      H := LxHexVal(RxPeek);
      If H < 0 Then
      Begin
        Lo := -1;
        Break;
      End;
      Lo := Lo * 16 + H;
      Inc(RxPos);
    End;
    If (Lo >= $DC00) And (Lo <= $DFFF) Then V := $10000 + ((V - $D800) Shl 10) + (Lo - $DC00)
    Else RxPos := Save;
  End;
  RxUnicodeEsc := V;
End;

{ \p(...) : quelques proprietes (General_Category et Script de base) }
Function RxPropEsc(Neg : Boolean) : Boolean;
Var St, Base, I, R : LongInt; S, Nm, Vl : String;
Begin
  RxPropEsc := False;
  If RxPeek <> 123 Then
  Begin
    RxError('Invalid property name');
    Exit;
  End;
  Inc(RxPos);
  St := RxPos;
  While (RxPos < RxLen) And (RxPeek <> 125) Do Inc(RxPos);
  If RxPos >= RxLen Then
  Begin
    RxError('Invalid property name');
    Exit;
  End;
  S := JxPStr(JxSubStr(RxPat, St, RxPos - St));
  Inc(RxPos);
  Base := RcN;
  I := Pos('=', S);
  St := -1;
  If I > 0 Then
  Begin
    Nm := Copy(S, 1, I - 1); Vl := Copy(S, I + 1, 255);
    If (Nm = 'General_Category') Or (Nm = 'gc') Then St := UniFind('G', Vl)
    Else If (Nm = 'Script') Or (Nm = 'sc') Then St := UniFind('S', Vl)
    Else If (Nm = 'Script_Extensions') Or (Nm = 'scx') Then St := UniFind('X', Vl);
  End
  Else
  Begin
    St := UniFind('G', S);
    If St < 0 Then St := UniFind('B', S);
  End;
  If St < 0 Then
  Begin
    RxError('Invalid property name');
    Exit;
  End;
  R := UniDecode(St);
  For I := 0 To UniSetCnt[St] - 1 Do RcAdd(PJxL(R + I * 8)^, PJxL(R + I * 8 + 4)^);
  If Neg Then RcNegateFrom(Base);
  RxPropEsc := True;
End;

{ echappement de classe ou d'atome : Cls (dans [...]) ; renvoie le
  caractere (>= 0) ou -1 si une classe a ete ajoutee a la liste }
Function RxClassEscape(Cls : Boolean) : LongInt;
Var C, V, Base : LongInt;
Begin
  RxClassEscape := -2;
  If RxPos >= RxLen Then
  Begin
    RxError('\ at end of pattern');
    Exit;
  End;
  C := RxNextCh;
  Case C Of
    100, 115, 119 :
      Begin
        RcAddEsc(C);
        RxClassEscape := -1;
      End;
    68, 83, 87 :
      Begin
        Base := RcN;
        RcAddEsc(C + 32);
        RcNegateFrom(Base);
        RxClassEscape := -1;
      End;
    112, 80 :
      If RxUni Then
      Begin
        If RxPropEsc(C = 80) Then RxClassEscape := -1;
      End
      Else RxClassEscape := C;
    98 : If Cls Then RxClassEscape := 8 Else RxClassEscape := C;
    45 : If Cls Or Not RxUni Then RxClassEscape := 45 Else RxError('Invalid escape');
    116 : RxClassEscape := 9;
    110 : RxClassEscape := 10;
    118 : RxClassEscape := 11;
    102 : RxClassEscape := 12;
    114 : RxClassEscape := 13;
    48 :
      If Not ((RxPeek >= 48) And (RxPeek <= 57)) Then RxClassEscape := 0
      Else If RxUni Then RxError('Invalid decimal escape')
      Else
      Begin
        { octal ancien }
        V := 0;
        If (RxPeek >= 48) And (RxPeek <= 55) Then
        Begin
          V := RxNextCh - 48;
          If (RxPeek >= 48) And (RxPeek <= 55) Then V := V * 8 + RxNextCh - 48;
        End;
        RxClassEscape := V;
      End;
    99 :
      Begin
        V := RxPeek;
        If ((V >= 65) And (V <= 90)) Or ((V >= 97) And (V <= 122)) Then
        Begin
          Inc(RxPos);
          RxClassEscape := V Mod 32;
        End
        Else If Cls And Not RxUni And (((V >= 48) And (V <= 57)) Or (V = 95)) Then
        Begin
          Inc(RxPos);
          RxClassEscape := V Mod 32;
        End
        Else If RxUni Then RxError('Invalid unicode escape')
        Else
        Begin
          Dec(RxPos);
          RxClassEscape := 92;
        End;
      End;
    120 :
      Begin
        If (LxHexVal(RxPeek) >= 0) And (LxHexVal(RxPeekAt(RxPos + 1)) >= 0) Then
        Begin
          V := LxHexVal(RxPeek) * 16 + LxHexVal(RxPeekAt(RxPos + 1));
          RxPos := RxPos + 2;
          RxClassEscape := V;
        End
        Else If RxUni Then RxError('Invalid escape')
        Else RxClassEscape := 120;
      End;
    117 :
      Begin
        V := RxUnicodeEsc;
        If V < 0 Then
        Begin
          If RxUni Then RxError('Invalid Unicode escape')
          Else RxClassEscape := 117;
        End
        Else RxClassEscape := V;
      End;
    49..57 :
      If RxUni Then RxError('Invalid escape')
      Else
      Begin
        If (C <= 55) Then
        Begin
          V := C - 48;
          If (RxPeek >= 48) And (RxPeek <= 55) Then V := V * 8 + RxNextCh - 48;
          If (V < 32) And (RxPeek >= 48) And (RxPeek <= 55) Then V := V * 8 + RxNextCh - 48;
          RxClassEscape := V;
        End
        Else RxClassEscape := C;
      End;
  Else
    If RxUni And Not RxIsSyntax(C) Then RxError('Invalid escape')
    Else If Not RxUni And (C = 107) And RxNamedSeen And Not Cls Then RxError('Invalid named reference')
    Else RxClassEscape := C;
  End;
End;

Var RxLastNeg : Boolean; RxLastBase : LongInt;

{ [ ... ] : plages ajoutees a partir de RxLastBase }
Function RxClass : Boolean;
Var Neg : Boolean; Base, A, B : LongInt;
Begin
  RxClass := False;
  Inc(RxPos);
  Neg := False;
  If RxPeek = 94 Then
  Begin
    Neg := True;
    Inc(RxPos);
  End;
  Base := RcN;
  While (RxPos < RxLen) And (RxPeek <> 93) And Not RxErr Do
  Begin
    If RxPeek = 92 Then
    Begin
      Inc(RxPos);
      A := RxClassEscape(True);
    End
    Else A := RxNextCh;
    If RxErr Then Exit;
    If (RxPeek = 45) And (RxPeekAt(RxPos + 1) <> 93) And (RxPeekAt(RxPos + 1) <> -1) Then
    Begin
      Inc(RxPos);
      If RxPeek = 92 Then
      Begin
        Inc(RxPos);
        B := RxClassEscape(True);
      End
      Else B := RxNextCh;
      If RxErr Then Exit;
      If (A < 0) Or (B < 0) Then
      Begin
        If RxUni Then
        Begin
          RxError('Invalid character class');
          Exit;
        End;
        If A >= 0 Then RcAdd(A, A);
        RcAdd(45, 45);
        If B >= 0 Then RcAdd(B, B);
        Continue;
      End;
      If A > B Then
      Begin
        RxError('Range out of order in character class');
        Exit;
      End;
      RcAdd(A, B);
    End
    Else If A >= 0 Then RcAdd(A, A);
  End;
  If RxPeek <> 93 Then
  Begin
    RxError('Unterminated character class');
    Exit;
  End;
  Inc(RxPos);
  RxLastNeg := Neg;
  RxLastBase := Base;
  RxClass := True;
End;

{ quantificateur (n,m) a partir de RxPos (sur accolade) ; False sinon }
Function RxBraces(Var Mn, Mx : LongInt) : Boolean;
Var P : LongInt; D : Double;
Begin
  RxBraces := False;
  P := RxPos + 1;
  If Not ((RxPeekAt(P) >= 48) And (RxPeekAt(P) <= 57)) Then Exit;
  D := 0;
  While (RxPeekAt(P) >= 48) And (RxPeekAt(P) <= 57) Do
  Begin
    D := D * 10 + RxPeekAt(P) - 48;
    Inc(P);
  End;
  If D > 2147483646 Then D := 2147483646;
  Mn := Trunc(D); Mx := Mn;
  If RxPeekAt(P) = 44 Then
  Begin
    Inc(P);
    If (RxPeekAt(P) >= 48) And (RxPeekAt(P) <= 57) Then
    Begin
      D := 0;
      While (RxPeekAt(P) >= 48) And (RxPeekAt(P) <= 57) Do
      Begin
        D := D * 10 + RxPeekAt(P) - 48;
        Inc(P);
      End;
      If D > 2147483646 Then D := 2147483646;
      Mx := Trunc(D);
    End
    Else Mx := -1;
  End;
  If RxPeekAt(P) <> 125 Then Exit;
  RxPos := P + 1;
  RxBraces := True;
End;

{ nom de groupe <...> apres le '<' }
Function RxGroupName : LongInt;
Var C : LongInt; First : Boolean;
Begin
  RxGroupName := 0;
  LxBufReset;
  First := True;
  Repeat
    If RxPos >= RxLen Then
    Begin
      RxError('Invalid capture group name');
      Exit;
    End;
    If RxPeek = 62 Then Break;
    If RxPeek = 92 Then
    Begin
      Inc(RxPos);
      If RxPeek <> 117 Then
      Begin
        RxError('Invalid capture group name');
        Exit;
      End;
      Inc(RxPos);
      Inc(RxPos, 0);
      C := RxUnicodeEsc;
      If (C < 0) And (RxPeek = 123) Then C := -1;
    End
    Else
    Begin
      C := JxSCh(RxPat, RxPos); Inc(RxPos);
      If (C >= $D800) And (C <= $DBFF) And (RxPos < RxLen) And (JxSCh(RxPat, RxPos) >= $DC00) And (JxSCh(RxPat, RxPos) <= $DFFF) Then
      Begin
        C := $10000 + ((C - $D800) Shl 10) + (JxSCh(RxPat, RxPos) - $DC00);
        Inc(RxPos);
      End;
    End;
    If (C < 0) Or (First And Not LxIsIdStart(C)) Or (Not First And Not LxIsIdPart(C)) Then
    Begin
      RxError('Invalid capture group name');
      Exit;
    End;
    LxBufAddCp(C);
    First := False;
  Until False;
  Inc(RxPos);
  If LxBufN = 0 Then
  Begin
    RxError('Invalid capture group name');
    Exit;
  End;
  RxGroupName := JxAtom(LxBufStr);
End;

Function RxFindGroup(Name : LongInt) : LongInt;
Var I : LongInt;
Begin
  RxFindGroup := -1;
  For I := 1 To JxValsCap(RxNames) - 1 Do
    If JxValAt(RxNames, I)^.P = Name Then
    Begin
      RxFindGroup := I;
      Exit;
    End;
End;


{ ==================================================================== }
{ Arbre du motif                                                         }
{ ==================================================================== }
Const
  RN_EMPTY = 0; RN_CHAR = 1; RN_ANY = 2; RN_CLASS = 3; RN_ASSERT = 4; RN_GROUP = 5; RN_LOOK = 6;
  RN_BACKREF = 7; RN_QUANT = 8; RN_SEQ = 9; RN_ALT = 10; RN_NAMEDREF = 11;
  RX_MAXNODE = 32767;

Var
  RnT, RnA, RnNx, RnV1, RnV2, RnV3, RnV4 : Array[0..RX_MAXNODE] Of LongInt;
  RnN : LongInt;
  RpLo, RpHi : Array[0..32767] Of LongInt;
  RpN : LongInt;

Function RnNew(T : LongInt) : LongInt;
Begin
  If RnN >= RX_MAXNODE Then
  Begin
    RxError('Pattern too large');
    RnNew := 0;
    Exit;
  End;
  Inc(RnN);
  RnT[RnN] := T; RnA[RnN] := 0; RnNx[RnN] := 0;
  RnV1[RnN] := 0; RnV2[RnN] := 0; RnV3[RnN] := 0; RnV4[RnN] := 0;
  RnNew := RnN;
End;

{ classe : plages [Base, RcN) copiees dans le reservoir }
Function RnClassFrom(Neg : Boolean; Base : LongInt) : LongInt;
Var N, I : LongInt;
Begin
  N := RnNew(RN_CLASS);
  RcSortFrom(Base);
  RnV1[N] := RpN; RnV2[N] := 0; RnV3[N] := Ord(Neg);
  For I := Base To RcN - 1 Do
    If (RnV2[N] > 0) And (RcLo[I] <= RpHi[RpN - 1] + 1) Then
    Begin
      If RcHi[I] > RpHi[RpN - 1] Then RpHi[RpN - 1] := RcHi[I];
    End
    Else If RpN < 32767 Then
    Begin
      RpLo[RpN] := RcLo[I]; RpHi[RpN] := RcHi[I];
      Inc(RpN); Inc(RnV2[N]);
    End;
  RcN := Base;
  RnClassFrom := N;
End;

Function RpDisj(Back : Boolean) : LongInt; Forward;

Function RpAtom(Var Q : Boolean) : LongInt;
Var C, N, G, Kind, St, Nm, V, Base, Mn, Mx : LongInt;
Begin
  RpAtom := 0;
  Q := True;
  C := RxPeek;
  N := 0;
  Case C Of
    94 :
      Begin
        Inc(RxPos);
        N := RnNew(RN_ASSERT); RnV1[N] := 0; Q := False;
      End;
    36 :
      Begin
        Inc(RxPos);
        N := RnNew(RN_ASSERT); RnV1[N] := 1; Q := False;
      End;
    46 :
      Begin
        Inc(RxPos);
        N := RnNew(RN_ANY);
      End;
    91 :
      Begin
        If Not RxClass Then Exit;
        N := RnClassFrom(RxLastNeg, RxLastBase);
      End;
    40 :
      Begin
        Inc(RxPos);
        If RxPeek = 63 Then
        Begin
          Inc(RxPos);
          C := RxPeek;
          If C = 58 Then
          Begin
            Inc(RxPos);
            N := RnNew(RN_GROUP); RnV1[N] := 0;
            RnA[N] := RpDisj(False);
          End
          Else If (C = 61) Or (C = 33) Or ((C = 60) And ((RxPeekAt(RxPos + 1) = 61) Or (RxPeekAt(RxPos + 1) = 33))) Then
          Begin
            If C = 60 Then
            Begin
              Inc(RxPos);
              If RxPeek = 61 Then Kind := 2 Else Kind := 3;
            End
            Else If C = 61 Then Kind := 0 Else Kind := 1;
            Inc(RxPos);
            N := RnNew(RN_LOOK); RnV1[N] := Kind;
            RnA[N] := RpDisj(Kind >= 2);
            Q := Not RxUni And (Kind < 2);
          End
          Else If C = 60 Then
          Begin
            Inc(RxPos);
            Nm := RxGroupName;
            If RxErr Then Exit;
            Inc(RxGroupIdx);
            N := RnNew(RN_GROUP); RnV1[N] := RxGroupIdx;
            RnA[N] := RpDisj(False);
          End
          Else
          Begin
            RxError('Invalid group');
            Exit;
          End;
        End
        Else
        Begin
          Inc(RxGroupIdx);
          N := RnNew(RN_GROUP); RnV1[N] := RxGroupIdx;
          RnA[N] := RpDisj(False);
        End;
        If RxErr Then Exit;
        If RxPeek <> 41 Then
        Begin
          RxError('Unterminated group');
          Exit;
        End;
        Inc(RxPos);
      End;
    92 :
      Begin
        Inc(RxPos);
        C := RxPeek;
        If C = 98 Then
        Begin
          Inc(RxPos);
          N := RnNew(RN_ASSERT); RnV1[N] := 2; Q := False;
        End
        Else If C = 66 Then
        Begin
          Inc(RxPos);
          N := RnNew(RN_ASSERT); RnV1[N] := 3; Q := False;
        End
        Else If (C >= 49) And (C <= 57) Then
        Begin
          St := RxPos;
          V := 0;
          While (RxPeek >= 48) And (RxPeek <= 57) Do
          Begin
            V := V * 10 + RxNextCh - 48;
            If V > 100000 Then V := 100000;
          End;
          If V <= RxNGroups Then
          Begin
            N := RnNew(RN_BACKREF); RnV1[N] := V;
          End
          Else If RxUni Then
          Begin
            RxError('Invalid escape');
            Exit;
          End
          Else
          Begin
            RxPos := St;
            V := RxClassEscape(False);
            If RxErr Then Exit;
            N := RnNew(RN_CHAR); RnV1[N] := V;
          End;
        End
        Else If (C = 107) And (RxUni Or RxNamedSeen) Then
        Begin
          Inc(RxPos);
          If RxPeek <> 60 Then
          Begin
            RxError('Invalid named reference');
            Exit;
          End;
          Inc(RxPos);
          Nm := RxGroupName;
          If RxErr Then Exit;
          G := RxFindGroup(Nm);
          If G < 0 Then
          Begin
            RxError('Invalid named capture referenced');
            Exit;
          End;
          N := RnNew(RN_BACKREF); RnV1[N] := G;
        End
        Else
        Begin
          Base := RcN;
          V := RxClassEscape(False);
          If RxErr Then Exit;
          If V = -1 Then N := RnClassFrom(False, Base)
          Else
          Begin
            N := RnNew(RN_CHAR); RnV1[N] := V;
          End;
        End;
      End;
    41, 124, -1 : Exit;
    42, 43, 63 :
      Begin
        RxError('Nothing to repeat');
        Exit;
      End;
    123 :
      Begin
        If RxUni Then
        Begin
          RxError('Lone quantifier brackets');
          Exit;
        End;
        St := RxPos;
        If RxBraces(Mn, Mx) Then
        Begin
          RxError('Nothing to repeat');
          Exit;
        End;
        RxPos := St + 1;
        N := RnNew(RN_CHAR); RnV1[N] := 123;
      End;
    125, 93 :
      Begin
        If RxUni Then
        Begin
          RxError('Lone quantifier brackets');
          Exit;
        End;
        Inc(RxPos);
        N := RnNew(RN_CHAR); RnV1[N] := C;
      End;
  Else
    N := RnNew(RN_CHAR); RnV1[N] := RxNextCh;
  End;
  RpAtom := N;
End;

Function RpTerm : LongInt;
Var A, Q, C, Mn, Mx, Lo, N, St : LongInt; Greedy, Qok : Boolean;
Begin
  RpTerm := 0;
  Lo := RxGroupIdx;
  A := RpAtom(Qok);
  If (A = 0) Or RxErr Then Exit;
  C := RxPeek;
  Mn := -2;
  If C = 42 Then
  Begin
    Mn := 0; Mx := -1; Inc(RxPos);
  End
  Else If C = 43 Then
  Begin
    Mn := 1; Mx := -1; Inc(RxPos);
  End
  Else If C = 63 Then
  Begin
    Mn := 0; Mx := 1; Inc(RxPos);
  End
  Else If C = 123 Then
  Begin
    St := RxPos;
    If RxBraces(Mn, Mx) Then
    Begin
      If (Mx >= 0) And (Mx < Mn) Then
      Begin
        RxError('numbers out of order in {} quantifier');
        Exit;
      End;
    End
    Else
    Begin
      If RxUni Then
      Begin
        RxError('Incomplete quantifier');
        Exit;
      End;
      RxPos := St;
      Mn := -2;
    End;
  End;
  If Mn = -2 Then
  Begin
    RpTerm := A;
    Exit;
  End;
  If Not Qok Then
  Begin
    RxError('Nothing to repeat');
    Exit;
  End;
  Greedy := True;
  If RxPeek = 63 Then
  Begin
    Greedy := False;
    Inc(RxPos);
  End;
  N := RnNew(RN_QUANT);
  RnA[N] := A; RnV1[N] := Mn; RnV2[N] := Mx; RnV3[N] := Ord(Greedy);
  RnV4[N] := Lo * 65536 + RxGroupIdx;
  RpTerm := N;
End;

Function RpAlt : LongInt;
Var S, Last, T : LongInt;
Begin
  S := RnNew(RN_SEQ);
  Last := 0;
  While (RxPos < RxLen) And (RxPeek <> 124) And (RxPeek <> 41) And Not RxErr Do
  Begin
    T := RpTerm;
    If RxErr Then Break;
    If T = 0 Then
    Begin
      RxError('Unexpected character');
      Break;
    End;
    If Last = 0 Then RnA[S] := T Else RnNx[Last] := T;
    Last := T;
  End;
  RpAlt := S;
End;

Function RpDisj(Back : Boolean) : LongInt;
Var D, Last, A : LongInt;
Begin
  D := RnNew(RN_ALT);
  A := RpAlt;
  RnA[D] := A; Last := A;
  While (RxPeek = 124) And Not RxErr Do
  Begin
    Inc(RxPos);
    A := RpAlt;
    RnNx[Last] := A; Last := A;
  End;
  RpDisj := D;
End;

{ pre-passe : nombre de groupes et noms }
Procedure RxPrescan;
Var I, C, InCls, Nm, N, Save : LongInt;
Begin
  I := 0; InCls := 0; N := 0;
  RxNames := JxValsNew(16);
  RxNamedSeen := False;
  While I < RxLen Do
  Begin
    C := JxSCh(RxPat, I);
    If C = 92 Then
    Begin
      I := I + 2;
      Continue;
    End;
    If C = 91 Then InCls := 1
    Else If (C = 93) Then InCls := 0
    Else If (C = 40) And (InCls = 0) Then
    Begin
      If (I + 1 < RxLen) And (JxSCh(RxPat, I + 1) = 63) Then
      Begin
        If (I + 2 < RxLen) And (JxSCh(RxPat, I + 2) = 60) And (I + 3 < RxLen) And
           (JxSCh(RxPat, I + 3) <> 61) And (JxSCh(RxPat, I + 3) <> 33) Then
        Begin
          Inc(N);
          RxNamedSeen := True;
          Save := RxPos;
          RxPos := I + 3;
          Nm := RxGroupName;
          RxPos := Save;
          If RxErr Then Exit;
          If N >= JxValsCap(RxNames) Then
          Begin
            Save := JxValsNew(N * 2);
            JxCopy(RxNames + 8, Save + 8, JxValsCap(RxNames) * 16);
            RxNames := Save;
          End;
          If RxFindGroup(Nm) >= 0 Then
          Begin
            RxError('Duplicate capture group name');
            Exit;
          End;
          JxStrV(JxValAt(RxNames, N)^, Nm);
        End;
      End
      Else Inc(N);
    End;
    Inc(I);
  End;
  RxNGroups := N;
  PJxL(RxNames + 4)^ := N + 1;
End;

{ ==================================================================== }
{ Production du code                                                     }
{ ==================================================================== }
Var
  RgBuf, RgN, RgCap : LongInt;

Procedure RgW(W : LongInt);
Var Nw : LongInt;
Begin
  If RgN >= RgCap Then
  Begin
    Nw := JxRawAlloc(RgCap * 8);
    JxCopy(RgBuf, Nw, RgN * 4);
    JxRawFree(RgBuf);
    RgBuf := Nw; RgCap := RgCap * 2;
  End;
  PJxL(RgBuf + RgN * 4)^ := W;
  Inc(RgN);
End;

Procedure RgSet(I, V : LongInt);
Begin
  PJxL(RgBuf + I * 4)^ := V;
End;

Procedure RgNode(N : LongInt; Back : Boolean);
Var C, Bk, I, A, Cnt, St, J, R, Rj, Mn, Mx, Lo, Hi : LongInt; Kids : Array[0..1023] Of LongInt;
    Jumps : Array[0..255] Of LongInt; NJ : LongInt;
Begin
  If (N = 0) Or RxErr Then Exit;
  If Back Then Bk := RX_BACK Else Bk := 0;
  Case RnT[N] Of
    RN_CHAR :
      Begin
        If RxCaseI Then
        Begin
          RgW(RX_CHARI Or Bk); RgW(RxCanon(RnV1[N]));
        End
        Else
        Begin
          RgW(RX_CHAR Or Bk); RgW(RnV1[N]);
        End;
      End;
    RN_ANY :
      If (RxFlags And RF_S) <> 0 Then RgW(RX_ANYNL Or Bk) Else RgW(RX_ANY Or Bk);
    RN_CLASS :
      Begin
        If RnV3[N] <> 0 Then RgW(RX_NCLASS Or Bk) Else RgW(RX_CLASS Or Bk);
        RgW(RnV2[N]);
        For I := 0 To RnV2[N] - 1 Do
        Begin
          RgW(RpLo[RnV1[N] + I]); RgW(RpHi[RnV1[N] + I]);
        End;
      End;
    RN_ASSERT :
      Case RnV1[N] Of
        0 : If (RxFlags And RF_M) <> 0 Then RgW(RX_BOLM) Else RgW(RX_BOL);
        1 : If (RxFlags And RF_M) <> 0 Then RgW(RX_EOLM) Else RgW(RX_EOL);
        2 : RgW(RX_WORDB);
        3 : RgW(RX_NWORDB);
      End;
    RN_GROUP :
      If RnV1[N] = 0 Then RgNode(RnA[N], Back)
      Else
      Begin
        RgW(RX_SAVE);
        If Back Then RgW(RnV1[N] * 2 + 1) Else RgW(RnV1[N] * 2);
        RgNode(RnA[N], Back);
        RgW(RX_SAVE);
        If Back Then RgW(RnV1[N] * 2) Else RgW(RnV1[N] * 2 + 1);
      End;
    RN_LOOK :
      Begin
        RgW(RX_LOOK); RgW(RnV1[N]);
        St := RgN; RgW(0);
        RgNode(RnA[N], RnV1[N] >= 2);
        RgW(RX_SUCCESS);
        RgSet(St, RgN);
      End;
    RN_BACKREF :
      Begin
        RgW(RX_BACKREF Or Bk); RgW(RnV1[N]);
      End;
    RN_SEQ :
      Begin
        Cnt := 0;
        A := RnA[N];
        While (A <> 0) And (Cnt < 1024) Do
        Begin
          Kids[Cnt] := A; Inc(Cnt);
          A := RnNx[A];
        End;
        If Back Then
          For I := Cnt - 1 DownTo 0 Do RgNode(Kids[I], True)
        Else
          For I := 0 To Cnt - 1 Do RgNode(Kids[I], False);
      End;
    RN_ALT :
      Begin
        A := RnA[N];
        If RnNx[A] = 0 Then
        Begin
          RgNode(A, Back);
          Exit;
        End;
        NJ := 0;
        While A <> 0 Do
        Begin
          If RnNx[A] <> 0 Then
          Begin
            RgW(RX_SPLIT); RgW(RgN + 2); St := RgN; RgW(0);
            RgNode(A, Back);
            RgW(RX_JMP);
            If NJ < 256 Then
            Begin
              Jumps[NJ] := RgN; Inc(NJ);
            End;
            RgW(0);
            RgSet(St, RgN);
          End
          Else RgNode(A, Back);
          A := RnNx[A];
        End;
        For I := 0 To NJ - 1 Do RgSet(Jumps[I], RgN);
      End;
    RN_QUANT :
      Begin
        Mn := RnV1[N]; Mx := RnV2[N];
        Lo := RnV4[N] Div 65536; Hi := RnV4[N] Mod 65536;
        If Mx = 0 Then Exit;
        If (Mn = 1) And (Mx = 1) Then
        Begin
          RgNode(RnA[N], Back);
          Exit;
        End;
        If (Mn = 0) And (Mx = 1) Then
        Begin
          RgW(RX_SPLIT);
          If RnV3[N] <> 0 Then
          Begin
            RgW(RgN + 2); St := RgN; RgW(0);
          End
          Else
          Begin
            St := RgN; RgW(0); RgW(RgN + 1);
          End;
          R := RxNRegs; Inc(RxNRegs);
          RgW(RX_SETPOS); RgW(R);
          RgW(RX_RESET); RgW(Lo + 1); RgW(Hi);
          RgNode(RnA[N], Back);
          RgW(RX_CHKPOS); RgW(R);
          RgSet(St, RgN);
          Exit;
        End;
        If (Mx = -1) And (Mn <= 1) Then
        Begin
          If Mn = 1 Then
          Begin
            RgW(RX_RESET); RgW(Lo + 1); RgW(Hi);
            RgNode(RnA[N], Back);
          End;
          R := RxNRegs; Inc(RxNRegs);
          St := RgN;
          RgW(RX_SPLIT);
          If RnV3[N] <> 0 Then
          Begin
            RgW(RgN + 2); J := RgN; RgW(0);
          End
          Else
          Begin
            J := RgN; RgW(0); RgW(RgN + 1);
          End;
          RgW(RX_SETPOS); RgW(R);
          RgW(RX_RESET); RgW(Lo + 1); RgW(Hi);
          RgNode(RnA[N], Back);
          RgW(RX_CHKPOS); RgW(R);
          RgW(RX_JMP); RgW(St);
          RgSet(J, RgN);
          Exit;
        End;
        { (m,n) : compteur }
        R := RxNRegs; Inc(RxNRegs);
        Rj := RxNRegs; Inc(RxNRegs);
        RgW(RX_CNTINIT); RgW(R);
        St := RgN;
        RgW(RX_CNTLOOP); RgW(R); RgW(Mn); RgW(Mx); RgW(RnV3[N]); J := RgN; RgW(0);
        RgW(RX_SETPOS); RgW(Rj);
        RgW(RX_RESET); RgW(Lo + 1); RgW(Hi);
        RgNode(RnA[N], Back);
        RgW(RX_CHKPOS2); RgW(Rj); RgW(R); RgW(Mn);
        RgW(RX_CNTINC); RgW(R);
        RgW(RX_JMP); RgW(St);
        RgSet(J, RgN);
      End;
  End;
End;

{ compile le motif : programme (RAW) ou 0 avec RxErrMsg }
Function RxCompile(Pat, Fl : LongInt) : LongInt;
Var Root, P, I, C, Bits : LongInt;
Begin
  RxCompile := 0;
  RxErr := False; RxErrMsg := '';
  RxPat := Pat; RxLen := JxSLen(Pat); RxPos := 0;
  { drapeaux }
  Bits := 0;
  For I := 0 To JxSLen(Fl) - 1 Do
  Begin
    C := JxSCh(Fl, I);
    Case C Of
      100 : P := RF_D;
      103 : P := RF_G;
      105 : P := RF_I;
      109 : P := RF_M;
      115 : P := RF_S;
      117 : P := RF_U;
      118 : P := RF_V;
      121 : P := RF_Y;
    Else
      P := -1;
    End;
    If (P < 0) Or ((Bits And P) <> 0) Then
    Begin
      RxErr := True;
      RxErrMsg := 'Invalid regular expression flags';
      Exit;
    End;
    Bits := Bits Or P;
  End;
  If ((Bits And RF_U) <> 0) And ((Bits And RF_V) <> 0) Then
  Begin
    RxErr := True;
    RxErrMsg := 'Invalid regular expression flags';
    Exit;
  End;
  RxFlags := Bits;
  RxUni := (Bits And (RF_U Or RF_V)) <> 0;
  RxUnicode := RxUni;
  RxCaseI := (Bits And RF_I) <> 0;
  RxGroupIdx := 0; RxNRegs := 0; RnN := 0; RpN := 0; RcN := 0;
  Inc(JxNoGc);
  RxPrescan;
  If Not RxErr Then
  Begin
    Root := RpDisj(False);
    If Not RxErr And (RxPos < RxLen) Then
    Begin
      If RxPeek = 41 Then RxError('Unmatched '')''') Else RxError('Unexpected character');
    End;
  End;
  If RxErr Then
  Begin
    Dec(JxNoGc);
    Exit;
  End;
  RgCap := 256; RgBuf := JxRawAlloc(RgCap * 4); RgN := 0;
  { en-tete : [0] drapeaux [1] groupes [2] registres [3] noms (indice de VALS) }
  RgW(Bits); RgW(RxNGroups); RgW(0); RgW(0);
  RgNode(Root, False);
  RgW(RX_MATCH);
  RgSet(2, RxNRegs);
  P := JxGcAlloc(8 + RgN * 4, JT_RAW);
  JxCopy(RgBuf, P + 8, RgN * 4);
  PJxL(P + 4)^ := RgN;
  JxRawFree(RgBuf);
  Dec(JxNoGc);
  RxCompile := P;
End;

{ ==================================================================== }
{ Execution                                                              }
{ ==================================================================== }

Procedure RxBtPush(K, A, B : LongInt);
Var Nw : LongInt;
Begin
  If RxBtN >= RxBtCap Then
  Begin
    Nw := JxRawAlloc(RxBtCap * 24);
    JxCopy(RxBt, Nw, RxBtN * 12);
    JxRawFree(RxBt);
    RxBt := Nw; RxBtCap := RxBtCap * 2;
  End;
  PJxL(RxBt + RxBtN * 12)^ := K;
  PJxL(RxBt + RxBtN * 12 + 4)^ := A;
  PJxL(RxBt + RxBtN * 12 + 8)^ := B;
  Inc(RxBtN);
End;

{ caractere en Pos (vers l'avant) ; W : largeur ; -1 fin }
Function RxChF(Pos : LongInt; Var W : LongInt) : LongInt;
Var C, D : LongInt;
Begin
  W := 1;
  If Pos >= RxSLen Then
  Begin
    RxChF := -1;
    Exit;
  End;
  C := PJxW(RxStr + JXS_HDR + Pos * 2)^;
  If RxUnicode And (C >= $D800) And (C <= $DBFF) And (Pos + 1 < RxSLen) Then
  Begin
    D := PJxW(RxStr + JXS_HDR + Pos * 2 + 2)^;
    If (D >= $DC00) And (D <= $DFFF) Then
    Begin
      C := $10000 + ((C - $D800) Shl 10) + (D - $DC00);
      W := 2;
    End;
  End;
  RxChF := C;
End;

{ caractere avant Pos (vers l'arriere) }
Function RxChB(Pos : LongInt; Var W : LongInt) : LongInt;
Var C, D : LongInt;
Begin
  W := 1;
  If Pos <= 0 Then
  Begin
    RxChB := -1;
    Exit;
  End;
  C := PJxW(RxStr + JXS_HDR + (Pos - 1) * 2)^;
  If RxUnicode And (C >= $DC00) And (C <= $DFFF) And (Pos >= 2) Then
  Begin
    D := PJxW(RxStr + JXS_HDR + (Pos - 2) * 2)^;
    If (D >= $D800) And (D <= $DBFF) Then
    Begin
      C := $10000 + ((D - $D800) Shl 10) + (C - $DC00);
      W := 2;
    End;
  End;
  RxChB := C;
End;

Function RxInClass(Pc, C : LongInt) : Boolean;
Var N, I, Lo, Hi, X, Y : LongInt;
Begin
  RxInClass := False;
  N := PJxL(RxCode + Pc * 4)^;
  { recherche dichotomique : intervalles tries et disjoints }
  Lo := 0; Hi := N - 1;
  While Lo <= Hi Do
  Begin
    I := (Lo + Hi) Div 2;
    If C < PJxL(RxCode + (Pc + 1 + I * 2) * 4)^ Then Hi := I - 1
    Else If C > PJxL(RxCode + (Pc + 2 + I * 2) * 4)^ Then Lo := I + 1
    Else
    Begin
      RxInClass := True;
      Exit;
    End;
  End;
  If RxCaseI Then
  Begin
    X := RxCanon(C);
    Y := JxLower(C);
    If (X = C) And (Y = C) Then
    Begin
      X := JxUpper(C);
      If X = C Then Exit;
    End;
    For I := 0 To N - 1 Do
    Begin
      Lo := PJxL(RxCode + (Pc + 1 + I * 2) * 4)^; Hi := PJxL(RxCode + (Pc + 2 + I * 2) * 4)^;
      If ((X >= Lo) And (X <= Hi)) Or ((Y >= Lo) And (Y <= Hi)) Or
         ((JxUpper(C) >= Lo) And (JxUpper(C) <= Hi) And (Not RxUnicode Or (RxCanon(JxUpper(C)) = RxCanon(C)))) Then
      Begin
        RxInClass := True;
        Exit;
      End;
      { plages a casse : canoniser chaque bout }
      If (Hi - Lo < 512) And (C < 65536) Then
        If (RxCanon(Lo) <= RxCanon(C)) And (RxCanon(C) <= RxCanon(Hi)) And (Hi - Lo < 64) Then
        Begin
          X := Lo;
          While X <= Hi Do
          Begin
            If RxCanon(X) = RxCanon(C) Then
            Begin
              RxInClass := True;
              Exit;
            End;
            Inc(X);
          End;
        End;
    End;
  End;
End;

Function RxWordAt(Pos : LongInt) : Boolean;
Var C, W : LongInt;
Begin
  RxWordAt := False;
  If (Pos < 0) Or (Pos >= RxSLen) Then Exit;
  C := PJxW(RxStr + JXS_HDR + Pos * 2)^;
  RxWordAt := RxIsWordCh(C) Or (RxUnicode And RxCaseI And ((C = $17F) Or (C = $212A)));
End;

Function RxIsLT(C : LongInt) : Boolean;
Begin
  RxIsLT := (C = 10) Or (C = 13) Or (C = $2028) Or (C = $2029);
End;

{ automate : Pc de depart, Pos ; True si succes (RxEnd : position) }
Var RxEnd : LongInt;

Function RxRun(Pc, Pos : LongInt) : Boolean;
Var Base, Op, C, W, A, B, I, K, N, Kind, SubEnd, Mark, St, Cnt : LongInt; Ok, Fail : Boolean;
Begin
  RxRun := False;
  Base := RxBtN;
  Repeat
    Fail := False;
    Inc(RxSteps);
    Op := PJxL(RxCode + Pc * 4)^;
    Case Op And 63 Of
      RX_CHAR :
        Begin
          If (Op And RX_BACK) <> 0 Then C := RxChB(Pos, W) Else C := RxChF(Pos, W);
          If C <> PJxL(RxCode + Pc * 4 + 4)^ Then Fail := True
          Else
          Begin
            If (Op And RX_BACK) <> 0 Then Pos := Pos - W Else Pos := Pos + W;
            Pc := Pc + 2;
          End;
        End;
      RX_CHARI :
        Begin
          If (Op And RX_BACK) <> 0 Then C := RxChB(Pos, W) Else C := RxChF(Pos, W);
          If (C < 0) Or (RxCanon(C) <> PJxL(RxCode + Pc * 4 + 4)^) Then Fail := True
          Else
          Begin
            If (Op And RX_BACK) <> 0 Then Pos := Pos - W Else Pos := Pos + W;
            Pc := Pc + 2;
          End;
        End;
      RX_ANY, RX_ANYNL :
        Begin
          If (Op And RX_BACK) <> 0 Then C := RxChB(Pos, W) Else C := RxChF(Pos, W);
          If (C < 0) Or (((Op And 63) = RX_ANY) And RxIsLT(C)) Then Fail := True
          Else
          Begin
            If (Op And RX_BACK) <> 0 Then Pos := Pos - W Else Pos := Pos + W;
            Inc(Pc);
          End;
        End;
      RX_CLASS, RX_NCLASS :
        Begin
          If (Op And RX_BACK) <> 0 Then C := RxChB(Pos, W) Else C := RxChF(Pos, W);
          If C < 0 Then Fail := True
          Else
          Begin
            Ok := RxInClass(Pc + 1, C);
            If (Op And 63) = RX_NCLASS Then Ok := Not Ok;
            If Not Ok Then Fail := True
            Else
            Begin
              If (Op And RX_BACK) <> 0 Then Pos := Pos - W Else Pos := Pos + W;
              Pc := Pc + 2 + 2 * PJxL(RxCode + Pc * 4 + 4)^;
            End;
          End;
        End;
      RX_BOL : If Pos = 0 Then Inc(Pc) Else Fail := True;
      RX_EOL : If Pos = RxSLen Then Inc(Pc) Else Fail := True;
      RX_BOLM :
        If (Pos = 0) Or RxIsLT(PJxW(RxStr + JXS_HDR + (Pos - 1) * 2)^) Then Inc(Pc) Else Fail := True;
      RX_EOLM :
        If (Pos = RxSLen) Or RxIsLT(PJxW(RxStr + JXS_HDR + Pos * 2)^) Then Inc(Pc) Else Fail := True;
      RX_WORDB, RX_NWORDB :
        Begin
          Ok := RxWordAt(Pos - 1) <> RxWordAt(Pos);
          If (Op = RX_NWORDB) Then Ok := Not Ok;
          If Ok Then Inc(Pc) Else Fail := True;
        End;
      RX_SPLIT :
        Begin
          RxBtPush(BT_BRANCH, PJxL(RxCode + Pc * 4 + 8)^, Pos);
          Pc := PJxL(RxCode + Pc * 4 + 4)^;
        End;
      RX_JMP : Pc := PJxL(RxCode + Pc * 4 + 4)^;
      RX_SAVE :
        Begin
          A := PJxL(RxCode + Pc * 4 + 4)^;
          RxBtPush(BT_CAP, A, RxCaps[A]);
          RxCaps[A] := Pos;
          Pc := Pc + 2;
        End;
      RX_RESET :
        Begin
          A := PJxL(RxCode + Pc * 4 + 4)^; B := PJxL(RxCode + Pc * 4 + 8)^;
          For I := A To B Do
          Begin
            If RxCaps[I * 2] >= 0 Then
            Begin
              RxBtPush(BT_CAP, I * 2, RxCaps[I * 2]);
              RxCaps[I * 2] := -1;
            End;
            If RxCaps[I * 2 + 1] >= 0 Then
            Begin
              RxBtPush(BT_CAP, I * 2 + 1, RxCaps[I * 2 + 1]);
              RxCaps[I * 2 + 1] := -1;
            End;
          End;
          Pc := Pc + 3;
        End;
      RX_SETPOS :
        Begin
          A := PJxL(RxCode + Pc * 4 + 4)^;
          RxBtPush(BT_REG, A, RxRegs[A]);
          RxRegs[A] := Pos;
          Pc := Pc + 2;
        End;
      RX_CHKPOS :
        Begin
          A := PJxL(RxCode + Pc * 4 + 4)^;
          If RxRegs[A] = Pos Then Fail := True Else Pc := Pc + 2;
        End;
      RX_CHKPOS2 :
        Begin
          { iteration vide une fois le minimum atteint : echec }
          A := PJxL(RxCode + Pc * 4 + 4)^; K := PJxL(RxCode + Pc * 4 + 8)^;
          If (RxRegs[A] = Pos) And (RxRegs[K] >= PJxL(RxCode + Pc * 4 + 12)^) Then Fail := True
          Else Pc := Pc + 4;
        End;
      RX_CNTINIT :
        Begin
          A := PJxL(RxCode + Pc * 4 + 4)^;
          RxBtPush(BT_REG, A, RxRegs[A]);
          RxRegs[A] := 0;
          Pc := Pc + 2;
        End;
      RX_CNTINC :
        Begin
          A := PJxL(RxCode + Pc * 4 + 4)^;
          RxBtPush(BT_REG, A, RxRegs[A]);
          RxRegs[A] := RxRegs[A] + 1;
          Pc := Pc + 2;
        End;
      RX_CNTLOOP :
        Begin
          A := PJxL(RxCode + Pc * 4 + 4)^;
          Cnt := RxRegs[A];
          K := PJxL(RxCode + Pc * 4 + 8)^;      { min }
          N := PJxL(RxCode + Pc * 4 + 12)^;     { max }
          B := PJxL(RxCode + Pc * 4 + 20)^;     { sortie }
          If Cnt < K Then Pc := Pc + 6
          Else If (N >= 0) And (Cnt >= N) Then Pc := B
          Else If PJxL(RxCode + Pc * 4 + 16)^ <> 0 Then
          Begin
            RxBtPush(BT_BRANCH, B, Pos);
            Pc := Pc + 6;
          End
          Else
          Begin
            RxBtPush(BT_BRANCH, Pc + 6, Pos);
            Pc := B;
          End;
        End;
      RX_BACKREF :
        Begin
          A := PJxL(RxCode + Pc * 4 + 4)^;
          If (RxCaps[A * 2] < 0) Or (RxCaps[A * 2 + 1] < 0) Then Pc := Pc + 2
          Else
          Begin
            N := RxCaps[A * 2 + 1] - RxCaps[A * 2];
            Ok := True;
            If (Op And RX_BACK) <> 0 Then
            Begin
              If Pos - N < 0 Then Ok := False
              Else
                For I := 0 To N - 1 Do
                Begin
                  C := PJxW(RxStr + JXS_HDR + (Pos - N + I) * 2)^;
                  K := PJxW(RxStr + JXS_HDR + (RxCaps[A * 2] + I) * 2)^;
                  If (C <> K) And Not (RxCaseI And (RxCanon(C) = RxCanon(K))) Then
                  Begin
                    Ok := False;
                    Break;
                  End;
                End;
              If Ok Then Pos := Pos - N;
            End
            Else
            Begin
              If Pos + N > RxSLen Then Ok := False
              Else
                For I := 0 To N - 1 Do
                Begin
                  C := PJxW(RxStr + JXS_HDR + (Pos + I) * 2)^;
                  K := PJxW(RxStr + JXS_HDR + (RxCaps[A * 2] + I) * 2)^;
                  If (C <> K) And Not (RxCaseI And (RxCanon(C) = RxCanon(K))) Then
                  Begin
                    Ok := False;
                    Break;
                  End;
                End;
              If Ok Then Pos := Pos + N;
            End;
            If Ok Then Pc := Pc + 2 Else Fail := True;
          End;
        End;
      RX_LOOK :
        Begin
          Kind := PJxL(RxCode + Pc * 4 + 4)^;
          SubEnd := PJxL(RxCode + Pc * 4 + 8)^;
          Mark := RxBtN;
          Ok := RxRun(Pc + 3, Pos);
          If Kind And 1 = 0 Then
          Begin
            If Not Ok Then Fail := True
            Else
            Begin
              { garder les annulations de captures, oublier les branches }
              St := Mark;
              For I := Mark To RxBtN - 1 Do
                If PJxL(RxBt + I * 12)^ <> BT_BRANCH Then
                Begin
                  JxCopy(RxBt + I * 12, RxBt + St * 12, 12);
                  Inc(St);
                End;
              RxBtN := St;
              Pc := SubEnd;
            End;
          End
          Else
          Begin
            If Ok Then
            Begin
              { annuler les captures de l'assertion }
              While RxBtN > Mark Do
              Begin
                Dec(RxBtN);
                K := PJxL(RxBt + RxBtN * 12)^;
                If K = BT_CAP Then RxCaps[PJxL(RxBt + RxBtN * 12 + 4)^] := PJxL(RxBt + RxBtN * 12 + 8)^
                Else If K = BT_REG Then RxRegs[PJxL(RxBt + RxBtN * 12 + 4)^] := PJxL(RxBt + RxBtN * 12 + 8)^;
              End;
              Fail := True;
            End
            Else Pc := SubEnd;
          End;
        End;
      RX_SUCCESS, RX_MATCH :
        Begin
          RxEnd := Pos;
          RxRun := True;
          Exit;
        End;
    Else
      Fail := True;
    End;
    If Fail Then
    Begin
      { retour arriere }
      Repeat
        If RxBtN <= Base Then Exit;
        Dec(RxBtN);
        K := PJxL(RxBt + RxBtN * 12)^;
        A := PJxL(RxBt + RxBtN * 12 + 4)^; B := PJxL(RxBt + RxBtN * 12 + 8)^;
        If K = BT_BRANCH Then
        Begin
          Pc := A; Pos := B;
          Break;
        End
        Else If K = BT_CAP Then RxCaps[A] := B
        Else If K = BT_REG Then RxRegs[A] := B;
      Until False;
    End;
    If RxSteps > 200000000 Then
    Begin
      JxThrowRange('Regular expression too complex');
      Exit;
    End;
  Until False;
End;

{ recherche a partir de Start (Sticky : seulement a Start) ; captures dans RxCaps }
Function RxSearch(Prog, Str, Start : LongInt; Sticky : Boolean) : LongInt;
Var Fl, NG, I, P : LongInt;
Begin
  RxSearch := -1;
  RxCode := Prog + 8;
  Fl := PJxL(RxCode)^;
  NG := PJxL(RxCode + 4)^;
  RxStr := Str; RxSLen := JxSLen(Str);
  RxUnicode := (Fl And (RF_U Or RF_V)) <> 0;
  RxCaseI := (Fl And RF_I) <> 0;
  If RxBt = 0 Then
  Begin
    RxBtCap := 4096;
    RxBt := JxRawAlloc(RxBtCap * 12);
  End;
  RxSteps := 0;
  P := Start;
  While P <= RxSLen Do
  Begin
    For I := 0 To NG * 2 + 1 Do RxCaps[I] := -1;
    For I := 0 To 255 Do RxRegs[I] := -1;
    RxBtN := 0;
    RxCaps[0] := P;
    If RxRun(4, P) Then
    Begin
      RxCaps[1] := RxEnd;
      RxSearch := P;
      Exit;
    End;
    If JxExc Then Exit;
    If Sticky Then Exit;
    { ne pas couper une paire de substitution en mode u }
    If RxUnicode And (P < RxSLen) And (PJxW(Str + JXS_HDR + P * 2)^ >= $D800) And
       (PJxW(Str + JXS_HDR + P * 2)^ <= $DBFF) And (P + 1 < RxSLen) And
       (PJxW(Str + JXS_HDR + P * 2 + 2)^ >= $DC00) And (PJxW(Str + JXS_HDR + P * 2 + 2)^ <= $DFFF) Then
      P := P + 2
    Else Inc(P);
  End;
End;
