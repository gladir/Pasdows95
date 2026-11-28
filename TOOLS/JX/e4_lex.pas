{ ==================================================================== }
{ Moteur Jx : analyse lexicale (ECMAScript 2023)                         }
{ ==================================================================== }

Const
  { genres de jetons }
  T_EOF = 0; T_ID = 1; T_NUM = 2; T_STR = 3; T_PUNC = 4; T_TPL = 5; T_REGEX = 6; T_BIGINT = 7;
  T_PRIV = 8;
  { ponctuation }
  P_LBRACE = 1; P_RBRACE = 2; P_LPAREN = 3; P_RPAREN = 4; P_LBRACK = 5; P_RBRACK = 6; P_DOT = 7;
  P_ELLIPSIS = 8; P_SEMI = 9; P_COMMA = 10; P_LT = 11; P_GT = 12; P_LE = 13; P_GE = 14; P_EQ = 15;
  P_NE = 16; P_SEQ = 17; P_SNE = 18; P_PLUS = 19; P_MINUS = 20; P_STAR = 21; P_PERCENT = 22;
  P_POW = 23; P_INC = 24; P_DEC = 25; P_SHL = 26; P_SAR = 27; P_SHR = 28; P_AMP = 29; P_BAR = 30;
  P_CARET = 31; P_NOT = 32; P_TILDE = 33; P_AND = 34; P_OR = 35; P_NULLISH = 36; P_QUESTION = 37;
  P_OPTCHAIN = 38; P_COLON = 39; P_ASSIGN = 40; P_ADDA = 41; P_SUBA = 42; P_MULA = 43; P_MODA = 44;
  P_POWA = 45; P_SHLA = 46; P_SARA = 47; P_SHRA = 48; P_ANDA = 49; P_ORA = 50; P_XORA = 51;
  P_LANDA = 52; P_LORA = 53; P_NULLA = 54; P_ARROW = 55; P_DIV = 56; P_DIVA = 57; P_AT = 58;
  P_HASH = 59;
  { parties de gabarit }
  TP_FULL = 0; TP_HEAD = 1; TP_MIDDLE = 2; TP_TAIL = 3;

Type
  TJxLexSave = Record
    Pos, Line, LineSt, TokT, TokOp, TokS, TokE, TokStr, TokRaw, TokLine, TokCol, TokFl : LongInt;
    TokV : Double;
    TokNL : Boolean;
  End;

Var
  LxSrc, LxLen, LxPos, LxLine, LxLineSt : LongInt;
  LxTokT, LxTokOp, LxTokS, LxTokE, LxTokLine, LxTokCol : LongInt;
  LxTokV : Double;
  LxTokStr : LongInt;              { identifiant (atome), chaine, motif ; BigInt : chiffres }
  LxTokRaw : LongInt;              { gabarit : texte brut ; expression rationnelle : drapeaux }
  LxTokNL : Boolean;               { fin de ligne avant le jeton }
  { drapeaux du jeton : 1 echappement dans l'identifiant, 2 octal ancien
    (litteral ou sequence), 4 gabarit sans valeur cuite, 8 \8 \9,
    16 BigInt base, 32 numerique commencant par 0 (non octal) }
  LxTokFl : LongInt;
  LxErr : Boolean;
  LxErrMsg : String;
  LxErrLine, LxErrCol : LongInt;
  LxModule : Boolean;              { but Module : pas de commentaires HTML }
  LxBuf : LongInt;                 { tampon de chaines (VALS-like brut) }
  LxBufCap, LxBufN : LongInt;

Procedure LxError(Msg : String);
Begin
  If LxErr Then Exit;
  LxErr := True;
  LxErrMsg := Msg;
  LxErrLine := LxTokLine;
  LxErrCol := LxTokCol;
  LxTokT := T_EOF;
End;

Procedure LxErrorAt(Msg : String);
Begin
  If LxErr Then Exit;
  LxErr := True;
  LxErrMsg := Msg;
  LxErrLine := LxLine;
  LxErrCol := LxPos - LxLineSt + 1;
  LxTokT := T_EOF;
End;

Function LxCh(I : LongInt) : LongInt;
Begin
  LxCh := 0;
  If (I < 0) Or (I >= LxLen) Then LxCh := -1
  Else LxCh := PJxW(LxSrc + JXS_HDR + I * 2)^;
