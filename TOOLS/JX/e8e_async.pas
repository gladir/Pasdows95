{ ==================================================================== }
{ Moteur Jx : iterateurs asynchrones (CreateAsyncFromSyncIterator)      }
{ ==================================================================== }

Var
  JxNatAfsUnwrap, JxNatAfsCloser : LongInt;

Function JxRejectedWith(Var E : TJx) : LongInt;
Var P : LongInt;
Begin
  P := JxPromiseNew(JxIntr[JI_PROMISEPROTO]);
  JxRejectP(P, E);
  JxRejectedWith := P;
End;

Procedure NatAfsUnwrap(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxObjV(R, JxIterResult(JxArg(Argc, Argv, 0)^, JxSlot(JxCurFn, 1)^.N <> 0));
End;

Procedure NatAfsCloser(Argc, Argv : LongInt; Var This_, R : TJx);
Var It : TJx;
Begin
  It := JxSlot(JxCurFn, 1)^;
  JxIterClose(It, True);
  JxThrowV(JxArg(Argc, Argv, 0)^);
End;

{ AsyncFromSyncIteratorContinuation }
Function JxAfsCont(Var Res, SyncIt : TJx; Close : Boolean) : LongInt;
Var D, V, E, OnF, OnR : TJx; Done : Boolean; W, F, G, P, Cap : LongInt;
Begin
  If Not JxGet(Res.P, JxAt[A_DONE], D) Then
  Begin
    E := JxExcV; JxExc := False;
    JxAfsCont := JxRejectedWith(E);
    Exit;
  End;
  Done := JxToBool(D);
  If Not JxGet(Res.P, JxAt[A_VALUE], V) Then
  Begin
    E := JxExcV; JxExc := False;
    JxAfsCont := JxRejectedWith(E);
    Exit;
  End;
  W := JxPromiseResolveV(V);
  If W = 0 Then
  Begin
    E := JxExcV; JxExc := False;
    If Not Done And Close Then JxIterClose(SyncIt, True);
    JxAfsCont := JxRejectedWith(E);
    Exit;
  End;
  F := JxNewNative(JxNatAfsUnwrap, 0, 1, False);
  JxBool(JxSlot(F, 1)^, Done);
  JxObjV(OnF, F);
  If Done Or Not Close Then JxUndef(OnR)
  Else
  Begin
    G := JxNewNative(JxNatAfsCloser, 0, 1, False);
    JxSlot(G, 1)^ := SyncIt;
    JxObjV(OnR, G);
  End;
  P := JxPromiseNew(JxIntr[JI_PROMISEPROTO]);
  Cap := JxValsNew(3);
  JxObjV(JxValAt(Cap, 0)^, P);
  JxMakeResolvers(P, JxValAt(Cap, 1)^, JxValAt(Cap, 2)^);
  JxPromiseThen(W, OnF, OnR, Cap);
  JxAfsCont := P;
End;

Function JxThisAfs(Var T : TJx; Var It, Nx : TJx) : Boolean;
Var Ok : Boolean;
Begin
  Ok := (T.K = JX_OBJ) And (JxSlot(T.P, 0)^.K = JX_OBJ);
  JxThisAfs := Ok;
  If Ok Then
  Begin
    It := JxSlot(T.P, 0)^; Nx := JxSlot(T.P, 1)^;
  End;
End;

Procedure NatAfsNext(Argc, Argv : LongInt; Var This_, R : TJx);
Var It, Nx, Res, E : TJx;
Begin
  If Not JxThisAfs(This_, It, Nx) Then Exit;
  If Argc > 0 Then
  Begin
    If Not JxCallFn(Nx, It, 1, Argv, Res) Then
    Begin
      E := JxExcV; JxExc := False;
      JxObjV(R, JxRejectedWith(E));
      Exit;
    End;
  End
  Else If Not JxCallFn(Nx, It, 0, 0, Res) Then
  Begin
    E := JxExcV; JxExc := False;
    JxObjV(R, JxRejectedWith(E));
    Exit;
  End;
  If Res.K <> JX_OBJ Then
  Begin
    JxObjV(E, JxMakeErr(JI_TYPEERR, JxStrP('iterator result is not an object')));
    JxObjV(R, JxRejectedWith(E));
    Exit;
  End;
  JxObjV(R, JxAfsCont(Res, It, True));
End;

Procedure JxAfsRetThrow(Argc, Argv : LongInt; Var This_, R : TJx; IsThrow : Boolean);
Var It, Nx, M, Res, E, V : TJx; P : LongInt;
Begin
  If Not JxThisAfs(This_, It, Nx) Then Exit;
  V := JxArg(Argc, Argv, 0)^;
  If IsThrow Then
  Begin
    If Not JxGetMethod(It, JxAt[A_THROW], M) Then
    Begin
      E := JxExcV; JxExc := False;
      JxObjV(R, JxRejectedWith(E));
      Exit;
    End;
  End
  Else If Not JxGetMethod(It, JxAt[A_RETURN], M) Then
  Begin
    E := JxExcV; JxExc := False;
    JxObjV(R, JxRejectedWith(E));
    Exit;
  End;
  If M.K = JX_UNDEF Then
  Begin
    If IsThrow Then
    Begin
      { fermer l'iterateur synchrone puis TypeError }
      JxIterClose(It, False);
      If JxExc Then
      Begin
        E := JxExcV; JxExc := False;
      End
      Else JxObjV(E, JxMakeErr(JI_TYPEERR, JxStrP('The iterator does not provide a ''throw'' method')));
      JxObjV(R, JxRejectedWith(E));
      Exit;
    End;
    P := JxPromiseNew(JxIntr[JI_PROMISEPROTO]);
    JxObjV(E, JxIterResult(V, True));
    JxFulfill(P, E);
    JxObjV(R, P);
    Exit;
  End;
  If Argc > 0 Then
  Begin
    If Not JxCallFn(M, It, 1, LongInt(@V), Res) Then
    Begin
      E := JxExcV; JxExc := False;
      JxObjV(R, JxRejectedWith(E));
      Exit;
    End;
  End
  Else If Not JxCallFn(M, It, 0, 0, Res) Then
  Begin
    E := JxExcV; JxExc := False;
    JxObjV(R, JxRejectedWith(E));
    Exit;
  End;
  If Res.K <> JX_OBJ Then
  Begin
    JxObjV(E, JxMakeErr(JI_TYPEERR, JxStrP('iterator result is not an object')));
    JxObjV(R, JxRejectedWith(E));
    Exit;
  End;
  JxObjV(R, JxAfsCont(Res, It, IsThrow));
End;

Procedure NatAfsReturn(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxAfsRetThrow(Argc, Argv, This_, R, False);
End;

Procedure NatAfsThrow(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxAfsRetThrow(Argc, Argv, This_, R, True);
End;

{ GetIterator(obj, async) }
Function JxGetAsyncIterator(Var V : TJx; Var It, Nx : TJx) : Boolean;
Var M, SIt, SNx : TJx; O : LongInt;
Begin
  JxGetAsyncIterator := False;
  If Not JxGetMethod(V, JxWks[JW_ASYNCITERATOR], M) Then Exit;
  If M.K = JX_UNDEF Then
  Begin
    If Not JxGetIterator(V, SIt, SNx) Then Exit;
    O := JxObjNew(JC_OBJECT, JxIntr[JI_ASYNCFROMSYNCPROTO]);
    JxSlot(O, 0)^ := SIt; JxSlot(O, 1)^ := SNx;
    JxObjV(It, O);
    If Not JxGet(O, JxAt[A_NEXT], Nx) Then Exit;
    JxGetAsyncIterator := True;
    Exit;
  End;
  If Not JxCallFn(M, V, 0, 0, It) Then Exit;
  If It.K <> JX_OBJ Then
  Begin
    JxThrowType('Result of the Symbol.asyncIterator method is not an object');
    Exit;
  End;
  If Not JxGet(It.P, JxAt[A_NEXT], Nx) Then Exit;
  JxGetAsyncIterator := True;
End;

Procedure JxInitAsync;
Var P : LongInt;
Begin
  JxNatAfsUnwrap := JxNatReg(NatAfsUnwrap);
  JxNatAfsCloser := JxNatReg(NatAfsCloser);
  P := JxObjNew(JC_OBJECT, JxIntr[JI_ASYNCITERPROTO]);
  JxIntr[JI_ASYNCFROMSYNCPROTO] := P;
  JxDefMethod(P, 'next', NatAfsNext, 1);
  JxDefMethod(P, 'return', NatAfsReturn, 1);
  JxDefMethod(P, 'throw', NatAfsThrow, 1);
End;
