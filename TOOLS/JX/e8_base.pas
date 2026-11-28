{ ==================================================================== }
{ Moteur Jx : bibliotheque standard - base (Object, Function, Error,    }
{ Symbol, Boolean, fonctions globales)                                  }
{ ==================================================================== }

Type
  TJxPrintHook = Procedure(S : LongInt);

Var
  JxPrintHook : TJxPrintHook;
  JxSymRegistry : LongInt;         { Symbol.for : objet cle -> symbole }

Function JxArg(Argc, Argv, I : LongInt) : PJx;
Begin
  If I < Argc Then JxArg := PJx(Argv + I * 16) Else JxArg := @JxUndefV;
End;

{ methode native sur O : nom, numero, longueur }
Function JxDefMethodK(O, Key, Id, Len : LongInt) : LongInt;
Var F : LongInt; V : TJx;
Begin
  F := JxNewNative(Id, Key, Len, False);
  JxObjV(V, F);
  JxDefData(O, Key, V, JP_WC);
  JxDefMethodK := F;
End;

Function JxDefMethod(O : LongInt; Name : String; P : TJxNat; Len : LongInt) : LongInt;
Begin
  JxDefMethod := JxDefMethodK(O, JxAtomP(Name), JxNatReg(P), Len);
End;

Function JxDefMethodS(O, Sym : LongInt; P : TJxNat; Len : LongInt) : LongInt;
Begin
  JxDefMethodS := JxDefMethodK(O, Sym, JxNatReg(P), Len);
End;

Function JxNewGetter(Key : LongInt; P : TJxNat) : LongInt;
Var F : LongInt;
Begin
  F := JxNewNative(JxNatReg(P), 0, 0, False);
  JxSetFnName(F, Key, 'get');
  JxNewGetter := F;
End;

Function JxNewSetter(Key : LongInt; P : TJxNat) : LongInt;
Var F : LongInt;
Begin
  F := JxNewNative(JxNatReg(P), 0, 1, False);
  JxSetFnName(F, Key, 'set');
  JxNewSetter := F;
End;

Procedure JxDefGetter(O : LongInt; Name : String; P : TJxNat);
Var K : LongInt;
Begin
  K := JxAtomP(Name);
  JxDefAcc(O, K, JxNewGetter(K, P), 0, JP_C);
End;

Procedure JxDefGetterK(O, K : LongInt; P : TJxNat);
Begin
  JxDefAcc(O, K, JxNewGetter(K, P), 0, JP_C);
End;

{ constructeur natif : prototype non ecrivable, constructor sur le prototype }
Function JxMakeCtor(Name : String; P : TJxNat; Len, Proto : LongInt) : LongInt;
Var F : LongInt;
Begin
  F := JxNewNative(JxNatReg(P), JxAtomP(Name), Len, True);
  If Proto <> 0 Then
  Begin
    JxDefObj(F, JxAt[A_PROTOTYPE], Proto, 0);
    JxDefObj(Proto, JxAt[A_CONSTRUCTOR], F, JP_WC);
  End;
  JxMakeCtor := F;
End;

Procedure JxDefGlobal(Name : String; O : LongInt);
Begin
  JxDefObj(JxGlobal, JxAtomP(Name), O, JP_WC);
End;

Function JxThisObj(Var T : TJx; Var O : LongInt) : Boolean;
Begin
  JxThisObj := JxToObj(T, O);
End;

{ --- descripteurs <-> objets --- }
Function JxFromDesc(Var D : TJxDesc) : LongInt;
Var O : LongInt; B : TJx;
Begin
  O := JxNewObject;
  If (D.Fl And (JD_GET Or JD_SET)) <> 0 Then
  Begin
    JxCreateData(O, JxAt[A_GET], D.G);
    JxCreateData(O, JxAt[A_SET], D.S);
  End
  Else
  Begin
    JxCreateData(O, JxAt[A_VALUE], D.V);
    JxBool(B, (D.A And JP_W) <> 0);
    JxCreateData(O, JxAt[A_WRITABLE], B);
  End;
  JxBool(B, (D.A And JP_E) <> 0);
  JxCreateData(O, JxAt[A_ENUMERABLE], B);
  JxBool(B, (D.A And JP_C) <> 0);
  JxCreateData(O, JxAt[A_CONFIGURABLE], B);
  JxFromDesc := O;
End;

{ ToPropertyDescriptor }
Function JxToDesc(Var V : TJx; Var D : TJxDesc) : Boolean;
Var O : LongInt; X : TJx;
Function JxDescField(K : LongInt; Var R : TJx) : Boolean;
Begin
  JxDescField := False;
  If JxHasProp(O, K) Then
  Begin
    If JxGet(O, K, R) Then JxDescField := True;
  End;
End;
Begin
  JxToDesc := False;
  JxDescClear(D);
  If V.K <> JX_OBJ Then
  Begin
    JxThrowType('Property description must be an object');
    Exit;
  End;
  O := V.P;
  If JxDescField(JxAt[A_ENUMERABLE], X) Then
  Begin
    D.Fl := D.Fl Or JD_E;
    If JxToBool(X) Then D.A := D.A Or JP_E;
  End;
  If JxExc Then Exit;
  If JxDescField(JxAt[A_CONFIGURABLE], X) Then
  Begin
    D.Fl := D.Fl Or JD_C;
    If JxToBool(X) Then D.A := D.A Or JP_C;
  End;
  If JxExc Then Exit;
  If JxDescField(JxAt[A_VALUE], X) Then
  Begin
    D.Fl := D.Fl Or JD_VALUE;
    D.V := X;
  End;
  If JxExc Then Exit;
  If JxDescField(JxAt[A_WRITABLE], X) Then
  Begin
    D.Fl := D.Fl Or JD_W;
    If JxToBool(X) Then D.A := D.A Or JP_W;
  End;
  If JxExc Then Exit;
  If JxDescField(JxAt[A_GET], X) Then
  Begin
    If Not JxIsCallable(X) And (X.K <> JX_UNDEF) Then
    Begin
      JxThrowType('Getter must be a function');
      Exit;
    End;
    D.Fl := D.Fl Or JD_GET;
    D.G := X;
  End;
  If JxExc Then Exit;
  If JxDescField(JxAt[A_SET], X) Then
  Begin
    If Not JxIsCallable(X) And (X.K <> JX_UNDEF) Then
    Begin
      JxThrowType('Setter must be a function');
      Exit;
    End;
    D.Fl := D.Fl Or JD_SET;
    D.S := X;
  End;
  If JxExc Then Exit;
  If ((D.Fl And (JD_GET Or JD_SET)) <> 0) And ((D.Fl And (JD_VALUE Or JD_W)) <> 0) Then
  Begin
    JxThrowType('Invalid property descriptor. Cannot both specify accessors and a value or writable attribute');
    Exit;
  End;
  JxToDesc := True;
End;

{ ==================================================================== }
{ Object                                                                 }
{ ==================================================================== }