End;

Function LxIsLT(C : LongInt) : Boolean;
Begin
  LxIsLT := (C = 10) Or (C = 13) Or (C = $2028) Or (C = $2029);
End;

Function LxIsIdStart(C : LongInt) : Boolean;
Begin
  LxIsIdStart := UniIsIdStart(C);
End;

Function LxIsIdPart(C : LongInt) : Boolean;
Begin
  LxIsIdPart := UniIsIdCont(C);
End;

Function LxHexVal(C : LongInt) : LongInt;
Begin
  LxHexVal := 0;
  If (C >= 48) And (C <= 57) Then LxHexVal := C - 48
  Else If (C >= 97) And (C <= 102) Then LxHexVal := C - 87
  Else If (C >= 65) And (C <= 70) Then LxHexVal := C - 55
  Else LxHexVal := -1;
End;

{ --- tampon de construction de chaines (unites UTF-16) --- }
Procedure LxBufReset;
Begin
  LxBufN := 0;
End;

Procedure LxBufAdd(C : LongInt);
Var Nw : LongInt;
Begin
  If LxBufN >= LxBufCap Then
  Begin
    Nw := JxRawAlloc(LxBufCap * 4);
    JxCopy(LxBuf, Nw, LxBufN * 2);
    JxRawFree(LxBuf);
    LxBuf := Nw; LxBufCap := LxBufCap * 2;
  End;
  PJxW(LxBuf + LxBufN * 2)^ := C And $FFFF;
  Inc(LxBufN);
End;

{ point de code (> $FFFF : paire de substitution) }
Procedure LxBufAddCp(C : LongInt);
Begin
  If C > $FFFF Then
  Begin
    C := C - $10000;
    LxBufAdd($D800 + (C Shr 10));
    LxBufAdd($DC00 + (C And $3FF));
  End
  Else LxBufAdd(C);
End;

Function LxBufStr : LongInt;
Var P : LongInt;
Begin
  LxBufStr := 0;
  P := JxStrNew(LxBufN);
  JxCopy(LxBuf, P + JXS_HDR, LxBufN * 2);
  LxBufStr := P;
End;

