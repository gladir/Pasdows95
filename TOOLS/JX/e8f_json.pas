{ ==================================================================== }
{ Moteur Jx : JSON                                                       }
{ ==================================================================== }

Var
  JsnSrc, JsnLen, JsnPos : LongInt;
  JsnErr : Boolean;

Procedure JsnFail(Msg : String);
Begin
  If JsnErr Then Exit;
  JsnErr := True;
  JxThrowSyntax(Msg + ' in JSON at position ' + IStr(JsnPos));
End;

Function JsnCh : LongInt;
Begin
  If JsnPos < JsnLen Then JsnCh := JxSCh(JsnSrc, JsnPos) Else JsnCh := -1;
End;

Procedure JsnWs;
Var C : LongInt;
Begin
  While JsnPos < JsnLen Do
  Begin
    C := JxSCh(JsnSrc, JsnPos);
    If (C = 32) Or (C = 9) Or (C = 10) Or (C = 13) Then Inc(JsnPos) Else Break;
  End;
End;

Function JsnString(Var S : LongInt) : Boolean;
Var C, V, I, H : LongInt;
Begin
  JsnString := False;
  Inc(JsnPos);
  LxBufReset;
  Repeat
    If JsnPos >= JsnLen Then
    Begin
      JsnFail('Unterminated string');
      Exit;
    End;
    C := JxSCh(JsnSrc, JsnPos);
    Inc(JsnPos);
    If C = 34 Then Break;
    If C < 32 Then
    Begin
      Dec(JsnPos);
      JsnFail('Bad control character in string literal');
      Exit;
    End;
    If C = 92 Then
    Begin
      If JsnPos >= JsnLen Then
      Begin
        JsnFail('Bad escaped character');
        Exit;
      End;
      C := JxSCh(JsnSrc, JsnPos);
      Inc(JsnPos);
      Case C Of
        34 : LxBufAdd(34);
        92 : LxBufAdd(92);
        47 : LxBufAdd(47);
        98 : LxBufAdd(8);
        102 : LxBufAdd(12);
        110 : LxBufAdd(10);
        114 : LxBufAdd(13);
        116 : LxBufAdd(9);
        117 :
          Begin
            V := 0;
            For I := 0 To 3 Do
            Begin
              If JsnPos >= JsnLen Then H := -1 Else H := LxHexVal(JxSCh(JsnSrc, JsnPos));
              If H < 0 Then
              Begin
                JsnFail('Bad Unicode escape');
                Exit;
              End;
              V := V * 16 + H;
              Inc(JsnPos);
            End;
            LxBufAdd(V);
          End;
      Else
        Dec(JsnPos);
        JsnFail('Bad escaped character');
        Exit;
      End;
    End
    Else LxBufAdd(C);
  Until False;
  S := LxBufStr;
  JsnString := True;
End;

