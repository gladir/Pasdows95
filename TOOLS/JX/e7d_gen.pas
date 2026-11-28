{ ==================================================================== }
{ Moteur Jx : generateurs, promesses (taches), fonctions async          }
{ ==================================================================== }
{ Un generateur garde l'etat de sa trame (registres, pile d'operandes,
  pc, environnement) dans une VALS ; next() la remet sur la pile de la
  machine virtuelle et reprend l'execution. Les fonctions async sont des
  coroutines du meme genre, reprises par les taches des promesses. }

Const
  GS_START = 0; GS_YIELD = 1; GS_RUN = 2; GS_DONE = 3;
  GM_NEXT = 0; GM_THROW = 1; GM_RETURN = 2;
  PS_PENDING = 0; PS_FULFILLED = 1; PS_REJECTED = 2;

Var
  JxJobs, JxJobHead, JxJobTail : LongInt;   { file des taches (VALS circulaire) }
  JxNatResume, JxNatResolveFn, JxNatRejectFn, JxNatThenableJob : LongInt;
  JxRejectionHook : Boolean;

{ --- etat de trame --- }
Function JxSaveFrame(Fi : LongInt) : LongInt;
Var N, S : LongInt;
Begin
  N := JxSp - JxFr[Fi].Bp;
  If N < 0 Then N := 0;
  S := JxValsNew(10 + N);
  JxObjV(JxValAt(S, 0)^, JxFr[Fi].Fn);
  JxValAt(S, 1)^ := JxFr[Fi].This;
  JxValAt(S, 2)^ := JxFr[Fi].NewT;
  JxValAt(S, 3)^.K := JX_INTERNAL; JxValAt(S, 3)^.P := JxFr[Fi].Env;
  JxNum(JxValAt(S, 4)^, JxFr[Fi].Pc);
  JxNum(JxValAt(S, 5)^, JxFr[Fi].Argc);
  JxValAt(S, 6)^.K := JX_INTERNAL; JxValAt(S, 6)^.P := JxFr[Fi].Extra;
  JxNum(JxValAt(S, 7)^, N);
  JxNum(JxValAt(S, 8)^, JxFr[Fi].Mode);
  JxNum(JxValAt(S, 9)^, JxFr[Fi].OpPc);
  JxCopy(JxVs + JxFr[Fi].Bp * 16, S + 8 + 10 * 16, N * 16);
  JxSaveFrame := S;
End;

{ remet l'etat sur la pile : renvoie l'indice de la case resultat }
Function JxRestoreFrame(S, Flags, Gen : LongInt) : LongInt;
Var Base, N, Fi, F, C : LongInt;
Begin
  Base := JxSp;
  N := Trunc(JxValAt(S, 7)^.N);
  F := JxValAt(S, 0)^.P;
  C := JxSlot(F, 0)^.P;
  If (JxNFr >= JX_MAXFR - 2) Or (JxSp + N + PJxL(C + JK_MAXSTK)^ + 64 >= JX_VSCAP) Then
  Begin
    JxThrowRange('Maximum call stack size exceeded');
    JxRestoreFrame := -1;
    Exit;
  End;
  JxPush(JxValAt(S, 0)^);
  JxPush(JxValAt(S, 1)^);
  Fi := JxNFr;
  JxFr[Fi].Bp := JxSp;
  JxCopy(S + 8 + 10 * 16, JxVs + JxSp * 16, N * 16);
  JxSp := JxSp + N;
  JxFr[Fi].Fn := F; JxFr[Fi].Code := C;
  JxFr[Fi].Pc := Trunc(JxValAt(S, 4)^.N); JxFr[Fi].OpPc := Trunc(JxValAt(S, 9)^.N);
  JxFr[Fi].Env := JxValAt(S, 3)^.P; JxFr[Fi].Argc := Trunc(JxValAt(S, 5)^.N);
  JxFr[Fi].Extra := JxValAt(S, 6)^.P; JxFr[Fi].Flags := Flags; JxFr[Fi].Gen := Gen;
  JxFr[Fi].Bc := PJxL(C + JK_BC)^ + 8; JxFr[Fi].Consts := PJxL(C + JK_CONSTS)^ + 8;
  JxFr[Fi].Mode := Trunc(JxValAt(S, 8)^.N);
  JxFr[Fi].This := JxValAt(S, 1)^; JxFr[Fi].NewT := JxValAt(S, 2)^;
  If (PJxL(C + JK_FL)^ And CF_ARROW) <> 0 Then JxFr[Fi].Flags := JxFr[Fi].Flags Or FR_ARROW;
  JxNFr := Fi + 1;
  JxRestoreFrame := Base;