Procedure LxInit(Src : LongInt);
Begin
  LxSrc := Src; LxLen := JxSLen(Src); LxPos := 0; LxLine := 1; LxLineSt := 0;
  LxErr := False; LxErrMsg := ''; LxTokT := T_EOF; LxTokNL := False; LxTokFl := 0;
  If LxBuf = 0 Then
  Begin
    LxBufCap := 4096;
    LxBuf := JxRawAlloc(LxBufCap * 2);
  End;
  { #! en tete }
  If (LxCh(0) = 35) And (LxCh(1) = 33) Then
    While (LxPos < LxLen) And Not LxIsLT(LxCh(LxPos)) Do Inc(LxPos);
End;

Procedure LxSave(Var S : TJxLexSave);
Begin
  S.Pos := LxPos; S.Line := LxLine; S.LineSt := LxLineSt; S.TokT := LxTokT; S.TokOp := LxTokOp;
  S.TokS := LxTokS; S.TokE := LxTokE; S.TokStr := LxTokStr; S.TokRaw := LxTokRaw;
  S.TokLine := LxTokLine; S.TokCol := LxTokCol; S.TokFl := LxTokFl; S.TokV := LxTokV;
  S.TokNL := LxTokNL;
End;

Procedure LxRestore(Var S : TJxLexSave);
Begin
  LxPos := S.Pos; LxLine := S.Line; LxLineSt := S.LineSt; LxTokT := S.TokT; LxTokOp := S.TokOp;
  LxTokS := S.TokS; LxTokE := S.TokE; LxTokStr := S.TokStr; LxTokRaw := S.TokRaw;
  LxTokLine := S.TokLine; LxTokCol := S.TokCol; LxTokFl := S.TokFl; LxTokV := S.TokV;
  LxTokNL := S.TokNL;
End;

Procedure LxNewLine(C : LongInt);
Begin
  { CR LF : une seule fin de ligne }
  If (C = 13) And (LxCh(LxPos) = 10) Then Inc(LxPos);
  Inc(LxLine);
  LxLineSt := LxPos;
End;

{ espaces, fins de ligne et commentaires ; LxTokNL si fin de ligne }
Procedure LxSkip;
Var C, D : LongInt; LineStart : Boolean;
Begin
  LineStart := (LxPos = 0) Or LxTokNL;
  While LxPos < LxLen Do
  Begin
    C := PJxW(LxSrc + JXS_HDR + LxPos * 2)^;
    If LxIsLT(C) Then
    Begin
      Inc(LxPos);
      LxNewLine(C);
      LxTokNL := True;
      LineStart := True;
    End
    Else If JxIsWs(C) Then Inc(LxPos)
    Else If C = 47 Then
    Begin
      D := LxCh(LxPos + 1);
      If D = 47 Then
      Begin
        While (LxPos < LxLen) And Not LxIsLT(LxCh(LxPos)) Do Inc(LxPos);
      End
      Else If D = 42 Then
      Begin
        LxPos := LxPos + 2;
        Repeat
          If LxPos >= LxLen Then
          Begin
            LxErrorAt('Unterminated comment');
            Exit;
          End;
          C := LxCh(LxPos);
          Inc(LxPos);
          If (C = 42) And (LxCh(LxPos) = 47) Then
          Begin
            Inc(LxPos);
            Break;
          End;
          If LxIsLT(C) Then
          Begin
            LxNewLine(C);
            LxTokNL := True;
            LineStart := True;
          End;
        Until False;
      End
      Else Exit;
    End
    Else If (C = 60) And Not LxModule And (LxCh(LxPos + 1) = 33) And (LxCh(LxPos + 2) = 45) And
            (LxCh(LxPos + 3) = 45) Then
    Begin
      { <!-- commentaire HTML (annexe B) }
      While (LxPos < LxLen) And Not LxIsLT(LxCh(LxPos)) Do Inc(LxPos);
    End
    Else If (C = 45) And LineStart And Not LxModule And (LxCh(LxPos + 1) = 45) And (LxCh(LxPos + 2) = 62) Then
    Begin
      { --> en debut de ligne }
      While (LxPos < LxLen) And Not LxIsLT(LxCh(LxPos)) Do Inc(LxPos);
    End
    Else Exit;
  End;
End;

{ \uXXXX ou \u(...) apres le \ (LxPos sur u) ; -1 si invalide }
Function LxUniEsc : LongInt;
Var V, H, N : LongInt;
Begin
  LxUniEsc := -1;
  If LxCh(LxPos) <> 117 Then Exit;
  Inc(LxPos);
  If LxCh(LxPos) = 123 Then
  Begin
    Inc(LxPos);
    V := 0; N := 0;
    Repeat
      H := LxHexVal(LxCh(LxPos));
      If H < 0 Then Break;
      V := V * 16 + H;
      If V > $10FFFF Then Exit;
      Inc(N); Inc(LxPos);
    Until False;
    If (N = 0) Or (LxCh(LxPos) <> 125) Then Exit;
    Inc(LxPos);
    LxUniEsc := V;
    Exit;
  End;
  V := 0;
  For N := 0 To 3 Do
  Begin
    H := LxHexVal(LxCh(LxPos));
    If H < 0 Then Exit;
    V := V * 16 + H;
    Inc(LxPos);
  End;
  LxUniEsc := V;
End;

{ point de code a LxPos (paires de substitution) }
Function LxCpAt(I : LongInt; Var W : LongInt) : LongInt;
Var C, D : LongInt;
Begin
  LxCpAt := 0;
  C := LxCh(I); W := 1;
  If (C >= $D800) And (C <= $DBFF) Then
  Begin
    D := LxCh(I + 1);
    If (D >= $DC00) And (D <= $DFFF) Then
    Begin
      C := $10000 + ((C - $D800) Shl 10) + (D - $DC00);
      W := 2;
    End;
  End;
  LxCpAt := C;
End;

Procedure LxIdent;
Var C, W : LongInt; First : Boolean; P : LongInt;
Begin
  LxBufReset;
  First := True;
  Repeat
    C := LxCpAt(LxPos, W);
    If C = 92 Then
    Begin
      Inc(LxPos);
      C := LxUniEsc;
      LxTokFl := LxTokFl Or 1;
      If (C < 0) Or (First And Not LxIsIdStart(C)) Or (Not First And Not LxIsIdPart(C)) Then
      Begin
        LxErrorAt('Invalid Unicode escape sequence');
        Exit;
      End;
      LxBufAddCp(C);
    End
    Else If (First And LxIsIdStart(C)) Or (Not First And LxIsIdPart(C)) Then
    Begin
      LxBufAddCp(C);
      LxPos := LxPos + W;
    End
    Else Break;
    First := False;
  Until False;
  P := LxBufStr;
  LxTokStr := JxAtom(P);
End;

{ chiffres avec separateurs _ (base B) vers le tampon ; False si _ mal place }
Function LxDigits(B : LongInt; Var Any : Boolean) : Boolean;
Var C, V : LongInt; LastSep : Boolean;
Begin
  LxDigits := False;
  Any := False; LastSep := False;
  Repeat
    C := LxCh(LxPos);
    If C = 95 Then
    Begin
      If Not Any Or LastSep Then Exit;
      LastSep := True;
      Inc(LxPos);
      Continue;
    End;
    V := LxHexVal(C);
    If (V < 0) Or (V >= B) Then Break;
    LxBufAdd(C);
    Any := True; LastSep := False;
    Inc(LxPos);
  Until False;
  If LastSep Then Exit;
  LxDigits := True;
End;

Procedure LxNumber;
Var C, B, Bits, I, St : LongInt; Any, Ok, IsInt, Leg : Boolean; P : LongInt; R : Double;
Begin
  LxTokT := T_NUM;
  LxBufReset;
  C := LxCh(LxPos);
  IsInt := True;
  If (C = 48) And (((LxCh(LxPos + 1) Or 32) = 120) Or ((LxCh(LxPos + 1) Or 32) = 111) Or
                   ((LxCh(LxPos + 1) Or 32) = 98)) Then
  Begin
    C := LxCh(LxPos + 1) Or 32;
    If C = 120 Then
    Begin
      B := 16; Bits := 4;
    End
    Else If C = 111 Then
    Begin
      B := 8; Bits := 3;
    End
    Else
    Begin
      B := 2; Bits := 1;
    End;
    LxPos := LxPos + 2;
    If Not LxDigits(B, Any) Or Not Any Then
    Begin
      LxErrorAt('Invalid or unexpected token');
      Exit;
    End;
    P := LxBufStr;
    If LxCh(LxPos) = 110 Then
    Begin
      Inc(LxPos);
      LxTokT := T_BIGINT; LxTokStr := P; LxTokV := B;
    End
    Else LxTokV := JxPow2Radix(P, 0, JxSLen(P), Bits);
  End
  Else
  Begin
    Leg := False;
    If (C = 48) And (LxCh(LxPos + 1) >= 48) And (LxCh(LxPos + 1) <= 57) Then
    Begin
      { 0777 (octal ancien) ou 089 (decimal commencant par 0) }
      St := LxPos;
      Leg := True;
      While (LxCh(LxPos) >= 48) And (LxCh(LxPos) <= 57) Do
      Begin
        If LxCh(LxPos) >= 56 Then Leg := False;
        Inc(LxPos);
      End;
      LxTokFl := LxTokFl Or 2;
      If Leg Then
      Begin
        R := 0;
        For I := St To LxPos - 1 Do R := R * 8 + (LxCh(I) - 48);
        LxTokV := R;
        If LxIsIdStart(LxCh(LxPos)) Or ((LxCh(LxPos) >= 48) And (LxCh(LxPos) <= 57)) Or (LxCh(LxPos) = 95) Then
          LxErrorAt('Invalid or unexpected token');
        Exit;
      End;
      For I := St To LxPos - 1 Do LxBufAdd(LxCh(I));
      If LxCh(LxPos) = 95 Then
      Begin
        LxErrorAt('Numeric separators are not allowed here');
        Exit;
      End;
      IsInt := True;
      If LxCh(LxPos) = 46 Then
      Begin
        IsInt := False;
        LxBufAdd(46);
        Inc(LxPos);
        If Not LxDigits(10, Any) Then
        Begin
          LxErrorAt('Invalid or unexpected token');
          Exit;
        End;
      End;
    End
    Else
    Begin
      If (C = 48) And (LxCh(LxPos + 1) = 95) Then
      Begin
        LxErrorAt('Numeric separator can not be used after leading 0.');
        Exit;
      End;
      If C <> 46 Then
        If Not LxDigits(10, Any) Then
        Begin
          LxErrorAt('Invalid or unexpected token');
          Exit;
        End;
      If LxCh(LxPos) = 46 Then
      Begin
        IsInt := False;
        LxBufAdd(46);
        Inc(LxPos);
        If LxCh(LxPos) = 95 Then
        Begin
          LxErrorAt('Invalid or unexpected token');
          Exit;
        End;
        If Not LxDigits(10, Any) Then
        Begin
          LxErrorAt('Invalid or unexpected token');
          Exit;
        End;
      End;
    End;
    C := LxCh(LxPos);
    If (C = 101) Or (C = 69) Then
    Begin
      IsInt := False;
      LxBufAdd(101);
      Inc(LxPos);
      C := LxCh(LxPos);
      If (C = 43) Or (C = 45) Then
      Begin
        LxBufAdd(C);
        Inc(LxPos);
      End;
      If Not LxDigits(10, Any) Or Not Any Then
      Begin
        LxErrorAt('Invalid or unexpected token');
        Exit;
      End;
    End;
    P := LxBufStr;
    If (LxCh(LxPos) = 110) And IsInt And ((LxTokFl And 2) = 0) Then
    Begin
      Inc(LxPos);
      LxTokT := T_BIGINT; LxTokStr := P; LxTokV := 10;
    End
    Else
    Begin
      Ok := JxDecParse(P, 0, JxSLen(P), R);
      If Not Ok Then
      Begin
        LxErrorAt('Invalid or unexpected token');
        Exit;
      End;
      LxTokV := R;
    End;
  End;
  { un nombre ne peut etre suivi d'un identifiant ou d'un chiffre }
  C := LxCh(LxPos);
  If LxIsIdStart(C) Or ((C >= 48) And (C <= 57)) Or (C = 92) Then
    LxErrorAt('Invalid or unexpected token');
End;

{ sequence d'echappement (LxPos apres \) ; Tpl : gabarit (octal interdit,
  invalide -> -2) ; renvoie -1 pour une continuation de ligne }