Function JsnValue(Var R : TJx; Depth : LongInt) : Boolean;
Var C, St, O, A, K, S : LongInt; V : TJx; D : Double;
Begin
  JsnValue := False;
  If Depth > 2000 Then
  Begin
    JsnFail('Too deep');
    Exit;
  End;
  JsnWs;
  C := JsnCh;
  Case C Of
    123 :
      Begin
        O := JxNewObject;
        JxObjV(R, O);
        Inc(JsnPos);
        JsnWs;
        If JsnCh = 125 Then
        Begin
          Inc(JsnPos);
          JsnValue := True;
          Exit;
        End;
        Repeat
          JsnWs;
          If JsnCh <> 34 Then
          Begin
            JsnFail('Unexpected token');
            Exit;
          End;
          If Not JsnString(S) Then Exit;
          K := JxAtom(S);
          JsnWs;
          If JsnCh <> 58 Then
          Begin
            JsnFail('Unexpected token');
            Exit;
          End;
          Inc(JsnPos);
          If Not JsnValue(V, Depth + 1) Then Exit;
          JxCreateData(O, K, V);
          JsnWs;
          C := JsnCh;
          Inc(JsnPos);
          If C = 125 Then Break;
          If C <> 44 Then
          Begin
            Dec(JsnPos);
            JsnFail('Unexpected token');
            Exit;
          End;
        Until False;
      End;
    91 :
      Begin
        A := JxNewArray(0);
        JxObjV(R, A);
        Inc(JsnPos);
        JsnWs;
        If JsnCh = 93 Then
        Begin
          Inc(JsnPos);
          JsnValue := True;
          Exit;
        End;
        Repeat
          If Not JsnValue(V, Depth + 1) Then Exit;
          JxArrPush(A, V);
          JsnWs;
          C := JsnCh;
          Inc(JsnPos);
          If C = 93 Then Break;
          If C <> 44 Then
          Begin
            Dec(JsnPos);
            JsnFail('Unexpected token');
            Exit;
          End;
        Until False;
      End;
    34 :
      Begin
        If Not JsnString(S) Then Exit;
        JxStrV(R, S);
      End;
    116, 102, 110 :
      Begin
        If (JsnPos + 4 <= JsnLen) And JxStrEqP(JxSubStr(JsnSrc, JsnPos, 4), 'true') Then
        Begin
          JxBool(R, True); JsnPos := JsnPos + 4;
        End
        Else If (JsnPos + 5 <= JsnLen) And JxStrEqP(JxSubStr(JsnSrc, JsnPos, 5), 'false') Then
        Begin
          JxBool(R, False); JsnPos := JsnPos + 5;
        End
        Else If (JsnPos + 4 <= JsnLen) And JxStrEqP(JxSubStr(JsnSrc, JsnPos, 4), 'null') Then
        Begin
          JxNull(R); JsnPos := JsnPos + 4;
        End
        Else
        Begin
          JsnFail('Unexpected token');
          Exit;
        End;
      End;
    45, 48..57 :
      Begin
        St := JsnPos;
        If JsnCh = 45 Then Inc(JsnPos);
        If JsnCh = 48 Then Inc(JsnPos)
        Else If (JsnCh >= 49) And (JsnCh <= 57) Then
          While (JsnCh >= 48) And (JsnCh <= 57) Do Inc(JsnPos)
        Else
        Begin
          JsnFail('No number after minus sign');
          Exit;
        End;
        If JsnCh = 46 Then
        Begin
          Inc(JsnPos);
          If Not ((JsnCh >= 48) And (JsnCh <= 57)) Then
          Begin
            JsnFail('Unterminated fractional number');
            Exit;
          End;
          While (JsnCh >= 48) And (JsnCh <= 57) Do Inc(JsnPos);
        End;
        If (JsnCh = 101) Or (JsnCh = 69) Then
        Begin
          Inc(JsnPos);
          If (JsnCh = 43) Or (JsnCh = 45) Then Inc(JsnPos);
          If Not ((JsnCh >= 48) And (JsnCh <= 57)) Then
          Begin
            JsnFail('Exponent part is missing a number');
            Exit;
          End;
          While (JsnCh >= 48) And (JsnCh <= 57) Do Inc(JsnPos);
        End;
        If JxSCh(JsnSrc, St) = 45 Then
        Begin
          If Not JxDecParse(JsnSrc, St + 1, JsnPos, D) Then D := JxNaN;
          D := -D;
        End
        Else If Not JxDecParse(JsnSrc, St, JsnPos, D) Then D := JxNaN;
        JxNum(R, D);
      End;
  Else
    JsnFail('Unexpected token');
    Exit;
  End;
  JsnValue := True;
End;

{ InternalizeJSONProperty }
Function JsnRevive(Var Reviver : TJx; Holder, Key : LongInt; Var R : TJx) : Boolean;
Var V, X, KV, HV : TJx; Keys, I, N : LongInt; Len, K : Double; IsArr : Boolean; Args : Array[0..1] Of TJx;
Begin
  JsnRevive := False;
  If Not JxGet(Holder, Key, V) Then Exit;
  If V.K = JX_OBJ Then
  Begin
    IsArr := JxIsArrayV(V);
    If JxExc Then Exit;
    If IsArr Then
    Begin
      If Not JxLenOf(V.P, Len) Then Exit;
      K := 0;
      While K < Len Do
      Begin
        If Not JsnRevive(Reviver, V.P, JxNumKey(K), X) Then Exit;
        If X.K = JX_UNDEF Then
        Begin
          JxDelete(V.P, JxNumKey(K));
          If JxExc Then Exit;
        End
        Else
        Begin
          JxCreateData(V.P, JxNumKey(K), X);
          If JxExc Then Exit;
        End;
        K := K + 1;
      End;
    End
    Else
    Begin
      JxEnumOwn(V.P, 0, KV);
      If JxExc Then Exit;
      N := JxElNum(KV.P);
      For I := 0 To N - 1 Do
      Begin
        Keys := JxEl(KV.P, I)^.P;
        If Not JsnRevive(Reviver, V.P, Keys, X) Then Exit;
        If X.K = JX_UNDEF Then
        Begin
          JxDelete(V.P, Keys);
          If JxExc Then Exit;
        End
        Else
        Begin
          JxCreateData(V.P, Keys, X);
          If JxExc Then Exit;
        End;
      End;
    End;
  End;
  JxStrV(Args[0], JxKeyToStr(Key)); Args[1] := V;
  JxObjV(HV, Holder);
  JsnRevive := JxCallFn(Reviver, HV, 2, LongInt(@Args[0]), R);