End;

{ ==================================================================== }
{ Promesses                                                              }
{ ==================================================================== }

Procedure JxJobAdd(J : LongInt);
Var Cap, N, Nw, I : LongInt;
Begin
  Cap := JxValsCap(JxJobs);
  N := JxJobTail - JxJobHead;
  If N + 1 >= Cap Then
  Begin
    Nw := JxValsNew(Cap * 2);
    For I := 0 To N - 1 Do JxValAt(Nw, I)^ := JxValAt(JxJobs, (JxJobHead + I) Mod Cap)^;
    JxJobs := Nw; JxJobHead := 0; JxJobTail := N; Cap := Cap * 2;
  End;
  JxValAt(JxJobs, JxJobTail Mod Cap)^.K := JX_INTERNAL;
  JxValAt(JxJobs, JxJobTail Mod Cap)^.P := J;
  Inc(JxJobTail);
End;

Function JxIsPromise(Var V : TJx) : Boolean;
Begin
  JxIsPromise := (V.K = JX_OBJ) And (JxCls(V.P) = JC_PROMISE);
End;

Function JxPromiseNew(Proto : LongInt) : LongInt;
Var P : LongInt;
Begin
  P := JxObjNew(JC_PROMISE, Proto);
  JxNum(JxSlot(P, 0)^, PS_PENDING);
  JxSlot(P, 2)^.K := JX_INTERNAL; JxSlot(P, 2)^.P := JxValsNew(4);
  JxValAt(JxSlot(P, 2)^.P, 0)^.N := 0;
  JxPromiseNew := P;
End;

{ reaction : VALS [capPromise, capResolve, capReject, onFulfilled, onRejected] }
Procedure JxTriggerReactions(P : LongInt; Rejected : Boolean; Var Arg : TJx);
Var L, N, I, R, J : LongInt;
Begin
  L := JxSlot(P, 2)^.P;
  N := Trunc(JxValAt(L, 0)^.N);
  For I := 0 To N - 1 Do
  Begin
    R := JxValAt(L, 1 + I)^.P;
    J := JxValsNew(4);
    JxNum(JxValAt(J, 0)^, 1);
    JxValAt(J, 1)^.K := JX_INTERNAL; JxValAt(J, 1)^.P := R;
    JxValAt(J, 2)^ := Arg;
    JxBool(JxValAt(J, 3)^, Rejected);
    JxJobAdd(J);
  End;
  JxSlot(P, 2)^.P := JxValsNew(4);
  JxValAt(JxSlot(P, 2)^.P, 0)^.N := 0;
End;

Procedure JxFulfill(P : LongInt; Var V : TJx);
Begin
  If JxSlot(P, 0)^.N <> PS_PENDING Then Exit;
  JxNum(JxSlot(P, 0)^, PS_FULFILLED);
  JxSlot(P, 1)^ := V;
  JxTriggerReactions(P, False, V);
End;

Procedure JxRejectP(P : LongInt; Var V : TJx);
Begin
  If JxSlot(P, 0)^.N <> PS_PENDING Then Exit;
  JxNum(JxSlot(P, 0)^, PS_REJECTED);
  JxSlot(P, 1)^ := V;
  JxTriggerReactions(P, True, V);
End;