Function LxEscape(Tpl : Boolean) : LongInt;
Var C, V, H, N : LongInt;
Begin
  LxEscape := 0;
  C := LxCh(LxPos);
  Inc(LxPos);
  LxEscape := -2;
  Case C Of
    98 : LxEscape := 8;
    116 : LxEscape := 9;
    110 : LxEscape := 10;
    118 : LxEscape := 11;
    102 : LxEscape := 12;
    114 : LxEscape := 13;
    10, $2028, $2029 :
      Begin
        LxNewLine(C);
        LxEscape := -1;
      End;
    13 :
      Begin
        LxNewLine(C);
        LxEscape := -1;
      End;
    120 :
      Begin
        H := LxHexVal(LxCh(LxPos));
        N := LxHexVal(LxCh(LxPos + 1));
        If (H < 0) Or (N < 0) Then Exit;
        LxPos := LxPos + 2;
        LxEscape := H * 16 + N;
      End;
    117 :
      Begin
        Dec(LxPos);
        V := LxUniEsc;
        If V < 0 Then Exit;
        LxEscape := V;
      End;
    48..55 :
      Begin
        If (C = 48) And Not ((LxCh(LxPos) >= 48) And (LxCh(LxPos) <= 57)) Then
        Begin
          LxEscape := 0;
          Exit;
        End;
        If Tpl Then Exit;
        LxTokFl := LxTokFl Or 2;
        V := C - 48;
        If (LxCh(LxPos) >= 48) And (LxCh(LxPos) <= 55) Then
        Begin
          V := V * 8 + LxCh(LxPos) - 48;
          Inc(LxPos);
          If (C <= 51) And (LxCh(LxPos) >= 48) And (LxCh(LxPos) <= 55) Then
          Begin
            V := V * 8 + LxCh(LxPos) - 48;
            Inc(LxPos);
          End;
        End;
        LxEscape := V;
      End;
    56, 57 :
      Begin
        If Tpl Then Exit;
        LxTokFl := LxTokFl Or 8;
        LxEscape := C;
      End;
    -1 : LxEscape := -3;
  Else
    LxEscape := C;
  End;