End;

Procedure NatJsonParse(Argc, Argv : LongInt; Var This_, R : TJx);
Var S, Root : LongInt; V, Rev : TJx;
Begin
  If Not JxToStr(JxArg(Argc, Argv, 0)^, S) Then Exit;
  JsnSrc := S; JsnLen := JxSLen(S); JsnPos := 0; JsnErr := False;
  If Not JsnValue(V, 0) Then Exit;
  JsnWs;
  If JsnPos < JsnLen Then
  Begin
    JsnFail('Unexpected non-whitespace character after JSON');
    Exit;
  End;
  Rev := JxArg(Argc, Argv, 1)^;
  If JxIsCallable(Rev) Then
  Begin
    Root := JxNewObject;
    JxCreateData(Root, JxAt[A_EMPTY], V);
    JsnRevive(Rev, Root, JxAt[A_EMPTY], R);
  End
  Else R := V;
End;

{ --- stringify : le texte est ecrit directement dans un tampon unique
  (UTF-16, hors ramasse-miettes) ; un appel imbrique (toJSON, fonction de
  remplacement) ecrit a la suite puis rend sa part : le tampon sert de pile }
Var
  JsoStack : LongInt;              { VALS des objets en cours (cycles) }
  JsoDepth : LongInt;
  JsoIndent, JsoGap : LongInt;
  JsoReplacer : TJx;
  JsoPropList : LongInt;           { tableau des cles permises, ou 0 }
  JsoBuf, JsoLen, JsoCap : LongInt;

Procedure JsoGrow(N : LongInt);
Var Nc, Nb : LongInt;
Begin
  If JsoLen + N <= JsoCap Then Exit;
  Nc := JsoCap * 2;
  If Nc < JsoLen + N + 1024 Then Nc := JsoLen + N + 1024;
  Nb := JxRawAlloc(Nc * 2);
  If Nb = 0 Then
  Begin
    JxThrowRange('Invalid string length');
    Exit;
  End;
  If JsoBuf <> 0 Then
  Begin
    JxCopy(JsoBuf, Nb, JsoLen * 2);
    JxRawFree(JsoBuf);
  End;
  JsoBuf := Nb; JsoCap := Nc;
End;

Procedure JsoAdd(C : LongInt);
Begin
  If JsoLen >= JsoCap Then
  Begin
    JsoGrow(1);
    If JsoLen >= JsoCap Then Exit;
  End;
  PJxW(JsoBuf + JsoLen * 2)^ := C;
  Inc(JsoLen);
End;

Procedure JsoAddStr(S : LongInt);
Var N : LongInt;
Begin
  N := JxSLen(S);
  If N = 0 Then Exit;
  JsoGrow(N);
  If JsoLen + N > JsoCap Then Exit;
  JxCopy(S + JXS_HDR, JsoBuf + JsoLen * 2, N * 2);
  JsoLen := JsoLen + N;
End;

{ texte du tampon depuis Start, qui est ensuite rendu }
Function JsoTake(Start : LongInt) : LongInt;
Var S : LongInt;
Begin
  S := JxStrNew(JsoLen - Start);
  If S <> 0 Then JxCopy(JsoBuf + Start * 2, S + JXS_HDR, (JsoLen - Start) * 2);
  JsoLen := Start;
  JsoTake := S;
End;

