{ ==================================================================== }
{ Moteur Jx : boucle d'interpretation du bytecode                       }
{ ==================================================================== }

{ gestionnaire d'exception de la trame Fi pour OpPc : True si trouve }
Function JxFindHandler(Fi : LongInt) : Boolean;
Var C, H, N, I, E, Pc : LongInt;
Begin
  JxFindHandler := False;
  C := JxFr[Fi].Code;
  H := PJxL(C + JK_HAND)^;
  If H = 0 Then Exit;
  N := PJxL(C + JK_NHAND)^;
  Pc := JxFr[Fi].OpPc;
  For I := 0 To N - 1 Do
  Begin
    E := H + 8 + I * 16;
    If (Pc >= PJxL(E)^) And (Pc < PJxL(E + 4)^) Then
    Begin
      JxSp := JxFr[Fi].Bp + PJxL(C + JK_NREGS)^ + PJxL(E + 12)^;
      JxPush(JxExcV);
      JxFr[Fi].Pc := PJxL(E + 8)^;
      JxExc := False;
      JxFindHandler := True;
      Exit;
    End;
  End;
End;

{ ligne source de la trame (messages) }
Function JxFrLine(Fi : LongInt) : LongInt;
Var C, L, N, I, Pc, R : LongInt;
Begin
  R := 0;
  C := JxFr[Fi].Code;
  L := PJxL(C + JK_LINES)^;
  If L <> 0 Then
  Begin
    N := PJxL(C + JK_NLINES)^;
    Pc := JxFr[Fi].OpPc;
    For I := 0 To N - 1 Do
      If PJxL(L + 8 + I * 8)^ <= Pc Then R := PJxL(L + 8 + I * 8 + 4)^;
  End;
  JxFrLine := R;
End;

Function JxNotFnMsg(Var V : TJx) : String;
Var S : String;
Begin
  Case V.K Of
    JX_UNDEF : S := 'undefined';
    JX_NULL : S := 'null';
    JX_NUM : S := JxNumToPStr(V.N);
    JX_STR : S := '"' + JxPStr(V.P) + '"';
    JX_BOOL : If V.N <> 0 Then S := 'true' Else S := 'false';
  Else
    S := 'value';
  End;
  JxNotFnMsg := S + ' is not a function';
End;

Procedure JxRun(Base : LongInt);
Var Fi, Pc, Bc, Ca, Ra, Op, A, B, I, N, O, K, Idx : LongInt; T, X, R, V, W : TJx; P : PJx;
    Ok, Bl : Boolean; D : Double; Dsc : TJxDesc; Reload : Boolean;
Begin
  Fi := JxNFr - 1;
  Reload := True;
  Pc := 0; Bc := 0; Ca := 0; Ra := 0;
  While True Do
  Begin
    If JxExc Then
    Begin
      { exception : gestionnaire de la trame ou trame appelante }
      JxFr[Fi].Pc := Pc;
      If Not JxExcLineSet Then
      Begin
        JxExcLine := JxFrLine(Fi);
        JxExcLineSet := True;
      End;
      Repeat
        { arret par l'hote : ni catch, ni finally, ni rejet de promesse }
        If Not JxTerm Then
          If JxFindHandler(Fi) Then Break;
        Bl := (JxFr[Fi].Flags And FR_BASE) <> 0;
        Idx := JxFr[Fi].Bp - 2;
        If ((JxFr[Fi].Flags And (FR_GEN Or FR_ASYNC)) <> 0) And Not JxTerm Then
          If JxGenThrow(Fi, R) Then
          Begin
            { async : la promesse est rejetee, l'appelant recoit la promesse }
            JxV(Idx)^ := R;
            JxSp := Idx + 1;
            Dec(JxNFr);
            If Bl Or (JxNFr <= Base) Then Exit;
            Fi := JxNFr - 1;
            Break;
          End;
        JxSp := Idx;
        If JxSp < 0 Then JxSp := 0;
        Dec(JxNFr);
        If Bl Or (JxNFr <= Base) Then Exit;
        Fi := JxNFr - 1;
      Until False;
      Reload := True;
    End;
    If Reload Then
    Begin
      Fi := JxNFr - 1;
      Pc := JxFr[Fi].Pc; Bc := JxFr[Fi].Bc; Ca := JxFr[Fi].Consts;
      Ra := JxVs + JxFr[Fi].Bp * 16;
      Reload := False;
    End;
    JxFr[Fi].OpPc := Pc;
    Op := PJxL(Bc + Pc * 4)^;
    Inc(Pc);
    Case Op Of
      OP_GETR :
        Begin
          PJx(JxVs + JxSp * 16)^ := PJx(Ra + PJxL(Bc + Pc * 4)^ * 16)^;
          Inc(JxSp); Inc(Pc);
        End;
      OP_PUTR :
        Begin
          Dec(JxSp);
          PJx(Ra + PJxL(Bc + Pc * 4)^ * 16)^ := PJx(JxVs + JxSp * 16)^;
          Inc(Pc);
        End;
      OP_SETR :
        Begin
          PJx(Ra + PJxL(Bc + Pc * 4)^ * 16)^ := PJx(JxVs + (JxSp - 1) * 16)^;
          Inc(Pc);
        End;
      OP_CONST :
        Begin
          PJx(JxVs + JxSp * 16)^ := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16)^;
          Inc(JxSp); Inc(Pc);
        End;
      OP_INT :
        Begin
          JxNum(PJx(JxVs + JxSp * 16)^, PJxL(Bc + Pc * 4)^);
          Inc(JxSp); Inc(Pc);
        End;
      OP_POP : Dec(JxSp);
      OP_DUP :
        Begin
          PJx(JxVs + JxSp * 16)^ := PJx(JxVs + (JxSp - 1) * 16)^;
          Inc(JxSp);
        End;
      OP_UNDEF : JxPushUndef;
      OP_NULL :
        Begin
          JxNull(PJx(JxVs + JxSp * 16)^); Inc(JxSp);
        End;
      OP_TRUE :
        Begin
          JxBool(PJx(JxVs + JxSp * 16)^, True); Inc(JxSp);
        End;
      OP_FALSE :
        Begin
          JxBool(PJx(JxVs + JxSp * 16)^, False); Inc(JxSp);
        End;
      OP_EMPTY :
        Begin
          P := PJx(JxVs + JxSp * 16);
          P^.K := JX_EMPTY; P^.P := 0; P^.N := 0;
          Inc(JxSp);
        End;
      OP_THIS : JxPush(JxFr[Fi].This);
      OP_DTHIS :
        Begin
          If JxFr[Fi].This.K = JX_EMPTY Then
            JxThrowRef('Must call super constructor in derived class before accessing ''this'' or returning from derived constructor')
          Else JxPush(JxFr[Fi].This);
        End;
      OP_CHKTHIS :
        If JxTop^.K = JX_EMPTY Then
          JxThrowRef('Must call super constructor in derived class before accessing ''this'' or returning from derived constructor');
      OP_NEWTARGET : JxPush(JxFr[Fi].NewT);
      OP_SWAP :
        Begin
          T := JxV(JxSp - 1)^; JxV(JxSp - 1)^ := JxV(JxSp - 2)^; JxV(JxSp - 2)^ := T;
        End;
      OP_ROT3 :
        Begin
          { a b c -> c a b }
          T := JxV(JxSp - 1)^;
          JxV(JxSp - 1)^ := JxV(JxSp - 2)^; JxV(JxSp - 2)^ := JxV(JxSp - 3)^; JxV(JxSp - 3)^ := T;
        End;
      OP_ROT4 :
        Begin
          T := JxV(JxSp - 1)^;
          JxV(JxSp - 1)^ := JxV(JxSp - 2)^; JxV(JxSp - 2)^ := JxV(JxSp - 3)^;
          JxV(JxSp - 3)^ := JxV(JxSp - 4)^; JxV(JxSp - 4)^ := T;
        End;
      OP_OVER : JxPush(JxV(JxSp - 2)^);
      OP_DUP2 :
        Begin
          JxPush(JxV(JxSp - 2)^); JxPush(JxV(JxSp - 2)^);
        End;
      OP_GETRC :
        Begin
          P := PJx(Ra + PJxL(Bc + Pc * 4)^ * 16);
          If P^.K = JX_EMPTY Then JxTdzErr(PJx(Ca + PJxL(Bc + Pc * 4 + 4)^ * 16)^.P)
          Else JxPush(P^);
          Pc := Pc + 2;
        End;
      OP_SETRC :
        Begin
          P := PJx(Ra + PJxL(Bc + Pc * 4)^ * 16);
          If P^.K = JX_EMPTY Then JxTdzErr(PJx(Ca + PJxL(Bc + Pc * 4 + 4)^ * 16)^.P)
          Else P^ := JxTop^;
          Pc := Pc + 2;
        End;
      OP_GETE :
        Begin
          JxPush(JxEnvSlot(JxFr[Fi].Env, PJxL(Bc + Pc * 4)^, PJxL(Bc + Pc * 4 + 4)^)^);
          Pc := Pc + 2;
        End;
      OP_SETE :
        Begin
          JxEnvSlot(JxFr[Fi].Env, PJxL(Bc + Pc * 4)^, PJxL(Bc + Pc * 4 + 4)^)^ := JxTop^;
          Pc := Pc + 2;
        End;
      OP_GETEC :
        Begin
          P := JxEnvSlot(JxFr[Fi].Env, PJxL(Bc + Pc * 4)^, PJxL(Bc + Pc * 4 + 4)^);
          If P^.K = JX_EMPTY Then JxTdzErr(PJx(Ca + PJxL(Bc + Pc * 4 + 8)^ * 16)^.P)
          Else JxPush(P^);
          Pc := Pc + 3;
        End;
      OP_SETEC :
        Begin
          P := JxEnvSlot(JxFr[Fi].Env, PJxL(Bc + Pc * 4)^, PJxL(Bc + Pc * 4 + 4)^);
          If P^.K = JX_EMPTY Then JxTdzErr(PJx(Ca + PJxL(Bc + Pc * 4 + 8)^ * 16)^.P)
          Else P^ := JxTop^;
          Pc := Pc + 3;
        End;
      OP_GETP :
        Begin
          K := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16)^.P;
          Inc(Pc);
          P := JxTop;
          T := P^;
          If T.K = JX_OBJ Then
          Begin
            { propriete propre de donnees : chemin rapide }
            O := T.P;
            If (PJxL(O + JO_FL)^ And JF_EXOTIC) = 0 Then
            Begin
              I := JxOwnEnt(O, K);
              If (I <> 0) And ((PJxL(I + 4)^ And JP_ACC) = 0) Then
              Begin
                P^ := PJx(I + 8)^;
                Continue;
              End;
            End;
            If JxGetV(O, K, T, R) Then JxTop^ := R;
          End
          Else If JxGetVV(T, K, R) Then JxTop^ := R;
        End;
      OP_SETP :
        Begin
          K := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16)^.P;
          Inc(Pc);
          V := JxV(JxSp - 1)^; T := JxV(JxSp - 2)^;
          If JxSetVV(T, K, V, (PJxL(JxFr[Fi].Code + JK_FL)^ And CF_STRICT) <> 0) Then
          Begin
            Dec(JxSp);
            JxTop^ := V;
          End;
        End;
      OP_GETI :
        Begin
          T := JxV(JxSp - 2)^; X := JxV(JxSp - 1)^;
          If JxGetKeyed(T, X, R) Then
          Begin
            Dec(JxSp);
            JxTop^ := R;
          End;
        End;
      OP_SETI :
        Begin
          T := JxV(JxSp - 3)^; X := JxV(JxSp - 2)^; V := JxV(JxSp - 1)^;
          If JxSetKeyed(T, X, V, (PJxL(JxFr[Fi].Code + JK_FL)^ And CF_STRICT) <> 0) Then
          Begin
            JxSp := JxSp - 2;
            JxTop^ := V;
          End;
        End;
      OP_CALL, OP_EVAL :
        Begin
          N := PJxL(Bc + Pc * 4)^;
          Inc(Pc);
          Idx := JxSp - N - 2;
          T := JxV(Idx)^;
          If (Op = OP_EVAL) And (T.K = JX_OBJ) And (T.P = JxIntr[JI_EVAL]) Then
          Begin
            JxFr[Fi].Pc := Pc;
            If N > 0 Then V := JxV(Idx + 2)^ Else JxUndef(V);
            If JxDirectEval(V, Fi, R) Then
            Begin
              JxSp := Idx + 1;
              JxV(Idx)^ := R;
            End;
            Continue;
          End;
          If (T.K = JX_OBJ) And (PJxL(T.P + JO_CLS)^ = JC_FUNCTION) And
             ((PJxL(T.P + JO_FL)^ And JF_CLASSCTOR) = 0) Then
          Begin
            JxFr[Fi].Pc := Pc;
            JxUndef(W);
            If JxPushFrame(T.P, N, 0, W) Then Reload := True;
            Continue;
          End;
          If Not JxIsCallable(T) Then
          Begin
            JxThrowType(JxNotFnMsg(T));
            Continue;
          End;
          JxFr[Fi].Pc := Pc;
          X := JxV(Idx + 1)^;
          If JxCallFn(T, X, N, JxVs + (Idx + 2) * 16, R) Then
          Begin
            JxV(Idx)^ := R;
            JxSp := Idx + 1;
          End;
        End;
      OP_CALLSPREAD :
        Begin
          { [f, this, tableau] }
          Idx := JxSp - 3;
          T := JxV(Idx)^; X := JxV(Idx + 1)^; O := JxV(Idx + 2)^.P;
          N := JxElNum(O);
          JxSp := Idx + 2;
          For I := 0 To N - 1 Do JxPush(JxEl(O, I)^);
          If (T.K = JX_OBJ) And (PJxL(T.P + JO_CLS)^ = JC_FUNCTION) And
             ((PJxL(T.P + JO_FL)^ And JF_CLASSCTOR) = 0) Then
          Begin
            JxFr[Fi].Pc := Pc;
            JxUndef(W);
            If JxPushFrame(T.P, N, 0, W) Then Reload := True;
            Continue;
          End;
          If Not JxIsCallable(T) Then
          Begin
            JxThrowType(JxNotFnMsg(T));
            Continue;
          End;
          JxFr[Fi].Pc := Pc;
          If JxCallFn(T, X, N, JxVs + (Idx + 2) * 16, R) Then
          Begin
            JxV(Idx)^ := R;
            JxSp := Idx + 1;
          End;
        End;
      OP_NEW, OP_NEWSPREAD :
        Begin
          If Op = OP_NEW Then
          Begin
            N := PJxL(Bc + Pc * 4)^;
            Inc(Pc);
            Idx := JxSp - N - 2;
          End
          Else
          Begin
            Idx := JxSp - 3;
            O := JxV(Idx + 2)^.P;
            N := JxElNum(O);
            JxSp := Idx + 2;
            For I := 0 To N - 1 Do JxPush(JxEl(O, I)^);
          End;
          T := JxV(Idx)^; W := JxV(Idx + 1)^;
          If Not JxIsCtor(T) Then
          Begin
            JxThrowType(JxNotFnMsg(T) + ' (not a constructor)');
            Continue;
          End;
          JxFr[Fi].Pc := Pc;
          If (PJxL(T.P + JO_CLS)^ = JC_FUNCTION) And
             ((PJxL(JxSlot(T.P, 0)^.P + JK_FL)^ And CF_DEFAULTCTOR) = 0) Then
          Begin
            If (PJxL(T.P + JO_FL)^ And JF_DERIVED) <> 0 Then
            Begin
              X.K := JX_EMPTY; X.P := 0; X.N := 0;
            End
            Else
            Begin
              O := JxCreateFromCtor(W, JC_OBJECT, JI_OBJPROTO);
              If JxExc Then Continue;
              JxObjV(X, O);
            End;
            JxV(Idx + 1)^ := X;
            If JxPushFrame(T.P, N, FR_CONSTRUCT, W) Then Reload := True;
            Continue;
          End;
          If JxConstruct(T, N, JxVs + (Idx + 2) * 16, W, R) Then
          Begin
            JxV(Idx)^ := R;
            JxSp := Idx + 1;
          End;
        End;
      OP_RET, OP_DERIVEDRET :
        Begin
          V := JxTop^;
          If Op = OP_DERIVEDRET Then
          Begin
            X := V;
            V := JxV(JxSp - 2)^;
            If V.K <> JX_OBJ Then
            Begin
              If V.K <> JX_UNDEF Then
              Begin
                JxThrowType('Derived constructors may only return object or undefined');
                Continue;
              End;
              If X.K = JX_EMPTY Then
              Begin
                JxThrowRef('Must call super constructor in derived class before accessing ''this'' or returning from derived constructor');
                Continue;
              End;
              V := X;
            End;
          End
          Else If ((JxFr[Fi].Flags And FR_CONSTRUCT) <> 0) And (V.K <> JX_OBJ) Then
          Begin
            If (V.K <> JX_UNDEF) And ((PJxL(JxFr[Fi].Code + JK_FL)^ And CF_CLASSCTOR) <> 0) Then
            Begin
              JxThrowType('Class constructors may only return object or undefined');
              Continue;
            End;
            V := JxFr[Fi].This;
          End;
          If (JxFr[Fi].Flags And (FR_GEN Or FR_ASYNC)) <> 0 Then
          Begin
            JxFr[Fi].Pc := Pc;
            If Not JxGenReturn(Fi, V) Then Continue;
          End;
          Bl := (JxFr[Fi].Flags And FR_BASE) <> 0;
          Idx := JxFr[Fi].Bp - 2;
          JxV(Idx)^ := V;
          JxSp := Idx + 1;
          Dec(JxNFr);
          If Bl Or (JxNFr <= Base) Then Exit;
          Reload := True;
        End;
      OP_JMP :
        Begin
          I := PJxL(Bc + Pc * 4)^;
          If I < Pc Then
          Begin
            { saut arriere (boucle) : budget, crochet de l'hote, arret }
            Dec(JxSteps);
            If (JxSteps <= 0) Or JxTerm Or JxOutOfMem Then
            Begin
              JxSteps := JX_TICK;
              JxTickHook;
              If JxStopReq Or JxTerm Or JxOutOfMem Then
              Begin
                JxStopReq := False; JxTerm := True;
                If JxOutOfMem Then JxThrowRange('memoire insuffisante')
                Else JxThrowRange('script interrompu');
                Continue;
              End;
            End;
          End;
          Pc := I;
        End;
      OP_JF :
        Begin
          Dec(JxSp);
          P := PJx(JxVs + JxSp * 16);
          If P^.K = JX_BOOL Then Bl := P^.N <> 0 Else Bl := JxToBool(P^);
          If Not Bl Then Pc := PJxL(Bc + Pc * 4)^ Else Inc(Pc);
        End;
      OP_JT :
        Begin
          Dec(JxSp);
          P := PJx(JxVs + JxSp * 16);
          If P^.K = JX_BOOL Then Bl := P^.N <> 0 Else Bl := JxToBool(P^);
          If Bl Then
          Begin
            I := PJxL(Bc + Pc * 4)^;
            If I < Pc Then
            Begin
              Dec(JxSteps);
              If (JxSteps <= 0) Or JxTerm Or JxOutOfMem Then
              Begin
                JxSteps := JX_TICK;
                JxTickHook;
                If JxStopReq Or JxTerm Or JxOutOfMem Then
                Begin
                  JxStopReq := False; JxTerm := True;
                  If JxOutOfMem Then JxThrowRange('memoire insuffisante')
                  Else JxThrowRange('script interrompu');
                  Continue;
                End;
              End;
            End;
            Pc := I;
          End
          Else Inc(Pc);
        End;
      OP_JFK :
        If Not JxToBool(JxTop^) Then Pc := PJxL(Bc + Pc * 4)^ Else Inc(Pc);
      OP_JTK :
        If JxToBool(JxTop^) Then Pc := PJxL(Bc + Pc * 4)^ Else Inc(Pc);
      OP_JNNK :
        If (JxTop^.K <> JX_UNDEF) And (JxTop^.K <> JX_NULL) Then Pc := PJxL(Bc + Pc * 4)^ Else Inc(Pc);
      OP_JNUNDEF :
        If JxTop^.K <> JX_UNDEF Then Pc := PJxL(Bc + Pc * 4)^ Else Inc(Pc);
      OP_ADD :
        Begin
          P := PJx(JxVs + (JxSp - 2) * 16);
          If (P^.K = JX_NUM) And (JxTop^.K = JX_NUM) Then
          Begin
            P^.N := P^.N + JxTop^.N;
            Dec(JxSp);
          End
          Else
          Begin
            T := P^; X := JxTop^;
            If JxAddV(T, X, R) Then
            Begin
              Dec(JxSp);
              JxTop^ := R;
            End;
          End;
        End;
      OP_SUB, OP_MUL, OP_DIV, OP_MOD, OP_POW, OP_SHL, OP_SAR, OP_SHR, OP_BAND, OP_BOR, OP_BXOR :
        Begin
          P := PJx(JxVs + (JxSp - 2) * 16);
          If (P^.K = JX_NUM) And (JxTop^.K = JX_NUM) And (Op <= OP_MUL) Then
          Begin
            If Op = OP_SUB Then P^.N := P^.N - JxTop^.N Else P^.N := P^.N * JxTop^.N;
            Dec(JxSp);
          End
          Else
          Begin
            T := P^; X := JxTop^;
            If JxArith(Op, T, X, R) Then
            Begin
              Dec(JxSp);
              JxTop^ := R;
            End;
          End;
        End;
      OP_LT, OP_GT, OP_LE, OP_GE :
        Begin
          T := JxV(JxSp - 2)^; X := JxV(JxSp - 1)^;
          If (T.K = JX_NUM) And (X.K = JX_NUM) Then
          Begin
            Case Op Of
              OP_LT : Bl := T.N < X.N;
              OP_GT : Bl := T.N > X.N;
              OP_LE : Bl := T.N <= X.N;
            Else
              Bl := T.N >= X.N;
            End;
            Dec(JxSp);
            JxBool(JxTop^, Bl);
            Continue;
          End;
          Case Op Of
            OP_LT : Ok := JxLess(T, X, True, I);
            OP_GT : Ok := JxLess(X, T, False, I);
            OP_LE : Ok := JxLess(X, T, False, I);
          Else
            Ok := JxLess(T, X, True, I);
          End;
          If Not Ok Then Continue;
          If (Op = OP_LT) Or (Op = OP_GT) Then Bl := I = 1 Else Bl := I = 0;
          Dec(JxSp);
          JxBool(JxTop^, Bl);
        End;
      OP_SEQ, OP_SNE :
        Begin
          Bl := JxStrictEq(JxV(JxSp - 2)^, JxV(JxSp - 1)^);
          If Op = OP_SNE Then Bl := Not Bl;
          Dec(JxSp);
          JxBool(JxTop^, Bl);
        End;
      OP_EQ, OP_NE :
        Begin
          T := JxV(JxSp - 2)^; X := JxV(JxSp - 1)^;
          If JxLooseEq(T, X, Bl) Then
          Begin
            If Op = OP_NE Then Bl := Not Bl;
            Dec(JxSp);
            JxBool(JxTop^, Bl);
          End;
        End;
      OP_INSTANCEOF :
        Begin
          T := JxV(JxSp - 2)^; X := JxV(JxSp - 1)^;
          If JxInstanceOf(T, X, Bl) Then
          Begin
            Dec(JxSp);
            JxBool(JxTop^, Bl);
          End;
        End;
      OP_IN :
        Begin
          T := JxV(JxSp - 2)^; X := JxV(JxSp - 1)^;
          If X.K <> JX_OBJ Then
          Begin
            JxThrowType('Cannot use ''in'' operator to search for a key in a non-object');
            Continue;
          End;
          If JxToKey(T, K) Then
          Begin
            Bl := JxHasProp(X.P, K);
            If Not JxExc Then
            Begin
              Dec(JxSp);
              JxBool(JxTop^, Bl);
            End;
          End;
        End;
      OP_INC, OP_DEC :
        Begin
          P := JxTop;
          If P^.K = JX_NUM Then
          Begin
            If Op = OP_INC Then P^.N := P^.N + 1 Else P^.N := P^.N - 1;
          End
          Else
          Begin
            T := P^;
            If JxBigUnary(Op, T, R) Then JxTop^ := R;
          End;
        End;
      OP_TONUM :
        Begin
          T := JxTop^;
          If T.K <> JX_NUM Then
            If JxToNumeric(T, R) Then JxTop^ := R;
        End;
      OP_NEG :
        Begin
          T := JxTop^;
          If T.K = JX_NUM Then JxTop^.N := -T.N
          Else If JxToNumeric(T, R) Then
          Begin
            If R.K = JX_NUM Then
            Begin
              R.N := -R.N;
              JxTop^ := R;
            End
            Else If JxBigUnary(OP_NEG, R, X) Then JxTop^ := X;
          End;
        End;
      OP_PLUS :
        Begin
          T := JxTop^;
          If JxToNum(T, D) Then JxNum(JxTop^, D);
        End;
      OP_NOT : JxBool(JxTop^, Not JxToBool(JxTop^));
      OP_BNOT :
        Begin
          T := JxTop^;
          If T.K = JX_NUM Then JxNum(JxTop^, Not JxD2I32(T.N))
          Else If JxToNumeric(T, R) Then
          Begin
            If R.K = JX_NUM Then JxNum(JxTop^, Not JxD2I32(R.N))
            Else If JxBigUnary(OP_BNOT, R, X) Then JxTop^ := X;
          End;
        End;
      OP_TYPEOF : JxStrV(JxTop^, JxTypeOfAtom(JxTop^));
      OP_TOSTR :
        Begin
          T := JxTop^;
          If T.K <> JX_STR Then
            If JxToStr(T, K) Then JxStrV(JxTop^, K);
        End;
      OP_TOPROPKEY, OP_TOKEY :
        Begin
          T := JxTop^;
          If (T.K <> JX_STR) And (T.K <> JX_SYM) Then
            If JxToKey(T, K) Then
            Begin
              If JxIsSymKey(K) Then
              Begin
                JxTop^.K := JX_SYM; JxTop^.P := K;
              End
              Else JxStrV(JxTop^, K);
            End;
        End;
      OP_GETG :
        Begin
          K := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16)^.P;
          Inc(Pc);
          If JxGetGlobal(K, R, False) Then JxPush(R);
        End;
      OP_TYPEOFG :
        Begin
          K := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16)^.P;
          Inc(Pc);
          If JxGetGlobal(K, R, True) Then
          Begin
            JxPush(R);
            JxStrV(JxTop^, JxTypeOfAtom(R));
          End;
        End;
      OP_SETG, OP_STRICTSET :
        Begin
          K := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16)^.P;
          Inc(Pc);
          V := JxTop^;
          JxSetGlobal(K, V, Op = OP_STRICTSET);
        End;
      OP_DELG :
        Begin
          K := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16)^.P;
          Inc(Pc);
          If JxOwnEnt(JxIntr[JI_GLOBALLEX], K) <> 0 Then Bl := False
          Else Bl := JxDelete(JxGlobal, K);
          If Not JxExc Then
          Begin
            JxPushUndef;
            JxBool(JxTop^, Bl);
          End;
        End;
      OP_DECLVAR :
        Begin
          K := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16)^.P;
          Inc(Pc);
          JxGlobalLexInit(K, JxTop^);
        End;
      OP_GLOBALDECL :
        Begin
          A := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16)^.P;
          Inc(Pc);
          JxFr[Fi].Pc := Pc;
          JxGlobalDecl(A, Fi);
        End;
      OP_EVALDECL :
        Begin
          A := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16)^.P;
          Inc(Pc);
          JxFr[Fi].Pc := Pc;
          JxEvalDecl(A, Fi);
        End;
      OP_DGET, OP_DTYPEOF, OP_DCALLREF :
        Begin
          K := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16)^.P;
          Inc(Pc);
          JxFr[Fi].Pc := Pc;
          I := JxDynFind(JxFr[Fi].Env, K, P, O);
          If JxExc Then Continue;
          JxUndef(W);
          If I = 1 Then
          Begin
            If P^.K = JX_EMPTY Then
            Begin
              JxTdzErr(K);
              Continue;
            End;
            R := P^;
          End
          Else If I = 2 Then
          Begin
            If Not JxGet(O, K, R) Then Continue;
            JxObjV(W, O);
            { objet des var de eval : pas un this }
            If JxCls(O) <> JC_WITHVARS Then W := W Else JxUndef(W);
          End
          Else If Not JxGetGlobal(K, R, Op = OP_DTYPEOF) Then Continue;
          If Op = OP_DTYPEOF Then JxStrV(R, JxTypeOfAtom(R));
          JxPush(R);
          If Op = OP_DCALLREF Then JxPush(W);
        End;
      OP_DSET :
        Begin
          K := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16)^.P;
          Inc(Pc);
          JxFr[Fi].Pc := Pc;
          V := JxTop^;
          I := JxDynFind(JxFr[Fi].Env, K, P, O);
          If JxExc Then Continue;
          If I = 1 Then
          Begin
            If P^.K = JX_EMPTY Then JxTdzErr(K) Else P^ := V;
          End
          Else If I = 2 Then
          Begin
            JxObjV(T, O);
            JxSetVV(T, K, V, (PJxL(JxFr[Fi].Code + JK_FL)^ And CF_STRICT) <> 0);
          End
          Else JxSetGlobal(K, V, (PJxL(JxFr[Fi].Code + JK_FL)^ And CF_STRICT) <> 0);
        End;
      OP_DDEL :
        Begin
          K := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16)^.P;
          Inc(Pc);
          I := JxDynFind(JxFr[Fi].Env, K, P, O);
          If JxExc Then Continue;
          If I = 1 Then Bl := False
          Else If I = 2 Then Bl := JxDelete(O, K)
          Else If JxOwnEnt(JxIntr[JI_GLOBALLEX], K) <> 0 Then Bl := False
          Else Bl := JxDelete(JxGlobal, K);
          If Not JxExc Then
          Begin
            JxPushUndef;
            JxBool(JxTop^, Bl);
          End;
        End;
      OP_THROWCONST :
        Begin
          Inc(Pc);
          JxThrowType('Assignment to constant variable.');
        End;
      OP_THROWREF :
        Begin
          K := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16)^.P;
          Inc(Pc);
          JxThrowErr(JI_REFERR, JxPStr(K));
        End;
      OP_THROW :
        Begin
          Dec(JxSp);
          JxThrowV(JxV(JxSp)^);
        End;
      OP_PUSHENV :
        Begin
          A := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16)^.P;
          Inc(Pc);
          JxFr[Fi].Env := JxEnvNew(JxFr[Fi].Env, A);
        End;
      OP_POPENV : JxFr[Fi].Env := PJxL(JxFr[Fi].Env + 4)^;
      OP_COPYENV :
        Begin
          A := JxFr[Fi].Env;
          N := PJxL(A + 12)^;
          B := JxGcAlloc(16 + N * 16, JT_ENV);
          JxCopy(A + 4, B + 4, 12 + N * 16);
          JxFr[Fi].Env := B;
        End;
      OP_PUSHWITH :
        Begin
          T := JxTop^;
          If JxToObj(T, O) Then
          Begin
            Dec(JxSp);
            A := JxEnvNew(JxFr[Fi].Env, JxWithDesc);
            JxObjV(PJx(A + 16)^, O);
            JxFr[Fi].Env := A;
          End;
        End;
      OP_SAVEENV :
        Begin
          P := PJx(Ra + PJxL(Bc + Pc * 4)^ * 16);
          P^.K := JX_INTERNAL; P^.P := JxFr[Fi].Env;
          Inc(Pc);
        End;
      OP_LOADENV :
        Begin
          JxFr[Fi].Env := PJx(Ra + PJxL(Bc + Pc * 4)^ * 16)^.P;
          Inc(Pc);
        End;
      OP_NEWOBJ :
        Begin
          JxPushUndef;
          JxObjV(JxTop^, JxNewObject);
        End;
      OP_NEWARR :
        Begin
          Inc(Pc);
          JxPushUndef;
          JxObjV(JxTop^, JxNewArray(0));
        End;
      OP_ARRPUSH :
        Begin
          Dec(JxSp);
          JxArrPush(JxTop^.P, JxV(JxSp)^);
        End;
      OP_ARRHOLE :
        Begin
          O := JxTop^.P;
          N := JxElNum(O);
          JxElSetNum(O, N + 1);
          JxSetArrLenF(O, N + 1);
        End;
      OP_ARRSPREAD :
        Begin
          T := JxTop^;
          If JxSpreadInto(JxV(JxSp - 2)^.P, T) Then Dec(JxSp);
        End;
      OP_DEFP :
        Begin
          K := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16)^.P;
          Inc(Pc);
          Dec(JxSp);
          O := JxTop^.P;
          If JxOwnEnt(O, K) = 0 Then JxPropAdd(O, K, JP_WEC, JxV(JxSp)^)
          Else JxCreateData(O, K, JxV(JxSp)^);
        End;
      OP_DEFI :
        Begin
          V := JxV(JxSp - 1)^; T := JxV(JxSp - 2)^;
          If JxToKey(T, K) Then
          Begin
            JxSp := JxSp - 2;
            JxCreateData(JxTop^.P, K, V);
          End;
        End;
      OP_DEFMETHOD, OP_DEFGET, OP_DEFSET, OP_DEFMETHODI, OP_DEFGETI, OP_DEFSETI :
        Begin
          If (Op = OP_DEFMETHOD) Or (Op = OP_DEFGET) Or (Op = OP_DEFSET) Then
          Begin
            K := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16)^.P;
            Inc(Pc);
            A := PJxL(Bc + Pc * 4)^;
            Inc(Pc);
            V := JxV(JxSp - 1)^;
            JxSp := JxSp - 1;
          End
          Else
          Begin
            A := PJxL(Bc + Pc * 4)^;
            Inc(Pc);
            V := JxV(JxSp - 1)^;
            K := JxV(JxSp - 2)^.P;
            JxSp := JxSp - 2;
          End;
          O := JxTop^.P;
          JxObjV(JxSlot(V.P, 2)^, O);
          JxDescClear(Dsc);
          Dsc.Fl := JD_E Or JD_C; Dsc.A := JP_C;
          If (A And 1) = 0 Then Dsc.A := Dsc.A Or JP_E;
          If (Op = OP_DEFGET) Or (Op = OP_DEFGETI) Then
          Begin
            JxSetFnName(V.P, K, 'get');
            Dsc.Fl := Dsc.Fl Or JD_GET; Dsc.G := V;
          End
          Else If (Op = OP_DEFSET) Or (Op = OP_DEFSETI) Then
          Begin
            JxSetFnName(V.P, K, 'set');
            Dsc.Fl := Dsc.Fl Or JD_SET; Dsc.S := V;
          End
          Else
          Begin
            JxSetFnName(V.P, K, '');
            Dsc.Fl := Dsc.Fl Or JD_VALUE Or JD_W; Dsc.A := Dsc.A Or JP_W; Dsc.V := V;
          End;
          JxDefineOrThrow(O, K, Dsc);
        End;
      OP_SETFNAME :
        Begin
          V := JxTop^; T := JxV(JxSp - 2)^;
          If (V.K = JX_OBJ) And Not JxHasOwnName(V.P) Then JxSetFnName(V.P, T.P, '');
        End;
      OP_SETPROTO :
        Begin
          Dec(JxSp);
          V := JxV(JxSp)^;
          If V.K = JX_OBJ Then JxSetProtoOf(JxTop^.P, V.P)
          Else If V.K = JX_NULL Then JxSetProtoOf(JxTop^.P, 0);
        End;
      OP_COPYDATA :
        Begin
          V := JxTop^;
          If JxCopyData(JxV(JxSp - 2)^.P, V, 0) Then Dec(JxSp);
        End;
      OP_OBJREST :
        Begin
          V := JxV(JxSp - 2)^; T := JxV(JxSp - 1)^;
          O := JxNewObject;
          If JxCopyData(O, V, T.P) Then
          Begin
            Dec(JxSp);
            JxObjV(JxTop^, O);
          End;
        End;
      OP_TOOBJ :
        If (JxTop^.K = JX_UNDEF) Or (JxTop^.K = JX_NULL) Then
          JxThrowType('Cannot destructure ''' + JxPStr(JxTypeOfAtom(JxTop^)) + ''' as it is ' + JxBaseName(JxTop^) + '.');
      OP_FUNC, OP_FUNCN :
        Begin
          A := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16)^.P;
          Inc(Pc);
          O := JxMakeFunction(A, JxFr[Fi].Env, Fi);
          If Op = OP_FUNCN Then
          Begin
            K := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16)^.P;
            Inc(Pc);
            JxSetFnName(O, K, '');
          End;
          JxPushUndef;
          JxObjV(JxTop^, O);
        End;
      OP_CLASS :
        Begin
          A := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16)^.P;
          K := PJx(Ca + PJxL(Bc + Pc * 4 + 4)^ * 16)^.P;
          Pc := Pc + 2;
          JxFr[Fi].Pc := Pc;
          T := JxTop^;
          If JxClassDef(T, A, K, Fi, R, X) Then
          Begin
            JxTop^ := R;
            JxPush(X);
          End;
        End;
      OP_DEFFIELD :
        Begin
          A := PJxL(Bc + Pc * 4)^;
          Inc(Pc);
          V := JxV(JxSp - 1)^; T := JxV(JxSp - 2)^;
          JxSp := JxSp - 2;
          O := JxV(JxSp - 2)^.P;
          If V.K = JX_OBJ Then
          Begin
            { objet d'attache : prototype (instances) ou constructeur }
            If (A And 1) <> 0 Then JxObjV(JxSlot(V.P, 2)^, O)
            Else JxSlot(V.P, 2)^ := JxV(JxSp - 1)^;
            If (A And 6) = 2 Then JxSetFnName(V.P, T.P, '')
            Else If (A And 6) = 4 Then JxSetFnName(V.P, T.P, 'get')
            Else If (A And 6) = 6 Then JxSetFnName(V.P, T.P, 'set');
          End;
          JxClassElemAdd(O, A, T, V);
        End;
      OP_INITCLASSFLD :
        Begin
          JxFr[Fi].Pc := Pc;
          O := JxV(JxSp - 2)^.P;
          JxRunElems(O, JxSymStaticFields, O);
        End;
      OP_INITFIELDS :
        Begin
          JxFr[Fi].Pc := Pc;
          O := JxFrActive(Fi);
          If (O <> 0) And (JxTop^.K = JX_OBJ) Then JxRunElems(O, JxSymFields, JxTop^.P);
        End;
      OP_SUPERCALL, OP_SUPERCALLSP :
        Begin
          If Op = OP_SUPERCALL Then
          Begin
            N := PJxL(Bc + Pc * 4)^;
            Inc(Pc);
            Idx := JxSp - N;
          End
          Else
          Begin
            Idx := JxSp - 1;
            O := JxV(Idx)^.P;
            N := JxElNum(O);
            JxSp := Idx;
            For I := 0 To N - 1 Do JxPush(JxEl(O, I)^);
          End;
          JxFr[Fi].Pc := Pc;
          O := JxFrActive(Fi);
          A := 0;
          If O <> 0 Then A := JxGetProtoOf(O);
          JxObjV(T, A);
          If (A = 0) Or Not JxIsCtor(T) Then
          Begin
            If Not JxExc Then JxThrowType('Super constructor is not a constructor');
            Continue;
          End;
          W := JxFr[Fi].NewT;
          If JxConstruct(T, N, JxVs + Idx * 16, W, R) Then
          Begin
            JxSp := Idx;
            JxPush(R);
          End;
        End;
      OP_BINDTHIS :
        Begin
          A := PJxL(Bc + Pc * 4)^;
          Inc(Pc);
          If A >= 0 Then P := PJx(Ra + A * 16)
          Else
          Begin
            P := JxEnvSlot(JxFr[Fi].Env, -1 - A, PJxL(Bc + Pc * 4)^);
            Inc(Pc);
          End;
          If P^.K <> JX_EMPTY Then
          Begin
            JxThrowRef('Super constructor may only be called once');
            Continue;
          End;
          P^ := JxTop^;
          If (JxFr[Fi].Flags And FR_ARROW) = 0 Then JxFr[Fi].This := JxTop^;
        End;
      OP_GETSUPER, OP_GETSUPERI, OP_SETSUPERI :
        Begin
          If Op = OP_GETSUPER Then
          Begin
            K := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16)^.P;
            Inc(Pc);
          End
          Else If Op = OP_GETSUPERI Then K := JxTop^.P
          Else K := JxV(JxSp - 2)^.P;
          JxFr[Fi].Pc := Pc;
          If JxFr[Fi].This.K = JX_EMPTY Then
          Begin
            JxThrowRef('Must call super constructor in derived class before accessing ''this'' or returning from derived constructor');
            Continue;
          End;
          O := JxFrHome(Fi);
          A := 0;
          If O <> 0 Then A := JxGetProtoOf(O);
          If JxExc Then Continue;
          If A = 0 Then
          Begin
            JxThrowType('Cannot read properties of null (super)');
            Continue;
          End;
          T := JxFr[Fi].This;
          If Op = OP_SETSUPERI Then
          Begin
            V := JxTop^;
            Ok := JxSetV(A, K, V, T);
            If JxExc Then Continue;
            If Not Ok And ((PJxL(JxFr[Fi].Code + JK_FL)^ And CF_STRICT) <> 0) Then
            Begin
              JxThrowType('Cannot assign to read only property ''' + JxKeyPStr(K) + '''');
              Continue;
            End;
            Dec(JxSp);
            JxTop^ := V;
          End
          Else If JxGetV(A, K, T, R) Then
          Begin
            If Op = OP_GETSUPER Then JxPush(R) Else JxTop^ := R;
          End;
        End;
      OP_DELSUPER : JxThrowRef('Unsupported reference to ''super''');
      OP_NEWPRIV :
        Begin
          K := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16)^.P;
          Inc(Pc);
          O := JxSymNew(JxConcat(JxStrP('#'), K));
          PJxL(O + 8)^ := 2 Or 4;
          JxPushUndef;
          JxTop^.K := JX_SYM; JxTop^.P := O;
        End;
      OP_GETPRIV, OP_INPRIV :
        Begin
          T := JxV(JxSp - 2)^; K := JxTop^.P;
          If T.K <> JX_OBJ Then
          Begin
            If Op = OP_INPRIV Then JxThrowType('Cannot use ''in'' operator to search for a private field in a non-object')
            Else JxThrowType('Cannot read private member from a non-object');
            Continue;
          End;
          I := JxOwnEnt(T.P, K);
          If Op = OP_INPRIV Then
          Begin
            Dec(JxSp);
            JxBool(JxTop^, I <> 0);
            Continue;
          End;
          If I = 0 Then
          Begin
            JxThrowType('Cannot read private member ' + JxPStr(PJxL(K + 4)^) + ' from an object whose class did not declare it');
            Continue;
          End;
          If (PJxL(I + 4)^ And JP_ACC) <> 0 Then
          Begin
            W := JxValAt(PJx(I + 8)^.P, 0)^;
            If W.K <> JX_OBJ Then
            Begin
              JxThrowType('''' + JxPStr(PJxL(K + 4)^) + ''' was defined without a getter');
              Continue;
            End;
            JxFr[Fi].Pc := Pc;
            If JxCallFn(W, T, 0, 0, R) Then
            Begin
              Dec(JxSp);
              JxTop^ := R;
            End;
          End
          Else
          Begin
            Dec(JxSp);
            JxTop^ := PJx(I + 8)^;
          End;
        End;
      OP_SETPRIV :
        Begin
          T := JxV(JxSp - 3)^; V := JxV(JxSp - 2)^; K := JxTop^.P;
          If T.K <> JX_OBJ Then
          Begin
            JxThrowType('Cannot write private member to a non-object');
            Continue;
          End;
          I := JxOwnEnt(T.P, K);
          If I = 0 Then
          Begin
            JxThrowType('Cannot write private member ' + JxPStr(PJxL(K + 4)^) + ' to an object whose class did not declare it');
            Continue;
          End;
          If (PJxL(I + 4)^ And JP_ACC) <> 0 Then
          Begin
            W := JxValAt(PJx(I + 8)^.P, 1)^;
            If W.K <> JX_OBJ Then
            Begin
              JxThrowType('''' + JxPStr(PJxL(K + 4)^) + ''' was defined without a setter');
              Continue;
            End;
            JxFr[Fi].Pc := Pc;
            If Not JxCallFn(W, T, 1, LongInt(@V), R) Then Continue;
          End
          Else If (PJxL(I + 4)^ And JP_W) = 0 Then
          Begin
            JxThrowType('Private method is not writable');
            Continue;
          End
          Else PJx(I + 8)^ := V;
          JxSp := JxSp - 2;
          JxTop^ := V;
        End;
      OP_TEMPLATE :
        Begin
          P := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16);
          Inc(Pc);
          If P^.K = JX_INTERNAL Then
          Begin
            O := JxTemplateObj(P^.P);
            JxObjV(P^, O);
          End;
          JxPush(P^);
        End;
      OP_REGEXP :
        Begin
          A := PJxL(Bc + Pc * 4)^;
          Inc(Pc);
          JxFr[Fi].Pc := Pc;
          If JxRegExpCreate(PJx(Ca + A * 16)^.P, PJx(Ca + (A + 1) * 16)^.P, R) Then JxPush(R);
        End;
      OP_ARGUMENTS :
        Begin
          A := PJxL(Bc + Pc * 4)^;
          Inc(Pc);
          If A >= 0 Then JxArgsMap := PJx(Ca + A * 16)^.P Else JxArgsMap := 0;
          JxMakeArgsObj(Fi, R);
          JxPush(R);
        End;
      OP_REST :
        Begin
          A := PJxL(Bc + Pc * 4)^;
          Inc(Pc);
          O := JxNewArray(0);
          N := PJxL(JxFr[Fi].Code + JK_NARGS)^;
          For I := A To JxFr[Fi].Argc - 1 Do
            If I < N Then JxArrPush(O, PJx(Ra + I * 16)^)
            Else JxArrPush(O, JxValAt(JxFr[Fi].Extra, I - N)^);
          JxPushUndef;
          JxObjV(JxTop^, O);
        End;
      OP_GETARG :
        Begin
          A := PJxL(Bc + Pc * 4)^;
          Inc(Pc);
          JxPush(PJx(Ra + A * 16)^);
        End;
      OP_GETITER :
        Begin
          T := JxTop^;
          JxFr[Fi].Pc := Pc;
          If JxGetIterator(T, R, X) Then
          Begin
            JxTop^ := R;
            JxPush(X);
          End;
        End;
      OP_ITERSTEP :
        Begin
          JxFr[Fi].Pc := Pc + 1;
          T := JxV(JxSp - 2)^; X := JxV(JxSp - 1)^;
          If JxIterStep(T, X, Bl, R) Then
          Begin
            If Bl Then
            Begin
              JxSp := JxSp - 2;
              Pc := PJxL(Bc + Pc * 4)^;
            End
            Else
            Begin
              Inc(Pc);
              JxPush(R);
            End;
          End;
        End;
      OP_ITERVAL :
        Begin
          JxFr[Fi].Pc := Pc;
          P := JxV(JxSp - 1);
          If P^.K = JX_EMPTY Then JxPushUndef
          Else
          Begin
            T := JxV(JxSp - 2)^; X := P^;
            If JxIterStep(T, X, Bl, R) Then
            Begin
              If Bl Then
              Begin
                JxV(JxSp - 1)^.K := JX_EMPTY;
                JxPushUndef;
              End
              Else JxPush(R);
            End
            Else JxV(JxSp - 1)^.K := JX_EMPTY;
          End;
        End;
      OP_ITERREST :
        Begin
          JxFr[Fi].Pc := Pc;
          O := JxNewArray(0);
          P := JxV(JxSp - 1);
          Ok := True;
          While P^.K <> JX_EMPTY Do
          Begin
            T := JxV(JxSp - 2)^; X := P^;
            If Not JxIterStep(T, X, Bl, R) Then
            Begin
              JxV(JxSp - 1)^.K := JX_EMPTY;
              Ok := False;
              Break;
            End;
            If Bl Then JxV(JxSp - 1)^.K := JX_EMPTY Else JxArrPush(O, R);
            P := JxV(JxSp - 1);
          End;
          If Ok Then
          Begin
            JxPushUndef;
            JxObjV(JxTop^, O);
          End;
        End;
      OP_ITERDONE :
        Begin
          JxFr[Fi].Pc := Pc;
          T := JxV(JxSp - 2)^;
          Bl := JxV(JxSp - 1)^.K = JX_EMPTY;
          JxSp := JxSp - 2;
          If Not Bl Then JxIterClose(T, False);
        End;
      OP_ITERCLOSE :
        Begin
          A := PJxL(Bc + Pc * 4)^;
          Inc(Pc);
          JxFr[Fi].Pc := Pc;
          T := JxV(JxSp - 2)^;
          Bl := JxV(JxSp - 1)^.K = JX_EMPTY;
          JxSp := JxSp - 2;
          If Not Bl Then JxIterClose(T, (A And 1) <> 0);
        End;
      OP_FORINSTART :
        Begin
          T := JxTop^;
          JxFr[Fi].Pc := Pc;
          If JxForInNew(T, R) Then JxTop^ := R;
        End;
      OP_FORINNEXT :
        Begin
          JxFr[Fi].Pc := Pc + 1;
          If JxForInNext(JxTop^.P, R) Then
          Begin
            Inc(Pc);
            JxPush(R);
          End
          Else If Not JxExc Then
          Begin
            Dec(JxSp);
            Pc := PJxL(Bc + Pc * 4)^;
          End;
        End;
      OP_DELP, OP_DELI :
        Begin
          If Op = OP_DELP Then
          Begin
            K := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16)^.P;
            Inc(Pc);
            T := JxTop^;
          End
          Else
          Begin
            T := JxV(JxSp - 2)^; X := JxTop^;
            If (T.K = JX_UNDEF) Or (T.K = JX_NULL) Then
            Begin
              JxThrowType('Cannot convert undefined or null to object');
              Continue;
            End;
            If Not JxToKey(X, K) Then Continue;
            Dec(JxSp);
          End;
          If Not JxToObj(T, O) Then Continue;
          Bl := JxDelete(O, K);
          If JxExc Then Continue;
          If Not Bl And ((PJxL(JxFr[Fi].Code + JK_FL)^ And CF_STRICT) <> 0) Then
          Begin
            JxThrowType('Cannot delete property ''' + JxKeyPStr(K) + '''');
            Continue;
          End;
          JxBool(JxTop^, Bl);
        End;
      OP_GENSTART :
        Begin
          JxFr[Fi].Pc := Pc;
          If Not JxGenStart(Fi) Then Continue;
          { le generateur (ou la promesse) est rendu a l'appelant }
          Bl := (JxFr[Fi].Flags And FR_BASE) <> 0;
          Dec(JxNFr);
          If Bl Or (JxNFr <= Base) Then Exit;
          Reload := True;
        End;
      OP_YIELD, OP_AWAIT, OP_YIELDSTAR :
        Begin
          If Op <> OP_AWAIT Then
          Begin
            JxFr[Fi].Mode := PJxL(Bc + Pc * 4)^;   { reprise par return() }
            Inc(Pc);
          End;
          JxFr[Fi].Pc := Pc;
          V := JxTop^;
          Dec(JxSp);
          If Op = OP_YIELD Then A := 0 Else If Op = OP_AWAIT Then A := 1 Else A := 2;
          If JxGenYield(Fi, V, A) Then
          Begin
            { suspendu : la trame est retiree }
            Bl := (JxFr[Fi].Flags And FR_BASE) <> 0;
            Dec(JxNFr);
            If Bl Or (JxNFr <= Base) Then Exit;
          End;
          Reload := True;
        End;
      OP_ASYNCITER :
        Begin
          T := JxTop^;
          JxFr[Fi].Pc := Pc;
          If JxGetAsyncIterator(T, R, X) Then
          Begin
            JxTop^ := R;
            JxPush(X);
          End;
        End;
      OP_ITERNEXT :
        Begin
          JxFr[Fi].Pc := Pc;
          T := JxV(JxSp - 2)^; X := JxV(JxSp - 1)^;
          If JxCallFn(X, T, 0, 0, R) Then JxPush(R);
        End;
      OP_CHKOBJ :
        If JxTop^.K <> JX_OBJ Then JxThrowType('Iterator result ' + JxNotFnMsg(JxTop^) + ' is not an object');
      OP_ITERDONEJ :
        Begin
          JxFr[Fi].Pc := Pc + 1;
          T := JxTop^;
          If Not JxGet(T.P, JxAt[A_DONE], R) Then Continue;
          If JxToBool(R) Then
          Begin
            JxSp := JxSp - 3;
            Pc := PJxL(Bc + Pc * 4)^;
          End
          Else
          Begin
            Inc(Pc);
            If JxGet(T.P, JxAt[A_VALUE], R) Then JxTop^ := R;
          End;
        End;
      OP_ITERRETCALL :
        Begin
          JxFr[Fi].Pc := Pc + 1;
          T := JxV(JxSp - 2)^;
          If Not JxGetMethod(T, JxAt[A_RETURN], X) Then Continue;
          If X.K = JX_UNDEF Then
          Begin
            JxSp := JxSp - 2;
            Pc := PJxL(Bc + Pc * 4)^;
          End
          Else
          Begin
            Inc(Pc);
            If JxCallFn(X, T, 0, 0, R) Then
            Begin
              JxSp := JxSp - 1;
              JxTop^ := R;
            End;
          End;
        End;
      OP_YSCALL :
        Begin
          A := PJxL(Bc + Pc * 4)^;
          JxFr[Fi].Pc := Pc + 2;
          N := Trunc(PJx(Ra + A * 16)^.N);
          T := JxV(JxSp - 3)^; X := JxV(JxSp - 2)^; V := JxTop^;
          If N = 0 Then
          Begin
            Pc := Pc + 2;
            If JxCallFn(X, T, 1, LongInt(@V), R) Then JxTop^ := R;
          End
          Else If N = 1 Then
          Begin
            Pc := Pc + 2;
            If Not JxGetMethod(T, JxAt[A_THROW], W) Then Continue;
            If W.K = JX_UNDEF Then
            Begin
              JxIterClose(T, False);
              If Not JxExc Then JxThrowType('The iterator does not provide a ''throw'' method');
              Continue;
            End;
            If JxCallFn(W, T, 1, LongInt(@V), R) Then JxTop^ := R;
          End
          Else
          Begin
            If Not JxGetMethod(T, JxAt[A_RETURN], W) Then Continue;
            If W.K = JX_UNDEF Then
            Begin
              Pc := PJxL(Bc + Pc * 4 + 4)^;
              Continue;
            End;
            Pc := Pc + 2;
            If JxCallFn(W, T, 1, LongInt(@V), R) Then
            Begin
              If R.K <> JX_OBJ Then
              Begin
                JxThrowType('iterator result is not an object');
                Continue;
              End;
              JxTop^ := R;
            End;
          End;
        End;
      OP_YIELDRAW :
        Begin
          JxFr[Fi].Pc := Pc;
          V := JxTop^;
          Dec(JxSp);
          If JxGenYield(Fi, V, 3) Then
          Begin
            Bl := (JxFr[Fi].Flags And FR_BASE) <> 0;
            Dec(JxNFr);
            If Bl Or (JxNFr <= Base) Then Exit;
          End;
          Reload := True;
        End;
      OP_POPN :
        Begin
          JxSp := JxSp - PJxL(Bc + Pc * 4)^;
          Inc(Pc);
        End;
      OP_PICK :
        Begin
          JxPush(JxV(JxSp - 1 - PJxL(Bc + Pc * 4)^)^);
          Inc(Pc);
        End;
      OP_IMPORT :
        Begin
          JxFr[Fi].Pc := Pc;
          T := JxTop^;
          JxDynImport(PJxL(JxFr[Fi].Code + JK_REF)^, T, R);
          If Not JxExc Then JxTop^ := R;
        End;
      OP_IMPORTMETA :
        Begin
          JxPushUndef;
          JxObjV(JxTop^, JxImportMeta(PJxL(JxFr[Fi].Code + JK_REF)^));
        End;
      OP_IMPREF :
        Begin
          K := PJx(Ca + PJxL(Bc + Pc * 4)^ * 16)^.P;
          Inc(Pc);
          If JxTop^.K = JX_INTERNAL Then
          Begin
            JxFr[Fi].Pc := Pc;
            T := JxTop^;
            If JxImpDeref(T, K) Then JxTop^ := T;
          End;
        End;
      OP_MODPAUSE :
        Begin
          JxFr[Fi].Pc := Pc;
          JxModPaused(Fi);
          JxUndef(V);
          If JxGenYield(Fi, V, 4) Then
          Begin
            Bl := (JxFr[Fi].Flags And FR_BASE) <> 0;
            Dec(JxNFr);
            If Bl Or (JxNFr <= Base) Then Exit;
          End;
          Reload := True;
        End;
      OP_NOP, OP_DEBUGGER, OP_SRCLINE : ;
    Else
      JxThrowErr(JI_ERRPROTO, 'Bytecode inconnu ' + IStr(Op) + ' pc=' + IStr(Pc) + ' bc=' + IStr(Bc) +
        ' code=' + IStr(JxFr[Fi].Code) + ' len=' + IStr(PJxL(JxFr[Fi].Code + JK_BCLEN)^) + ' fr=' + IStr(Fi) +
        ' gc=' + IStr(JxGcCount));
    End;
  End;
End;