End;

Procedure LxString(Q : LongInt);
Var C, V : LongInt;
Begin
  LxTokT := T_STR;
  LxBufReset;
  Inc(LxPos);
  Repeat
    If LxPos >= LxLen Then
    Begin
      LxErrorAt('Invalid or unexpected token');
      Exit;
    End;
    C := PJxW(LxSrc + JXS_HDR + LxPos * 2)^;
    If C = Q Then
    Begin
      Inc(LxPos);
      Break;
    End;
    If (C = 10) Or (C = 13) Then
    Begin
      LxErrorAt('Invalid or unexpected token');
      Exit;
    End;
    If C = 92 Then
    Begin
      Inc(LxPos);
      V := LxEscape(False);
      If V = -2 Then
      Begin
        LxErrorAt('Invalid hexadecimal escape sequence');
        Exit;
      End;
      If V = -3 Then
      Begin
        LxErrorAt('Invalid or unexpected token');
        Exit;
      End;
      If V >= 0 Then LxBufAddCp(V);
    End
    Else
    Begin
      LxBufAdd(C);
      Inc(LxPos);
    End;
  Until False;
  LxTokStr := LxBufStr;
End;

{ partie de gabarit a partir de LxPos (apres l'apostrophe inverse ou l'accolade) : cuite et brute }
Procedure LxTemplate(First : Boolean);
Var C, V, St, RawSt, I : LongInt; Bad : Boolean; Raw : LongInt;
Begin
  LxTokT := T_TPL;
  LxBufReset;
  Bad := False;
  RawSt := LxPos;
  Repeat
    If LxPos >= LxLen Then
    Begin
      LxErrorAt('Unterminated template literal');
      Exit;
    End;
    C := LxCh(LxPos);
    If C = 96 Then
    Begin
      St := LxPos;
      Inc(LxPos);
      If First Then LxTokOp := TP_FULL Else LxTokOp := TP_TAIL;
      Break;
    End;
    If (C = 36) And (LxCh(LxPos + 1) = 123) Then
    Begin
      St := LxPos;
      LxPos := LxPos + 2;
      If First Then LxTokOp := TP_HEAD Else LxTokOp := TP_MIDDLE;
      Break;
    End;
    If C = 92 Then
    Begin
      Inc(LxPos);
      V := LxEscape(True);
      If V <= -2 Then
      Begin
        Bad := True;
        If V = -3 Then
        Begin
          LxErrorAt('Unterminated template literal');
          Exit;
        End;
      End
      Else If V >= 0 Then LxBufAddCp(V);
    End
    Else If (C = 13) Then
    Begin
      Inc(LxPos);
      LxNewLine(C);
      LxBufAdd(10);
    End
    Else
    Begin
      Inc(LxPos);
      If LxIsLT(C) Then LxNewLine(C);
      LxBufAdd(C);
    End;
  Until False;
  If Bad Then
  Begin
    LxTokFl := LxTokFl Or 4;
    LxTokStr := 0;
  End
  Else LxTokStr := LxBufStr;
  { texte brut : CR LF et CR -> LF }
  LxBufReset;
  I := RawSt;
  While I < St Do
  Begin
    C := LxCh(I);
    If C = 13 Then
    Begin
      LxBufAdd(10);
      If LxCh(I + 1) = 10 Then Inc(I);
    End
    Else LxBufAdd(C);
    Inc(I);
  End;
  Raw := LxBufStr;
  LxTokRaw := Raw;