{ fonction de resolution d'une promesse (algorithme "resolve") }
Procedure JxResolveP(P : LongInt; Var V : TJx);
Var T, E : TJx; J : LongInt;
Begin
  If (V.K = JX_OBJ) And (V.P = P) Then
  Begin
    JxObjV(E, JxMakeErr(JI_TYPEERR, JxStrP('Chaining cycle detected for promise')));
    JxRejectP(P, E);
    Exit;
  End;
  If V.K <> JX_OBJ Then
  Begin
    JxFulfill(P, V);
    Exit;
  End;
  If Not JxGet(V.P, JxAt[A_THEN], T) Then
  Begin
    E := JxExcV; JxExc := False;
    JxRejectP(P, E);
    Exit;
  End;
  If Not JxIsCallable(T) Then
  Begin
    JxFulfill(P, V);
    Exit;
  End;
  { PromiseResolveThenableJob }
  J := JxValsNew(4);
  JxNum(JxValAt(J, 0)^, 2);
  JxObjV(JxValAt(J, 1)^, P);
  JxValAt(J, 2)^ := V;
  JxValAt(J, 3)^ := T;
  JxJobAdd(J);
End;

{ fonctions resolve / reject liees a P (S2 : promesse, S3 : drapeau partage) }
Procedure JxMakeResolvers(P : LongInt; Var Res, Rej : TJx);
Var F, G, Flag : LongInt;
Begin
  Flag := JxValsNew(1);
  F := JxNewNative(JxNatResolveFn, 0, 1, False);
  JxObjV(JxSlot(F, 1)^, P);
  JxSlot(F, 2)^.K := JX_INTERNAL; JxSlot(F, 2)^.P := Flag;
  G := JxNewNative(JxNatRejectFn, 0, 1, False);
  JxObjV(JxSlot(G, 1)^, P);
  JxSlot(G, 2)^.K := JX_INTERNAL; JxSlot(G, 2)^.P := Flag;
  JxObjV(Res, F); JxObjV(Rej, G);
End;

Procedure NatResolveFn(Argc, Argv : LongInt; Var This_, R : TJx);
Var Flag : LongInt; V : TJx;
Begin
  Flag := JxSlot(JxCurFn, 2)^.P;
  If JxValAt(Flag, 0)^.K <> JX_UNDEF Then Exit;
  JxBool(JxValAt(Flag, 0)^, True);
  If Argc > 0 Then V := PJx(Argv)^ Else JxUndef(V);
  JxResolveP(JxSlot(JxCurFn, 1)^.P, V);
End;

Procedure NatRejectFn(Argc, Argv : LongInt; Var This_, R : TJx);
Var Flag : LongInt; V : TJx;
Begin
  Flag := JxSlot(JxCurFn, 2)^.P;
  If JxValAt(Flag, 0)^.K <> JX_UNDEF Then Exit;
  JxBool(JxValAt(Flag, 0)^, True);
  If Argc > 0 Then V := PJx(Argv)^ Else JxUndef(V);
  JxRejectP(JxSlot(JxCurFn, 1)^.P, V);
End;

{ PerformPromiseThen ; Cap : VALS [promesse, resolve, reject] ou 0 }
Procedure JxPromiseThen(P : LongInt; Var OnF, OnR : TJx; Cap : LongInt);
Var R, L, N, Nw, J : LongInt; St : Double; V : TJx;
Begin
  R := JxValsNew(5);
  If Cap <> 0 Then
  Begin
    JxValAt(R, 0)^ := JxValAt(Cap, 0)^;
    JxValAt(R, 1)^ := JxValAt(Cap, 1)^;
    JxValAt(R, 2)^ := JxValAt(Cap, 2)^;
  End;
  If JxIsCallable(OnF) Then JxValAt(R, 3)^ := OnF;
  If JxIsCallable(OnR) Then JxValAt(R, 4)^ := OnR;
  St := JxSlot(P, 0)^.N;
  If St = PS_PENDING Then
  Begin
    L := JxSlot(P, 2)^.P;
    N := Trunc(JxValAt(L, 0)^.N);
    If N + 1 >= JxValsCap(L) Then
    Begin
      Nw := JxValsNew(JxValsCap(L) * 2);
      JxCopy(L + 8, Nw + 8, JxValsCap(L) * 16);
      L := Nw;
      JxSlot(P, 2)^.P := L;
    End;
    JxValAt(L, 1 + N)^.K := JX_INTERNAL; JxValAt(L, 1 + N)^.P := R;
    JxValAt(L, 0)^.N := N + 1;
  End
  Else
  Begin
    J := JxValsNew(4);
    JxNum(JxValAt(J, 0)^, 1);
    JxValAt(J, 1)^.K := JX_INTERNAL; JxValAt(J, 1)^.P := R;
    JxValAt(J, 2)^ := JxSlot(P, 1)^;
    JxBool(JxValAt(J, 3)^, St = PS_REJECTED);
    JxJobAdd(J);
  End;
  PJxL(P + 36)^ := 1;              { prise en charge (rejets non geres) }
End;

{ execute une tache }
Procedure JxRunJob(J : LongInt);
Var Kind, R : LongInt; H, Arg, X, T, Res, Rej, Und : TJx; Rejected : Boolean; A : Array[0..1] Of TJx;
Begin
  Kind := Trunc(JxValAt(J, 0)^.N);
  JxUndef(Und);
  If Kind = 1 Then
  Begin
    R := JxValAt(J, 1)^.P;
    Arg := JxValAt(J, 2)^;
    Rejected := JxValAt(J, 3)^.N <> 0;
    If Rejected Then H := JxValAt(R, 4)^ Else H := JxValAt(R, 3)^;
    If H.K = JX_UNDEF Then
    Begin
      X := Arg;
    End
    Else
    Begin
      If Not JxCallFn(H, Und, 1, LongInt(@Arg), X) Then
      Begin
        Rejected := True;
        X := JxExcV; JxExc := False;
      End
      Else Rejected := False;
    End;
    { capacite du resultat }
    If JxValAt(R, 0)^.K = JX_UNDEF Then Exit;
    If Rejected Then T := JxValAt(R, 2)^ Else T := JxValAt(R, 1)^;
    JxCallFn(T, Und, 1, LongInt(@X), Res);
    JxExc := False;
  End
  Else If Kind = 2 Then
  Begin
    { thenable.then(resolve, reject) }
    JxMakeResolvers(JxValAt(J, 1)^.P, Res, Rej);
    A[0] := Res; A[1] := Rej;
    T := JxValAt(J, 2)^; H := JxValAt(J, 3)^;
    If Not JxCallFn(H, T, 2, LongInt(@A[0]), X) Then
    Begin
      X := JxExcV; JxExc := False;
      JxCallFn(Rej, Und, 1, LongInt(@X), Res);
      JxExc := False;
    End;
  End
  Else If Kind = 3 Then
  Begin
    { tache generique : fonction et argument }
    H := JxValAt(J, 1)^; Arg := JxValAt(J, 2)^;
    JxCallFn(H, Und, 1, LongInt(@Arg), X);
    JxExc := False;
  End;
End;

{ vide la file des micro-taches }
Procedure JxRunJobs;
Var J, Cap, Cnt : LongInt;
Begin
  Cnt := 0;
  While (JxJobHead < JxJobTail) And Not JxStopReq And Not JxTerm Do
  Begin
    Cap := JxValsCap(JxJobs);
    J := JxValAt(JxJobs, JxJobHead Mod Cap)^.P;
    JxUndef(JxValAt(JxJobs, JxJobHead Mod Cap)^);
    Inc(JxJobHead);
    JxRunJob(J);
    Inc(Cnt);
    If Cnt > 10000000 Then Break;
  End;
  If JxJobHead = JxJobTail Then
  Begin
    JxJobHead := 0; JxJobTail := 0;
  End;
End;

{ PromiseResolve(%Promise%, V) }
Function JxPromiseResolveV(Var V : TJx) : LongInt;
Var C : TJx; P : LongInt;
Begin
  JxPromiseResolveV := 0;
  If JxIsPromise(V) Then
  Begin
    If Not JxGet(V.P, JxAt[A_CONSTRUCTOR], C) Then Exit;
    If (C.K = JX_OBJ) And (C.P = JxIntr[JI_PROMISECTOR]) Then
    Begin
      JxPromiseResolveV := V.P;
      Exit;
    End;
  End;
  P := JxPromiseNew(JxIntr[JI_PROMISEPROTO]);
  JxResolveP(P, V);
  JxPromiseResolveV := P;
End;

{ ==================================================================== }
{ Generateurs et fonctions async                                         }
{ ==================================================================== }

{ GENSTART : True si la trame est suspendue (generateur) }
Function JxGenStart(Fi : LongInt) : Boolean;
Var F, C, G, Pr, Co : LongInt; PV : TJx;
Begin
  JxGenStart := False;
  F := JxFr[Fi].Fn;
  C := JxFr[Fi].Code;
  If (PJxL(C + JK_FL)^ And CF_GEN) <> 0 Then
  Begin
    If (PJxL(C + JK_FL)^ And CF_ASYNC) <> 0 Then Pr := JxIntr[JI_ASYNCGENPROTO] Else Pr := JxIntr[JI_GENPROTO];
    If Not JxGet(F, JxAt[A_PROTOTYPE], PV) Then Exit;
    If PV.K = JX_OBJ Then Pr := PV.P;
    If (PJxL(C + JK_FL)^ And CF_ASYNC) <> 0 Then G := JxObjNew(JC_ASYNCGEN, Pr)
    Else G := JxObjNew(JC_GENERATOR, Pr);
    JxSlot(G, 0)^.K := JX_INTERNAL; JxSlot(G, 0)^.P := JxSaveFrame(Fi);
    JxNum(JxSlot(G, 1)^, GS_START);
    If (PJxL(C + JK_FL)^ And CF_ASYNC) <> 0 Then
    Begin
      { file des requetes }
      JxSlot(G, 2)^.K := JX_INTERNAL; JxSlot(G, 2)^.P := JxValsNew(8);
      JxValAt(JxSlot(G, 2)^.P, 0)^.N := 0;
    End;
    JxObjV(JxV(JxFr[Fi].Bp - 2)^, G);
    JxSp := JxFr[Fi].Bp - 1;
    JxGenStart := True;
    Exit;
  End;
  { async : promesse, execution synchrone jusqu'au premier await }
  Co := JxObjNew(JC_ASYNCFN, 0);
  JxObjV(JxSlot(Co, 2)^, JxPromiseNew(JxIntr[JI_PROMISEPROTO]));
  JxFr[Fi].Gen := Co;
  JxFr[Fi].Flags := JxFr[Fi].Flags Or FR_ASYNC;
End;

Function JxAsyncGenStep(G : LongInt) : Boolean; Forward;
Procedure JxAsyncGenSettle(G : LongInt; Var V : TJx; Done, Rejected : Boolean); Forward;

{ abonnement d'une coroutine a la fin d'une promesse (await) }
Procedure JxAwaitSubscribe(Co : LongInt; Var V : TJx);
Var P, F, G : LongInt; OnF, OnR : TJx;
Begin
  P := JxPromiseResolveV(V);
  If P = 0 Then
  Begin
    { exception dans le constructeur : rejet immediat }
    V := JxExcV; JxExc := False;
    P := JxPromiseNew(JxIntr[JI_PROMISEPROTO]);
    JxRejectP(P, V);
  End;
  F := JxNewNative(JxNatResume, 0, 1, False);
  JxObjV(JxSlot(F, 1)^, Co); JxNum(JxSlot(F, 2)^, GM_NEXT);
  G := JxNewNative(JxNatResume, 0, 1, False);
  JxObjV(JxSlot(G, 1)^, Co); JxNum(JxSlot(G, 2)^, GM_THROW);
  JxObjV(OnF, F); JxObjV(OnR, G);
  JxPromiseThen(P, OnF, OnR, 0);
End;

{ YIELD (0), AWAIT (1), YIELD* (2) : True si la trame est suspendue }
Function JxGenYield(Fi : LongInt; Var V : TJx; Kind : LongInt) : Boolean;
Var G : LongInt;
Begin
  JxGenYield := False;
  G := JxFr[Fi].Gen;
  If G = 0 Then
  Begin
    JxThrowSyntax('yield/await hors d''un generateur');
    Exit;
  End;
  JxSlot(G, 0)^.K := JX_INTERNAL; JxSlot(G, 0)^.P := JxSaveFrame(Fi);
  { reprise brute (yield*) : valeur et mode empiles }
  If Kind = 3 Then JxValAt(JxSlot(G, 0)^.P, 9)^.P := 1 Else JxValAt(JxSlot(G, 0)^.P, 9)^.P := 0;
  If Kind = 4 Then
  Begin
    { pause d'un module apres l'initialisation de son environnement }
    JxV(JxFr[Fi].Bp - 2)^ := JxSlot(G, 2)^;
  End
  Else If Kind = 1 Then
  Begin
    JxAwaitSubscribe(G, V);
    If JxCls(G) = JC_ASYNCFN Then JxV(JxFr[Fi].Bp - 2)^ := JxSlot(G, 2)^
    Else JxUndef(JxV(JxFr[Fi].Bp - 2)^);
  End
  Else If JxCls(G) = JC_ASYNCGEN Then
  Begin
    JxNum(JxSlot(G, 1)^, GS_YIELD);
    JxAsyncGenSettle(G, V, False, False);
    JxUndef(JxV(JxFr[Fi].Bp - 2)^);
  End
  Else
  Begin
    JxNum(JxSlot(G, 1)^, GS_YIELD);
    If Kind = 3 Then JxV(JxFr[Fi].Bp - 2)^ := V
    Else JxObjV(JxV(JxFr[Fi].Bp - 2)^, JxIterResult(V, False));
  End;
  JxSp := JxFr[Fi].Bp - 1;
  JxGenYield := True;
End;

{ fin normale d'une trame generateur / async : V devient le resultat }
Function JxGenReturn(Fi : LongInt; Var V : TJx) : Boolean;
Var G : LongInt;
Begin
  JxGenReturn := True;
  G := JxFr[Fi].Gen;
  If G = 0 Then Exit;
  If JxCls(G) = JC_ASYNCFN Then
  Begin
    JxResolveP(JxSlot(G, 2)^.P, V);
    V := JxSlot(G, 2)^;
  End
  Else If JxCls(G) = JC_ASYNCGEN Then
  Begin
    JxNum(JxSlot(G, 1)^, GS_DONE);
    JxAsyncGenSettle(G, V, True, False);
    JxUndef(V);
  End
  Else
  Begin
    JxNum(JxSlot(G, 1)^, GS_DONE);
    JxSlot(G, 0)^.P := 0;
    JxObjV(V, JxIterResult(V, True));
  End;
End;

{ exception sortant d'une trame generateur / async ; True : absorbee }
Function JxGenThrow(Fi : LongInt; Var R : TJx) : Boolean;
Var G : LongInt; E : TJx;
Begin
  JxGenThrow := False;
  G := JxFr[Fi].Gen;
  If G = 0 Then Exit;
  If JxCls(G) = JC_ASYNCFN Then
  Begin
    E := JxExcV; JxExc := False;
    JxRejectP(JxSlot(G, 2)^.P, E);
    R := JxSlot(G, 2)^;
    JxGenThrow := True;
  End
  Else If JxCls(G) = JC_ASYNCGEN Then
  Begin
    E := JxExcV; JxExc := False;
    JxNum(JxSlot(G, 1)^, GS_DONE);
    JxAsyncGenSettle(G, E, True, True);
    JxUndef(R);
    JxGenThrow := True;
  End
  Else
  Begin
    JxNum(JxSlot(G, 1)^, GS_DONE);
    JxSlot(G, 0)^.P := 0;
  End;
End;

{ reprise d'une coroutine : Mode GM_* ; renvoie le resultat de la trame }
Function JxCoResume(G, Mode : LongInt; Var V, R : TJx; Flags : LongInt) : Boolean;
Var S, Base, Fi : LongInt; Start : Boolean;
Begin
  JxCoResume := False;
  S := JxSlot(G, 0)^.P;
  Start := (JxCls(G) <> JC_ASYNCFN) And (JxSlot(G, 1)^.N = GS_START);
  JxNum(JxSlot(G, 1)^, GS_RUN);
  Base := JxRestoreFrame(S, Flags Or FR_BASE, G);
  If Base < 0 Then Exit;
  Fi := JxNFr - 1;
  If JxValAt(S, 9)^.P = 1 Then
  Begin
    { yield* : le code traite lui-meme le mode }
    JxPush(V);
    JxPushUndef;
    JxNum(JxTop^, Mode);
  End
  Else If Mode = GM_THROW Then JxThrowV(V)
  Else If Mode = GM_RETURN Then
  Begin
    JxPush(V);
    JxFr[Fi].Pc := JxFr[Fi].Mode;
  End
  Else If Not Start Then JxPush(V);
  Inc(JxNatDepth);
  JxRun(Fi);
  Dec(JxNatDepth);
  If Not JxExc Then R := JxV(Base)^;
  JxSp := Base;
  JxCoResume := Not JxExc;
End;

{ next / return / throw d'un generateur }
Function JxGenResume(Var This_ : TJx; Mode : LongInt; Var V, R : TJx) : Boolean;
Var G : LongInt; St : Double;
Begin
  JxGenResume := False;
  If (This_.K <> JX_OBJ) Or (JxCls(This_.P) <> JC_GENERATOR) Then
  Begin
    JxThrowType('next method called on incompatible receiver');
    Exit;
  End;
  G := This_.P;
  St := JxSlot(G, 1)^.N;
  If St = GS_RUN Then
  Begin
    JxThrowType('Generator is already running');
    Exit;
  End;
  If (St = GS_START) And (Mode <> GM_NEXT) Then
  Begin
    JxNum(JxSlot(G, 1)^, GS_DONE);
    St := GS_DONE;
  End;
  If St = GS_DONE Then
  Begin
    If Mode = GM_THROW Then
    Begin
      JxThrowV(V);
      Exit;
    End;
    If Mode = GM_RETURN Then JxObjV(R, JxIterResult(V, True))
    Else JxObjV(R, JxIterResult(JxUndefV, True));
    JxGenResume := True;
    Exit;
  End;
  JxGenResume := JxCoResume(G, Mode, V, R, FR_GEN);
End;

{ reprise d'une fonction async par une reaction de promesse }
Procedure NatResume(Argc, Argv : LongInt; Var This_, R : TJx);
Var G, Mode : LongInt; V, X : TJx;
Begin
  G := JxSlot(JxCurFn, 1)^.P;
  Mode := Trunc(JxSlot(JxCurFn, 2)^.N);
  If Argc > 0 Then V := PJx(Argv)^ Else JxUndef(V);
  If JxCls(G) = JC_ASYNCFN Then JxCoResume(G, Mode, V, X, FR_ASYNC)
  Else
  Begin
    JxCoResume(G, Mode, V, X, FR_GEN);
  End;
  If JxExc And (JxExcV.K = JX_OBJ) Then WriteLn('resume exc ', JxPStr(PJx(JxOwnEnt(JxExcV.P, JxAt[A_MESSAGE]) + 8)^.P));
  JxExc := False;
End;

{ --- generateurs async : file de requetes [promesse, mode, valeur] --- }
Procedure JxAsyncGenSettle(G : LongInt; Var V : TJx; Done, Rejected : Boolean);
Var Q, N, I, P : LongInt; X : TJx;
Begin
  Q := JxSlot(G, 2)^.P;
  N := Trunc(JxValAt(Q, 0)^.N);
  If N = 0 Then Exit;
  P := JxValAt(Q, 1)^.P;
  { retire la premiere requete }
  For I := 1 To N * 3 - 3 Do JxValAt(Q, I)^ := JxValAt(Q, I + 3)^;
  JxValAt(Q, 0)^.N := N - 1;
  If Rejected Then JxRejectP(P, V)
  Else
  Begin
    JxObjV(X, JxIterResult(V, Done));
    JxFulfill(P, X);
  End;
  { requete suivante }
  If N - 1 > 0 Then JxAsyncGenStep(G);
End;

{ traite la requete en tete si le generateur est suspendu }
Function JxAsyncGenStep(G : LongInt) : Boolean;
Var Q, N, Mode : LongInt; St : Double; V, R : TJx;
Begin
  JxAsyncGenStep := True;
  Q := JxSlot(G, 2)^.P;
  N := Trunc(JxValAt(Q, 0)^.N);
  If N = 0 Then Exit;
  St := JxSlot(G, 1)^.N;
  If St = GS_RUN Then Exit;
  Mode := Trunc(JxValAt(Q, 2)^.N);
  V := JxValAt(Q, 3)^;
  If (St = GS_START) And (Mode <> GM_NEXT) Then
  Begin
    JxNum(JxSlot(G, 1)^, GS_DONE);
    St := GS_DONE;
  End;
  If St = GS_DONE Then
  Begin
    If Mode = GM_THROW Then JxAsyncGenSettle(G, V, True, True)
    Else If Mode = GM_RETURN Then JxAsyncGenSettle(G, V, True, False)
    Else JxAsyncGenSettle(G, JxUndefV, True, False);
    Exit;
  End;
  JxCoResume(G, Mode, V, R, FR_GEN);
  JxExc := False;
End;

{ next / return / throw d'un generateur async : promesse }
Function JxAsyncGenEnqueue(Var This_ : TJx; Mode : LongInt; Var V, R : TJx) : Boolean;
Var G, Q, N, Nw, P : LongInt; E : TJx;
Begin
  JxAsyncGenEnqueue := True;
  P := JxPromiseNew(JxIntr[JI_PROMISEPROTO]);
  JxObjV(R, P);
  If (This_.K <> JX_OBJ) Or (JxCls(This_.P) <> JC_ASYNCGEN) Then
  Begin
    JxObjV(E, JxMakeErr(JI_TYPEERR, JxStrP('not an async generator')));
    JxRejectP(P, E);
    Exit;
  End;
  G := This_.P;
  Q := JxSlot(G, 2)^.P;
  N := Trunc(JxValAt(Q, 0)^.N);
  If 1 + (N + 1) * 3 > JxValsCap(Q) Then
  Begin
    Nw := JxValsNew(JxValsCap(Q) * 2 + 3);
    JxCopy(Q + 8, Nw + 8, JxValsCap(Q) * 16);
    Q := Nw;
    JxSlot(G, 2)^.P := Q;
  End;
  JxObjV(JxValAt(Q, 1 + N * 3)^, P);
  JxNum(JxValAt(Q, 2 + N * 3)^, Mode);
  JxValAt(Q, 3 + N * 3)^ := V;
  JxValAt(Q, 0)^.N := N + 1;
  If N = 0 Then JxAsyncGenStep(G);
End;

Procedure JxGenInit;
Begin
  JxJobs := JxValsNew(64); JxJobHead := 0; JxJobTail := 0;
  JxRoot(LongInt(@JxJobs), 1, 1);
  JxNatResume := JxNatReg(NatResume);
  JxNatResolveFn := JxNatReg(NatResolveFn);
  JxNatRejectFn := JxNatReg(NatRejectFn);
End;