Procedure JsoQuoteTo(S : LongInt);
Var I, C, N : LongInt; Hex : String[16];
Begin
  Hex := '0123456789abcdef';
  N := JxSLen(S);
  JsoGrow(N + 2);
  JsoAdd(34);
  I := 0;
  While I < N Do
  Begin
    C := JxSCh(S, I);
    Case C Of
      8 : Begin JsoAdd(92); JsoAdd(98); End;
      9 : Begin JsoAdd(92); JsoAdd(116); End;
      10 : Begin JsoAdd(92); JsoAdd(110); End;
      12 : Begin JsoAdd(92); JsoAdd(102); End;
      13 : Begin JsoAdd(92); JsoAdd(114); End;
      34 : Begin JsoAdd(92); JsoAdd(34); End;
      92 : Begin JsoAdd(92); JsoAdd(92); End;
    Else
      If (C < 32) Or ((C >= $D800) And (C <= $DFFF) And Not
         (((C <= $DBFF) And (I + 1 < N) And (JxSCh(S, I + 1) >= $DC00) And (JxSCh(S, I + 1) <= $DFFF)) Or
          ((C >= $DC00) And (I > 0) And (JxSCh(S, I - 1) >= $D800) And (JxSCh(S, I - 1) <= $DBFF)))) Then
      Begin
        JsoAdd(92); JsoAdd(117);
        JsoAdd(Ord(Hex[1 + (C Shr 12)])); JsoAdd(Ord(Hex[1 + ((C Shr 8) And 15)]));
        JsoAdd(Ord(Hex[1 + ((C Shr 4) And 15)])); JsoAdd(Ord(Hex[1 + (C And 15)]));
      End
      Else JsoAdd(C);
    End;
    Inc(I);
  End;
  JsoAdd(34);
End;

{ chaine entre guillemets (pour qui en a besoin hors stringify) }
Function JsoQuote(S : LongInt) : LongInt;
Var Start : LongInt;
Begin
  Start := JsoLen;
  JsoQuoteTo(S);
  JsoQuote := JsoTake(Start);
End;

Function JsoProp(Holder, Key : LongInt; Var Def : Boolean) : Boolean; Forward;

Function JsoCycle(O : LongInt) : Boolean;
Var I : LongInt;
Begin
  JsoCycle := False;
  For I := 0 To JsoDepth - 1 Do
    If JxValAt(JsoStack, I)^.P = O Then
    Begin
      JxThrowType('Converting circular structure to JSON');
      JsoCycle := True;
      Exit;
    End;
End;

Procedure JsoPush(O : LongInt);
Var Nw : LongInt;
Begin
  If JsoDepth >= JxValsCap(JsoStack) Then
  Begin
    Nw := JxValsNew(JxValsCap(JsoStack) * 2);
    JxCopy(JsoStack + 8, Nw + 8, JsoDepth * 16);
    JsoStack := Nw;
  End;
  JxObjV(JxValAt(JsoStack, JsoDepth)^, O);
  Inc(JsoDepth);
End;

Function JsoObject(O : LongInt) : Boolean;
Var Stepback, I, N, K, Cnt, Mark, Open : LongInt; KV : TJx; Def : Boolean;
Begin
  JsoObject := False;
  If JsoCycle(O) Then Exit;
  If JsoDepth > 4000 Then
  Begin
    JxThrowRange('Maximum call stack size exceeded');
    Exit;
  End;
  JsoPush(O);
  Stepback := JsoIndent;
  JsoIndent := JxConcat(JsoIndent, JsoGap);
  If JsoPropList <> 0 Then
  Begin
    KV.K := JX_OBJ; KV.P := JsoPropList;
  End
  Else
  Begin
    If Not JxEnumOwn(O, 0, KV) Then Exit;
  End;
  N := JxElNum(KV.P);
  JsoAdd(123);
  Open := JsoLen;
  Cnt := 0;
  For I := 0 To N - 1 Do
  Begin
    K := JxAtom(JxEl(KV.P, I)^.P);
    Mark := JsoLen;
    If Cnt > 0 Then JsoAdd(44);
    If JxSLen(JsoGap) > 0 Then
    Begin
      JsoAdd(10);
      JsoAddStr(JsoIndent);
    End;
    JsoQuoteTo(K);
    JsoAdd(58);
    If JxSLen(JsoGap) > 0 Then JsoAdd(32);
    If Not JsoProp(O, K, Def) Then Exit;
    If Def Then Inc(Cnt) Else JsoLen := Mark;
  End;
  If (Cnt > 0) And (JxSLen(JsoGap) > 0) Then
  Begin
    JsoAdd(10);
    JsoAddStr(Stepback);
  End;
  If Cnt = 0 Then JsoLen := Open;
  JsoAdd(125);
  Dec(JsoDepth);
  JsoIndent := Stepback;
  JsoObject := Not JxExc;