Procedure NatObjectCtor(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : LongInt; V : PJx;
Begin
  If (JxNewTgt.K = JX_OBJ) And (JxNewTgt.P <> JxCurFn) Then
  Begin
    O := JxCreateFromCtor(JxNewTgt, JC_OBJECT, JI_OBJPROTO);
    If O <> 0 Then JxObjV(R, O);
    Exit;
  End;
  V := JxArg(Argc, Argv, 0);
  If (V^.K = JX_UNDEF) Or (V^.K = JX_NULL) Then JxObjV(R, JxNewObject)
  Else If JxToObj(V^, O) Then JxObjV(R, O);
End;

Procedure NatObjGetProto(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, P : LongInt;
Begin
  If Not JxToObj(JxArg(Argc, Argv, 0)^, O) Then Exit;
  P := JxGetProtoOf(O);
  If JxExc Then Exit;
  If P = 0 Then JxNull(R) Else JxObjV(R, P);
End;

Procedure NatObjSetProto(Argc, Argv : LongInt; Var This_, R : TJx);
Var V, P : PJx;
Begin
  V := JxArg(Argc, Argv, 0); P := JxArg(Argc, Argv, 1);
  If (V^.K = JX_UNDEF) Or (V^.K = JX_NULL) Then
  Begin
    JxThrowType('Object.setPrototypeOf called on null or undefined');
    Exit;
  End;
  If (P^.K <> JX_OBJ) And (P^.K <> JX_NULL) Then
  Begin
    JxThrowType('Object prototype may only be an Object or null');
    Exit;
  End;
  R := V^;
  If V^.K <> JX_OBJ Then Exit;
  If P^.K = JX_NULL Then
  Begin
    If Not JxSetProtoOf(V^.P, 0) And Not JxExc Then JxThrowType('Cannot set prototype');
  End
  Else If Not JxSetProtoOf(V^.P, P^.P) And Not JxExc Then
    JxThrowType('Cyclic __proto__ value or object not extensible');
End;

{ ObjectDefineProperties }
Function JxDefineProps(O : LongInt; Var Props : TJx) : Boolean;
Var P, Keys, I, N, K : LongInt; D : TJxDesc; Ds : LongInt; V : TJx; Dd : TJxDesc;
    KL : LongInt;
Begin
  JxDefineProps := False;
  If Not JxToObj(Props, P) Then Exit;
  Keys := JxOwnKeys(P);
  If JxExc Then Exit;
  N := JxValsCap(Keys);
  Ds := JxValsNew(N * 4);
  KL := JxValsNew(N);
  K := 0;
  For I := 0 To N - 1 Do
  Begin
    If Not JxGetOwn(P, JxValAt(Keys, I)^.P, Dd) Then
    Begin
      If JxExc Then Exit;
      Continue;
    End;
    If (Dd.A And JP_E) = 0 Then Continue;
    If Not JxGet(P, JxValAt(Keys, I)^.P, V) Then Exit;
    If Not JxToDesc(V, D) Then Exit;
    { conservation du descripteur : 4 valeurs }
    JxNum(JxValAt(Ds, K * 4)^, D.Fl + D.A * 256);
    JxValAt(Ds, K * 4 + 1)^ := D.V;
    JxValAt(Ds, K * 4 + 2)^ := D.G;
    JxValAt(Ds, K * 4 + 3)^ := D.S;
    JxValAt(KL, K)^ := JxValAt(Keys, I)^;
    Inc(K);
  End;
  For I := 0 To K - 1 Do
  Begin
    D.Fl := Trunc(JxValAt(Ds, I * 4)^.N) And 255;
    D.A := Trunc(JxValAt(Ds, I * 4)^.N) Shr 8;
    D.V := JxValAt(Ds, I * 4 + 1)^; D.G := JxValAt(Ds, I * 4 + 2)^; D.S := JxValAt(Ds, I * 4 + 3)^;
    If Not JxDefineOrThrow(O, JxValAt(KL, I)^.P, D) Then Exit;
  End;
  JxDefineProps := True;
End;

Procedure NatObjCreate2(Argc, Argv : LongInt; Var This_, R : TJx);
Var P, Pr : PJx; O : LongInt;
Begin
  P := JxArg(Argc, Argv, 0);
  If P^.K = JX_OBJ Then O := JxObjNew(JC_OBJECT, P^.P)
  Else If P^.K = JX_NULL Then O := JxObjNew(JC_OBJECT, 0)
  Else
  Begin
    JxThrowType('Object prototype may only be an Object or null');
    Exit;
  End;
  Pr := JxArg(Argc, Argv, 1);
  If Pr^.K <> JX_UNDEF Then
    If Not JxDefineProps(O, Pr^) Then Exit;
  JxObjV(R, O);
End;

Procedure NatObjDefProp(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : PJx; K : LongInt; D : TJxDesc;
Begin
  O := JxArg(Argc, Argv, 0);
  If O^.K <> JX_OBJ Then
  Begin
    JxThrowType('Object.defineProperty called on non-object');
    Exit;
  End;
  If Not JxToKey(JxArg(Argc, Argv, 1)^, K) Then Exit;
  If Not JxToDesc(JxArg(Argc, Argv, 2)^, D) Then Exit;
  If Not JxDefineOrThrow(O^.P, K, D) Then Exit;
  R := O^;
End;

Procedure NatObjDefProps(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : PJx;
Begin
  O := JxArg(Argc, Argv, 0);
  If O^.K <> JX_OBJ Then
  Begin
    JxThrowType('Object.defineProperties called on non-object');
    Exit;
  End;
  If JxDefineProps(O^.P, JxArg(Argc, Argv, 1)^) Then R := O^;
End;

Procedure NatObjGOPD(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, K : LongInt; D : TJxDesc;
Begin
  If Not JxToObj(JxArg(Argc, Argv, 0)^, O) Then Exit;
  If Not JxToKey(JxArg(Argc, Argv, 1)^, K) Then Exit;
  If JxGetOwn(O, K, D) Then JxObjV(R, JxFromDesc(D));
End;

Procedure NatObjGOPDs(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, Keys, I, Res : LongInt; D : TJxDesc; V : TJx;
Begin
  If Not JxToObj(JxArg(Argc, Argv, 0)^, O) Then Exit;
  Keys := JxOwnKeys(O);
  If JxExc Then Exit;
  Res := JxNewObject;
  For I := 0 To JxValsCap(Keys) - 1 Do
  Begin
    If JxGetOwn(O, JxValAt(Keys, I)^.P, D) Then
    Begin
      JxObjV(V, JxFromDesc(D));
      JxCreateData(Res, JxValAt(Keys, I)^.P, V);
    End;
    If JxExc Then Exit;
  End;
  JxObjV(R, Res);
End;

{ liste de cles -> tableau ; Kind : 0 chaines, 1 symboles }
Function JxKeysArray(Keys, Kind : LongInt) : LongInt;
Var A, I : LongInt;
Begin
  A := JxNewArray(0);
  For I := 0 To JxValsCap(Keys) - 1 Do
    If ((Kind = 0) And (JxValAt(Keys, I)^.K = JX_STR)) Or ((Kind = 1) And (JxValAt(Keys, I)^.K = JX_SYM)) Then
      JxArrPush(A, JxValAt(Keys, I)^);
  JxKeysArray := A;
End;

Procedure NatObjGOPN(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, Keys : LongInt;
Begin
  If Not JxToObj(JxArg(Argc, Argv, 0)^, O) Then Exit;
  Keys := JxOwnKeys(O);
  If Not JxExc Then JxObjV(R, JxKeysArray(Keys, 0));
End;

Procedure NatObjGOPS(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, Keys : LongInt;
Begin
  If Not JxToObj(JxArg(Argc, Argv, 0)^, O) Then Exit;
  Keys := JxOwnKeys(O);
  If Not JxExc Then JxObjV(R, JxKeysArray(Keys, 1));
End;

{ EnumerableOwnProperties : Kind 0 cles, 1 valeurs, 2 entrees }
Function JxEnumOwn(O, Kind : LongInt; Var R : TJx) : Boolean;
Var Keys, I, A, E, K : LongInt; D : TJxDesc; V, KV : TJx;
Begin
  JxEnumOwn := False;
  Keys := JxOwnKeys(O);
  If JxExc Then Exit;
  A := JxNewArray(0);
  For I := 0 To JxValsCap(Keys) - 1 Do
  Begin
    If JxValAt(Keys, I)^.K <> JX_STR Then Continue;
    K := JxValAt(Keys, I)^.P;
    If Not JxGetOwn(O, K, D) Then
    Begin
      If JxExc Then Exit;
      Continue;
    End;
    If (D.A And JP_E) = 0 Then Continue;
    If Kind = 0 Then JxArrPush(A, JxValAt(Keys, I)^)
    Else
    Begin
      If Not JxGet(O, K, V) Then Exit;
      If Kind = 1 Then JxArrPush(A, V)
      Else
      Begin
        E := JxNewArray(0);
        KV := JxValAt(Keys, I)^;
        JxArrPush(E, KV); JxArrPush(E, V);
        JxObjV(KV, E);
        JxArrPush(A, KV);
      End;
    End;
  End;
  JxObjV(R, A);
  JxEnumOwn := True;
End;

Procedure NatObjKeys(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : LongInt;
Begin
  If JxToObj(JxArg(Argc, Argv, 0)^, O) Then JxEnumOwn(O, 0, R);
End;

Procedure NatObjValues(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : LongInt;
Begin
  If JxToObj(JxArg(Argc, Argv, 0)^, O) Then JxEnumOwn(O, 1, R);
End;

Procedure NatObjEntries(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : LongInt;
Begin
  If JxToObj(JxArg(Argc, Argv, 0)^, O) Then JxEnumOwn(O, 2, R);
End;

Procedure NatObjAssign(Argc, Argv : LongInt; Var This_, R : TJx);
Var T, S, Keys, I, J, K : LongInt; D : TJxDesc; V : TJx; X : PJx;
Begin
  If Not JxToObj(JxArg(Argc, Argv, 0)^, T) Then Exit;
  For J := 1 To Argc - 1 Do
  Begin
    X := JxArg(Argc, Argv, J);
    If (X^.K = JX_UNDEF) Or (X^.K = JX_NULL) Then Continue;
    If Not JxToObj(X^, S) Then Exit;
    Keys := JxOwnKeys(S);
    If JxExc Then Exit;
    For I := 0 To JxValsCap(Keys) - 1 Do
    Begin
      K := JxValAt(Keys, I)^.P;
      If Not JxGetOwn(S, K, D) Then
      Begin
        If JxExc Then Exit;
        Continue;
      End;
      If (D.A And JP_E) = 0 Then Continue;
      If Not JxGet(S, K, V) Then Exit;
      If Not JxSetOrThrow(T, K, V) Then Exit;
    End;
  End;
  JxObjV(R, T);
End;

{ SetIntegrityLevel : Frozen ou scelle }
Function JxSetIntegrity(O : LongInt; Frozen : Boolean) : Boolean;
Var Keys, I : LongInt; D, Cur : TJxDesc;
Begin
  JxSetIntegrity := False;
  If Not JxPreventExt(O) Then
  Begin
    If Not JxExc Then JxThrowType('Cannot prevent extensions');
    Exit;
  End;
  If JxCls(O) = JC_ARRAY Then JxArrSlow(O);
  Keys := JxOwnKeys(O);
  If JxExc Then Exit;
  For I := 0 To JxValsCap(Keys) - 1 Do
  Begin
    JxDescClear(D);
    If Frozen Then
    Begin
      If Not JxGetOwn(O, JxValAt(Keys, I)^.P, Cur) Then
      Begin
        If JxExc Then Exit;
        Continue;
      End;
      If (Cur.Fl And JD_GET) <> 0 Then D.Fl := JD_C
      Else D.Fl := JD_C Or JD_W;
    End
    Else D.Fl := JD_C;
    D.A := 0;
    If Not JxDefineOrThrow(O, JxValAt(Keys, I)^.P, D) Then Exit;
  End;
  JxSetIntegrity := True;
End;

Function JxTestIntegrity(O : LongInt; Frozen : Boolean) : Boolean;
Var Keys, I : LongInt; D : TJxDesc;
Begin
  JxTestIntegrity := False;
  If JxIsExtensible(O) Then Exit;
  If JxExc Then Exit;
  Keys := JxOwnKeys(O);
  If JxExc Then Exit;
  For I := 0 To JxValsCap(Keys) - 1 Do
    If JxGetOwn(O, JxValAt(Keys, I)^.P, D) Then
    Begin
      If (D.A And JP_C) <> 0 Then Exit;
      If Frozen And ((D.Fl And JD_GET) = 0) And ((D.A And JP_W) <> 0) Then Exit;
    End
    Else If JxExc Then Exit;
  JxTestIntegrity := True;
End;

Procedure NatObjFreeze(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  R := JxArg(Argc, Argv, 0)^;
  If R.K = JX_OBJ Then JxSetIntegrity(R.P, True);
End;

Procedure NatObjSeal(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  R := JxArg(Argc, Argv, 0)^;
  If R.K = JX_OBJ Then JxSetIntegrity(R.P, False);
End;

Procedure NatObjPrevent(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  R := JxArg(Argc, Argv, 0)^;
  If R.K = JX_OBJ Then
    If Not JxPreventExt(R.P) And Not JxExc Then JxThrowType('Cannot prevent extensions');
End;

Procedure NatObjIsFrozen(Argc, Argv : LongInt; Var This_, R : TJx);
Var V : PJx;
Begin
  V := JxArg(Argc, Argv, 0);
  If V^.K <> JX_OBJ Then JxBool(R, True) Else JxBool(R, JxTestIntegrity(V^.P, True));
End;

Procedure NatObjIsSealed(Argc, Argv : LongInt; Var This_, R : TJx);
Var V : PJx;
Begin
  V := JxArg(Argc, Argv, 0);
  If V^.K <> JX_OBJ Then JxBool(R, True) Else JxBool(R, JxTestIntegrity(V^.P, False));
End;

Procedure NatObjIsExt(Argc, Argv : LongInt; Var This_, R : TJx);
Var V : PJx;
Begin
  V := JxArg(Argc, Argv, 0);
  If V^.K <> JX_OBJ Then JxBool(R, False) Else JxBool(R, JxIsExtensible(V^.P));
End;

Procedure NatObjIs(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxBool(R, JxSameValue(JxArg(Argc, Argv, 0)^, JxArg(Argc, Argv, 1)^));
End;

Procedure NatObjHasOwn(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, K : LongInt;
Begin
  If Not JxToObj(JxArg(Argc, Argv, 0)^, O) Then Exit;
  If Not JxToKey(JxArg(Argc, Argv, 1)^, K) Then Exit;
  JxBool(R, JxHasOwn(O, K));
End;

Procedure NatObjFromEntries(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : LongInt; It, Nx, E, K, V : TJx; Done : Boolean; Key : LongInt;
Begin
  If (JxArg(Argc, Argv, 0)^.K = JX_UNDEF) Or (JxArg(Argc, Argv, 0)^.K = JX_NULL) Then
  Begin
    JxThrowType('Object.fromEntries requires an iterable');
    Exit;
  End;
  O := JxNewObject;
  If Not JxGetIterator(JxArg(Argc, Argv, 0)^, It, Nx) Then Exit;
  Repeat
    If Not JxIterStep(It, Nx, Done, E) Then Exit;
    If Done Then Break;
    If E.K <> JX_OBJ Then
    Begin
      JxThrowType('Iterator value is not an entry object');
      JxIterClose(It, True);
      Exit;
    End;
    If Not JxGetIdx(E.P, 0, K) Or Not JxGetIdx(E.P, 1, V) Or Not JxToKey(K, Key) Then
    Begin
      JxIterClose(It, True);
      Exit;
    End;
    JxCreateData(O, Key, V);
  Until False;
  JxObjV(R, O);
End;

{ Object.prototype }
Procedure NatObjProtoHasOwn(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, K : LongInt;
Begin
  If Not JxToKey(JxArg(Argc, Argv, 0)^, K) Then Exit;
  If Not JxToObj(This_, O) Then Exit;
  JxBool(R, JxHasOwn(O, K));
End;

Procedure NatObjProtoIsProtoOf(Argc, Argv : LongInt; Var This_, R : TJx);
Var V : PJx; O, P : LongInt;
Begin
  V := JxArg(Argc, Argv, 0);
  JxBool(R, False);
  If V^.K <> JX_OBJ Then Exit;
  If Not JxToObj(This_, O) Then Exit;
  P := V^.P;
  Repeat
    P := JxGetProtoOf(P);
    If JxExc Then Exit;
    If P = 0 Then Exit;
    If P = O Then
    Begin
      JxBool(R, True);
      Exit;
    End;
  Until False;
End;

Procedure NatObjProtoPropEnum(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, K : LongInt; D : TJxDesc;
Begin
  If Not JxToKey(JxArg(Argc, Argv, 0)^, K) Then Exit;
  If Not JxToObj(This_, O) Then Exit;
  If JxGetOwn(O, K, D) Then JxBool(R, (D.A And JP_E) <> 0) Else JxBool(R, False);
End;

Function JxBuiltinTag(O : LongInt) : String;
Begin
  Case JxCls(O) Of
    JC_ARRAY : JxBuiltinTag := 'Array';
    JC_FUNCTION, JC_NATIVE, JC_BOUND : JxBuiltinTag := 'Function';
    JC_ERROR : JxBuiltinTag := 'Error';
    JC_BOOLEAN : JxBuiltinTag := 'Boolean';
    JC_NUMBER : JxBuiltinTag := 'Number';
    JC_STRING : JxBuiltinTag := 'String';
    JC_DATE : JxBuiltinTag := 'Date';
    JC_REGEXP : JxBuiltinTag := 'RegExp';
    JC_ARGUMENTS : JxBuiltinTag := 'Arguments';
    JC_PROXY :
      If (PJxL(O + JO_FL)^ And JF_CALL) <> 0 Then JxBuiltinTag := 'Function'
      Else JxBuiltinTag := 'Object';
  Else
    JxBuiltinTag := 'Object';
  End;
End;

Procedure NatObjProtoToString(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : LongInt; T : TJx; S : String;
Begin
  If This_.K = JX_UNDEF Then
  Begin
    JxStrV(R, JxStrP('[object Undefined]'));
    Exit;
  End;
  If This_.K = JX_NULL Then
  Begin
    JxStrV(R, JxStrP('[object Null]'));
    Exit;
  End;
  If Not JxToObj(This_, O) Then Exit;
  If JxIsArrayO(O) Then S := 'Array' Else S := JxBuiltinTag(O);
  If JxExc Then Exit;
  If Not JxGet(O, JxWks[JW_TOSTRINGTAG], T) Then Exit;
  If T.K = JX_STR Then
    JxStrV(R, JxCat3(JxStrP('[object '), T.P, JxStrP(']')))
  Else JxStrV(R, JxStrP('[object ' + S + ']'));
End;

Procedure NatObjProtoToLocale(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxInvoke(This_, JxAt[A_TOSTRING], 0, 0, R);
End;

Procedure NatObjProtoValueOf(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : LongInt;
Begin
  If JxToObj(This_, O) Then JxObjV(R, O);
End;

Procedure NatObjProtoGetProto(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, P : LongInt;
Begin
  If Not JxToObj(This_, O) Then Exit;
  P := JxGetProtoOf(O);
  If JxExc Then Exit;
  If P = 0 Then JxNull(R) Else JxObjV(R, P);
End;

Procedure NatObjProtoSetProto(Argc, Argv : LongInt; Var This_, R : TJx);
Var P : PJx;
Begin
  If (This_.K = JX_UNDEF) Or (This_.K = JX_NULL) Then
  Begin
    JxThrowType('Object.prototype.__proto__ called on null or undefined');
    Exit;
  End;
  P := JxArg(Argc, Argv, 0);
  If ((P^.K <> JX_OBJ) And (P^.K <> JX_NULL)) Or (This_.K <> JX_OBJ) Then Exit;
  If P^.K = JX_NULL Then
  Begin
    If Not JxSetProtoOf(This_.P, 0) And Not JxExc Then JxThrowType('Object.prototype.__proto__ setter failed');
  End
  Else If Not JxSetProtoOf(This_.P, P^.P) And Not JxExc Then
    JxThrowType('Cyclic __proto__ value');
End;

Procedure NatObjDefineGetter(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, K : LongInt; D : TJxDesc; F : PJx;
Begin
  If Not JxToObj(This_, O) Then Exit;
  F := JxArg(Argc, Argv, 1);
  If Not JxIsCallable(F^) Then
  Begin
    JxThrowType('Object.prototype.__defineGetter__: Expecting function');
    Exit;
  End;
  If Not JxToKey(JxArg(Argc, Argv, 0)^, K) Then Exit;
  JxDescClear(D);
  D.Fl := JD_GET Or JD_E Or JD_C; D.A := JP_E Or JP_C; D.G := F^;
  JxDefineOrThrow(O, K, D);
End;

Procedure NatObjDefineSetter(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, K : LongInt; D : TJxDesc; F : PJx;
Begin
  If Not JxToObj(This_, O) Then Exit;
  F := JxArg(Argc, Argv, 1);
  If Not JxIsCallable(F^) Then
  Begin
    JxThrowType('Object.prototype.__defineSetter__: Expecting function');
    Exit;
  End;
  If Not JxToKey(JxArg(Argc, Argv, 0)^, K) Then Exit;
  JxDescClear(D);
  D.Fl := JD_SET Or JD_E Or JD_C; D.A := JP_E Or JP_C; D.S := F^;
  JxDefineOrThrow(O, K, D);
End;

Procedure LookupAcc(Argc, Argv : LongInt; Var This_, R : TJx; Setter : Boolean);
Var O, K : LongInt; D : TJxDesc;
Begin
  If Not JxToObj(This_, O) Then Exit;
  If Not JxToKey(JxArg(Argc, Argv, 0)^, K) Then Exit;
  While O <> 0 Do
  Begin
    If JxGetOwn(O, K, D) Then
    Begin
      If (D.Fl And JD_GET) <> 0 Then
      Begin
        If Setter Then R := D.S Else R := D.G;
      End;
      Exit;
    End;
    If JxExc Then Exit;
    O := JxGetProtoOf(O);
    If JxExc Then Exit;
  End;
End;

Procedure NatObjLookupGetter(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  LookupAcc(Argc, Argv, This_, R, False);
End;

Procedure NatObjLookupSetter(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  LookupAcc(Argc, Argv, This_, R, True);
End;

{ ==================================================================== }
{ Function                                                               }
{ ==================================================================== }

Procedure NatFuncProto(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
End;

Procedure NatFuncCall(Argc, Argv : LongInt; Var This_, R : TJx);
Var T : TJx;
Begin
  If Not JxIsCallable(This_) Then
  Begin
    JxThrowType('Function.prototype.call called on non-callable');
    Exit;
  End;
  T := JxArg(Argc, Argv, 0)^;
  If Argc > 1 Then JxCallFn(This_, T, Argc - 1, Argv + 16, R)
  Else JxCallFn(This_, T, 0, 0, R);
End;

Procedure NatFuncApply(Argc, Argv : LongInt; Var This_, R : TJx);
Var T : TJx; A : PJx; L : LongInt;
Begin
  If Not JxIsCallable(This_) Then
  Begin
    JxThrowType('Function.prototype.apply was called on non-callable');
    Exit;
  End;
  T := JxArg(Argc, Argv, 0)^;
  A := JxArg(Argc, Argv, 1);
  If (A^.K = JX_UNDEF) Or (A^.K = JX_NULL) Then
  Begin
    JxCallFn(This_, T, 0, 0, R);
    Exit;
  End;
  If Not JxListFromArrayLike(A^, L) Then Exit;
  JxCallFn(This_, T, JxValsCap(L), L + 8, R);
End;

Procedure NatFuncBind(Argc, Argv : LongInt; Var This_, R : TJx);
Var F, L, I : LongInt; Len, D : Double; V, N : TJx; Fl : LongInt; HasLen : Boolean; Nm : LongInt;
Begin
  If Not JxIsCallable(This_) Then
  Begin
    JxThrowType('Bind must be called on a function');
    Exit;
  End;
  F := JxObjNew(JC_BOUND, JxGetProtoOf(This_.P));
  If JxExc Then Exit;
  Fl := JF_EXT Or JF_CALL;
  If (PJxL(This_.P + JO_FL)^ And JF_CTOR) <> 0 Then Fl := Fl Or JF_CTOR;
  PJxL(F + JO_FL)^ := Fl;
  JxSlot(F, 0)^ := This_;
  JxSlot(F, 1)^ := JxArg(Argc, Argv, 0)^;
  If Argc > 1 Then L := JxValsNew(Argc - 1) Else L := JxValsNew(0);
  For I := 1 To Argc - 1 Do JxValAt(L, I - 1)^ := PJx(Argv + I * 16)^;
  JxSlot(F, 2)^.K := JX_INTERNAL; JxSlot(F, 2)^.P := L;
  { length et name }
  Len := 0;
  HasLen := JxHasOwn(This_.P, JxAt[A_LENGTH]);
  If JxExc Then Exit;
  If HasLen Then
  Begin
    If Not JxGet(This_.P, JxAt[A_LENGTH], V) Then Exit;
    If V.K = JX_NUM Then
    Begin
      If Not JxIsFinite(V.N) Then
      Begin
        If V.N > 0 Then Len := V.N Else Len := 0;
      End
      Else
      Begin
        D := JxTrunc(V.N) - (Argc - 1);
        If (Argc = 0) Then D := JxTrunc(V.N);
        If D > 0 Then Len := D;
        If D = 0 Then Len := 0;
      End;
    End;
  End;
  JxDefNum(F, JxAt[A_LENGTH], Len, JP_C);
  If Not JxGet(This_.P, JxAt[A_NAME], N) Then Exit;
  If N.K = JX_STR Then Nm := N.P Else Nm := JxAt[A_EMPTY];
  JxDefStr(F, JxAt[A_NAME], JxConcat(JxStrP('bound '), Nm), JP_C);
  JxObjV(R, F);
End;

Procedure NatFuncToString(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, C, S, A, B : LongInt; N : TJx;
Begin
  If Not JxIsCallable(This_) Then
  Begin
    JxThrowType('Function.prototype.toString requires that ''this'' be a Function');
    Exit;
  End;
  O := This_.P;
  If JxCls(O) = JC_FUNCTION Then
  Begin
    C := JxSlot(O, 0)^.P;
    S := PJxL(C + JK_SRC)^;
    A := PJxL(C + JK_SRCST)^; B := PJxL(C + JK_SRCEN)^;
    If (S <> 0) And (B > A) Then
    Begin
      JxStrV(R, JxSubStr(S, A, B - A));
      Exit;
    End;
  End;
  N.K := JX_UNDEF;
  JxGet(O, JxAt[A_NAME], N);
  JxExc := False;
  If N.K = JX_STR Then
    JxStrV(R, JxCat3(JxStrP('function '), N.P, JxStrP('() { [native code] }')))
  Else JxStrV(R, JxStrP('function () { [native code] }'));
End;

Procedure NatFuncHasInstance(Argc, Argv : LongInt; Var This_, R : TJx);
Var B : Boolean;
Begin
  If JxOrdHasInstance(This_, JxArg(Argc, Argv, 0)^, B) Then JxBool(R, B);
End;

{ Function(p1, ..., body) : Kind 0 normale, 1 generateur, 2 async, 3 async gen }
Procedure JxDynamicFunction(Argc, Argv, Kind : LongInt; Var R : TJx);
Var P, Body, S, Code, I, Pr : LongInt; V : TJx; Pre : String;
Begin
  P := JxAt[A_EMPTY];
  For I := 0 To Argc - 2 Do
  Begin
    If Not JxToStr(PJx(Argv + I * 16)^, S) Then Exit;
    If I > 0 Then P := JxConcat(P, JxStrP(','));
    P := JxConcat(P, S);
  End;
  If Argc > 0 Then
  Begin
    If Not JxToStr(PJx(Argv + (Argc - 1) * 16)^, Body) Then Exit;
  End
  Else Body := JxAt[A_EMPTY];
  Case Kind Of
    1 : Pre := '(function* anonymous(';
    2 : Pre := '(async function anonymous(';
    3 : Pre := '(async function* anonymous(';
  Else
    Pre := '(function anonymous(';
  End;
  S := JxCat3(JxStrP(Pre), P, JxStrP(#10') {'#10));
  S := JxCat3(S, Body, JxStrP(#10'})'));
  { verification : le corps et les parametres ne doivent pas se refermer }
  If Not JxCompile(S, SC_SCRIPT, False, Code) Then Exit;
  If Not JxRunCode(Code, V) Then Exit;
  { prototype depuis new.target }
  If (JxNewTgt.K = JX_OBJ) And (V.K = JX_OBJ) Then
  Begin
    Case Kind Of
      1 : Pr := JI_GENFUNCPROTO;
      2 : Pr := JI_ASYNCFUNCPROTO;
      3 : Pr := JI_ASYNCGENFUNCPROTO;
    Else
      Pr := JI_FUNCPROTO;
    End;
    Pr := JxProtoFromCtor(JxNewTgt, Pr);
    If JxExc Then Exit;
    PJxL(V.P + JO_PROTO)^ := Pr;
  End;
  R := V;
End;

Procedure NatFunctionCtor(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxDynamicFunction(Argc, Argv, 0, R);
End;

Procedure NatGenFunctionCtor(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxDynamicFunction(Argc, Argv, 1, R);
End;

Procedure NatAsyncFunctionCtor(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxDynamicFunction(Argc, Argv, 2, R);
End;

Procedure NatAsyncGenFunctionCtor(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxDynamicFunction(Argc, Argv, 3, R);
End;

Procedure NatThrower(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxThrowType('''caller'', ''callee'', and ''arguments'' properties may not be accessed on strict mode functions or the arguments objects for calls to them');
End;

{ ==================================================================== }
{ Error                                                                  }
{ ==================================================================== }

Function JxErrProtoOf(F : LongInt) : LongInt;
Var I : LongInt;
Begin
  JxErrProtoOf := JI_ERRPROTO;
  For I := JI_ERRPROTO To JI_AGGERR Do
    If JxIntr[I] <> 0 Then
      If (JxOwnEnt(F, JxAt[A_PROTOTYPE]) <> 0) And
         (PJx(JxOwnEnt(F, JxAt[A_PROTOTYPE]) + 8)^.P = JxIntr[I]) Then JxErrProtoOf := I;
End;

{ InstallErrorCause }
Function JxErrCause(O : LongInt; Var Opt : TJx) : Boolean;
Var V : TJx;
Begin
  JxErrCause := True;
  If Opt.K = JX_OBJ Then
    If JxHasProp(Opt.P, JxAt[A_CAUSE]) Then
    Begin
      JxErrCause := False;
      If Not JxGet(Opt.P, JxAt[A_CAUSE], V) Then Exit;
      JxDefData(O, JxAt[A_CAUSE], V, JP_WC);
      JxErrCause := True;
    End;
  If JxExc Then JxErrCause := False;
End;

Procedure NatErrorCtor(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, PI, S : LongInt; NT : TJx; M : PJx;
Begin
  PI := JxErrProtoOf(JxCurFn);
  If JxNewTgt.K = JX_OBJ Then NT := JxNewTgt Else JxObjV(NT, JxCurFn);
  O := JxCreateFromCtor(NT, JC_ERROR, PI);
  If JxExc Then Exit;
  M := JxArg(Argc, Argv, 0);
  If M^.K <> JX_UNDEF Then
  Begin
    If Not JxToStr(M^, S) Then Exit;
    JxDefStr(O, JxAt[A_MESSAGE], S, JP_WC);
  End;
  If Not JxErrCause(O, JxArg(Argc, Argv, 1)^) Then Exit;
  JxObjV(R, O);
End;

Procedure NatAggErrorCtor(Argc, Argv : LongInt; Var This_, R : TJx);
Var O, S, A : LongInt; NT, It, Nx, X : TJx; M : PJx; Done : Boolean;
Begin
  If JxNewTgt.K = JX_OBJ Then NT := JxNewTgt Else JxObjV(NT, JxCurFn);
  O := JxCreateFromCtor(NT, JC_ERROR, JI_AGGERR);
  If JxExc Then Exit;
  M := JxArg(Argc, Argv, 1);
  If M^.K <> JX_UNDEF Then
  Begin
    If Not JxToStr(M^, S) Then Exit;
    JxDefStr(O, JxAt[A_MESSAGE], S, JP_WC);
  End;
  If Not JxErrCause(O, JxArg(Argc, Argv, 2)^) Then Exit;
  A := JxNewArray(0);
  If Not JxGetIterator(JxArg(Argc, Argv, 0)^, It, Nx) Then Exit;
  Repeat
    If Not JxIterStep(It, Nx, Done, X) Then Exit;
    If Done Then Break;
    JxArrPush(A, X);
  Until False;
  JxDefObj(O, JxAt[A_ERRORS], A, JP_WC);
  JxObjV(R, O);
End;

Procedure NatErrorToString(Argc, Argv : LongInt; Var This_, R : TJx);
Var N, M : TJx; Ns, Ms : LongInt;
Begin
  If This_.K <> JX_OBJ Then
  Begin
    JxThrowType('Error.prototype.toString requires that ''this'' be an Object');
    Exit;
  End;
  If Not JxGet(This_.P, JxAt[A_NAME], N) Then Exit;
  If N.K = JX_UNDEF Then Ns := JxStrP('Error')
  Else If Not JxToStr(N, Ns) Then Exit;
  If Not JxGet(This_.P, JxAt[A_MESSAGE], M) Then Exit;
  If M.K = JX_UNDEF Then Ms := JxAt[A_EMPTY]
  Else If Not JxToStr(M, Ms) Then Exit;
  If JxSLen(Ns) = 0 Then JxStrV(R, Ms)
  Else If JxSLen(Ms) = 0 Then JxStrV(R, Ns)
  Else JxStrV(R, JxCat3(Ns, JxStrP(': '), Ms));
End;

{ ==================================================================== }
{ Symbol, Boolean                                                        }
{ ==================================================================== }

Procedure NatSymbolCtor(Argc, Argv : LongInt; Var This_, R : TJx);
Var D, S : LongInt; V : PJx;
Begin
  If JxNewTgt.K <> JX_UNDEF Then
  Begin
    JxThrowType('Symbol is not a constructor');
    Exit;
  End;
  V := JxArg(Argc, Argv, 0);
  D := 0;
  If V^.K <> JX_UNDEF Then
    If Not JxToStr(V^, D) Then Exit;
  S := JxSymNew(D);
  R.K := JX_SYM; R.P := S; R.N := 0;
End;

Function JxThisSymbol(Var T : TJx; Var S : LongInt) : Boolean;
Begin
  JxThisSymbol := True;
  If T.K = JX_SYM Then S := T.P
  Else If (T.K = JX_OBJ) And (JxCls(T.P) = JC_SYMBOL) Then S := JxSlot(T.P, 0)^.P
  Else
  Begin
    JxThrowType('Symbol.prototype method called on incompatible receiver');
    JxThisSymbol := False;
  End;
End;

Procedure NatSymToString(Argc, Argv : LongInt; Var This_, R : TJx);
Var S, D : LongInt;
Begin
  If Not JxThisSymbol(This_, S) Then Exit;
  D := PJxL(S + 4)^;
  If D = 0 Then D := JxAt[A_EMPTY];
  JxStrV(R, JxCat3(JxStrP('Symbol('), D, JxStrP(')')));
End;

Procedure NatSymValueOf(Argc, Argv : LongInt; Var This_, R : TJx);
Var S : LongInt;
Begin
  If Not JxThisSymbol(This_, S) Then Exit;
  R.K := JX_SYM; R.P := S;
End;

Procedure NatSymDesc(Argc, Argv : LongInt; Var This_, R : TJx);
Var S : LongInt;
Begin
  If Not JxThisSymbol(This_, S) Then Exit;
  If PJxL(S + 4)^ <> 0 Then JxStrV(R, PJxL(S + 4)^);
End;

Procedure NatSymFor(Argc, Argv : LongInt; Var This_, R : TJx);
Var S, K, E : LongInt; V : TJx;
Begin
  If Not JxToStr(JxArg(Argc, Argv, 0)^, S) Then Exit;
  K := JxAtom(S);
  E := JxOwnEnt(JxSymRegistry, K);
  If E <> 0 Then
  Begin
    R := PJx(E + 8)^;
    Exit;
  End;
  V.K := JX_SYM; V.N := 0; V.P := JxSymNew(K);
  PJxL(V.P + 8)^ := 1;
  JxPropAdd(JxSymRegistry, K, JP_WEC, V);
  R := V;
End;

Procedure NatSymKeyFor(Argc, Argv : LongInt; Var This_, R : TJx);
Var V : PJx;
Begin
  V := JxArg(Argc, Argv, 0);
  If V^.K <> JX_SYM Then
  Begin
    JxThrowType('Symbol.keyFor: argument is not a symbol');
    Exit;
  End;
  If (PJxL(V^.P + 8)^ And 1) <> 0 Then JxStrV(R, PJxL(V^.P + 4)^);
End;

Procedure NatBooleanCtor(Argc, Argv : LongInt; Var This_, R : TJx);
Var B : TJx; O : LongInt;
Begin
  JxBool(B, JxToBool(JxArg(Argc, Argv, 0)^));
  If JxNewTgt.K = JX_UNDEF Then
  Begin
    R := B;
    Exit;
  End;
  O := JxCreateFromCtor(JxNewTgt, JC_BOOLEAN, JI_BOOLPROTO);
  If JxExc Then Exit;
  JxSlot(O, 0)^ := B;
  JxObjV(R, O);
End;

Function JxThisBool(Var T : TJx; Var B : Boolean) : Boolean;
Begin
  JxThisBool := True;
  If T.K = JX_BOOL Then B := T.N <> 0
  Else If (T.K = JX_OBJ) And (JxCls(T.P) = JC_BOOLEAN) Then B := JxSlot(T.P, 0)^.N <> 0
  Else
  Begin
    JxThrowType('Boolean.prototype method called on incompatible receiver');
    JxThisBool := False;
  End;
End;

Procedure NatBoolToString(Argc, Argv : LongInt; Var This_, R : TJx);
Var B : Boolean;
Begin
  If JxThisBool(This_, B) Then
    If B Then JxStrV(R, JxAt[A_TRUE]) Else JxStrV(R, JxAt[A_FALSE]);
End;

Procedure NatBoolValueOf(Argc, Argv : LongInt; Var This_, R : TJx);
Var B : Boolean;
Begin
  If JxThisBool(This_, B) Then JxBool(R, B);
End;

{ ==================================================================== }
{ Fonctions globales                                                     }
{ ==================================================================== }

Procedure NatPrint(Argc, Argv : LongInt; Var This_, R : TJx);
Var I, S, A : LongInt;
Begin
  A := JxAt[A_EMPTY];
  For I := 0 To Argc - 1 Do
  Begin
    If Not JxToStr(PJx(Argv + I * 16)^, S) Then Exit;
    If I > 0 Then A := JxConcat(A, JxStrP(' '));
    A := JxConcat(A, S);
  End;
  JxPrintHook(A);
End;

Procedure NatEval(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxIndirectEval(JxArg(Argc, Argv, 0)^, R);
End;

Procedure NatIsNaN(Argc, Argv : LongInt; Var This_, R : TJx);
Var D : Double;
Begin
  If JxToNum(JxArg(Argc, Argv, 0)^, D) Then JxBool(R, JxIsNaN(D));
End;

Procedure NatIsFinite(Argc, Argv : LongInt; Var This_, R : TJx);
Var D : Double;
Begin
  If JxToNum(JxArg(Argc, Argv, 0)^, D) Then JxBool(R, JxIsFinite(D));
End;

Procedure NatParseFloat(Argc, Argv : LongInt; Var This_, R : TJx);
Var S, I0, I, N, C, Best : LongInt; D : Double; Neg : Boolean;
Begin
  If Not JxToStr(JxArg(Argc, Argv, 0)^, S) Then Exit;
  N := JxSLen(S);
  I0 := 0;
  While (I0 < N) And JxIsWs(JxSCh(S, I0)) Do Inc(I0);
  Neg := False;
  I := I0;
  If (I < N) And ((JxSCh(S, I) = 43) Or (JxSCh(S, I) = 45)) Then
  Begin
    Neg := JxSCh(S, I) = 45;
    Inc(I);
  End;
  If (I + 8 <= N) And JxStrEqP(JxSubStr(S, I, 8), 'Infinity') Then
  Begin
    JxNum(R, JxInf(Neg));
    Exit;
  End;
  { plus long prefixe decimal valide }
  Best := -1;
  C := I;
  While (C < N) And (JxSCh(S, C) >= 48) And (JxSCh(S, C) <= 57) Do Inc(C);
  If C > I Then Best := C;
  If (C < N) And (JxSCh(S, C) = 46) Then
  Begin
    Inc(C);
    While (C < N) And (JxSCh(S, C) >= 48) And (JxSCh(S, C) <= 57) Do Inc(C);
    If (C > I + 1) Or (Best >= 0) Then Best := C;
  End;
  If (Best >= 0) And (C < N) And ((JxSCh(S, C) = 101) Or (JxSCh(S, C) = 69)) Then
  Begin
    Inc(C);
    If (C < N) And ((JxSCh(S, C) = 43) Or (JxSCh(S, C) = 45)) Then Inc(C);
    If (C < N) And (JxSCh(S, C) >= 48) And (JxSCh(S, C) <= 57) Then
    Begin
      While (C < N) And (JxSCh(S, C) >= 48) And (JxSCh(S, C) <= 57) Do Inc(C);
      Best := C;
    End;
  End;
  If Best < 0 Then
  Begin
    JxNum(R, JxNaN);
    Exit;
  End;
  If Not JxDecParse(S, I, Best, D) Then D := JxNaN;
  If Neg Then D := -D;
  JxNum(R, D);
End;

Procedure NatParseInt(Argc, Argv : LongInt; Var This_, R : TJx);
Var S, I, N, Rad, C, V, St : LongInt; D : Double; Neg, Strip : Boolean; Ri : LongInt;
Begin
  If Not JxToStr(JxArg(Argc, Argv, 0)^, S) Then Exit;
  If Not JxToI32(JxArg(Argc, Argv, 1)^, Rad) Then Exit;
  N := JxSLen(S);
  I := 0;
  While (I < N) And JxIsWs(JxSCh(S, I)) Do Inc(I);
  Neg := False;
  If (I < N) And ((JxSCh(S, I) = 43) Or (JxSCh(S, I) = 45)) Then
  Begin
    Neg := JxSCh(S, I) = 45;
    Inc(I);
  End;
  Strip := True;
  If Rad <> 0 Then
  Begin
    If (Rad < 2) Or (Rad > 36) Then
    Begin
      JxNum(R, JxNaN);
      Exit;
    End;
    If Rad <> 16 Then Strip := False;
  End
  Else Rad := 10;
  If Strip And (I + 1 < N) And (JxSCh(S, I) = 48) And ((JxSCh(S, I + 1) Or 32) = 120) Then
  Begin
    I := I + 2;
    Rad := 16;
  End;
  St := I;
  While I < N Do
  Begin
    C := JxSCh(S, I);
    If (C >= 48) And (C <= 57) Then V := C - 48
    Else If ((C Or 32) >= 97) And ((C Or 32) <= 122) Then V := (C Or 32) - 87
    Else Break;
    If V >= Rad Then Break;
    Inc(I);
  End;
  If I = St Then
  Begin
    JxNum(R, JxNaN);
    Exit;
  End;
  If Rad = 10 Then
  Begin
    If Not JxDecParse(S, St, I, D) Then D := JxNaN;
  End
  Else If (Rad = 2) Or (Rad = 4) Or (Rad = 8) Or (Rad = 16) Or (Rad = 32) Then
  Begin
    Ri := 0;
    While (1 Shl (Ri + 1)) <= Rad Do Inc(Ri);
    D := JxPow2Radix(S, St, I, Ri);
  End
  Else
  Begin
    D := 0;
    For C := St To I - 1 Do
    Begin
      V := JxSCh(S, C);
      If V <= 57 Then V := V - 48 Else V := (V Or 32) - 87;
      D := D * Rad + V;
    End;
  End;
  If Neg Then D := -D;
  JxNum(R, D);
End;

{ --- URI --- }
Function JxUriReserved(C : LongInt; Component : Boolean) : Boolean;
Begin
  JxUriReserved := False;
  If (C >= 97) And (C <= 122) Then Exit;
  If (C >= 65) And (C <= 90) Then Exit;
  If (C >= 48) And (C <= 57) Then Exit;
  If (C = 45) Or (C = 95) Or (C = 46) Or (C = 33) Or (C = 126) Or (C = 42) Or (C = 39) Or (C = 40) Or (C = 41) Then Exit;
  If Not Component Then
    If (C = 59) Or (C = 47) Or (C = 63) Or (C = 58) Or (C = 64) Or (C = 38) Or (C = 61) Or (C = 43) Or
       (C = 36) Or (C = 44) Or (C = 35) Then Exit;
  JxUriReserved := True;
End;

Procedure JxUriEncode(Argc, Argv : LongInt; Var R : TJx; Component : Boolean);
Var S, I, N, C, D, Cp, J, K : LongInt; B : Array[0..3] Of LongInt; Hex : String;
Begin
  If Not JxToStr(JxArg(Argc, Argv, 0)^, S) Then Exit;
  Hex := '0123456789ABCDEF';
  N := JxSLen(S);
  LxBufReset;
  I := 0;
  While I < N Do
  Begin
    C := JxSCh(S, I);
    If Not JxUriReserved(C, Component) Then
    Begin
      LxBufAdd(C);
      Inc(I);
      Continue;
    End;
    If (C >= $DC00) And (C <= $DFFF) Then
    Begin
      JxThrowErr(JI_URIERR, 'URI malformed');
      Exit;
    End;
    If (C >= $D800) And (C <= $DBFF) Then
    Begin
      If I + 1 >= N Then
      Begin
        JxThrowErr(JI_URIERR, 'URI malformed');
        Exit;
      End;
      D := JxSCh(S, I + 1);
      If (D < $DC00) Or (D > $DFFF) Then
      Begin
        JxThrowErr(JI_URIERR, 'URI malformed');
        Exit;
      End;
      Cp := $10000 + ((C - $D800) Shl 10) + (D - $DC00);
      I := I + 2;
    End
    Else
    Begin
      Cp := C;
      Inc(I);
    End;
    If Cp < $80 Then
    Begin
      B[0] := Cp; K := 1;
    End
    Else If Cp < $800 Then
    Begin
      B[0] := $C0 Or (Cp Shr 6); B[1] := $80 Or (Cp And $3F); K := 2;
    End
    Else If Cp < $10000 Then
    Begin
      B[0] := $E0 Or (Cp Shr 12); B[1] := $80 Or ((Cp Shr 6) And $3F); B[2] := $80 Or (Cp And $3F); K := 3;
    End
    Else
    Begin
      B[0] := $F0 Or (Cp Shr 18); B[1] := $80 Or ((Cp Shr 12) And $3F);
      B[2] := $80 Or ((Cp Shr 6) And $3F); B[3] := $80 Or (Cp And $3F); K := 4;
    End;
    For J := 0 To K - 1 Do
    Begin
      LxBufAdd(37);
      LxBufAdd(Ord(Hex[1 + (B[J] Shr 4)]));
      LxBufAdd(Ord(Hex[1 + (B[J] And 15)]));
    End;
  End;
  JxStrV(R, LxBufStr);
End;

Procedure NatEncodeURI(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxUriEncode(Argc, Argv, R, False);
End;

Procedure NatEncodeURIComp(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxUriEncode(Argc, Argv, R, True);
End;

Procedure JxUriDecode(Argc, Argv : LongInt; Var R : TJx; Component : Boolean);
Var S, I, N, C, B, K, J, Cp, Min, X, St : LongInt;
Function JxUriHexAt(P : LongInt) : LongInt;
Var H, L : LongInt;
Begin
  JxUriHexAt := -1;
  If (P + 2 >= N + 1) Or (JxSCh(S, P) <> 37) Then Exit;
  If P + 2 >= N Then Exit;
  H := LxHexVal(JxSCh(S, P + 1)); L := LxHexVal(JxSCh(S, P + 2));
  If (H < 0) Or (L < 0) Then Exit;
  JxUriHexAt := H * 16 + L;
End;
Begin
  If Not JxToStr(JxArg(Argc, Argv, 0)^, S) Then Exit;
  N := JxSLen(S);
  LxBufReset;
  I := 0;
  While I < N Do
  Begin
    C := JxSCh(S, I);
    If C <> 37 Then
    Begin
      LxBufAdd(C);
      Inc(I);
      Continue;
    End;
    St := I;
    B := JxUriHexAt(I);
    If B < 0 Then
    Begin
      JxThrowErr(JI_URIERR, 'URI malformed');
      Exit;
    End;
    I := I + 3;
    If B < $80 Then
    Begin
      { caracteres reserves gardes sous forme %XX (decodeURI) }
      If Not Component And Not JxUriReserved(B, False) And (B <> 37) And
         ((B = 59) Or (B = 47) Or (B = 63) Or (B = 58) Or (B = 64) Or (B = 38) Or (B = 61) Or
          (B = 43) Or (B = 36) Or (B = 44) Or (B = 35)) Then
      Begin
        For J := St To I - 1 Do LxBufAdd(JxSCh(S, J));
      End
      Else LxBufAdd(B);
      Continue;
    End;
    If (B And $E0) = $C0 Then
    Begin
      K := 2; Cp := B And $1F; Min := $80;
    End
    Else If (B And $F0) = $E0 Then
    Begin
      K := 3; Cp := B And $0F; Min := $800;
    End
    Else If (B And $F8) = $F0 Then
    Begin
      K := 4; Cp := B And $07; Min := $10000;
    End
    Else
    Begin
      JxThrowErr(JI_URIERR, 'URI malformed');
      Exit;
    End;
    For J := 1 To K - 1 Do
    Begin
      X := JxUriHexAt(I);
      If (X < 0) Or ((X And $C0) <> $80) Then
      Begin
        JxThrowErr(JI_URIERR, 'URI malformed');
        Exit;
      End;
      Cp := (Cp Shl 6) Or (X And $3F);
      I := I + 3;
    End;
    If (Cp < Min) Or (Cp > $10FFFF) Or ((Cp >= $D800) And (Cp <= $DFFF)) Then
    Begin
      JxThrowErr(JI_URIERR, 'URI malformed');
      Exit;
    End;
    LxBufAddCp(Cp);
  End;
  JxStrV(R, LxBufStr);
End;

Procedure NatDecodeURI(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxUriDecode(Argc, Argv, R, False);
End;

Procedure NatDecodeURIComp(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxUriDecode(Argc, Argv, R, True);
End;

Procedure NatEscape(Argc, Argv : LongInt; Var This_, R : TJx);
Var S, I, C : LongInt; Hex : String;
Begin
  If Not JxToStr(JxArg(Argc, Argv, 0)^, S) Then Exit;
  Hex := '0123456789ABCDEF';
  LxBufReset;
  For I := 0 To JxSLen(S) - 1 Do
  Begin
    C := JxSCh(S, I);
    If ((C >= 65) And (C <= 90)) Or ((C >= 97) And (C <= 122)) Or ((C >= 48) And (C <= 57)) Or
       (C = 64) Or (C = 42) Or (C = 95) Or (C = 43) Or (C = 45) Or (C = 46) Or (C = 47) Then LxBufAdd(C)
    Else If C < 256 Then
    Begin
      LxBufAdd(37); LxBufAdd(Ord(Hex[1 + (C Shr 4)])); LxBufAdd(Ord(Hex[1 + (C And 15)]));
    End
    Else
    Begin
      LxBufAdd(37); LxBufAdd(117);
      LxBufAdd(Ord(Hex[1 + (C Shr 12)])); LxBufAdd(Ord(Hex[1 + ((C Shr 8) And 15)]));
      LxBufAdd(Ord(Hex[1 + ((C Shr 4) And 15)])); LxBufAdd(Ord(Hex[1 + (C And 15)]));
    End;
  End;
  JxStrV(R, LxBufStr);
End;

Procedure NatUnescape(Argc, Argv : LongInt; Var This_, R : TJx);
Var S, I, N, C, A, B, D, E : LongInt;
Begin
  If Not JxToStr(JxArg(Argc, Argv, 0)^, S) Then Exit;
  N := JxSLen(S);
  LxBufReset;
  I := 0;
  While I < N Do
  Begin
    C := JxSCh(S, I);
    If C = 37 Then
    Begin
      If (I + 5 < N + 0) And (JxSCh(S, I + 1) = 117) Then
      Begin
        A := LxHexVal(JxSCh(S, I + 2)); B := LxHexVal(JxSCh(S, I + 3));
        D := LxHexVal(JxSCh(S, I + 4)); E := LxHexVal(JxSCh(S, I + 5));
        If (A >= 0) And (B >= 0) And (D >= 0) And (E >= 0) Then
        Begin
          LxBufAdd((A Shl 12) Or (B Shl 8) Or (D Shl 4) Or E);
          I := I + 6;
          Continue;
        End;
      End;
      If I + 2 < N Then
      Begin
        A := LxHexVal(JxSCh(S, I + 1)); B := LxHexVal(JxSCh(S, I + 2));
        If (A >= 0) And (B >= 0) Then
        Begin
          LxBufAdd(A * 16 + B);
          I := I + 3;
          Continue;
        End;
      End;
    End;
    LxBufAdd(C);
    Inc(I);
  End;
  JxStrV(R, LxBufStr);
End;

{ ==================================================================== }
{ Initialisation du domaine (realm)                                      }
{ ==================================================================== }

Procedure JxInitErrors;
Var Ep, F, P, I, ErrCtor : LongInt;
Procedure JxNatErrDef(Idx : LongInt; Name : String);
Var C, Pr : LongInt;
Begin
  Pr := JxObjNew(JC_OBJECT, Ep);
  JxIntr[Idx] := Pr;
  C := JxMakeCtor(Name, NatErrorCtor, 1, Pr);
  PJxL(C + JO_PROTO)^ := ErrCtor;
  JxDefStr(Pr, JxAt[A_NAME], JxAtomP(Name), JP_WC);
  JxDefStr(Pr, JxAt[A_MESSAGE], JxAt[A_EMPTY], JP_WC);
  JxDefGlobal(Name, C);
End;
Begin
  Ep := JxObjNew(JC_OBJECT, JxIntr[JI_OBJPROTO]);
  JxIntr[JI_ERRPROTO] := Ep;
  ErrCtor := JxMakeCtor('Error', NatErrorCtor, 1, Ep);
  JxIntr[JI_ERRCTOR] := ErrCtor;
  JxDefStr(Ep, JxAt[A_NAME], JxAtomP('Error'), JP_WC);
  JxDefStr(Ep, JxAt[A_MESSAGE], JxAt[A_EMPTY], JP_WC);
  JxDefMethod(Ep, 'toString', NatErrorToString, 0);
  JxDefGlobal('Error', ErrCtor);
  JxNatErrDef(JI_TYPEERR, 'TypeError');
  JxNatErrDef(JI_RANGEERR, 'RangeError');
  JxNatErrDef(JI_REFERR, 'ReferenceError');
  JxNatErrDef(JI_SYNTAXERR, 'SyntaxError');
  JxNatErrDef(JI_EVALERR, 'EvalError');
  JxNatErrDef(JI_URIERR, 'URIError');
  { AggregateError }
  P := JxObjNew(JC_OBJECT, Ep);
  JxIntr[JI_AGGERR] := P;
  F := JxMakeCtor('AggregateError', NatAggErrorCtor, 2, P);
  PJxL(F + JO_PROTO)^ := ErrCtor;
  JxDefStr(P, JxAt[A_NAME], JxAtomP('AggregateError'), JP_WC);
  JxDefStr(P, JxAt[A_MESSAGE], JxAt[A_EMPTY], JP_WC);
  JxDefGlobal('AggregateError', F);
End;

Procedure JxInitBase;
Var Op, Fp, G, F, P, I, S : LongInt; V : TJx;
Begin
  Op := JxObjNew(JC_OBJECT, 0);
  JxIntr[JI_OBJPROTO] := Op;
  Fp := JxObjNew(JC_NATIVE, Op);
  PJxL(Fp + JO_FL)^ := JF_EXT Or JF_CALL;
  JxIntr[JI_FUNCPROTO] := Fp;
  JxNum(JxSlot(Fp, 0)^, JxNatReg(NatFuncProto));
  JxDefNum(Fp, JxAt[A_LENGTH], 0, JP_C);
  JxDefStr(Fp, JxAt[A_NAME], JxAt[A_EMPTY], JP_C);
  { objet global }
  G := JxObjNew(JC_GLOBAL, Op);
  JxIntr[JI_GLOBAL] := G;
  JxIntr[JI_GLOBALLEX] := JxObjNew(JC_OBJECT, 0);
  JxSymRegistry := JxObjNew(JC_OBJECT, 0);
  JxRoot(LongInt(@JxSymRegistry), 1, 1);
  JxIntr[JI_ARRPROTO] := JxNewArray(0);
  PJxL(JxIntr[JI_ARRPROTO] + JO_PROTO)^ := Op;
  { %ThrowTypeError% }
  F := JxNewNative(JxNatReg(NatThrower), 0, 0, False);
  JxDefData(F, JxAt[A_NAME], JxUndefV, 0);
  JxDefStr(F, JxAt[A_NAME], JxAt[A_EMPTY], 0);
  JxDefNum(F, JxAt[A_LENGTH], 0, 0);
  PJxL(F + JO_FL)^ := PJxL(F + JO_FL)^ And Not JF_EXT;
  JxIntr[JI_THROWER] := F;
  JxDefAcc(Fp, JxAt[A_CALLER], F, F, JP_C);
  JxDefAcc(Fp, JxAt[A_ARGUMENTS], F, F, JP_C);
  { Object }
  F := JxMakeCtor('Object', NatObjectCtor, 1, Op);
  JxIntr[JI_OBJECTCTOR] := F;
  JxDefMethod(F, 'getPrototypeOf', NatObjGetProto, 1);
  JxDefMethod(F, 'setPrototypeOf', NatObjSetProto, 2);
  JxDefMethod(F, 'create', NatObjCreate2, 2);
  JxDefMethod(F, 'defineProperty', NatObjDefProp, 3);
  JxDefMethod(F, 'defineProperties', NatObjDefProps, 2);
  JxDefMethod(F, 'getOwnPropertyDescriptor', NatObjGOPD, 2);
  JxDefMethod(F, 'getOwnPropertyDescriptors', NatObjGOPDs, 1);
  JxDefMethod(F, 'getOwnPropertyNames', NatObjGOPN, 1);
  JxDefMethod(F, 'getOwnPropertySymbols', NatObjGOPS, 1);
  JxDefMethod(F, 'keys', NatObjKeys, 1);
  JxDefMethod(F, 'values', NatObjValues, 1);
  JxDefMethod(F, 'entries', NatObjEntries, 1);
  JxDefMethod(F, 'assign', NatObjAssign, 2);
  JxDefMethod(F, 'freeze', NatObjFreeze, 1);
  JxDefMethod(F, 'seal', NatObjSeal, 1);
  JxDefMethod(F, 'preventExtensions', NatObjPrevent, 1);
  JxDefMethod(F, 'isFrozen', NatObjIsFrozen, 1);
  JxDefMethod(F, 'isSealed', NatObjIsSealed, 1);
  JxDefMethod(F, 'isExtensible', NatObjIsExt, 1);
  JxDefMethod(F, 'is', NatObjIs, 2);
  JxDefMethod(F, 'hasOwn', NatObjHasOwn, 2);
  JxDefMethod(F, 'fromEntries', NatObjFromEntries, 1);
  JxDefGlobal('Object', F);
  JxDefMethod(Op, 'hasOwnProperty', NatObjProtoHasOwn, 1);
  JxDefMethod(Op, 'isPrototypeOf', NatObjProtoIsProtoOf, 1);
  JxDefMethod(Op, 'propertyIsEnumerable', NatObjProtoPropEnum, 1);
  JxDefMethod(Op, 'toString', NatObjProtoToString, 0);
  JxDefMethod(Op, 'toLocaleString', NatObjProtoToLocale, 0);
  JxDefMethod(Op, 'valueOf', NatObjProtoValueOf, 0);
  JxDefMethod(Op, '__defineGetter__', NatObjDefineGetter, 2);
  JxDefMethod(Op, '__defineSetter__', NatObjDefineSetter, 2);
  JxDefMethod(Op, '__lookupGetter__', NatObjLookupGetter, 1);
  JxDefMethod(Op, '__lookupSetter__', NatObjLookupSetter, 1);
  JxDefAcc(Op, JxAt[A_PROTO], JxNewGetter(JxAt[A_PROTO], NatObjProtoGetProto),
           JxNewSetter(JxAt[A_PROTO], NatObjProtoSetProto), JP_C);
  { Function }
  F := JxMakeCtor('Function', NatFunctionCtor, 1, Fp);
  JxIntr[JI_FUNCCTOR] := F;
  JxDefGlobal('Function', F);
  JxDefMethod(Fp, 'call', NatFuncCall, 1);
  JxDefMethod(Fp, 'apply', NatFuncApply, 2);
  JxDefMethod(Fp, 'bind', NatFuncBind, 1);
  JxDefMethod(Fp, 'toString', NatFuncToString, 0);
  F := JxDefMethodS(Fp, JxWks[JW_HASINSTANCE], NatFuncHasInstance, 1);
  PJxL(JxOwnEnt(Fp, JxWks[JW_HASINSTANCE]) + 4)^ := 0;
  JxInitErrors;
  { Symbol }
  P := JxObjNew(JC_OBJECT, Op);
  JxIntr[JI_SYMPROTO] := P;
  F := JxMakeCtor('Symbol', NatSymbolCtor, 0, P);
  JxIntr[JI_SYMCTOR] := F;
  For I := 0 To JW_N - 1 Do
  Begin
    S := PJxL(JxWks[I] + 4)^;
    V.K := JX_SYM; V.N := 0; V.P := JxWks[I];
    JxDefData(F, JxAtom(JxSubStr(S, 7, JxSLen(S) - 7)), V, 0);
  End;
  JxDefMethod(F, 'for', NatSymFor, 1);
  JxDefMethod(F, 'keyFor', NatSymKeyFor, 1);
  JxDefMethod(P, 'toString', NatSymToString, 0);
  JxDefMethod(P, 'valueOf', NatSymValueOf, 0);
  JxDefGetter(P, 'description', NatSymDesc);
  JxDefMethodS(P, JxWks[JW_TOPRIMITIVE], NatSymValueOf, 1);
  PJxL(JxOwnEnt(P, JxWks[JW_TOPRIMITIVE]) + 4)^ := JP_C;
  JxDefStr(P, JxWks[JW_TOSTRINGTAG], JxAtomP('Symbol'), JP_C);
  JxDefObj(JxGlobal, JxAtomP('Symbol'), JxIntr[JI_SYMCTOR], JP_WC);
  { Boolean }
  P := JxObjNew(JC_BOOLEAN, Op);
  JxBool(JxSlot(P, 0)^, False);
  JxIntr[JI_BOOLPROTO] := P;
  F := JxMakeCtor('Boolean', NatBooleanCtor, 1, P);
  JxIntr[JI_BOOLCTOR] := F;
  JxDefMethod(P, 'toString', NatBoolToString, 0);
  JxDefMethod(P, 'valueOf', NatBoolValueOf, 0);
  JxDefGlobal('Boolean', F);
  { globales }
  JxDefObj(G, JxAt[A_GLOBALTHIS], G, JP_WC);
  JxDefNum(G, JxAt[A_NAN], JxNaN, 0);
  JxDefNum(G, JxAt[A_INFINITY], JxInf(False), 0);
  JxDefData(G, JxAt[A_UNDEFINED], JxUndefV, 0);
  JxDefMethod(G, 'print', NatPrint, 1);
  JxIntr[JI_EVAL] := JxDefMethod(G, 'eval', NatEval, 1);
  JxDefMethod(G, 'isNaN', NatIsNaN, 1);
  JxDefMethod(G, 'isFinite', NatIsFinite, 1);
  JxDefMethod(G, 'parseFloat', NatParseFloat, 1);
  JxDefMethod(G, 'parseInt', NatParseInt, 2);
  JxDefMethod(G, 'encodeURI', NatEncodeURI, 1);
  JxDefMethod(G, 'encodeURIComponent', NatEncodeURIComp, 1);
  JxDefMethod(G, 'decodeURI', NatDecodeURI, 1);
  JxDefMethod(G, 'decodeURIComponent', NatDecodeURIComp, 1);
  JxDefMethod(G, 'escape', NatEscape, 1);
  JxDefMethod(G, 'unescape', NatUnescape, 1);
  { symboles internes }
  JxSymFields := JxSymNew(JxStrP('fields')); PJxL(JxSymFields + 8)^ := 2;
  JxSymStaticFields := JxSymNew(JxStrP('static')); PJxL(JxSymStaticFields + 8)^ := 2;
  JxRoot(LongInt(@JxSymFields), 1, 1);
  JxRoot(LongInt(@JxSymStaticFields), 1, 1);
  JxWithDesc := JxValsNew(1);
  JxNum(JxValAt(JxWithDesc, 0)^, -1);
  JxRoot(LongInt(@JxWithDesc), 1, 1);
End;