End;

Procedure LxPunc;
Var C, D, E, F : LongInt;
Begin
  LxTokT := T_PUNC;
  C := LxCh(LxPos); D := LxCh(LxPos + 1); E := LxCh(LxPos + 2); F := LxCh(LxPos + 3);
  Inc(LxPos);
  Case C Of
    123 : LxTokOp := P_LBRACE;
    125 : LxTokOp := P_RBRACE;
    40 : LxTokOp := P_LPAREN;
    41 : LxTokOp := P_RPAREN;
    91 : LxTokOp := P_LBRACK;
    93 : LxTokOp := P_RBRACK;
    59 : LxTokOp := P_SEMI;
    44 : LxTokOp := P_COMMA;
    58 : LxTokOp := P_COLON;
    126 : LxTokOp := P_TILDE;
    64 : LxTokOp := P_AT;
    46 :
      If (D = 46) And (E = 46) Then
      Begin
        LxTokOp := P_ELLIPSIS; LxPos := LxPos + 2;
      End
      Else LxTokOp := P_DOT;
    60 :
      If D = 60 Then
      Begin
        If E = 61 Then
        Begin
          LxTokOp := P_SHLA; LxPos := LxPos + 2;
        End
        Else
        Begin
          LxTokOp := P_SHL; Inc(LxPos);
        End;
      End
      Else If D = 61 Then
      Begin
        LxTokOp := P_LE; Inc(LxPos);
      End
      Else LxTokOp := P_LT;
    62 :
      If D = 62 Then
      Begin
        If E = 62 Then
        Begin
          If F = 61 Then
          Begin
            LxTokOp := P_SHRA; LxPos := LxPos + 3;
          End
          Else
          Begin
            LxTokOp := P_SHR; LxPos := LxPos + 2;
          End;
        End
        Else If E = 61 Then
        Begin
          LxTokOp := P_SARA; LxPos := LxPos + 2;
        End
        Else
        Begin
          LxTokOp := P_SAR; Inc(LxPos);
        End;
      End
      Else If D = 61 Then
      Begin
        LxTokOp := P_GE; Inc(LxPos);
      End
      Else LxTokOp := P_GT;
    61 :
      If D = 61 Then
      Begin
        If E = 61 Then
        Begin
          LxTokOp := P_SEQ; LxPos := LxPos + 2;
        End
        Else
        Begin
          LxTokOp := P_EQ; Inc(LxPos);
        End;
      End
      Else If D = 62 Then
      Begin
        LxTokOp := P_ARROW; Inc(LxPos);
      End
      Else LxTokOp := P_ASSIGN;
    33 :
      If D = 61 Then
      Begin
        If E = 61 Then
        Begin
          LxTokOp := P_SNE; LxPos := LxPos + 2;
        End
        Else
        Begin
          LxTokOp := P_NE; Inc(LxPos);
        End;
      End
      Else LxTokOp := P_NOT;
    43 :
      If D = 43 Then
      Begin
        LxTokOp := P_INC; Inc(LxPos);
      End
      Else If D = 61 Then
      Begin
        LxTokOp := P_ADDA; Inc(LxPos);
      End
      Else LxTokOp := P_PLUS;
    45 :
      If D = 45 Then
      Begin
        LxTokOp := P_DEC; Inc(LxPos);
      End
      Else If D = 61 Then
      Begin
        LxTokOp := P_SUBA; Inc(LxPos);
      End
      Else LxTokOp := P_MINUS;
    42 :
      If D = 42 Then
      Begin
        If E = 61 Then
        Begin
          LxTokOp := P_POWA; LxPos := LxPos + 2;
        End
        Else
        Begin
          LxTokOp := P_POW; Inc(LxPos);
        End;
      End
      Else If D = 61 Then
      Begin
        LxTokOp := P_MULA; Inc(LxPos);
      End
      Else LxTokOp := P_STAR;
    37 :
      If D = 61 Then
      Begin
        LxTokOp := P_MODA; Inc(LxPos);
      End
      Else LxTokOp := P_PERCENT;
    38 :
      If D = 38 Then
      Begin
        If E = 61 Then
        Begin
          LxTokOp := P_LANDA; LxPos := LxPos + 2;
        End
        Else
        Begin
          LxTokOp := P_AND; Inc(LxPos);
        End;
      End
      Else If D = 61 Then
      Begin
        LxTokOp := P_ANDA; Inc(LxPos);
      End
      Else LxTokOp := P_AMP;
    124 :
      If D = 124 Then
      Begin
        If E = 61 Then
        Begin
          LxTokOp := P_LORA; LxPos := LxPos + 2;
        End
        Else
        Begin
          LxTokOp := P_OR; Inc(LxPos);
        End;
      End
      Else If D = 61 Then
      Begin
        LxTokOp := P_ORA; Inc(LxPos);
      End
      Else LxTokOp := P_BAR;
    94 :
      If D = 61 Then
      Begin
        LxTokOp := P_XORA; Inc(LxPos);
      End
      Else LxTokOp := P_CARET;
    63 :
      If D = 63 Then
      Begin
        If E = 61 Then
        Begin
          LxTokOp := P_NULLA; LxPos := LxPos + 2;
        End
        Else
        Begin
          LxTokOp := P_NULLISH; Inc(LxPos);
        End;
      End
      Else If (D = 46) And Not ((E >= 48) And (E <= 57)) Then
      Begin
        LxTokOp := P_OPTCHAIN; Inc(LxPos);
      End
      Else LxTokOp := P_QUESTION;
    47 :
      If D = 61 Then
      Begin
        LxTokOp := P_DIVA; Inc(LxPos);
      End
      Else LxTokOp := P_DIV;
  Else
    Dec(LxPos);
    LxErrorAt('Invalid or unexpected token');
  End;
