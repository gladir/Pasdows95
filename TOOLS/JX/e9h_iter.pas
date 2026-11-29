{ ==================================================================== }
{ Moteur Jx : methodes des ensembles (ES2025) et assistants d'iterateurs }
{ ==================================================================== }

Const
  IT_HELPER = 5; IT_WRAP = 6;
  IH_MAP = 0; IH_FILTER = 1; IH_TAKE = 2; IH_DROP = 3; IH_FLATMAP = 4;
  HS_START = 0; HS_YIELD = 1; HS_RUN = 2; HS_DONE = 3;
  { etat d'un assistant : VALS }
  HV_NEXT = 0; HV_FN = 1; HV_COUNT = 2; HV_KIND = 3; HV_STATE = 4; HV_REM = 5;
  HV_INNER = 6; HV_INNERNX = 7; HV_N = 8;

{ --- ensembles --- }
Function JxSetNew : LongInt;
Var O : LongInt;
Begin
  O := JxObjNew(JC_SET, JxIntr[JI_SETPROTO]);
  JxCollInit(O);
  JxSetNew := O;
End;

Function JxSetCopy(S : LongInt) : LongInt;
Var O, I, E : LongInt;
Begin
  O := JxSetNew;
  E := JxSlot(S, 0)^.P;
  For I := 0 To Trunc(JxSlot(S, 1)^.N) - 1 Do
    If JxValAt(E, I * 2)^.K <> JX_EMPTY Then JxCollSet(O, JxValAt(E, I * 2)^, JxValAt(E, I * 2)^);
  JxSetCopy := O;
End;

Function JxSetSize(S : LongInt) : LongInt; Begin JxSetSize := JxSlot(S, 1)^.P; End;
Function JxSetRaw(S : LongInt) : LongInt; Begin JxSetRaw := Trunc(JxSlot(S, 1)^.N); End;

{ GetSetRecord }
Function JxSetRecord(Var V : TJx; Var Sz : Double; Var Has, Keys : TJx) : Boolean;
Var X : TJx; D : Double;
Begin
  JxSetRecord := False;
  If V.K <> JX_OBJ Then
  Begin
    JxThrowType('The argument must be an object');
    Exit;
  End;
  If Not JxGet(V.P, JxAtomP('size'), X) Then Exit;
  If Not JxToNum(X, D) Then Exit;
  If JxIsNaN(D) Then
  Begin
    JxThrowType('The size property must be a number');
    Exit;
  End;
  D := JxTrunc(D);
  If D < 0 Then
  Begin
    JxThrowRange('The size property must not be negative');
    Exit;
  End;
  Sz := D;
  If Not JxGet(V.P, JxAtomP('has'), Has) Then Exit;
  If Not JxIsCallable(Has) Then
  Begin
    JxThrowType('The has property must be callable');
    Exit;
  End;
  If Not JxGet(V.P, JxAtomP('keys'), Keys) Then Exit;
  If Not JxIsCallable(Keys) Then
  Begin
    JxThrowType('The keys property must be callable');
    Exit;
  End;
  JxSetRecord := True;
End;

Function JxIterFromMethod(Var O, M : TJx; Var It, Nx : TJx) : Boolean;
Begin
  JxIterFromMethod := False;
  If Not JxCallFn(M, O, 0, 0, It) Then Exit;
  If It.K <> JX_OBJ Then
  Begin
    JxThrowType('keys() result is not an object');
    Exit;
  End;
  JxIterFromMethod := JxGet(It.P, JxAt[A_NEXT], Nx);
End;

Procedure JxCanonZero(Var V : TJx);
Begin
  If (V.K = JX_NUM) And (V.N = 0) Then V.N := 0;
End;

Function JxSetCallHas(Var Has, Other, E : TJx; Var B : Boolean) : Boolean;
Var X : TJx;
Begin
  JxSetCallHas := JxCallFn(Has, Other, 1, LongInt(@E), X);
  B := JxToBool(X);
End;

{ Kind : 0 union, 1 intersection, 2 difference, 3 symmetricDifference,
  4 isSubsetOf, 5 isSupersetOf, 6 isDisjointFrom }
Procedure JxSetOp(Argc, Argv : LongInt; Var This_, R : TJx; Kind : LongInt);
Var O, Res, I, E : LongInt; Other, Has, Keys, It, Nx, V, Ev : TJx; Sz : Double; Done, B : Boolean;
Begin
  If Not JxThisColl(This_, JC_SET, O) Then Exit;
  Other := JxArg(Argc, Argv, 0)^;
  If Not JxSetRecord(Other, Sz, Has, Keys) Then Exit;
  Case Kind Of
    0, 3 :
      Begin
        If Not JxIterFromMethod(Other, Keys, It, Nx) Then Exit;
        Res := JxSetCopy(O);
        Repeat
          If Not JxIterStep(It, Nx, Done, V) Then Exit;
          If Done Then Break;
          JxCanonZero(V);
          If Kind = 0 Then
          Begin
            If JxCollFind(Res, V) < 0 Then JxCollSet(Res, V, V);
          End
          Else If JxCollFind(O, V) >= 0 Then JxCollDelete(Res, V)
          Else If JxCollFind(Res, V) < 0 Then JxCollSet(Res, V, V);
        Until False;
        JxObjV(R, Res);
      End;
    1 :
      Begin
        Res := JxSetNew;
        If JxSetSize(O) <= Sz Then
        Begin
          I := 0;
          While I < JxSetRaw(O) Do
          Begin
            E := JxSlot(O, 0)^.P;
            Ev := JxValAt(E, I * 2)^;
            Inc(I);
            If Ev.K = JX_EMPTY Then Continue;
            If Not JxSetCallHas(Has, Other, Ev, B) Then Exit;
            If B And (JxCollFind(Res, Ev) < 0) Then JxCollSet(Res, Ev, Ev);
          End;
        End
        Else
        Begin
          If Not JxIterFromMethod(Other, Keys, It, Nx) Then Exit;
          Repeat
            If Not JxIterStep(It, Nx, Done, V) Then Exit;
            If Done Then Break;
            JxCanonZero(V);
            If (JxCollFind(O, V) >= 0) And (JxCollFind(Res, V) < 0) Then JxCollSet(Res, V, V);
          Until False;
        End;
        JxObjV(R, Res);
      End;
    2 :
      Begin
        Res := JxSetCopy(O);
        If JxSetSize(O) <= Sz Then
        Begin
          I := 0;
          While I < JxSetRaw(O) Do
          Begin
            E := JxSlot(O, 0)^.P;
            Ev := JxValAt(E, I * 2)^;
            Inc(I);
            If Ev.K = JX_EMPTY Then Continue;
            If Not JxSetCallHas(Has, Other, Ev, B) Then Exit;
            If B Then JxCollDelete(Res, Ev);
          End;
        End
        Else
        Begin
          If Not JxIterFromMethod(Other, Keys, It, Nx) Then Exit;
          Repeat
            If Not JxIterStep(It, Nx, Done, V) Then Exit;
            If Done Then Break;
            JxCanonZero(V);
            JxCollDelete(Res, V);
          Until False;
        End;
        JxObjV(R, Res);
      End;
    4 :
      Begin
        JxBool(R, False);
        If JxSetSize(O) > Sz Then Exit;
        I := 0;
        While I < JxSetRaw(O) Do
        Begin
          E := JxSlot(O, 0)^.P;
          Ev := JxValAt(E, I * 2)^;
          Inc(I);
          If Ev.K = JX_EMPTY Then Continue;
          If Not JxSetCallHas(Has, Other, Ev, B) Then Exit;
          If Not B Then Exit;
        End;
        JxBool(R, True);
      End;
    5 :
      Begin
        JxBool(R, False);
        If JxSetSize(O) < Sz Then Exit;
        If Not JxIterFromMethod(Other, Keys, It, Nx) Then Exit;
        Repeat
          If Not JxIterStep(It, Nx, Done, V) Then Exit;
          If Done Then Break;
          If JxCollFind(O, V) < 0 Then
          Begin
            JxIterClose(It, False);
            Exit;
          End;
        Until False;
        JxBool(R, True);
      End;
    6 :
      Begin
        JxBool(R, False);
        If JxSetSize(O) <= Sz Then
        Begin
          I := 0;
          While I < JxSetRaw(O) Do
          Begin
            E := JxSlot(O, 0)^.P;
            Ev := JxValAt(E, I * 2)^;
            Inc(I);
            If Ev.K = JX_EMPTY Then Continue;
            If Not JxSetCallHas(Has, Other, Ev, B) Then Exit;
            If B Then Exit;
          End;
        End
        Else
        Begin
          If Not JxIterFromMethod(Other, Keys, It, Nx) Then Exit;
          Repeat
            If Not JxIterStep(It, Nx, Done, V) Then Exit;
            If Done Then Break;
            If JxCollFind(O, V) >= 0 Then
            Begin
              JxIterClose(It, False);
              Exit;
            End;
          Until False;
        End;
        JxBool(R, True);
      End;
  End;
End;

Procedure NatSetUnion(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxSetOp(Argc, Argv, This_, R, 0); End;
Procedure NatSetIntersection(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxSetOp(Argc, Argv, This_, R, 1); End;
Procedure NatSetDifference(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxSetOp(Argc, Argv, This_, R, 2); End;
Procedure NatSetSymDiff(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxSetOp(Argc, Argv, This_, R, 3); End;
Procedure NatSetIsSubset(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxSetOp(Argc, Argv, This_, R, 4); End;
Procedure NatSetIsSuperset(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxSetOp(Argc, Argv, This_, R, 5); End;
Procedure NatSetIsDisjoint(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxSetOp(Argc, Argv, This_, R, 6); End;

{ --- assistants d'iterateurs --- }
Procedure JxCloseWithError(Var It : TJx);
Begin
  { exception en cours : fermeture sans perdre l'exception }
  JxIterClose(It, True);
End;

Function JxIterDirect(Var O, Nx : TJx) : Boolean;
Begin
  JxIterDirect := JxGet(O.P, JxAt[A_NEXT], Nx);
End;

Function JxHelperState(H : LongInt) : LongInt;
Begin
  JxHelperState := JxSlot(H, 1)^.P;
End;

Function HvAt(H, I : LongInt) : PJx;
Begin
  HvAt := JxValAt(JxSlot(H, 1)^.P, I);
End;

Function JxNewHelper(Var It, Nx, Fn : TJx; Kind : LongInt; Rem : Double) : LongInt;
Var H, S : LongInt;
Begin
  H := JxObjNew(JC_ITER, JxIntr[JI_ITERHELPERPROTO]);
  JxSlot(H, 0)^ := It;
  S := JxValsNew(HV_N);
  JxSlot(H, 1)^.K := JX_INTERNAL; JxSlot(H, 1)^.P := S;
  JxNum(JxSlot(H, 2)^, IT_HELPER * 16);
  JxValAt(S, HV_NEXT)^ := Nx;
  JxValAt(S, HV_FN)^ := Fn;
  JxNum(JxValAt(S, HV_COUNT)^, 0);
  JxNum(JxValAt(S, HV_KIND)^, Kind);
  JxNum(JxValAt(S, HV_STATE)^, HS_START);
  JxNum(JxValAt(S, HV_REM)^, Rem);
  JxNewHelper := H;
End;

Function JxThisIterObj(Var T : TJx) : Boolean;
Begin
  JxThisIterObj := T.K = JX_OBJ;
  If T.K <> JX_OBJ Then JxThrowType('Iterator helper called on non-object');
End;

{ map, filter, flatMap }
Procedure JxIterLazy(Argc, Argv : LongInt; Var This_, R : TJx; Kind : LongInt);
Var Fn, Nx : TJx;
Begin
  If Not JxThisIterObj(This_) Then Exit;
  Fn := JxArg(Argc, Argv, 0)^;
  If Not JxIsCallable(Fn) Then
  Begin
    JxThrowType('callback is not a function');
    JxCloseWithError(This_);
    Exit;
  End;
  If Not JxIterDirect(This_, Nx) Then Exit;
  JxObjV(R, JxNewHelper(This_, Nx, Fn, Kind, 0));
End;

Procedure NatIterMap(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxIterLazy(Argc, Argv, This_, R, IH_MAP); End;
Procedure NatIterFilter(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxIterLazy(Argc, Argv, This_, R, IH_FILTER); End;
Procedure NatIterFlatMap(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxIterLazy(Argc, Argv, This_, R, IH_FLATMAP); End;

{ take, drop }
Procedure JxIterLimit(Argc, Argv : LongInt; Var This_, R : TJx; Kind : LongInt);
Var D : Double; Nx, U : TJx;
Begin
  If Not JxThisIterObj(This_) Then Exit;
  If Not JxToNum(JxArg(Argc, Argv, 0)^, D) Then
  Begin
    JxCloseWithError(This_);
    Exit;
  End;
  If JxIsNaN(D) Then
  Begin
    JxThrowRange('limit must be a number');
    JxCloseWithError(This_);
    Exit;
  End;
  D := JxTrunc(D);
  If (D < 0) Or ((D > 9007199254740991.0) And Not JxIsInf(D)) Then
  Begin
    JxThrowRange('limit must be positive');
    JxCloseWithError(This_);
    Exit;
  End;
  If Not JxIterDirect(This_, Nx) Then Exit;
  JxUndef(U);
  JxObjV(R, JxNewHelper(This_, Nx, U, Kind, D));
End;

Procedure NatIterTake(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxIterLimit(Argc, Argv, This_, R, IH_TAKE); End;
Procedure NatIterDrop(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxIterLimit(Argc, Argv, This_, R, IH_DROP); End;

{ GetIteratorFlattenable }
Function JxFlattenable(Var V : TJx; AllowStr : Boolean; Var It, Nx : TJx) : Boolean;
Var M : TJx;
Begin
  JxFlattenable := False;
  If V.K <> JX_OBJ Then
    If Not (AllowStr And (V.K = JX_STR)) Then
    Begin
      JxThrowType('value is not an object');
      Exit;
    End;
  If Not JxGetMethod(V, JxWks[JW_ITERATOR], M) Then Exit;
  If M.K = JX_UNDEF Then It := V
  Else If Not JxCallFn(M, V, 0, 0, It) Then Exit;
  If It.K <> JX_OBJ Then
  Begin
    JxThrowType('iterator is not an object');
    Exit;
  End;
  JxFlattenable := JxGet(It.P, JxAt[A_NEXT], Nx);
End;

Function JxHelperIsHelper(Var T : TJx) : Boolean;
Begin
  JxHelperIsHelper := (T.K = JX_OBJ) And (JxCls(T.P) = JC_ITER) And (Trunc(JxSlot(T.P, 2)^.N) Div 16 = IT_HELPER);
End;

Procedure JxHelperFinish(H : LongInt; Var R : TJx);
Begin
  JxNum(HvAt(H, HV_STATE)^, HS_DONE);
  JxObjV(R, JxIterResult(JxUndefV, True));
End;

{ un pas de l'assistant ; R : objet resultat }
Procedure JxHelperStep(H : LongInt; Var R : TJx);
Var It, Nx, Fn, V, X, In_, InNx : TJx; Done : Boolean; Kind : LongInt; Args : Array[0..1] Of TJx;
    Rem : Double;
Begin
  It := JxSlot(H, 0)^; Nx := HvAt(H, HV_NEXT)^; Fn := HvAt(H, HV_FN)^;
  Kind := Trunc(HvAt(H, HV_KIND)^.N);
  Case Kind Of
    IH_MAP, IH_FILTER :
      Repeat
        If Not JxIterStep(It, Nx, Done, V) Then Exit;
        If Done Then
        Begin
          JxHelperFinish(H, R);
          Exit;
        End;
        Args[0] := V; Args[1] := HvAt(H, HV_COUNT)^;
        If Not JxCallFn(Fn, JxUndefV, 2, LongInt(@Args[0]), X) Then
        Begin
          JxCloseWithError(It);
          Exit;
        End;
        HvAt(H, HV_COUNT)^.N := HvAt(H, HV_COUNT)^.N + 1;
        If Kind = IH_MAP Then
        Begin
          JxObjV(R, JxIterResult(X, False));
          Exit;
        End;
        If JxToBool(X) Then
        Begin
          JxObjV(R, JxIterResult(V, False));
          Exit;
        End;
      Until False;
    IH_TAKE :
      Begin
        Rem := HvAt(H, HV_REM)^.N;
        If Rem = 0 Then
        Begin
          JxNum(HvAt(H, HV_STATE)^, HS_DONE);
          If Not JxIterClose(It, False) Then Exit;
          JxObjV(R, JxIterResult(JxUndefV, True));
          Exit;
        End;
        If Not JxIsInf(Rem) Then HvAt(H, HV_REM)^.N := Rem - 1;
        If Not JxIterStep(It, Nx, Done, V) Then Exit;
        If Done Then
        Begin
          JxHelperFinish(H, R);
          Exit;
        End;
        JxObjV(R, JxIterResult(V, False));
      End;
    IH_DROP :
      Begin
        While HvAt(H, HV_REM)^.N > 0 Do
        Begin
          If Not JxIsInf(HvAt(H, HV_REM)^.N) Then HvAt(H, HV_REM)^.N := HvAt(H, HV_REM)^.N - 1;
          If Not JxIterStep(It, Nx, Done, V) Then Exit;
          If Done Then
          Begin
            JxHelperFinish(H, R);
            Exit;
          End;
        End;
        If Not JxIterStep(It, Nx, Done, V) Then Exit;
        If Done Then
        Begin
          JxHelperFinish(H, R);
          Exit;
        End;
        JxObjV(R, JxIterResult(V, False));
      End;
    IH_FLATMAP :
      Repeat
        In_ := HvAt(H, HV_INNER)^;
        If In_.K = JX_OBJ Then
        Begin
          InNx := HvAt(H, HV_INNERNX)^;
          If Not JxIterStep(In_, InNx, Done, V) Then
          Begin
            JxCloseWithError(It);
            Exit;
          End;
          If Not Done Then
          Begin
            JxObjV(R, JxIterResult(V, False));
            Exit;
          End;
          JxUndef(HvAt(H, HV_INNER)^);
        End;
        If Not JxIterStep(It, Nx, Done, V) Then Exit;
        If Done Then
        Begin
          JxHelperFinish(H, R);
          Exit;
        End;
        Args[0] := V; Args[1] := HvAt(H, HV_COUNT)^;
        If Not JxCallFn(Fn, JxUndefV, 2, LongInt(@Args[0]), X) Then
        Begin
          JxCloseWithError(It);
          Exit;
        End;
        HvAt(H, HV_COUNT)^.N := HvAt(H, HV_COUNT)^.N + 1;
        If Not JxFlattenable(X, False, In_, InNx) Then
        Begin
          JxCloseWithError(It);
          Exit;
        End;
        HvAt(H, HV_INNER)^ := In_;
        HvAt(H, HV_INNERNX)^ := InNx;
      Until False;
  End;
End;

Procedure NatHelperNext(Argc, Argv : LongInt; Var This_, R : TJx);
Var H, St : LongInt;
Begin
  If Not JxHelperIsHelper(This_) Then
  Begin
    JxThrowType('next method called on incompatible receiver');
    Exit;
  End;
  H := This_.P;
  St := Trunc(HvAt(H, HV_STATE)^.N);
  If St = HS_RUN Then
  Begin
    JxThrowType('Generator is already running');
    Exit;
  End;
  If St = HS_DONE Then
  Begin
    JxObjV(R, JxIterResult(JxUndefV, True));
    Exit;
  End;
  JxNum(HvAt(H, HV_STATE)^, HS_RUN);
  JxHelperStep(H, R);
  If JxExc Then JxNum(HvAt(H, HV_STATE)^, HS_DONE)
  Else If Trunc(HvAt(H, HV_STATE)^.N) = HS_RUN Then JxNum(HvAt(H, HV_STATE)^, HS_YIELD);
End;

Procedure NatHelperReturn(Argc, Argv : LongInt; Var This_, R : TJx);
Var H, St : LongInt; It, In_ : TJx;
Begin
  If Not JxHelperIsHelper(This_) Then
  Begin
    JxThrowType('return method called on incompatible receiver');
    Exit;
  End;
  H := This_.P;
  St := Trunc(HvAt(H, HV_STATE)^.N);
  If St = HS_RUN Then
  Begin
    JxThrowType('Generator is already running');
    Exit;
  End;
  If St = HS_DONE Then
  Begin
    JxObjV(R, JxIterResult(JxUndefV, True));
    Exit;
  End;
  JxNum(HvAt(H, HV_STATE)^, HS_DONE);
  It := JxSlot(H, 0)^;
  In_ := HvAt(H, HV_INNER)^;
  If In_.K = JX_OBJ Then
  Begin
    If Not JxIterClose(In_, False) Then
    Begin
      JxCloseWithError(It);
      Exit;
    End;
  End;
  If Not JxIterClose(It, False) Then Exit;
  JxObjV(R, JxIterResult(JxUndefV, True));
End;

{ methodes immediates : Kind 0 reduce, 1 toArray, 2 forEach, 3 some, 4 every, 5 find }
Procedure JxIterEager(Argc, Argv : LongInt; Var This_, R : TJx; Kind : LongInt);
Var Fn, Nx, V, X, Acc : TJx; Done : Boolean; Args : Array[0..2] Of TJx; Cnt : Double; A : LongInt;
Begin
  If Not JxThisIterObj(This_) Then Exit;
  Fn := JxArg(Argc, Argv, 0)^;
  If (Kind <> 1) And Not JxIsCallable(Fn) Then
  Begin
    JxThrowType('callback is not a function');
    JxCloseWithError(This_);
    Exit;
  End;
  If Not JxIterDirect(This_, Nx) Then Exit;
  Cnt := 0;
  A := 0;
  If Kind = 0 Then
  Begin
    If Argc < 2 Then
    Begin
      If Not JxIterStep(This_, Nx, Done, Acc) Then Exit;
      If Done Then
      Begin
        JxThrowType('Reduce of empty iterator with no initial value');
        Exit;
      End;
      Cnt := 1;
    End
    Else Acc := PJx(Argv + 16)^;
  End
  Else If Kind = 1 Then A := JxNewArray(0);
  Repeat
    If Not JxIterStep(This_, Nx, Done, V) Then Exit;
    If Done Then Break;
    If Kind = 1 Then
    Begin
      JxArrPush(A, V);
      Continue;
    End;
    If Kind = 0 Then
    Begin
      Args[0] := Acc; Args[1] := V; JxNum(Args[2], Cnt);
      If Not JxCallFn(Fn, JxUndefV, 3, LongInt(@Args[0]), Acc) Then
      Begin
        JxCloseWithError(This_);
        Exit;
      End;
    End
    Else
    Begin
      Args[0] := V; JxNum(Args[1], Cnt);
      If Not JxCallFn(Fn, JxUndefV, 2, LongInt(@Args[0]), X) Then
      Begin
        JxCloseWithError(This_);
        Exit;
      End;
      If ((Kind = 3) And JxToBool(X)) Or ((Kind = 4) And Not JxToBool(X)) Or ((Kind = 5) And JxToBool(X)) Then
      Begin
        If Not JxIterClose(This_, False) Then Exit;
        If Kind = 3 Then JxBool(R, True) Else If Kind = 4 Then JxBool(R, False) Else R := V;
        Exit;
      End;
    End;
    Cnt := Cnt + 1;
  Until False;
  Case Kind Of
    0 : R := Acc;
    1 : JxObjV(R, A);
    3 : JxBool(R, False);
    4 : JxBool(R, True);
  Else
    JxUndef(R);
  End;
End;

Procedure NatIterReduce(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxIterEager(Argc, Argv, This_, R, 0); End;
Procedure NatIterToArray(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxIterEager(Argc, Argv, This_, R, 1); End;
Procedure NatIterForEach(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxIterEager(Argc, Argv, This_, R, 2); End;
Procedure NatIterSome(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxIterEager(Argc, Argv, This_, R, 3); End;
Procedure NatIterEvery(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxIterEager(Argc, Argv, This_, R, 4); End;
Procedure NatIterFind(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxIterEager(Argc, Argv, This_, R, 5); End;

{ constructeur abstrait Iterator }
Procedure NatIteratorCtor(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : LongInt;
Begin
  If (JxNewTgt.K = JX_UNDEF) Or ((JxNewTgt.K = JX_OBJ) And (JxNewTgt.P = JxCurFn)) Then
  Begin
    JxThrowType('Abstract class Iterator not directly constructable');
    Exit;
  End;
  O := JxCreateFromCtor(JxNewTgt, JC_OBJECT, JI_ITERPROTO);
  If Not JxExc Then JxObjV(R, O);
End;

{ Iterator.from }
Procedure NatIteratorFrom(Argc, Argv : LongInt; Var This_, R : TJx);
Var It, Nx, C : TJx; B : Boolean; W : LongInt;
Begin
  If Not JxFlattenable(JxArg(Argc, Argv, 0)^, True, It, Nx) Then Exit;
  JxObjV(C, JxIntr[JI_ITERCTOR]);
  If Not JxOrdHasInstance(C, It, B) Then Exit;
  If B Then
  Begin
    R := It;
    Exit;
  End;
  W := JxObjNew(JC_ITER, JxIntr[JI_WRAPITERPROTO]);
  JxSlot(W, 0)^ := It;
  JxSlot(W, 1)^ := Nx;
  JxNum(JxSlot(W, 2)^, IT_WRAP * 16);
  JxObjV(R, W);
End;

Function JxIsWrap(Var T : TJx) : Boolean;
Begin
  JxIsWrap := (T.K = JX_OBJ) And (JxCls(T.P) = JC_ITER) And (Trunc(JxSlot(T.P, 2)^.N) Div 16 = IT_WRAP);
End;

Procedure NatWrapNext(Argc, Argv : LongInt; Var This_, R : TJx);
Var It, Nx : TJx;
Begin
  If Not JxIsWrap(This_) Then
  Begin
    JxThrowType('next method called on incompatible receiver');
    Exit;
  End;
  It := JxSlot(This_.P, 0)^; Nx := JxSlot(This_.P, 1)^;
  JxCallFn(Nx, It, 0, 0, R);
End;

Procedure NatWrapReturn(Argc, Argv : LongInt; Var This_, R : TJx);
Var It, M : TJx;
Begin
  If Not JxIsWrap(This_) Then
  Begin
    JxThrowType('return method called on incompatible receiver');
    Exit;
  End;
  It := JxSlot(This_.P, 0)^;
  If Not JxGetMethod(It, JxAt[A_RETURN], M) Then Exit;
  If M.K = JX_UNDEF Then
  Begin
    JxObjV(R, JxIterResult(JxUndefV, True));
    Exit;
  End;
  JxCallFn(M, It, 0, 0, R);
End;

{ SetterThatIgnoresPrototypeProperties }
Procedure JxIgnoreProtoSet(Var This_ : TJx; Home, K : LongInt; Var V : TJx);
Var D : TJxDesc;
Begin
  If This_.K <> JX_OBJ Then
  Begin
    JxThrowType('setter called on non-object');
    Exit;
  End;
  If This_.P = Home Then
  Begin
    JxThrowType('Cannot assign to read only property of the prototype');
    Exit;
  End;
  If Not JxGetOwn(This_.P, K, D) Then
  Begin
    If JxExc Then Exit;
    JxCreateDataOrThrow(This_.P, K, V);
  End
  Else JxSetOrThrow(This_.P, K, V);
End;

Procedure NatIterTagGet(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxStrV(R, JxAtomP('Iterator'));
End;

Procedure NatIterTagSet(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxIgnoreProtoSet(This_, JxIntr[JI_ITERPROTO], JxWks[JW_TOSTRINGTAG], JxArg(Argc, Argv, 0)^);
End;

Procedure NatIterCtorGet(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxObjV(R, JxIntr[JI_ITERCTOR]);
End;

Procedure NatIterCtorSet(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxIgnoreProtoSet(This_, JxIntr[JI_ITERPROTO], JxAt[A_CONSTRUCTOR], JxArg(Argc, Argv, 0)^);
End;

Function JxCollCheck(Var T : TJx; Cls : LongInt) : Boolean;
Begin
  JxCollCheck := (T.K = JX_OBJ) And (JxCls(T.P) = Cls);
  If Not ((T.K = JX_OBJ) And (JxCls(T.P) = Cls)) Then JxThrowType('Method called on incompatible receiver');
End;

Procedure NatSetHas(Argc, Argv : LongInt; Var This_, R : TJx); Begin If JxCollCheck(This_, JC_SET) Then NatCollHas(Argc, Argv, This_, R); End;
Procedure NatSetDelete(Argc, Argv : LongInt; Var This_, R : TJx); Begin If JxCollCheck(This_, JC_SET) Then NatCollDelete(Argc, Argv, This_, R); End;
Procedure NatSetClear(Argc, Argv : LongInt; Var This_, R : TJx); Begin If JxCollCheck(This_, JC_SET) Then NatCollClear(Argc, Argv, This_, R); End;
Procedure NatSetForEach(Argc, Argv : LongInt; Var This_, R : TJx); Begin If JxCollCheck(This_, JC_SET) Then NatCollForEach(Argc, Argv, This_, R); End;
Procedure NatSetSize(Argc, Argv : LongInt; Var This_, R : TJx); Begin If JxCollCheck(This_, JC_SET) Then NatCollSize(Argc, Argv, This_, R); End;
Procedure NatMapHas(Argc, Argv : LongInt; Var This_, R : TJx); Begin If JxCollCheck(This_, JC_MAP) Then NatCollHas(Argc, Argv, This_, R); End;
Procedure NatMapDelete(Argc, Argv : LongInt; Var This_, R : TJx); Begin If JxCollCheck(This_, JC_MAP) Then NatCollDelete(Argc, Argv, This_, R); End;
Procedure NatMapClear(Argc, Argv : LongInt; Var This_, R : TJx); Begin If JxCollCheck(This_, JC_MAP) Then NatCollClear(Argc, Argv, This_, R); End;
Procedure NatMapForEach(Argc, Argv : LongInt; Var This_, R : TJx); Begin If JxCollCheck(This_, JC_MAP) Then NatCollForEach(Argc, Argv, This_, R); End;
Procedure NatMapSize(Argc, Argv : LongInt; Var This_, R : TJx); Begin If JxCollCheck(This_, JC_MAP) Then NatCollSize(Argc, Argv, This_, R); End;
Procedure NatWsHas(Argc, Argv : LongInt; Var This_, R : TJx); Begin If JxCollCheck(This_, JC_WEAKSET) Then NatCollHas(Argc, Argv, This_, R); End;
Procedure NatWsDelete(Argc, Argv : LongInt; Var This_, R : TJx); Begin If JxCollCheck(This_, JC_WEAKSET) Then NatCollDelete(Argc, Argv, This_, R); End;
Procedure NatWmHas(Argc, Argv : LongInt; Var This_, R : TJx); Begin If JxCollCheck(This_, JC_WEAKMAP) Then NatCollHas(Argc, Argv, This_, R); End;
Procedure NatWmDelete(Argc, Argv : LongInt; Var This_, R : TJx); Begin If JxCollCheck(This_, JC_WEAKMAP) Then NatCollDelete(Argc, Argv, This_, R); End;

Procedure JxInitIterHelpers;
Var Sp, Mp, Ip, C, Hp, Wp, G, S : LongInt;
Begin
  { ensembles }
  Sp := JxIntr[JI_SETPROTO];
  JxDefMethod(Sp, 'has', NatSetHas, 1);
  JxDefMethod(Sp, 'delete', NatSetDelete, 1);
  JxDefMethod(Sp, 'clear', NatSetClear, 0);
  JxDefMethod(Sp, 'forEach', NatSetForEach, 1);
  JxDefGetter(Sp, 'size', NatSetSize);
  Mp := JxIntr[JI_MAPPROTO];
  JxDefMethod(Mp, 'has', NatMapHas, 1);
  JxDefMethod(Mp, 'delete', NatMapDelete, 1);
  JxDefMethod(Mp, 'clear', NatMapClear, 0);
  JxDefMethod(Mp, 'forEach', NatMapForEach, 1);
  JxDefGetter(Mp, 'size', NatMapSize);
  JxDefMethod(JxIntr[JI_WEAKSETPROTO], 'has', NatWsHas, 1);
  JxDefMethod(JxIntr[JI_WEAKSETPROTO], 'delete', NatWsDelete, 1);
  JxDefMethod(JxIntr[JI_WEAKMAPPROTO], 'has', NatWmHas, 1);
  JxDefMethod(JxIntr[JI_WEAKMAPPROTO], 'delete', NatWmDelete, 1);
  JxDefMethod(Sp, 'difference', NatSetDifference, 1);
  JxDefMethod(Sp, 'intersection', NatSetIntersection, 1);
  JxDefMethod(Sp, 'isDisjointFrom', NatSetIsDisjoint, 1);
  JxDefMethod(Sp, 'isSubsetOf', NatSetIsSubset, 1);
  JxDefMethod(Sp, 'isSupersetOf', NatSetIsSuperset, 1);
  JxDefMethod(Sp, 'symmetricDifference', NatSetSymDiff, 1);
  JxDefMethod(Sp, 'union', NatSetUnion, 1);
  { Iterator }
  Ip := JxIntr[JI_ITERPROTO];
  C := JxNewNative(JxNatReg(NatIteratorCtor), JxAtomP('Iterator'), 0, True);
  JxDefObj(C, JxAt[A_PROTOTYPE], Ip, 0);
  JxIntr[JI_ITERCTOR] := C;
  JxDefGlobal('Iterator', C);
  JxDefMethod(C, 'from', NatIteratorFrom, 1);
  G := JxNewGetter(JxAt[A_CONSTRUCTOR], NatIterCtorGet);
  S := JxNewSetter(JxAt[A_CONSTRUCTOR], NatIterCtorSet);
  JxDefAcc(Ip, JxAt[A_CONSTRUCTOR], G, S, JP_C);
  G := JxNewGetter(JxWks[JW_TOSTRINGTAG], NatIterTagGet);
  S := JxNewSetter(JxWks[JW_TOSTRINGTAG], NatIterTagSet);
  JxDefAcc(Ip, JxWks[JW_TOSTRINGTAG], G, S, JP_C);
  JxDefMethod(Ip, 'drop', NatIterDrop, 1);
  JxDefMethod(Ip, 'every', NatIterEvery, 1);
  JxDefMethod(Ip, 'filter', NatIterFilter, 1);
  JxDefMethod(Ip, 'find', NatIterFind, 1);
  JxDefMethod(Ip, 'flatMap', NatIterFlatMap, 1);
  JxDefMethod(Ip, 'forEach', NatIterForEach, 1);
  JxDefMethod(Ip, 'map', NatIterMap, 1);
  JxDefMethod(Ip, 'reduce', NatIterReduce, 1);
  JxDefMethod(Ip, 'some', NatIterSome, 1);
  JxDefMethod(Ip, 'take', NatIterTake, 1);
  JxDefMethod(Ip, 'toArray', NatIterToArray, 0);
  { %IteratorHelperPrototype% }
  Hp := JxObjNew(JC_OBJECT, Ip);
  JxIntr[JI_ITERHELPERPROTO] := Hp;
  JxDefMethod(Hp, 'next', NatHelperNext, 0);
  JxDefMethod(Hp, 'return', NatHelperReturn, 0);
  JxDefStr(Hp, JxWks[JW_TOSTRINGTAG], JxAtomP('Iterator Helper'), JP_C);
  { %WrapForValidIteratorPrototype% }
  Wp := JxObjNew(JC_OBJECT, Ip);
  JxIntr[JI_WRAPITERPROTO] := Wp;
  JxDefMethod(Wp, 'next', NatWrapNext, 0);
  JxDefMethod(Wp, 'return', NatWrapReturn, 0);
End;
