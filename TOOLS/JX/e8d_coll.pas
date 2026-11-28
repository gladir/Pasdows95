{ ==================================================================== }
{ Moteur Jx : Promise, Map, Set, WeakMap, WeakSet, WeakRef,             }
{ FinalizationRegistry, Reflect, Proxy                                  }
{ ==================================================================== }

Const
  JX_WEAK = 10;                    { valeur faible : non marquee }

Var
  JxWeakList : LongInt;            { VALS des collections faibles (JX_WEAK) }
  JxWeakN : LongInt;
  JxNatCapExec, JxNatAllElem, JxNatFinallyThen, JxNatFinallyCatch, JxNatValueThunk,
  JxNatThrowerThunk, JxNatRevoke : LongInt;

{ ==================================================================== }
{ Promise                                                                }
{ ==================================================================== }

Function JxPromiseResolveCtor(Var C, X : TJx) : LongInt; Forward;
Procedure JxWeakRegister(O : LongInt); Forward;

{ NewPromiseCapability(C) -> VALS [promesse, resolve, reject] }
Procedure NatCapExec(Argc, Argv : LongInt; Var This_, R : TJx);
Var Cap : LongInt;
Begin
  Cap := JxSlot(JxCurFn, 1)^.P;
  If (JxValAt(Cap, 1)^.K <> JX_UNDEF) Or (JxValAt(Cap, 2)^.K <> JX_UNDEF) Then
  Begin
    JxThrowType('Promise executor has already been invoked with non-undefined arguments');
    Exit;
  End;
  JxValAt(Cap, 1)^ := JxArg(Argc, Argv, 0)^;
  JxValAt(Cap, 2)^ := JxArg(Argc, Argv, 1)^;
End;

Function JxNewCap(Var C : TJx; Var Cap : LongInt) : Boolean;
Var P, F : LongInt; Ex, X : TJx;
Begin
  JxNewCap := False;
  Cap := JxValsNew(3);
  If (C.K = JX_OBJ) And (C.P = JxIntr[JI_PROMISECTOR]) Then
  Begin
    P := JxPromiseNew(JxIntr[JI_PROMISEPROTO]);
    JxObjV(JxValAt(Cap, 0)^, P);
    JxMakeResolvers(P, JxValAt(Cap, 1)^, JxValAt(Cap, 2)^);
    JxNewCap := True;
    Exit;
  End;
  If Not JxIsCtor(C) Then
  Begin
    JxThrowType('Promise resolve or reject function is not callable');
    Exit;
  End;
  F := JxNewNative(JxNatCapExec, 0, 2, False);
  JxSlot(F, 1)^.K := JX_INTERNAL; JxSlot(F, 1)^.P := Cap;
  JxObjV(Ex, F);
  If Not JxConstruct(C, 1, LongInt(@Ex), C, X) Then Exit;
  If Not JxIsCallable(JxValAt(Cap, 1)^) Or Not JxIsCallable(JxValAt(Cap, 2)^) Then
  Begin
    JxThrowType('Promise resolve or reject function is not callable');
    Exit;
  End;
  JxValAt(Cap, 0)^ := X;
  JxNewCap := True;
End;

Procedure NatPromiseCtor(Argc, Argv : LongInt; Var This_, R : TJx);
Var P, Pr : LongInt; Ex, A, U, X : TJx; Args : Array[0..1] Of TJx;
Begin
  If JxNewTgt.K = JX_UNDEF Then
  Begin
    JxThrowType('Promise constructor cannot be invoked without ''new''');
    Exit;
  End;
  Ex := JxArg(Argc, Argv, 0)^;
  If Not JxIsCallable(Ex) Then
  Begin
    JxThrowType('Promise resolver is not a function');
    Exit;
  End;
  Pr := JxProtoFromCtor(JxNewTgt, JI_PROMISEPROTO);
  If JxExc Then Exit;
  P := JxPromiseNew(Pr);
  JxMakeResolvers(P, Args[0], Args[1]);
  JxUndef(U);
  If Not JxCallFn(Ex, U, 2, LongInt(@Args[0]), X) Then
  Begin
    A := JxExcV; JxExc := False;
    JxCallFn(Args[1], U, 1, LongInt(@A), X);
    If JxExc Then Exit;
  End;
  JxObjV(R, P);
End;

{ Promise.prototype.then }
Procedure NatPromiseThen(Argc, Argv : LongInt; Var This_, R : TJx);
Var C, S : TJx; Cap : LongInt;
Begin
  If Not JxIsPromise(This_) Then
  Begin
    JxThrowType('Promise.prototype.then called on incompatible receiver');
    Exit;
  End;
  { SpeciesConstructor(promise, %Promise%) }
  If Not JxGet(This_.P, JxAt[A_CONSTRUCTOR], C) Then Exit;
  If C.K = JX_UNDEF Then JxObjV(C, JxIntr[JI_PROMISECTOR])
  Else
  Begin
    If C.K <> JX_OBJ Then
    Begin
      JxThrowType('object.constructor is not an object');
      Exit;
    End;
    If Not JxGet(C.P, JxWks[JW_SPECIES], S) Then Exit;
    If (S.K = JX_UNDEF) Or (S.K = JX_NULL) Then JxObjV(C, JxIntr[JI_PROMISECTOR])
    Else If Not JxIsCtor(S) Then
    Begin
      JxThrowType('object.constructor[Symbol.species] is not a constructor');
      Exit;
    End
    Else C := S;
  End;
  If Not JxNewCap(C, Cap) Then Exit;
  JxPromiseThen(This_.P, JxArg(Argc, Argv, 0)^, JxArg(Argc, Argv, 1)^, Cap);
  R := JxValAt(Cap, 0)^;
End;

Procedure NatPromiseCatch(Argc, Argv : LongInt; Var This_, R : TJx);
Var Args : Array[0..1] Of TJx;
Begin
  JxUndef(Args[0]);
  Args[1] := JxArg(Argc, Argv, 0)^;
  JxInvoke(This_, JxAt[A_THEN], 2, LongInt(@Args[0]), R);
End;