End;

{ jeton suivant }
Procedure LxNext;
Var C, W : LongInt;
Begin
  If LxErr Then
  Begin
    LxTokT := T_EOF;
    Exit;
  End;
  LxTokNL := False;
  LxSkip;
  LxTokFl := 0;
  LxTokS := LxPos; LxTokLine := LxLine; LxTokCol := LxPos - LxLineSt + 1;
  If LxErr Then Exit;
  If LxPos >= LxLen Then
  Begin
    LxTokT := T_EOF;
    LxTokE := LxPos;
    Exit;
  End;
  C := LxCpAt(LxPos, W);
  If LxIsIdStart(C) Or (C = 92) Then
  Begin
    LxTokT := T_ID;
    LxIdent;
  End
  Else If (C >= 48) And (C <= 57) Then LxNumber
  Else If (C = 46) And (LxCh(LxPos + 1) >= 48) And (LxCh(LxPos + 1) <= 57) Then LxNumber
  Else If (C = 34) Or (C = 39) Then LxString(C)
  Else If C = 96 Then
  Begin
    Inc(LxPos);
    LxTemplate(True);
  End
  Else If C = 35 Then
  Begin
    Inc(LxPos);
    C := LxCpAt(LxPos, W);
    If Not (LxIsIdStart(C) Or (C = 92)) Then
    Begin
      LxErrorAt('Invalid or unexpected token');
      Exit;
    End;
    LxIdent;
    LxTokT := T_PRIV;
  End
  Else LxPunc;
  LxTokE := LxPos;