End;

Function JsoArray(O : LongInt) : Boolean;
Var Stepback : LongInt; Len, K : Double; Def : Boolean;
Begin
  JsoArray := False;
  If JsoCycle(O) Then Exit;
  If JsoDepth > 4000 Then
  Begin
    JxThrowRange('Maximum call stack size exceeded');
    Exit;
  End;
  JsoPush(O);
  Stepback := JsoIndent;
  JsoIndent := JxConcat(JsoIndent, JsoGap);
  If Not JxLenOf(O, Len) Then Exit;
  JsoAdd(91);
  K := 0;
  While K < Len Do
  Begin
    If K > 0 Then JsoAdd(44);
    If JxSLen(JsoGap) > 0 Then
    Begin
      JsoAdd(10);
      JsoAddStr(JsoIndent);
    End;
    If Not JsoProp(O, JxNumKey(K), Def) Then Exit;
    If Not Def Then JsoAddStr(JxAt[A_NULL]);
    K := K + 1;
  End;
  If (Len > 0) And (JxSLen(JsoGap) > 0) Then
  Begin
    JsoAdd(10);
    JsoAddStr(Stepback);
  End;
  JsoAdd(93);
  Dec(JsoDepth);
  JsoIndent := Stepback;
  JsoArray := Not JxExc;
End;

{ SerializeJSONProperty : ecrit la valeur ; Def = False si indefinie }
Function JsoProp(Holder, Key : LongInt; Var Def : Boolean) : Boolean;
Var V, F, X, HV, KS : TJx; IsArr : Boolean; D : Double; S : LongInt; Args : Array[0..1] Of TJx;
Begin
  JsoProp := False;
  Def := False;
  If Not JxGet(Holder, Key, V) Then Exit;
  If (V.K = JX_OBJ) Or (V.K = JX_BIGINT) Then
  Begin
    If Not JxGetVV(V, JxAt[A_TOJSON], F) Then Exit;
    If JxIsCallable(F) Then
    Begin
      JxStrV(KS, JxKeyToStr(Key));
      If Not JxCallFn(F, V, 1, LongInt(@KS), X) Then Exit;
      V := X;
    End;
  End;
  If JsoReplacer.K <> JX_UNDEF Then
  Begin
    JxObjV(HV, Holder);
    JxStrV(Args[0], JxKeyToStr(Key)); Args[1] := V;
    If Not JxCallFn(JsoReplacer, HV, 2, LongInt(@Args[0]), X) Then Exit;
    V := X;
  End;
  If V.K = JX_OBJ Then
  Begin
    Case JxCls(V.P) Of
      JC_NUMBER :
        Begin
          If Not JxToNum(V, D) Then Exit;
          JxNum(V, D);
        End;
      JC_STRING :
        Begin
          If Not JxToStr(V, S) Then Exit;
          JxStrV(V, S);
        End;
      JC_BOOLEAN : V := JxSlot(V.P, 0)^;
      JC_BIGINTOBJ : V := JxSlot(V.P, 0)^;
    End;
  End;
  Def := True;
  Case V.K Of
    JX_NULL : JsoAddStr(JxAt[A_NULL]);
    JX_BOOL : If V.N <> 0 Then JsoAddStr(JxAt[A_TRUE]) Else JsoAddStr(JxAt[A_FALSE]);
    JX_STR : JsoQuoteTo(V.P);
    JX_NUM : If JxIsFinite(V.N) Then JsoAddStr(JxNumToStr(V.N)) Else JsoAddStr(JxAt[A_NULL]);
    JX_BIGINT :
      Begin
        JxThrowType('Do not know how to serialize a BigInt');
        Exit;
      End;
    JX_OBJ :
      If Not JxIsCallable(V) Then
      Begin
        IsArr := JxIsArrayV(V);
        If JxExc Then Exit;
        If IsArr Then
        Begin
          If Not JsoArray(V.P) Then Exit;
        End
        Else If Not JsoObject(V.P) Then Exit;
      End
      Else Def := False;
  Else
    Def := False;
  End;
  JsoProp := Not JxExc;
End;

Procedure NatJsonStringify(Argc, Argv : LongInt; Var This_, R : TJx);
Var Rep, Sp, V, X : TJx; Wrapper, S, I, Pl : LongInt; Len, K, D : Double; Ok, IsArr : Boolean;
    SaveStack, SaveDepth, SaveIndent, SaveGap, SavePl, Start : LongInt; SaveRep : TJx; Def : Boolean;