{ finally : fonctions intermediaires (S2 : onFinally, S3 : constructeur) }
Procedure NatValueThunk(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  R := JxSlot(JxCurFn, 1)^;
End;

Procedure NatThrowerThunk(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxThrowV(JxSlot(JxCurFn, 1)^);
End;

Procedure JxFinallyStep(Argc, Argv : LongInt; Var R : TJx; Rejected : Boolean);
Var F, C, Res, U, V, T : TJx; P, Th : LongInt; Args : Array[0..0] Of TJx;
Begin
  F := JxSlot(JxCurFn, 1)^; C := JxSlot(JxCurFn, 2)^;
  JxUndef(U);
  If Not JxCallFn(F, U, 0, 0, Res) Then Exit;
  P := JxPromiseResolveCtor(C, Res);
  If P = 0 Then Exit;
  V := JxArg(Argc, Argv, 0)^;
  If Rejected Then Th := JxNewNative(JxNatThrowerThunk, 0, 0, False)
  Else Th := JxNewNative(JxNatValueThunk, 0, 0, False);
  JxSlot(Th, 1)^ := V;
  JxObjV(Args[0], Th);
  JxObjV(T, P);
  JxInvoke(T, JxAt[A_THEN], 1, LongInt(@Args[0]), R);
End;

Procedure NatFinallyThen(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxFinallyStep(Argc, Argv, R, False);
End;

Procedure NatFinallyCatch(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxFinallyStep(Argc, Argv, R, True);
End;

Procedure NatPromiseFinally(Argc, Argv : LongInt; Var This_, R : TJx);
Var C, S, F : TJx; A, B : LongInt; Args : Array[0..1] Of TJx;
Begin
  If This_.K <> JX_OBJ Then
  Begin
    JxThrowType('Promise.prototype.finally called on a non-object');
    Exit;
  End;
  If Not JxGet(This_.P, JxAt[A_CONSTRUCTOR], C) Then Exit;
  If C.K = JX_UNDEF Then JxObjV(C, JxIntr[JI_PROMISECTOR])
  Else
  Begin
    If C.K <> JX_OBJ Then
    Begin
      JxThrowType('object.constructor is not an object');
      Exit;
    End;
    If Not JxGet(C.P, JxWks[JW_SPECIES], S) Then Exit;
    If (S.K = JX_UNDEF) Or (S.K = JX_NULL) Then JxObjV(C, JxIntr[JI_PROMISECTOR])
    Else If Not JxIsCtor(S) Then
    Begin
      JxThrowType('object.constructor[Symbol.species] is not a constructor');
      Exit;
    End
    Else C := S;
  End;
  F := JxArg(Argc, Argv, 0)^;
  If Not JxIsCallable(F) Then
  Begin
    Args[0] := F; Args[1] := F;
  End
  Else
  Begin
    A := JxNewNative(JxNatFinallyThen, 0, 1, False);
    JxSlot(A, 1)^ := F; JxSlot(A, 2)^ := C;
    B := JxNewNative(JxNatFinallyCatch, 0, 1, False);
    JxSlot(B, 1)^ := F; JxSlot(B, 2)^ := C;
    JxObjV(Args[0], A); JxObjV(Args[1], B);
  End;
  JxInvoke(This_, JxAt[A_THEN], 2, LongInt(@Args[0]), R);
End;

{ PromiseResolve(C, x) -> objet promesse (0 si exception) }
Function JxPromiseResolveCtor(Var C, X : TJx) : LongInt;
Var K : TJx; Cap : LongInt; U, Y : TJx;
Begin
  JxPromiseResolveCtor := 0;
  If JxIsPromise(X) Then
  Begin
    If Not JxGet(X.P, JxAt[A_CONSTRUCTOR], K) Then Exit;
    If JxSameValue(K, C) Then
    Begin
      JxPromiseResolveCtor := X.P;
      Exit;
    End;
  End;
  If Not JxNewCap(C, Cap) Then Exit;
  JxUndef(U);
  If Not JxCallFn(JxValAt(Cap, 1)^, U, 1, LongInt(@X), Y) Then Exit;
  JxPromiseResolveCtor := JxValAt(Cap, 0)^.P;
End;

Procedure NatPromiseResolve(Argc, Argv : LongInt; Var This_, R : TJx);
Var P : LongInt;
Begin
  If This_.K <> JX_OBJ Then
  Begin
    JxThrowType('PromiseResolve called on non-object');
    Exit;
  End;
  P := JxPromiseResolveCtor(This_, JxArg(Argc, Argv, 0)^);
  If P <> 0 Then JxObjV(R, P);
End;

Procedure NatPromiseReject(Argc, Argv : LongInt; Var This_, R : TJx);
Var Cap : LongInt; U, Y : TJx;
Begin
  If Not JxNewCap(This_, Cap) Then Exit;
  JxUndef(U);
  If Not JxCallFn(JxValAt(Cap, 2)^, U, 1, Argv, Y) Then Exit;
  R := JxValAt(Cap, 0)^;
End;

Procedure NatPromiseWithResolvers(Argc, Argv : LongInt; Var This_, R : TJx);
Var Cap, O : LongInt;
Begin
  If Not JxNewCap(This_, Cap) Then Exit;
  O := JxNewObject;
  JxCreateData(O, JxAtomP('promise'), JxValAt(Cap, 0)^);
  JxCreateData(O, JxAt[A_RESOLVE], JxValAt(Cap, 1)^);
  JxCreateData(O, JxAt[A_REJECT], JxValAt(Cap, 2)^);
  JxObjV(R, O);
End;

{ element de Promise.all / allSettled / any : S2 = etat partage VALS
  [valeurs (tableau), restants (num), capacite (VALS)], S3 = indice + mode }
Procedure NatAllElem(Argc, Argv : LongInt; Var This_, R : TJx);
Var St, Mode, Idx, A, O : LongInt; V, X, U, E : TJx; Done : TJx;
Begin
  { appel unique }
  If JxSlot(JxCurFn, 2)^.K = JX_EMPTY Then Exit;
  St := JxSlot(JxCurFn, 1)^.P;
  Idx := Trunc(JxSlot(JxCurFn, 2)^.N) Div 4;
  Mode := Trunc(JxSlot(JxCurFn, 2)^.N) Mod 4;
  { les deux fonctions d'allSettled partagent le drapeau "deja appele" }
  If JxSlot(JxCurFn, 2)^.P <> 0 Then
  Begin
    If JxValAt(JxSlot(JxCurFn, 2)^.P, 0)^.K <> JX_UNDEF Then Exit;
    JxBool(JxValAt(JxSlot(JxCurFn, 2)^.P, 0)^, True);
  End
  Else JxSlot(JxCurFn, 2)^.K := JX_EMPTY;
  V := JxArg(Argc, Argv, 0)^;
  A := JxValAt(St, 0)^.P;
  If Mode = 0 Then X := V
  Else If Mode = 3 Then X := V
  Else
  Begin
    O := JxNewObject;
    If Mode = 1 Then
    Begin
      JxStrV(E, JxAt[A_FULFILLED]);
      JxCreateData(O, JxAt[A_STATUS], E);
      JxCreateData(O, JxAt[A_VALUE], V);
    End
    Else
    Begin
      JxStrV(E, JxAt[A_REJECTED]);
      JxCreateData(O, JxAt[A_STATUS], E);
      JxCreateData(O, JxAt[A_REASON], V);
    End;
    JxObjV(X, O);
  End;
  JxCreateData(A, JxIdxKey(Idx), X);
  JxValAt(St, 1)^.N := JxValAt(St, 1)^.N - 1;
  If JxValAt(St, 1)^.N = 0 Then
  Begin
    JxUndef(U);
    If Mode = 3 Then
    Begin
      { any : AggregateError }
      O := JxMakeErr(JI_AGGERR, 0);
      JxDefData(O, JxAt[A_ERRORS], JxValAt(St, 0)^, JP_WC);
      JxObjV(E, O);
      JxCallFn(JxValAt(JxValAt(St, 2)^.P, 2)^, U, 1, LongInt(@E), Done);
    End
    Else JxCallFn(JxValAt(JxValAt(St, 2)^.P, 1)^, U, 1, LongInt(@JxValAt(St, 0)^), Done);
  End;
End;

{ Promise.all (0), allSettled (1), any (2), race (3) }
Procedure JxPromiseCombine(Argc, Argv : LongInt; Var This_, R : TJx; Kind : LongInt);
Var Cap, St, A, Idx, F, G, Flag : LongInt; C, Res, It, Nx, V, NP, X, U, E, OnF, OnR : TJx;
    Done, Ok : Boolean; Args : Array[0..1] Of TJx;
Label_ : LongInt;
Begin
  C := This_;
  If Not JxNewCap(C, Cap) Then Exit;
  R := JxValAt(Cap, 0)^;
  JxUndef(U);
  If Not JxGet(C.P, JxAt[A_RESOLVE], Res) Or Not JxIsCallable(Res) Then
  Begin
    If Not JxExc Then JxThrowType('Promise resolve is not a function');
    E := JxExcV; JxExc := False;
    JxCallFn(JxValAt(Cap, 2)^, U, 1, LongInt(@E), X);
    Exit;
  End;
  If Not JxGetIterator(JxArg(Argc, Argv, 0)^, It, Nx) Then
  Begin
    E := JxExcV; JxExc := False;
    JxCallFn(JxValAt(Cap, 2)^, U, 1, LongInt(@E), X);
    Exit;
  End;
  St := JxValsNew(4);
  A := JxNewArray(0);
  JxObjV(JxValAt(St, 0)^, A);
  JxNum(JxValAt(St, 1)^, 1);
  JxValAt(St, 2)^.K := JX_INTERNAL; JxValAt(St, 2)^.P := Cap;
  Idx := 0;
  Ok := True;
  Repeat
    If Not JxIterStep(It, Nx, Done, V) Then
    Begin
      Ok := False;
      Break;
    End;
    If Done Then Break;
    If Kind <> 3 Then
    Begin
      JxUndef(X);
      JxCreateData(A, JxIdxKey(Idx), X);
    End;
    If Not JxCallFn(Res, C, 1, LongInt(@V), NP) Then
    Begin
      JxIterClose(It, True);
      Ok := False;
      Break;
    End;
    If Kind = 3 Then
    Begin
      OnF := JxValAt(Cap, 1)^; OnR := JxValAt(Cap, 2)^;
    End
    Else
    Begin
      JxValAt(St, 1)^.N := JxValAt(St, 1)^.N + 1;
      F := JxNewNative(JxNatAllElem, 0, 1, False);
      JxSlot(F, 1)^.K := JX_INTERNAL; JxSlot(F, 1)^.P := St;
      If Kind = 0 Then
      Begin
        JxNum(JxSlot(F, 2)^, Idx * 4 + 0);
        JxObjV(OnF, F); OnR := JxValAt(Cap, 2)^;
      End
      Else If Kind = 2 Then
      Begin
        JxNum(JxSlot(F, 2)^, Idx * 4 + 3);
        OnF := JxValAt(Cap, 1)^; JxObjV(OnR, F);
      End
      Else
      Begin
        Flag := JxValsNew(1);
        JxNum(JxSlot(F, 2)^, Idx * 4 + 1); JxSlot(F, 2)^.P := Flag;
        G := JxNewNative(JxNatAllElem, 0, 1, False);
        JxSlot(G, 1)^.K := JX_INTERNAL; JxSlot(G, 1)^.P := St;
        JxNum(JxSlot(G, 2)^, Idx * 4 + 2); JxSlot(G, 2)^.P := Flag;
        JxObjV(OnF, F); JxObjV(OnR, G);
      End;
    End;
    Args[0] := OnF; Args[1] := OnR;
    If Not JxInvoke(NP, JxAt[A_THEN], 2, LongInt(@Args[0]), X) Then
    Begin
      JxIterClose(It, True);
      Ok := False;
      Break;
    End;
    Inc(Idx);
  Until False;
  If Not Ok Then
  Begin
    E := JxExcV; JxExc := False;
    JxCallFn(JxValAt(Cap, 2)^, U, 1, LongInt(@E), X);
    Exit;
  End;
  If Kind = 3 Then Exit;
  JxValAt(St, 1)^.N := JxValAt(St, 1)^.N - 1;
  If JxValAt(St, 1)^.N = 0 Then
  Begin
    If Kind = 2 Then
    Begin
      F := JxMakeErr(JI_AGGERR, 0);
      JxDefData(F, JxAt[A_ERRORS], JxValAt(St, 0)^, JP_WC);
      JxObjV(E, F);
      JxCallFn(JxValAt(Cap, 2)^, U, 1, LongInt(@E), X);
    End
    Else JxCallFn(JxValAt(Cap, 1)^, U, 1, LongInt(@JxValAt(St, 0)^), X);
  End;
End;

Procedure NatPromiseAll(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxPromiseCombine(Argc, Argv, This_, R, 0); End;
Procedure NatPromiseAllSettled(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxPromiseCombine(Argc, Argv, This_, R, 1); End;
Procedure NatPromiseAny(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxPromiseCombine(Argc, Argv, This_, R, 2); End;
Procedure NatPromiseRace(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxPromiseCombine(Argc, Argv, This_, R, 3); End;

{ ==================================================================== }
{ Map, Set : table ordonnee (S1 entrees VALS [cle, valeur]..., S2.N
  entrees utilisees, S2.P taille, S3 index RAW) }
{ ==================================================================== }

Function JxValHash(Var V : TJx) : LongInt;
Var D : Double;
Begin
  Case V.K Of
    JX_STR : JxValHash := JxStrHash(V.P);
    JX_NUM :
      Begin
        D := V.N;
        If D = 0 Then D := 0;
        If JxIsNaN(D) Then JxValHash := 7
        Else JxValHash := (JxHi(D) * 31 + JxLo(D)) And $7FFFFFFF;
      End;
    JX_BIGINT : JxValHash := 11;
    JX_UNDEF, JX_NULL, JX_BOOL : JxValHash := V.K * 13 + Trunc(V.N);
  Else
    JxValHash := ((V.P Shr 4) * 31) And $7FFFFFFF;
  End;
End;

Function JxCollFind(O : LongInt; Var K : TJx) : LongInt;
Var E, T, Cap, H, X : LongInt; P : PJx;
Begin
  JxCollFind := -1;
  E := JxSlot(O, 0)^.P;
  T := JxSlot(O, 2)^.P;
  If T = 0 Then Exit;
  Cap := PJxL(T + 4)^;
  H := JxValHash(K) And (Cap - 1);
  Repeat
    X := PJxL(T + 8 + H * 4)^;
    If X = 0 Then Exit;
    P := JxValAt(E, (X - 1) * 2);
    If (P^.K <> JX_EMPTY) And JxSameValueZero(P^, K) Then
    Begin
      JxCollFind := X - 1;
      Exit;
    End;
    H := (H + 1) And (Cap - 1);
  Until False;
End;

Procedure JxCollRehash(O : LongInt);
Var E, N, Cap, T, I, H : LongInt;
Begin
  E := JxSlot(O, 0)^.P;
  N := Trunc(JxSlot(O, 1)^.N);
  Cap := 16;
  While Cap < JxValsCap(E) Do Cap := Cap * 2;
  T := JxGcAlloc(8 + Cap * 4, JT_RAW);
  PJxL(T + 4)^ := Cap;
  For I := 0 To N - 1 Do
    If JxValAt(E, I * 2)^.K <> JX_EMPTY Then
    Begin
      H := JxValHash(JxValAt(E, I * 2)^) And (Cap - 1);
      While PJxL(T + 8 + H * 4)^ <> 0 Do H := (H + 1) And (Cap - 1);
      PJxL(T + 8 + H * 4)^ := I + 1;
    End;
  JxSlot(O, 2)^.K := JX_INTERNAL; JxSlot(O, 2)^.P := T;
End;

Procedure JxCollInit(O : LongInt);
Begin
  JxSlot(O, 0)^.K := JX_INTERNAL; JxSlot(O, 0)^.P := JxValsNew(16);
  JxSlot(O, 1)^.K := JX_NUM; JxSlot(O, 1)^.N := 0; JxSlot(O, 1)^.P := 0;
  JxCollRehash(O);
End;

Procedure JxCollSet(O : LongInt; Var K, V : TJx);
Var I, E, N, Nw : LongInt; Key : TJx;
Begin
  I := JxCollFind(O, K);
  E := JxSlot(O, 0)^.P;
  If I >= 0 Then
  Begin
    JxValAt(E, I * 2 + 1)^ := V;
    Exit;
  End;
  N := Trunc(JxSlot(O, 1)^.N);
  If (N + 1) * 2 > JxValsCap(E) Then
  Begin
    Nw := JxValsNew(JxValsCap(E) * 2);
    JxCopy(E + 8, Nw + 8, N * 32);
    JxSlot(O, 0)^.P := Nw;
    E := Nw;
    JxCollRehash(O);
  End;
  Key := K;
  If (Key.K = JX_NUM) And (Key.N = 0) Then Key.N := 0;
  JxValAt(E, N * 2)^ := Key;
  JxValAt(E, N * 2 + 1)^ := V;
  JxSlot(O, 1)^.N := N + 1;
  Inc(JxSlot(O, 1)^.P);
  { index }
  If (N + 1) * 2 > PJxL(JxSlot(O, 2)^.P + 4)^ Then JxCollRehash(O)
  Else
  Begin
    I := JxValHash(K) And (PJxL(JxSlot(O, 2)^.P + 4)^ - 1);
    While PJxL(JxSlot(O, 2)^.P + 8 + I * 4)^ <> 0 Do I := (I + 1) And (PJxL(JxSlot(O, 2)^.P + 4)^ - 1);
    PJxL(JxSlot(O, 2)^.P + 8 + I * 4)^ := N + 1;
  End;
End;

Function JxCollDelete(O : LongInt; Var K : TJx) : Boolean;
Var I, E : LongInt;
Begin
  JxCollDelete := False;
  I := JxCollFind(O, K);
  If I < 0 Then Exit;
  E := JxSlot(O, 0)^.P;
  JxValAt(E, I * 2)^.K := JX_EMPTY; JxValAt(E, I * 2)^.P := 0;
  JxUndef(JxValAt(E, I * 2 + 1)^);
  Dec(JxSlot(O, 1)^.P);
  JxCollDelete := True;
End;

Function JxThisColl(Var T : TJx; Cls : LongInt; Var O : LongInt) : Boolean;
Begin
  JxThisColl := (T.K = JX_OBJ) And (JxCls(T.P) = Cls);
  If (T.K = JX_OBJ) And (JxCls(T.P) = Cls) Then O := T.P
  Else JxThrowType('Method called on incompatible receiver');
End;

{ remplit une collection depuis un iterable (adder : set / add) }
Procedure JxCollFromIter(O : LongInt; Var Src : TJx; IsMap : Boolean);
Var Adder, It, Nx, E, K, V, T, X : TJx; Done : Boolean; Args : Array[0..1] Of TJx;
Begin
  If (Src.K = JX_UNDEF) Or (Src.K = JX_NULL) Then Exit;
  If IsMap Then
  Begin
    If Not JxGet(O, JxAt[A_SET], Adder) Then Exit;
  End
  Else If Not JxGet(O, JxAt[A_ADD], Adder) Then Exit;
  If Not JxIsCallable(Adder) Then
  Begin
    JxThrowType('adder is not a function');
    Exit;
  End;
  If Not JxGetIterator(Src, It, Nx) Then Exit;
  JxObjV(T, O);
  Repeat
    If Not JxIterStep(It, Nx, Done, E) Then Exit;
    If Done Then Break;
    If IsMap Then
    Begin
      If E.K <> JX_OBJ Then
      Begin
        JxThrowType('Iterator value is not an entry object');
        JxIterClose(It, True);
        Exit;
      End;
      If Not JxGetIdx(E.P, 0, K) Or Not JxGetIdx(E.P, 1, V) Then
      Begin
        JxIterClose(It, True);
        Exit;
      End;
      Args[0] := K; Args[1] := V;
      If Not JxCallFn(Adder, T, 2, LongInt(@Args[0]), X) Then
      Begin
        JxIterClose(It, True);
        Exit;
      End;
    End
    Else If Not JxCallFn(Adder, T, 1, LongInt(@E), X) Then
    Begin
      JxIterClose(It, True);
      Exit;
    End;
  Until False;
End;

Procedure JxCollCtor(Argc, Argv : LongInt; Var R : TJx; Cls, ProtoI : LongInt; IsMap : Boolean);
Var O : LongInt;
Begin
  If JxNewTgt.K = JX_UNDEF Then
  Begin
    JxThrowType('Constructor requires ''new''');
    Exit;
  End;
  O := JxCreateFromCtor(JxNewTgt, Cls, ProtoI);
  If JxExc Then Exit;
  JxCollInit(O);
  If Cls In [JC_WEAKMAP, JC_WEAKSET] Then JxWeakRegister(O);
  JxCollFromIter(O, JxArg(Argc, Argv, 0)^, IsMap);
  If Not JxExc Then JxObjV(R, O);
End;

Procedure NatMapCtor(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxCollCtor(Argc, Argv, R, JC_MAP, JI_MAPPROTO, True); End;
Procedure NatSetCtor(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxCollCtor(Argc, Argv, R, JC_SET, JI_SETPROTO, False); End;
Procedure NatWeakMapCtor(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxCollCtor(Argc, Argv, R, JC_WEAKMAP, JI_WEAKMAPPROTO, True); End;
Procedure NatWeakSetCtor(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxCollCtor(Argc, Argv, R, JC_WEAKSET, JI_WEAKSETPROTO, False); End;

{ cle d'une collection faible valide : objet ou symbole non enregistre }
Function JxCanBeHeldWeakly(Var V : TJx) : Boolean;
Begin
  JxCanBeHeldWeakly := (V.K = JX_OBJ) Or ((V.K = JX_SYM) And ((PJxL(V.P + 8)^ And 1) = 0));
End;

Procedure NatMapGet(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, I, C : LongInt;
Begin
  If This_.K = JX_OBJ Then C := JxCls(This_.P) Else C := -1;
  If C <> JC_WEAKMAP Then C := JC_MAP;
  If Not JxThisColl(This_, C, O) Then Exit;
  I := JxCollFind(O, JxArg(Argc, Argv, 0)^);
  If I >= 0 Then R := JxValAt(JxSlot(O, 0)^.P, I * 2 + 1)^;
End;

Procedure NatMapSet(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, C : LongInt;
Begin
  If This_.K = JX_OBJ Then C := JxCls(This_.P) Else C := -1;
  If C <> JC_WEAKMAP Then C := JC_MAP;
  If Not JxThisColl(This_, C, O) Then Exit;
  If (C = JC_WEAKMAP) And Not JxCanBeHeldWeakly(JxArg(Argc, Argv, 0)^) Then
  Begin
    JxThrowType('Invalid value used as weak map key');
    Exit;
  End;
  JxCollSet(O, JxArg(Argc, Argv, 0)^, JxArg(Argc, Argv, 1)^);
  R := This_;
End;

Procedure NatCollHas(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : LongInt;
Begin
  If (This_.K <> JX_OBJ) Or Not (JxCls(This_.P) In [JC_MAP, JC_SET, JC_WEAKMAP, JC_WEAKSET]) Then
  Begin
    JxThrowType('Method called on incompatible receiver');
    Exit;
  End;
  O := This_.P;
  JxBool(R, JxCollFind(O, JxArg(Argc, Argv, 0)^) >= 0);
End;

Procedure NatCollDelete(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : LongInt;
Begin
  If (This_.K <> JX_OBJ) Or Not (JxCls(This_.P) In [JC_MAP, JC_SET, JC_WEAKMAP, JC_WEAKSET]) Then
  Begin
    JxThrowType('Method called on incompatible receiver');
    Exit;
  End;
  O := This_.P;
  JxBool(R, JxCollDelete(O, JxArg(Argc, Argv, 0)^));
End;

Procedure NatCollClear(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, E, I, N : LongInt;
Begin
  If (This_.K <> JX_OBJ) Or Not (JxCls(This_.P) In [JC_MAP, JC_SET]) Then
  Begin
    JxThrowType('Method called on incompatible receiver');
    Exit;
  End;
  O := This_.P;
  E := JxSlot(O, 0)^.P;
  N := Trunc(JxSlot(O, 1)^.N);
  For I := 0 To N - 1 Do
  Begin
    JxValAt(E, I * 2)^.K := JX_EMPTY; JxValAt(E, I * 2)^.P := 0;
    JxUndef(JxValAt(E, I * 2 + 1)^);
  End;
  JxSlot(O, 1)^.P := 0;
End;

Procedure NatCollSize(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  If (This_.K <> JX_OBJ) Or Not (JxCls(This_.P) In [JC_MAP, JC_SET]) Then
  Begin
    JxThrowType('Method called on incompatible receiver');
    Exit;
  End;
  JxNum(R, JxSlot(This_.P, 1)^.P);
End;

Procedure NatSetAdd(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, C : LongInt; V : TJx;
Begin
  If This_.K = JX_OBJ Then C := JxCls(This_.P) Else C := -1;
  If C <> JC_WEAKSET Then C := JC_SET;
  If Not JxThisColl(This_, C, O) Then Exit;
  V := JxArg(Argc, Argv, 0)^;
  If (C = JC_WEAKSET) And Not JxCanBeHeldWeakly(V) Then
  Begin
    JxThrowType('Invalid value used in weak set');
    Exit;
  End;
  If JxCollFind(O, V) < 0 Then JxCollSet(O, V, V);
  R := This_;
End;

Procedure NatCollForEach(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, I, E : LongInt; F, T, X : TJx; Args : Array[0..2] Of TJx;
Begin
  If (This_.K <> JX_OBJ) Or Not (JxCls(This_.P) In [JC_MAP, JC_SET]) Then
  Begin
    JxThrowType('Method called on incompatible receiver');
    Exit;
  End;
  O := This_.P;
  F := JxArg(Argc, Argv, 0)^; T := JxArg(Argc, Argv, 1)^;
  If Not JxIsCallable(F) Then
  Begin
    JxThrowType(JxNotFnMsg(F));
    Exit;
  End;
  I := 0;
  While I < Trunc(JxSlot(O, 1)^.N) Do
  Begin
    E := JxSlot(O, 0)^.P;
    If JxValAt(E, I * 2)^.K <> JX_EMPTY Then
    Begin
      Args[0] := JxValAt(E, I * 2 + 1)^; Args[1] := JxValAt(E, I * 2)^; Args[2] := This_;
      If Not JxCallFn(F, T, 3, LongInt(@Args[0]), X) Then Exit;
    End;
    Inc(I);
  End;
End;

Procedure JxCollIter(Var This_, R : TJx; Cls, Kind : LongInt);
Var O, Typ, Pr : LongInt;
Begin
  If Not JxThisColl(This_, Cls, O) Then Exit;
  If Cls = JC_MAP Then
  Begin
    Typ := IT_MAP; Pr := JI_MAPITERPROTO;
  End
  Else
  Begin
    Typ := IT_SET; Pr := JI_SETITERPROTO;
  End;
  JxObjV(R, JxNewIter(Pr, This_, Typ, Kind));
End;

Procedure NatMapKeys(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxCollIter(This_, R, JC_MAP, IK_KEYS); End;
Procedure NatMapValues(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxCollIter(This_, R, JC_MAP, IK_VALUES); End;
Procedure NatMapEntries(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxCollIter(This_, R, JC_MAP, IK_ENTRIES); End;
Procedure NatSetValues(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxCollIter(This_, R, JC_SET, IK_VALUES); End;
Procedure NatSetEntries(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxCollIter(This_, R, JC_SET, IK_ENTRIES); End;

Procedure NatCollIterNext(Argc, Argv : LongInt; Var This_, R : TJx);
Var I, O, Kind, Typ, E, Idx, A : LongInt; K, V : TJx;
Begin
  If (This_.K <> JX_OBJ) Or (JxCls(This_.P) <> JC_ITER) Then
  Begin
    JxThrowType('next method called on incompatible receiver');
    Exit;
  End;
  I := This_.P;
  Typ := Trunc(JxSlot(I, 2)^.N) Div 16;
  If (Typ <> IT_MAP) And (Typ <> IT_SET) Then
  Begin
    JxThrowType('next method called on incompatible receiver');
    Exit;
  End;
  Kind := Trunc(JxSlot(I, 2)^.N) Mod 16;
  If JxSlot(I, 0)^.K <> JX_OBJ Then
  Begin
    JxObjV(R, JxIterResult(JxUndefV, True));
    Exit;
  End;
  O := JxSlot(I, 0)^.P;
  Idx := Trunc(JxSlot(I, 1)^.N);
  E := JxSlot(O, 0)^.P;
  While Idx < Trunc(JxSlot(O, 1)^.N) Do
  Begin
    If JxValAt(E, Idx * 2)^.K <> JX_EMPTY Then
    Begin
      K := JxValAt(E, Idx * 2)^; V := JxValAt(E, Idx * 2 + 1)^;
      JxNum(JxSlot(I, 1)^, Idx + 1);
      If Kind = IK_KEYS Then JxObjV(R, JxIterResult(K, False))
      Else If Kind = IK_VALUES Then JxObjV(R, JxIterResult(V, False))
      Else
      Begin
        A := JxNewArray(0);
        JxArrPush(A, K); JxArrPush(A, V);
        JxObjV(K, A);
        JxObjV(R, JxIterResult(K, False));
      End;
      Exit;
    End;
    Inc(Idx);
  End;
  JxUndef(JxSlot(I, 0)^);
  JxObjV(R, JxIterResult(JxUndefV, True));
End;

Procedure NatMapGroupBy(Argc, Argv : LongInt; Var This_, R : TJx);
Var M, A, I : LongInt; It, Nx, V, F, K, U, Ix, G : TJx; Done : Boolean; Args : Array[0..1] Of TJx; Cnt : Double;
Begin
  F := JxArg(Argc, Argv, 1)^;
  If (JxArg(Argc, Argv, 0)^.K = JX_UNDEF) Or (JxArg(Argc, Argv, 0)^.K = JX_NULL) Then
  Begin
    JxThrowType('groupBy called on null or undefined');
    Exit;
  End;
  If Not JxIsCallable(F) Then
  Begin
    JxThrowType(JxNotFnMsg(F));
    Exit;
  End;
  M := JxObjNew(JC_MAP, JxIntr[JI_MAPPROTO]);
  JxCollInit(M);
  If Not JxGetIterator(JxArg(Argc, Argv, 0)^, It, Nx) Then Exit;
  Cnt := 0; JxUndef(U);
  Repeat
    If Not JxIterStep(It, Nx, Done, V) Then Exit;
    If Done Then Break;
    Args[0] := V; JxNum(Args[1], Cnt);
    If Not JxCallFn(F, U, 2, LongInt(@Args[0]), K) Then
    Begin
      JxIterClose(It, True);
      Exit;
    End;
    If (K.K = JX_NUM) And (K.N = 0) Then K.N := 0;
    I := JxCollFind(M, K);
    If I < 0 Then
    Begin
      JxObjV(G, JxNewArray(0));
      JxCollSet(M, K, G);
    End
    Else G := JxValAt(JxSlot(M, 0)^.P, I * 2 + 1)^;
    JxArrPush(G.P, V);
    Cnt := Cnt + 1;
  Until False;
  JxObjV(R, M);
End;

Procedure NatObjGroupBy(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, A, Key : LongInt; It, Nx, V, F, K, U, G : TJx; Done : Boolean; Args : Array[0..1] Of TJx; Cnt : Double;
Begin
  F := JxArg(Argc, Argv, 1)^;
  If (JxArg(Argc, Argv, 0)^.K = JX_UNDEF) Or (JxArg(Argc, Argv, 0)^.K = JX_NULL) Then
  Begin
    JxThrowType('groupBy called on null or undefined');
    Exit;
  End;
  If Not JxIsCallable(F) Then
  Begin
    JxThrowType(JxNotFnMsg(F));
    Exit;
  End;
  O := JxObjNew(JC_OBJECT, 0);
  If Not JxGetIterator(JxArg(Argc, Argv, 0)^, It, Nx) Then Exit;
  Cnt := 0; JxUndef(U);
  Repeat
    If Not JxIterStep(It, Nx, Done, V) Then Exit;
    If Done Then Break;
    Args[0] := V; JxNum(Args[1], Cnt);
    If Not JxCallFn(F, U, 2, LongInt(@Args[0]), K) Or Not JxToKey(K, Key) Then
    Begin
      JxIterClose(It, True);
      Exit;
    End;
    If JxOwnEnt(O, Key) = 0 Then
    Begin
      JxObjV(G, JxNewArray(0));
      JxPropAdd(O, Key, JP_WEC, G);
    End
    Else G := PJx(JxOwnEnt(O, Key) + 8)^;
    JxArrPush(G.P, V);
    Cnt := Cnt + 1;
  Until False;
  JxObjV(R, O);
End;

{ --- faibles --- }
Procedure JxWeakRegister(O : LongInt);
Var Nw : LongInt;
Begin
  If JxWeakN >= JxValsCap(JxWeakList) Then
  Begin
    Nw := JxValsNew(JxValsCap(JxWeakList) * 2);
    JxCopy(JxWeakList + 8, Nw + 8, JxWeakN * 16);
    JxWeakList := Nw;
  End;
  JxValAt(JxWeakList, JxWeakN)^.K := JX_WEAK;
  JxValAt(JxWeakList, JxWeakN)^.P := O;
  Inc(JxWeakN);
End;

Function JxIsMarked(P : LongInt) : Boolean;
Begin
  JxIsMarked := (P = 0) Or ((PJxL(P)^ And (JH_MARK Or JH_PIN)) <> 0);
End;

{ apres le marquage : ephemerons (cle vivante -> valeur vivante), puis
  retrait des entrees mortes }
Procedure JxGcWeak;
Var I, J, O, E, N, Cnt : LongInt; Changed : Boolean; P : PJx;
Begin
  Repeat
    Changed := False;
    For I := 0 To JxWeakN - 1 Do
    Begin
      O := JxValAt(JxWeakList, I)^.P;
      If (O = 0) Or Not JxIsMarked(O) Then Continue;
      If JxCls(O) = JC_WEAKREF Then Continue;
      E := JxSlot(O, 0)^.P;
      If E = 0 Then Continue;
      JxMark(E); JxMarkDrain;
      N := Trunc(JxSlot(O, 1)^.N);
      For J := 0 To N - 1 Do
      Begin
        P := JxValAt(E, J * 2);
        If (P^.K <> JX_EMPTY) And JxIsMarked(P^.P) And (JxCls(O) = JC_WEAKMAP) Then
        Begin
          If (JxValAt(E, J * 2 + 1)^.K In [JX_STR, JX_SYM, JX_OBJ, JX_BIGINT, JX_INTERNAL]) And
             Not JxIsMarked(JxValAt(E, J * 2 + 1)^.P) Then
          Begin
            JxMarkV(LongInt(JxValAt(E, J * 2 + 1)));
            JxMarkDrain;
            Changed := True;
          End;
        End;
      End;
    End;
  Until Not Changed;
  { retrait }
  Cnt := 0;
  For I := 0 To JxWeakN - 1 Do
  Begin
    O := JxValAt(JxWeakList, I)^.P;
    If (O = 0) Or Not JxIsMarked(O) Then Continue;
    If JxCls(O) = JC_WEAKREF Then
    Begin
      If (JxSlot(O, 0)^.K In [JX_OBJ, JX_SYM]) And Not JxIsMarked(JxSlot(O, 0)^.P) Then JxUndef(JxSlot(O, 0)^);
    End
    Else
    Begin
      E := JxSlot(O, 0)^.P;
      N := Trunc(JxSlot(O, 1)^.N);
      For J := 0 To N - 1 Do
      Begin
        P := JxValAt(E, J * 2);
        If (P^.K <> JX_EMPTY) And Not JxIsMarked(P^.P) Then
        Begin
          P^.K := JX_EMPTY; P^.P := 0;
          JxUndef(JxValAt(E, J * 2 + 1)^);
          Dec(JxSlot(O, 1)^.P);
        End;
      End;
    End;
    JxValAt(JxWeakList, Cnt)^ := JxValAt(JxWeakList, I)^;
    Inc(Cnt);
  End;
  For I := Cnt To JxWeakN - 1 Do JxUndef(JxValAt(JxWeakList, I)^);
  JxWeakN := Cnt;
End;

Procedure NatWeakRefCtor(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : LongInt;
Begin
  If JxNewTgt.K = JX_UNDEF Then
  Begin
    JxThrowType('Constructor WeakRef requires ''new''');
    Exit;
  End;
  If Not JxCanBeHeldWeakly(JxArg(Argc, Argv, 0)^) Then
  Begin
    JxThrowType('WeakRef: invalid target');
    Exit;
  End;
  O := JxCreateFromCtor(JxNewTgt, JC_WEAKREF, JI_WEAKREFPROTO);
  If JxExc Then Exit;
  { la cible reste vivante jusqu'a la fin de la tache (simplifie : forte) }
  JxSlot(O, 0)^ := JxArg(Argc, Argv, 0)^;
  JxObjV(R, O);
End;

Procedure NatWeakRefDeref(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  If (This_.K <> JX_OBJ) Or (JxCls(This_.P) <> JC_WEAKREF) Then
  Begin
    JxThrowType('WeakRef.prototype.deref called on incompatible receiver');
    Exit;
  End;
  R := JxSlot(This_.P, 0)^;
End;

Procedure NatFinRegCtor(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : LongInt;
Begin
  If JxNewTgt.K = JX_UNDEF Then
  Begin
    JxThrowType('Constructor FinalizationRegistry requires ''new''');
    Exit;
  End;
  If Not JxIsCallable(JxArg(Argc, Argv, 0)^) Then
  Begin
    JxThrowType('FinalizationRegistry: cleanup must be callable');
    Exit;
  End;
  O := JxCreateFromCtor(JxNewTgt, JC_FINREG, JI_FINREGPROTO);
  If JxExc Then Exit;
  JxSlot(O, 0)^ := JxArg(Argc, Argv, 0)^;
  JxSlot(O, 1)^.K := JX_INTERNAL; JxSlot(O, 1)^.P := JxObjNew(JC_MAP, 0);
  JxCollInit(JxSlot(O, 1)^.P);
  JxObjV(R, O);
End;

Procedure NatFinRegRegister(Argc, Argv : LongInt; Var This_, R : TJx);
Var T, H, Tok : TJx;
Begin
  If (This_.K <> JX_OBJ) Or (JxCls(This_.P) <> JC_FINREG) Then
  Begin
    JxThrowType('FinalizationRegistry.prototype.register called on incompatible receiver');
    Exit;
  End;
  T := JxArg(Argc, Argv, 0)^; H := JxArg(Argc, Argv, 1)^; Tok := JxArg(Argc, Argv, 2)^;
  If Not JxCanBeHeldWeakly(T) Then
  Begin
    JxThrowType('FinalizationRegistry.prototype.register: invalid target');
    Exit;
  End;
  If JxSameValue(T, H) Then
  Begin
    JxThrowType('FinalizationRegistry.prototype.register: target and holdings must not be same');
    Exit;
  End;
  If (Tok.K <> JX_UNDEF) And Not JxCanBeHeldWeakly(Tok) Then
  Begin
    JxThrowType('FinalizationRegistry.prototype.register: invalid unregister token');
    Exit;
  End;
  If Tok.K <> JX_UNDEF Then JxCollSet(JxSlot(This_.P, 1)^.P, Tok, H);
End;

Procedure NatFinRegUnregister(Argc, Argv : LongInt; Var This_, R : TJx);
Var Tok : TJx;
Begin
  If (This_.K <> JX_OBJ) Or (JxCls(This_.P) <> JC_FINREG) Then
  Begin
    JxThrowType('FinalizationRegistry.prototype.unregister called on incompatible receiver');
    Exit;
  End;
  Tok := JxArg(Argc, Argv, 0)^;
  If Not JxCanBeHeldWeakly(Tok) Then
  Begin
    JxThrowType('Invalid unregisterToken');
    Exit;
  End;
  JxBool(R, JxCollDelete(JxSlot(This_.P, 1)^.P, Tok));
End;

Procedure NatFinRegCleanup(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  If (This_.K <> JX_OBJ) Or (JxCls(This_.P) <> JC_FINREG) Then
  Begin
    JxThrowType('FinalizationRegistry.prototype.cleanupSome called on incompatible receiver');
    Exit;
  End;
  If (JxArg(Argc, Argv, 0)^.K <> JX_UNDEF) And Not JxIsCallable(JxArg(Argc, Argv, 0)^) Then
    JxThrowType('callback is not callable');
End;

{ ==================================================================== }
{ Proxy                                                                  }
{ ==================================================================== }

Function JxPxCheck(O : LongInt; Var T, H : LongInt) : Boolean;
Begin
  JxPxCheck := False;
  If JxSlot(O, 0)^.K <> JX_OBJ Then
  Begin
    JxThrowType('Cannot perform operation on a revoked proxy');
    Exit;
  End;
  T := JxSlot(O, 0)^.P; H := JxSlot(O, 1)^.P;
  JxPxCheck := True;
End;

{ trap : True si present (F) }
Function JxPxTrap(H, Name : LongInt; Var F : TJx) : Boolean;
Var HV : TJx;
Begin
  JxPxTrap := False;
  JxObjV(HV, H);
  If Not JxGetMethod(HV, Name, F) Then Exit;
  JxPxTrap := F.K <> JX_UNDEF;
End;

Function JxKeyVal(K : LongInt; Var V : TJx) : PJx;
Begin
  If JxIsSymKey(K) Then
  Begin
    V.K := JX_SYM; V.P := K; V.N := 0;
  End
  Else JxStrV(V, K);
  JxKeyVal := @V;
End;

Function JxProxyGetProto(O : LongInt) : LongInt;
Var T, H : LongInt; F, HV, X, TV : TJx; TP : LongInt;
Begin
  JxProxyGetProto := 0;
  If Not JxPxCheck(O, T, H) Then Exit;
  If Not JxPxTrap(H, JxAt[A_GETPROTOTYPEOF], F) Then
  Begin
    If JxExc Then Exit;
    JxProxyGetProto := JxGetProtoOf(T);
    Exit;
  End;
  JxObjV(HV, H); JxObjV(TV, T);
  If Not JxCallFn(F, HV, 1, LongInt(@TV), X) Then Exit;
  If (X.K <> JX_OBJ) And (X.K <> JX_NULL) Then
  Begin
    JxThrowType('getPrototypeOf trap returned neither object nor null');
    Exit;
  End;
  If X.K = JX_NULL Then X.P := 0;
  If JxIsExtensible(T) Then
  Begin
    JxProxyGetProto := X.P;
    Exit;
  End;
  If JxExc Then Exit;
  TP := JxGetProtoOf(T);
  If JxExc Then Exit;
  If TP <> X.P Then
  Begin
    JxThrowType('getPrototypeOf trap result differs from the non-extensible target prototype');
    Exit;
  End;
  JxProxyGetProto := X.P;
End;

Function JxProxySetProto(O, P : LongInt) : Boolean;
Var T, H : LongInt; F, HV, X : TJx; Args : Array[0..1] Of TJx; B : Boolean;
Begin
  JxProxySetProto := False;
  If Not JxPxCheck(O, T, H) Then Exit;
  If Not JxPxTrap(H, JxAt[A_SETPROTOTYPEOF], F) Then
  Begin
    If JxExc Then Exit;
    JxProxySetProto := JxSetProtoOf(T, P);
    Exit;
  End;
  JxObjV(HV, H); JxObjV(Args[0], T);
  If P = 0 Then JxNull(Args[1]) Else JxObjV(Args[1], P);
  If Not JxCallFn(F, HV, 2, LongInt(@Args[0]), X) Then Exit;
  B := JxToBool(X);
  If Not B Then Exit;
  If JxIsExtensible(T) Then
  Begin
    JxProxySetProto := True;
    Exit;
  End;
  If JxExc Then Exit;
  If JxGetProtoOf(T) <> P Then
  Begin
    If Not JxExc Then JxThrowType('setPrototypeOf trap returned true for non-extensible target with different prototype');
    Exit;
  End;
  JxProxySetProto := True;
End;

Function JxProxyIsExt(O : LongInt) : Boolean;
Var T, H : LongInt; F, HV, X, TV : TJx; B : Boolean;
Begin
  JxProxyIsExt := False;
  If Not JxPxCheck(O, T, H) Then Exit;
  If Not JxPxTrap(H, JxAt[A_ISEXTENSIBLE], F) Then
  Begin
    If JxExc Then Exit;
    JxProxyIsExt := JxIsExtensible(T);
    Exit;
  End;
  JxObjV(HV, H); JxObjV(TV, T);
  If Not JxCallFn(F, HV, 1, LongInt(@TV), X) Then Exit;
  B := JxToBool(X);
  If B <> JxIsExtensible(T) Then
  Begin
    If Not JxExc Then JxThrowType('isExtensible trap result does not reflect extensibility of proxy target');
    Exit;
  End;
  JxProxyIsExt := B;
End;

Function JxProxyPrevent(O : LongInt) : Boolean;
Var T, H : LongInt; F, HV, X, TV : TJx; B : Boolean;
Begin
  JxProxyPrevent := False;
  If Not JxPxCheck(O, T, H) Then Exit;
  If Not JxPxTrap(H, JxAt[A_PREVENTEXTENSIONS], F) Then
  Begin
    If JxExc Then Exit;
    JxProxyPrevent := JxPreventExt(T);
    Exit;
  End;
  JxObjV(HV, H); JxObjV(TV, T);
  If Not JxCallFn(F, HV, 1, LongInt(@TV), X) Then Exit;
  B := JxToBool(X);
  If B And JxIsExtensible(T) Then
  Begin
    If Not JxExc Then JxThrowType('preventExtensions trap returned truish but the proxy target is extensible');
    Exit;
  End;
  JxProxyPrevent := B;
End;

{ IsCompatiblePropertyDescriptor }
Function JxCompatDesc(Ext : Boolean; Var D : TJxDesc; Has : Boolean; Var Cur : TJxDesc) : Boolean;
Begin
  JxCompatDesc := JxValidate(Ext, Has, D, Cur);
End;

Function JxPxGetOwn(O, K : LongInt; Var D : TJxDesc) : Boolean;
Var T, H : LongInt; F, HV, X, KV : TJx; Args : Array[0..1] Of TJx; TD : TJxDesc; HasT, Ext : Boolean;
Begin
  JxPxGetOwn := False;
  If Not JxPxCheck(O, T, H) Then Exit;
  If Not JxPxTrap(H, JxAt[A_GETOWNPROPERTYDESCRIPTOR], F) Then
  Begin
    If JxExc Then Exit;
    JxPxGetOwn := JxGetOwn(T, K, D);
    Exit;
  End;
  JxObjV(HV, H); JxObjV(Args[0], T); JxKeyVal(K, Args[1]);
  If Not JxCallFn(F, HV, 2, LongInt(@Args[0]), X) Then Exit;
  If (X.K <> JX_OBJ) And (X.K <> JX_UNDEF) Then
  Begin
    JxThrowType('getOwnPropertyDescriptor trap returned neither object nor undefined');
    Exit;
  End;
  HasT := JxGetOwn(T, K, TD);
  If JxExc Then Exit;
  If X.K = JX_UNDEF Then
  Begin
    If Not HasT Then Exit;
    If (TD.A And JP_C) = 0 Then
    Begin
      JxThrowType('getOwnPropertyDescriptor trap returned undefined for non-configurable property');
      Exit;
    End;
    If Not JxIsExtensible(T) Then
    Begin
      If Not JxExc Then JxThrowType('getOwnPropertyDescriptor trap returned undefined for property of non-extensible target');
      Exit;
    End;
    Exit;
  End;
  Ext := JxIsExtensible(T);
  If JxExc Then Exit;
  If Not JxToDesc(X, D) Then Exit;
  { completer le descripteur }
  If (D.Fl And (JD_GET Or JD_SET)) = 0 Then D.Fl := D.Fl Or JD_VALUE Or JD_W
  Else D.Fl := D.Fl Or JD_GET Or JD_SET;
  D.Fl := D.Fl Or JD_E Or JD_C;
  If Not JxValidate(Ext, HasT, D, TD) Then
  Begin
    JxThrowType('getOwnPropertyDescriptor trap returned descriptor incompatible with the target');
    Exit;
  End;
  If (D.A And JP_C) = 0 Then
  Begin
    If Not HasT Or ((TD.A And JP_C) <> 0) Then
    Begin
      JxThrowType('getOwnPropertyDescriptor trap reported non-configurability for configurable or missing property');
      Exit;
    End;
    If ((D.Fl And JD_W) <> 0) And ((D.A And JP_W) = 0) And ((TD.A And JP_W) <> 0) And ((TD.Fl And JD_GET) = 0) Then
    Begin
      JxThrowType('getOwnPropertyDescriptor trap reported non-writable for writable property');
      Exit;
    End;
  End;
  JxPxGetOwn := True;
End;

Function JxPxDefine(O, K : LongInt; Var D : TJxDesc) : Boolean;
Var T, H : LongInt; F, HV, X : TJx; Args : Array[0..2] Of TJx; TD : TJxDesc; HasT, Ext, SetNC : Boolean;
Begin
  JxPxDefine := False;
  If Not JxPxCheck(O, T, H) Then Exit;
  If Not JxPxTrap(H, JxAt[A_DEFINEPROPERTY], F) Then
  Begin
    If JxExc Then Exit;
    JxPxDefine := JxDefine(T, K, D);
    Exit;
  End;
  JxObjV(HV, H); JxObjV(Args[0], T); JxKeyVal(K, Args[1]);
  { FromPropertyDescriptor : seulement les champs presents }
  Args[2].K := JX_OBJ; Args[2].N := 0; Args[2].P := JxNewObject;
  If (D.Fl And JD_VALUE) <> 0 Then JxCreateData(Args[2].P, JxAt[A_VALUE], D.V);
  If (D.Fl And JD_W) <> 0 Then
  Begin
    JxBool(X, (D.A And JP_W) <> 0); JxCreateData(Args[2].P, JxAt[A_WRITABLE], X);
  End;
  If (D.Fl And JD_GET) <> 0 Then JxCreateData(Args[2].P, JxAt[A_GET], D.G);
  If (D.Fl And JD_SET) <> 0 Then JxCreateData(Args[2].P, JxAt[A_SET], D.S);
  If (D.Fl And JD_E) <> 0 Then
  Begin
    JxBool(X, (D.A And JP_E) <> 0); JxCreateData(Args[2].P, JxAt[A_ENUMERABLE], X);
  End;
  If (D.Fl And JD_C) <> 0 Then
  Begin
    JxBool(X, (D.A And JP_C) <> 0); JxCreateData(Args[2].P, JxAt[A_CONFIGURABLE], X);
  End;
  If Not JxCallFn(F, HV, 3, LongInt(@Args[0]), X) Then Exit;
  If Not JxToBool(X) Then Exit;
  HasT := JxGetOwn(T, K, TD);
  If JxExc Then Exit;
  Ext := JxIsExtensible(T);
  If JxExc Then Exit;
  SetNC := ((D.Fl And JD_C) <> 0) And ((D.A And JP_C) = 0);
  If Not HasT Then
  Begin
    If Not Ext Then
    Begin
      JxThrowType('defineProperty trap returned truish for adding property to the non-extensible proxy target');
      Exit;
    End;
    If SetNC Then
    Begin
      JxThrowType('defineProperty trap returned truish for defining non-configurable property which is non-existent in the proxy target');
      Exit;
    End;
  End
  Else
  Begin
    If Not JxValidate(Ext, True, D, TD) Then
    Begin
      JxThrowType('defineProperty trap returned truish for adding property that is incompatible with the existing property in the proxy target');
      Exit;
    End;
    If SetNC And ((TD.A And JP_C) <> 0) Then
    Begin
      JxThrowType('defineProperty trap returned truish for defining non-configurable property which is configurable in the proxy target');
      Exit;
    End;
    If ((TD.Fl And JD_GET) = 0) And ((TD.A And (JP_C Or JP_W)) = JP_W) And ((D.Fl And JD_W) <> 0) And ((D.A And JP_W) = 0) Then
    Begin
      JxThrowType('defineProperty trap returned truish for defining non-configurable property as non-writable');
      Exit;
    End;
  End;
  JxPxDefine := True;
End;

Function JxPxHas(O, K : LongInt) : Boolean;
Var T, H : LongInt; F, HV, X : TJx; Args : Array[0..1] Of TJx; TD : TJxDesc; B : Boolean;
Begin
  JxPxHas := False;
  If Not JxPxCheck(O, T, H) Then Exit;
  If Not JxPxTrap(H, JxAt[A_HAS], F) Then
  Begin
    If JxExc Then Exit;
    JxPxHas := JxHasProp(T, K);
    Exit;
  End;
  JxObjV(HV, H); JxObjV(Args[0], T); JxKeyVal(K, Args[1]);
  If Not JxCallFn(F, HV, 2, LongInt(@Args[0]), X) Then Exit;
  B := JxToBool(X);
  If Not B Then
  Begin
    If JxGetOwn(T, K, TD) Then
    Begin
      If (TD.A And JP_C) = 0 Then
      Begin
        JxThrowType('has trap returned falsish for non-configurable property');
        Exit;
      End;
      If Not JxIsExtensible(T) Then
      Begin
        If Not JxExc Then JxThrowType('has trap returned falsish for property of non-extensible target');
        Exit;
      End;
    End;
    If JxExc Then Exit;
  End;
  JxPxHas := B;
End;

Function JxPxGet(O, K : LongInt; Var Recv, R : TJx) : Boolean;
Var T, H : LongInt; F, HV, X : TJx; Args : Array[0..2] Of TJx; TD : TJxDesc;
Begin
  JxPxGet := False;
  If Not JxPxCheck(O, T, H) Then Exit;
  If Not JxPxTrap(H, JxAt[A_GET], F) Then
  Begin
    If JxExc Then Exit;
    JxPxGet := JxGetV(T, K, Recv, R);
    Exit;
  End;
  JxObjV(HV, H); JxObjV(Args[0], T); JxKeyVal(K, Args[1]); Args[2] := Recv;
  If Not JxCallFn(F, HV, 3, LongInt(@Args[0]), X) Then Exit;
  If JxGetOwn(T, K, TD) Then
    If (TD.A And JP_C) = 0 Then
    Begin
      If ((TD.Fl And JD_GET) = 0) And ((TD.A And JP_W) = 0) And Not JxSameValue(X, TD.V) Then
      Begin
        JxThrowType('get trap returned a value different from the non-writable, non-configurable target property');
        Exit;
      End;
      If ((TD.Fl And JD_GET) <> 0) And (TD.G.K = JX_UNDEF) And (X.K <> JX_UNDEF) Then
      Begin
        JxThrowType('get trap must report undefined for accessor property without getter');
        Exit;
      End;
    End;
  If JxExc Then Exit;
  R := X;
  JxPxGet := True;
End;

Function JxPxSet(O, K : LongInt; Var V, Recv : TJx) : Boolean;
Var T, H : LongInt; F, HV, X : TJx; Args : Array[0..3] Of TJx; TD : TJxDesc;
Begin
  JxPxSet := False;
  If Not JxPxCheck(O, T, H) Then Exit;
  If Not JxPxTrap(H, JxAt[A_SET], F) Then
  Begin
    If JxExc Then Exit;
    JxPxSet := JxSetV(T, K, V, Recv);
    Exit;
  End;
  JxObjV(HV, H); JxObjV(Args[0], T); JxKeyVal(K, Args[1]); Args[2] := V; Args[3] := Recv;
  If Not JxCallFn(F, HV, 4, LongInt(@Args[0]), X) Then Exit;
  If Not JxToBool(X) Then Exit;
  If JxGetOwn(T, K, TD) Then
    If (TD.A And JP_C) = 0 Then
    Begin
      If ((TD.Fl And JD_GET) = 0) And ((TD.A And JP_W) = 0) And Not JxSameValue(V, TD.V) Then
      Begin
        JxThrowType('set trap returned truish for non-writable, non-configurable property with different value');
        Exit;
      End;
      If ((TD.Fl And JD_GET) <> 0) And (TD.S.K = JX_UNDEF) Then
      Begin
        JxThrowType('set trap returned truish for accessor property without setter');
        Exit;
      End;
    End;
  If JxExc Then Exit;
  JxPxSet := True;
End;

Function JxPxDelete(O, K : LongInt) : Boolean;
Var T, H : LongInt; F, HV, X : TJx; Args : Array[0..1] Of TJx; TD : TJxDesc;
Begin
  JxPxDelete := False;
  If Not JxPxCheck(O, T, H) Then Exit;
  If Not JxPxTrap(H, JxAt[A_DELETEPROPERTY], F) Then
  Begin
    If JxExc Then Exit;
    JxPxDelete := JxDelete(T, K);
    Exit;
  End;
  JxObjV(HV, H); JxObjV(Args[0], T); JxKeyVal(K, Args[1]);
  If Not JxCallFn(F, HV, 2, LongInt(@Args[0]), X) Then Exit;
  If Not JxToBool(X) Then Exit;
  If JxGetOwn(T, K, TD) Then
  Begin
    If (TD.A And JP_C) = 0 Then
    Begin
      JxThrowType('deleteProperty trap returned truish for non-configurable property');
      Exit;
    End;
    If Not JxIsExtensible(T) Then
    Begin
      If Not JxExc Then JxThrowType('deleteProperty trap returned truish for property of non-extensible target');
      Exit;
    End;
  End;
  If JxExc Then Exit;
  JxPxDelete := True;
End;

Function JxPxKeys(O : LongInt) : LongInt;
Var T, H, L, TK, I, J, N, K, Cnt : LongInt; F, HV, X, TV : TJx; Ext, Found : Boolean; TD : TJxDesc;
    Used : LongInt;
Begin
  JxPxKeys := JxValsNew(0);
  If Not JxPxCheck(O, T, H) Then Exit;
  If Not JxPxTrap(H, JxAt[A_OWNKEYS], F) Then
  Begin
    If JxExc Then Exit;
    JxPxKeys := JxOwnKeys(T);
    Exit;
  End;
  JxObjV(HV, H); JxObjV(TV, T);
  If Not JxCallFn(F, HV, 1, LongInt(@TV), X) Then Exit;
  If X.K <> JX_OBJ Then
  Begin
    JxThrowType('CreateListFromArrayLike called on non-object');
    Exit;
  End;
  If Not JxListFromArrayLike(X, L) Then Exit;
  N := JxValsCap(L);
  For I := 0 To N - 1 Do
  Begin
    If (JxValAt(L, I)^.K <> JX_STR) And (JxValAt(L, I)^.K <> JX_SYM) Then
    Begin
      JxThrowType('ownKeys trap result must contain only strings and symbols');
      Exit;
    End;
    If JxValAt(L, I)^.K = JX_STR Then JxValAt(L, I)^.P := JxAtom(JxValAt(L, I)^.P);
    For J := 0 To I - 1 Do
      If JxValAt(L, J)^.P = JxValAt(L, I)^.P Then
      Begin
        JxThrowType('ownKeys trap result contains duplicate entries');
        Exit;
      End;
  End;
  Ext := JxIsExtensible(T);
  If JxExc Then Exit;
  TK := JxOwnKeys(T);
  If JxExc Then Exit;
  Used := JxValsNew(N);
  For I := 0 To JxValsCap(TK) - 1 Do
  Begin
    K := JxValAt(TK, I)^.P;
    Found := False;
    For J := 0 To N - 1 Do
      If JxValAt(L, J)^.P = K Then
      Begin
        Found := True;
        JxBool(JxValAt(Used, J)^, True);
      End;
    If Not JxGetOwn(T, K, TD) Then
    Begin
      If JxExc Then Exit;
      Continue;
    End;
    If Not Found And (((TD.A And JP_C) = 0) Or Not Ext) Then
    Begin
      JxThrowType('ownKeys trap result did not include all required keys');
      Exit;
    End;
  End;
  If Not Ext Then
    For J := 0 To N - 1 Do
      If JxValAt(Used, J)^.K = JX_UNDEF Then
      Begin
        JxThrowType('ownKeys trap returned extra keys but proxy target is non-extensible');
        Exit;
      End;
  JxPxKeys := L;
End;

Function JxProxyCall(O : LongInt; Var This_ : TJx; Argc, Argv : LongInt; Var R : TJx) : Boolean;
Var T, H, A, I : LongInt; F, HV, TV : TJx; Args : Array[0..2] Of TJx;
Begin
  JxProxyCall := False;
  If Not JxPxCheck(O, T, H) Then Exit;
  JxObjV(TV, T);
  If Not JxPxTrap(H, JxAt[A_APPLY], F) Then
  Begin
    If JxExc Then Exit;
    JxProxyCall := JxCallFn(TV, This_, Argc, Argv, R);
    Exit;
  End;
  A := JxNewArray(0);
  For I := 0 To Argc - 1 Do JxArrPush(A, PJx(Argv + I * 16)^);
  JxObjV(HV, H); Args[0] := TV; Args[1] := This_; JxObjV(Args[2], A);
  JxProxyCall := JxCallFn(F, HV, 3, LongInt(@Args[0]), R);
End;

Function JxProxyConstruct(O, Argc, Argv : LongInt; Var NT, R : TJx) : Boolean;
Var T, H, A, I : LongInt; F, HV, TV, X : TJx; Args : Array[0..2] Of TJx;
Begin
  JxProxyConstruct := False;
  If Not JxPxCheck(O, T, H) Then Exit;
  JxObjV(TV, T);
  If Not JxPxTrap(H, JxAt[A_CONSTRUCT], F) Then
  Begin
    If JxExc Then Exit;
    JxProxyConstruct := JxConstruct(TV, Argc, Argv, NT, R);
    Exit;
  End;
  A := JxNewArray(0);
  For I := 0 To Argc - 1 Do JxArrPush(A, PJx(Argv + I * 16)^);
  JxObjV(HV, H); Args[0] := TV; JxObjV(Args[1], A); Args[2] := NT;
  If Not JxCallFn(F, HV, 3, LongInt(@Args[0]), X) Then Exit;
  If X.K <> JX_OBJ Then
  Begin
    JxThrowType('proxy [[Construct]] must return an object');
    Exit;
  End;
  R := X;
  JxProxyConstruct := True;
End;

Function JxProxyCreate(Var T, H : TJx; Var R : TJx) : Boolean;
Var O : LongInt;
Begin
  JxProxyCreate := False;
  If (T.K <> JX_OBJ) Or (H.K <> JX_OBJ) Then
  Begin
    JxThrowType('Cannot create proxy with a non-object as target or handler');
    Exit;
  End;
  O := JxObjNew(JC_PROXY, 0);
  PJxL(O + JO_FL)^ := JF_EXT Or JF_EXOTIC Or (PJxL(T.P + JO_FL)^ And (JF_CALL Or JF_CTOR));
  JxSlot(O, 0)^ := T; JxSlot(O, 1)^ := H;
  JxObjV(R, O);
  JxProxyCreate := True;
End;

Procedure NatProxyCtor(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  If JxNewTgt.K = JX_UNDEF Then
  Begin
    JxThrowType('Constructor Proxy requires ''new''');
    Exit;
  End;
  JxProxyCreate(JxArg(Argc, Argv, 0)^, JxArg(Argc, Argv, 1)^, R);
End;

Procedure NatProxyRevokeFn(Argc, Argv : LongInt; Var This_, R : TJx);
Var P : TJx;
Begin
  P := JxSlot(JxCurFn, 1)^;
  If P.K = JX_OBJ Then
  Begin
    JxNull(JxSlot(P.P, 0)^); JxNull(JxSlot(P.P, 1)^);
    JxUndef(JxSlot(JxCurFn, 1)^);
  End;
End;

Procedure NatProxyRevocable(Argc, Argv : LongInt; Var This_, R : TJx);
Var P : TJx; O, F : LongInt; V : TJx;
Begin
  If Not JxProxyCreate(JxArg(Argc, Argv, 0)^, JxArg(Argc, Argv, 1)^, P) Then Exit;
  F := JxNewNative(JxNatRevoke, 0, 0, False);
  JxSlot(F, 1)^ := P;
  O := JxNewObject;
  JxCreateData(O, JxAtomP('proxy'), P);
  JxObjV(V, F);
  JxCreateData(O, JxAtomP('revoke'), V);
  JxObjV(R, O);
End;

{ ==================================================================== }
{ Reflect                                                                }
{ ==================================================================== }

Function JxReflTarget(Argc, Argv : LongInt; Var O : LongInt) : Boolean;
Begin
  JxReflTarget := JxArg(Argc, Argv, 0)^.K = JX_OBJ;
  If JxArg(Argc, Argv, 0)^.K = JX_OBJ Then O := JxArg(Argc, Argv, 0)^.P
  Else JxThrowType('Reflect method called on non-object');
End;

Procedure NatReflApply(Argc, Argv : LongInt; Var This_, R : TJx);
Var L : LongInt;
Begin
  If Not JxIsCallable(JxArg(Argc, Argv, 0)^) Then
  Begin
    JxThrowType('Reflect.apply target is not callable');
    Exit;
  End;
  If Not JxListFromArrayLike(JxArg(Argc, Argv, 2)^, L) Then Exit;
  JxCallFn(JxArg(Argc, Argv, 0)^, JxArg(Argc, Argv, 1)^, JxValsCap(L), L + 8, R);
End;

Procedure NatReflConstruct(Argc, Argv : LongInt; Var This_, R : TJx);
Var L : LongInt; NT : TJx;
Begin
  If Not JxIsCtor(JxArg(Argc, Argv, 0)^) Then
  Begin
    JxThrowType('Reflect.construct target is not a constructor');
    Exit;
  End;
  If Argc > 2 Then NT := PJx(Argv + 32)^ Else NT := JxArg(Argc, Argv, 0)^;
  If Not JxIsCtor(NT) Then
  Begin
    JxThrowType('Reflect.construct newTarget is not a constructor');
    Exit;
  End;
  If Not JxListFromArrayLike(JxArg(Argc, Argv, 1)^, L) Then Exit;
  JxConstruct(JxArg(Argc, Argv, 0)^, JxValsCap(L), L + 8, NT, R);
End;

Procedure NatReflDefProp(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, K : LongInt; D : TJxDesc;
Begin
  If Not JxReflTarget(Argc, Argv, O) Then Exit;
  If Not JxToKey(JxArg(Argc, Argv, 1)^, K) Then Exit;
  If Not JxToDesc(JxArg(Argc, Argv, 2)^, D) Then Exit;
  JxBool(R, JxDefine(O, K, D));
End;

Procedure NatReflDelete(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, K : LongInt;
Begin
  If Not JxReflTarget(Argc, Argv, O) Then Exit;
  If Not JxToKey(JxArg(Argc, Argv, 1)^, K) Then Exit;
  JxBool(R, JxDelete(O, K));
End;

Procedure NatReflGet(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, K : LongInt; Recv : TJx;
Begin
  If Not JxReflTarget(Argc, Argv, O) Then Exit;
  If Not JxToKey(JxArg(Argc, Argv, 1)^, K) Then Exit;
  If Argc > 2 Then Recv := PJx(Argv + 32)^ Else JxObjV(Recv, O);
  JxGetV(O, K, Recv, R);
End;

Procedure NatReflSet(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, K : LongInt; Recv : TJx;
Begin
  If Not JxReflTarget(Argc, Argv, O) Then Exit;
  If Not JxToKey(JxArg(Argc, Argv, 1)^, K) Then Exit;
  If Argc > 3 Then Recv := PJx(Argv + 48)^ Else JxObjV(Recv, O);
  JxBool(R, JxSetV(O, K, JxArg(Argc, Argv, 2)^, Recv));
End;

Procedure NatReflGOPD(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, K : LongInt; D : TJxDesc;
Begin
  If Not JxReflTarget(Argc, Argv, O) Then Exit;
  If Not JxToKey(JxArg(Argc, Argv, 1)^, K) Then Exit;
  If JxGetOwn(O, K, D) Then JxObjV(R, JxFromDesc(D));
End;

Procedure NatReflGetProto(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, P : LongInt;
Begin
  If Not JxReflTarget(Argc, Argv, O) Then Exit;
  P := JxGetProtoOf(O);
  If JxExc Then Exit;
  If P = 0 Then JxNull(R) Else JxObjV(R, P);
End;

Procedure NatReflSetProto(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : LongInt; P : PJx;
Begin
  If Not JxReflTarget(Argc, Argv, O) Then Exit;
  P := JxArg(Argc, Argv, 1);
  If P^.K = JX_NULL Then JxBool(R, JxSetProtoOf(O, 0))
  Else If P^.K = JX_OBJ Then JxBool(R, JxSetProtoOf(O, P^.P))
  Else JxThrowType('Object prototype may only be an Object or null');
End;

Procedure NatReflHas(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, K : LongInt;
Begin
  If Not JxReflTarget(Argc, Argv, O) Then Exit;
  If Not JxToKey(JxArg(Argc, Argv, 1)^, K) Then Exit;
  JxBool(R, JxHasProp(O, K));
End;

Procedure NatReflIsExt(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : LongInt;
Begin
  If JxReflTarget(Argc, Argv, O) Then JxBool(R, JxIsExtensible(O));
End;

Procedure NatReflPrevent(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : LongInt;
Begin
  If JxReflTarget(Argc, Argv, O) Then JxBool(R, JxPreventExt(O));
End;

Procedure NatReflOwnKeys(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, K, A, I : LongInt;
Begin
  If Not JxReflTarget(Argc, Argv, O) Then Exit;
  K := JxOwnKeys(O);
  If JxExc Then Exit;
  A := JxNewArray(0);
  For I := 0 To JxValsCap(K) - 1 Do JxArrPush(A, JxValAt(K, I)^);
  JxObjV(R, A);
End;

Procedure JxInitColl;
Var P, F, Mp, Sp, Wm, Ws, Rf, Ip : LongInt; V : TJx;
Begin
  JxWeakList := JxValsNew(16); JxWeakN := 0;
  JxRoot(LongInt(@JxWeakList), 1, 1);
  JxNatCapExec := JxNatReg(NatCapExec);
  JxNatAllElem := JxNatReg(NatAllElem);
  JxNatFinallyThen := JxNatReg(NatFinallyThen);
  JxNatFinallyCatch := JxNatReg(NatFinallyCatch);
  JxNatValueThunk := JxNatReg(NatValueThunk);
  JxNatThrowerThunk := JxNatReg(NatThrowerThunk);
  JxNatRevoke := JxNatReg(NatProxyRevokeFn);
  { Promise }
  P := JxObjNew(JC_OBJECT, JxIntr[JI_OBJPROTO]);
  JxIntr[JI_PROMISEPROTO] := P;
  F := JxMakeCtor('Promise', NatPromiseCtor, 1, P);
  JxIntr[JI_PROMISECTOR] := F;
  JxDefMethod(F, 'all', NatPromiseAll, 1);
  JxDefMethod(F, 'allSettled', NatPromiseAllSettled, 1);
  JxDefMethod(F, 'any', NatPromiseAny, 1);
  JxDefMethod(F, 'race', NatPromiseRace, 1);
  JxDefMethod(F, 'reject', NatPromiseReject, 1);
  JxIntr[JI_PROMRESOLVE] := JxDefMethod(F, 'resolve', NatPromiseResolve, 1);
  JxDefMethod(F, 'withResolvers', NatPromiseWithResolvers, 0);
  JxDefGetterK(F, JxWks[JW_SPECIES], NatGetSpecies);
  JxIntr[JI_PROMTHEN] := JxDefMethod(P, 'then', NatPromiseThen, 2);
  JxDefMethod(P, 'catch', NatPromiseCatch, 1);
  JxDefMethod(P, 'finally', NatPromiseFinally, 1);
  JxDefStr(P, JxWks[JW_TOSTRINGTAG], JxAtomP('Promise'), JP_C);
  JxDefGlobal('Promise', F);
  { Map }
  Mp := JxObjNew(JC_OBJECT, JxIntr[JI_OBJPROTO]);
  JxIntr[JI_MAPPROTO] := Mp;
  F := JxMakeCtor('Map', NatMapCtor, 0, Mp);
  JxIntr[JI_MAPCTOR] := F;
  JxDefMethod(F, 'groupBy', NatMapGroupBy, 2);
  JxDefGetterK(F, JxWks[JW_SPECIES], NatGetSpecies);
  JxDefGlobal('Map', F);
  JxDefMethod(Mp, 'clear', NatCollClear, 0);
  JxDefMethod(Mp, 'delete', NatCollDelete, 1);
  F := JxDefMethod(Mp, 'entries', NatMapEntries, 0);
  JxDefObj(Mp, JxWks[JW_ITERATOR], F, JP_WC);
  JxDefMethod(Mp, 'forEach', NatCollForEach, 1);
  JxDefMethod(Mp, 'get', NatMapGet, 1);
  JxDefMethod(Mp, 'has', NatCollHas, 1);
  JxDefMethod(Mp, 'keys', NatMapKeys, 0);
  JxDefMethod(Mp, 'set', NatMapSet, 2);
  JxDefGetter(Mp, 'size', NatCollSize);
  JxDefMethod(Mp, 'values', NatMapValues, 0);
  JxDefStr(Mp, JxWks[JW_TOSTRINGTAG], JxAtomP('Map'), JP_C);
  Ip := JxObjNew(JC_OBJECT, JxIntr[JI_ITERPROTO]);
  JxIntr[JI_MAPITERPROTO] := Ip;
  JxDefMethod(Ip, 'next', NatCollIterNext, 0);
  JxDefStr(Ip, JxWks[JW_TOSTRINGTAG], JxAtomP('Map Iterator'), JP_C);
  { Set }
  Sp := JxObjNew(JC_OBJECT, JxIntr[JI_OBJPROTO]);
  JxIntr[JI_SETPROTO] := Sp;
  F := JxMakeCtor('Set', NatSetCtor, 0, Sp);
  JxIntr[JI_SETCTOR] := F;
  JxDefGetterK(F, JxWks[JW_SPECIES], NatGetSpecies);
  JxDefGlobal('Set', F);
  JxDefMethod(Sp, 'add', NatSetAdd, 1);
  JxDefMethod(Sp, 'clear', NatCollClear, 0);
  JxDefMethod(Sp, 'delete', NatCollDelete, 1);
  JxDefMethod(Sp, 'entries', NatSetEntries, 0);
  JxDefMethod(Sp, 'forEach', NatCollForEach, 1);
  JxDefMethod(Sp, 'has', NatCollHas, 1);
  JxDefGetter(Sp, 'size', NatCollSize);
  F := JxDefMethod(Sp, 'values', NatSetValues, 0);
  JxDefObj(Sp, JxAtomP('keys'), F, JP_WC);
  JxDefObj(Sp, JxWks[JW_ITERATOR], F, JP_WC);
  JxDefStr(Sp, JxWks[JW_TOSTRINGTAG], JxAtomP('Set'), JP_C);
  Ip := JxObjNew(JC_OBJECT, JxIntr[JI_ITERPROTO]);
  JxIntr[JI_SETITERPROTO] := Ip;
  JxDefMethod(Ip, 'next', NatCollIterNext, 0);
  JxDefStr(Ip, JxWks[JW_TOSTRINGTAG], JxAtomP('Set Iterator'), JP_C);
  { WeakMap, WeakSet }
  Wm := JxObjNew(JC_OBJECT, JxIntr[JI_OBJPROTO]);
  JxIntr[JI_WEAKMAPPROTO] := Wm;
  F := JxMakeCtor('WeakMap', NatWeakMapCtor, 0, Wm);
  JxDefGlobal('WeakMap', F);
  JxDefMethod(Wm, 'delete', NatCollDelete, 1);
  JxDefMethod(Wm, 'get', NatMapGet, 1);
  JxDefMethod(Wm, 'has', NatCollHas, 1);
  JxDefMethod(Wm, 'set', NatMapSet, 2);
  JxDefStr(Wm, JxWks[JW_TOSTRINGTAG], JxAtomP('WeakMap'), JP_C);
  Ws := JxObjNew(JC_OBJECT, JxIntr[JI_OBJPROTO]);
  JxIntr[JI_WEAKSETPROTO] := Ws;
  F := JxMakeCtor('WeakSet', NatWeakSetCtor, 0, Ws);
  JxDefGlobal('WeakSet', F);
  JxDefMethod(Ws, 'add', NatSetAdd, 1);
  JxDefMethod(Ws, 'delete', NatCollDelete, 1);
  JxDefMethod(Ws, 'has', NatCollHas, 1);
  JxDefStr(Ws, JxWks[JW_TOSTRINGTAG], JxAtomP('WeakSet'), JP_C);
  { WeakRef, FinalizationRegistry }
  P := JxObjNew(JC_OBJECT, JxIntr[JI_OBJPROTO]);
  JxIntr[JI_WEAKREFPROTO] := P;
  F := JxMakeCtor('WeakRef', NatWeakRefCtor, 1, P);
  JxDefGlobal('WeakRef', F);
  JxDefMethod(P, 'deref', NatWeakRefDeref, 0);
  JxDefStr(P, JxWks[JW_TOSTRINGTAG], JxAtomP('WeakRef'), JP_C);
  P := JxObjNew(JC_OBJECT, JxIntr[JI_OBJPROTO]);
  JxIntr[JI_FINREGPROTO] := P;
  F := JxMakeCtor('FinalizationRegistry', NatFinRegCtor, 1, P);
  JxDefGlobal('FinalizationRegistry', F);
  JxDefMethod(P, 'register', NatFinRegRegister, 2);
  JxDefMethod(P, 'unregister', NatFinRegUnregister, 1);
  JxDefMethod(P, 'cleanupSome', NatFinRegCleanup, 0);
  JxDefStr(P, JxWks[JW_TOSTRINGTAG], JxAtomP('FinalizationRegistry'), JP_C);
  { Proxy }
  F := JxNewNative(JxNatReg(NatProxyCtor), JxAtomP('Proxy'), 2, True);
  JxIntr[JI_PROXYCTOR] := F;
  JxDefMethod(F, 'revocable', NatProxyRevocable, 2);
  JxDefGlobal('Proxy', F);
  { Reflect }
  Rf := JxNewObject;
  JxIntr[JI_REFLECT] := Rf;
  JxDefMethod(Rf, 'apply', NatReflApply, 3);
  JxDefMethod(Rf, 'construct', NatReflConstruct, 2);
  JxDefMethod(Rf, 'defineProperty', NatReflDefProp, 3);
  JxDefMethod(Rf, 'deleteProperty', NatReflDelete, 2);
  JxDefMethod(Rf, 'get', NatReflGet, 2);
  JxDefMethod(Rf, 'getOwnPropertyDescriptor', NatReflGOPD, 2);
  JxDefMethod(Rf, 'getPrototypeOf', NatReflGetProto, 1);
  JxDefMethod(Rf, 'has', NatReflHas, 2);
  JxDefMethod(Rf, 'isExtensible', NatReflIsExt, 1);
  JxDefMethod(Rf, 'ownKeys', NatReflOwnKeys, 1);
  JxDefMethod(Rf, 'preventExtensions', NatReflPrevent, 1);
  JxDefMethod(Rf, 'set', NatReflSet, 3);
  JxDefMethod(Rf, 'setPrototypeOf', NatReflSetProto, 2);
  JxDefStr(Rf, JxWks[JW_TOSTRINGTAG], JxAtomP('Reflect'), JP_C);
  JxDefGlobal('Reflect', Rf);
  JxDefMethod(JxIntr[JI_OBJECTCTOR], 'groupBy', NatObjGroupBy, 2);
End;