End;

{ le jeton courant / ou /= commence une expression rationnelle : relire }
Procedure LxRegex;
Var C : LongInt; InCls : Boolean; Body : LongInt;
Begin
  LxPos := LxTokS + 1;
  LxBufReset;
  InCls := False;
  Repeat
    If LxPos >= LxLen Then
    Begin
      LxErrorAt('Invalid regular expression: missing /');
      Exit;
    End;
    C := LxCh(LxPos);
    If LxIsLT(C) Then
    Begin
      LxErrorAt('Invalid regular expression: missing /');
      Exit;
    End;
    Inc(LxPos);
    If C = 92 Then
    Begin
      LxBufAdd(C);
      C := LxCh(LxPos);
      If (C < 0) Or LxIsLT(C) Then
      Begin
        LxErrorAt('Invalid regular expression: missing /');
        Exit;
      End;
      LxBufAdd(C);
      Inc(LxPos);
      Continue;
    End;
    If C = 91 Then InCls := True
    Else If C = 93 Then InCls := False
    Else If (C = 47) And Not InCls Then Break;
    LxBufAdd(C);
  Until False;
  Body := LxBufStr;
  LxBufReset;
  While LxIsIdPart(LxCh(LxPos)) Or (LxCh(LxPos) = 92) Do
  Begin
    If LxCh(LxPos) = 92 Then
    Begin
      LxErrorAt('Invalid regular expression flags');
      Exit;
    End;
    LxBufAdd(LxCh(LxPos));
    Inc(LxPos);
  End;
  LxTokT := T_REGEX;
  LxTokStr := Body;
  LxTokRaw := LxBufStr;
  LxTokE := LxPos;
End;

{ suite d'un gabarit : le jeton courant est l'accolade fermante }
Procedure LxTplCont;
Begin
  LxPos := LxTokS + 1;
  LxTokFl := 0;
  LxTemplate(False);
  LxTokE := LxPos;
End;

Function LxIsP(Op : LongInt) : Boolean;
Begin
  LxIsP := (LxTokT = T_PUNC) And (LxTokOp = Op);
End;