Begin
  SaveStack := JsoStack; SaveDepth := JsoDepth; SaveIndent := JsoIndent; SaveGap := JsoGap;
  SavePl := JsoPropList; SaveRep := JsoReplacer;
  JsoStack := JxValsNew(16); JsoDepth := 0;
  JsoIndent := JxAt[A_EMPTY]; JsoGap := JxAt[A_EMPTY];
  JxUndef(JsoReplacer); JsoPropList := 0;
  Rep := JxArg(Argc, Argv, 1)^;
  If JxIsCallable(Rep) Then JsoReplacer := Rep
  Else If Rep.K = JX_OBJ Then
  Begin
    IsArr := JxIsArrayV(Rep);
    If IsArr Then
    Begin
      Pl := JxNewArray(0);
      If JxLenOf(Rep.P, Len) Then
      Begin
        K := 0;
        While K < Len Do
        Begin
          If Not JxGetIdx(Rep.P, K, V) Then Break;
          S := 0;
          If V.K = JX_STR Then S := V.P
          Else If V.K = JX_NUM Then S := JxNumToStr(V.N)
          Else If (V.K = JX_OBJ) And ((JxCls(V.P) = JC_STRING) Or (JxCls(V.P) = JC_NUMBER)) Then
          Begin
            If Not JxToStr(V, S) Then Break;
          End;
          If S <> 0 Then
          Begin
            S := JxAtom(S);
            Ok := True;
            For I := 0 To JxElNum(Pl) - 1 Do
              If JxEl(Pl, I)^.P = S Then Ok := False;
            If Ok Then
            Begin
              JxStrV(X, S);
              JxArrPush(Pl, X);
            End;
          End;
          K := K + 1;
        End;
      End;
      JsoPropList := Pl;
    End;
  End;
  If Not JxExc Then
  Begin
    Sp := JxArg(Argc, Argv, 2)^;
    If Sp.K = JX_OBJ Then
    Begin
      If JxCls(Sp.P) = JC_NUMBER Then
      Begin
        If JxToNum(Sp, D) Then JxNum(Sp, D);
      End
      Else If JxCls(Sp.P) = JC_STRING Then
      Begin
        If JxToStr(Sp, S) Then JxStrV(Sp, S);
      End;
    End;
    If Sp.K = JX_NUM Then
    Begin
      D := JxTrunc(Sp.N);
      If D > 10 Then D := 10;
      LxBufReset;
      I := 0;
      While I < D Do
      Begin
        LxBufAdd(32);
        Inc(I);
      End;
      JsoGap := LxBufStr;
    End
    Else If Sp.K = JX_STR Then JsoGap := JxSubStr(Sp.P, 0, 10);
  End;
  If Not JxExc Then
  Begin
    Wrapper := JxNewObject;
    JxCreateData(Wrapper, JxAt[A_EMPTY], JxArg(Argc, Argv, 0)^);
    Start := JsoLen;
    If JsoProp(Wrapper, JxAt[A_EMPTY], Def) And Def Then
    Begin
      S := JsoTake(Start);
      If S <> 0 Then JxStrV(R, S);
    End;
    JsoLen := Start;
  End;
  JsoStack := SaveStack; JsoDepth := SaveDepth; JsoIndent := SaveIndent; JsoGap := SaveGap;
  JsoPropList := SavePl; JsoReplacer := SaveRep;
End;

Procedure JxInitJson;
Var J : LongInt;
Begin
  J := JxNewObject;
  JxDefMethod(J, 'parse', NatJsonParse, 2);
  JxDefMethod(J, 'stringify', NatJsonStringify, 3);
  JxDefStr(J, JxWks[JW_TOSTRINGTAG], JxAtomP('JSON'), JP_C);
  JxDefGlobal('JSON', J);
  JsoBuf := 0; JsoLen := 0; JsoCap := 0;
  JxRoot(LongInt(@JsoStack), 1, 1);
  JxRoot(LongInt(@JsnSrc), 1, 1);
  JxRoot(LongInt(@JsoIndent), 1, 1);
  JxRoot(LongInt(@JsoGap), 1, 1);
  JxRoot(LongInt(@JsoPropList), 1, 1);
  JxRoot(LongInt(@JsoReplacer), 1, 0);
End;
