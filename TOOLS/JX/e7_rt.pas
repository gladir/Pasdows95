{ ==================================================================== }
{ Moteur Jx : execution - trames, appels, fonctions, environnements     }
{ ==================================================================== }

Const
  JX_MAXFR = 4000;                 { trames (profondeur d'appel) }
  JX_VSCAP = 262144;               { pile de valeurs : 4 Mo }
  JX_MAXNAT = 1024;
  FR_CONSTRUCT = 1; FR_BASE = 2; FR_GEN = 4; FR_ASYNC = 8; FR_EVAL = 16; FR_ARROW = 32;

Type
  TJxFrame = Record
    Fn, Code, Pc, OpPc, Bp, Env, Argc, Flags, Extra, Gen, Bc, Consts, Mode : LongInt;
    This, NewT : TJx;
  End;
  TJxNat = Procedure(Argc, Argv : LongInt; Var This_, R : TJx);

Var
  JxVs, JxSp : LongInt;            { pile de valeurs (TJx), indice du prochain }
  JxVsCap : LongInt;               { places de la pile de valeurs (JX_VSCAP, moins si la memoire manque) }
  JxLowMem : Boolean;              { donne par l'hote : peu de memoire, petite pile de valeurs }
  JxFr : Array[0..JX_MAXFR - 1] Of TJxFrame;
  JxNFr : LongInt;
  JxNat : Array[0..JX_MAXNAT - 1] Of TJxNat;
  JxNatN : LongInt;
  JxCurFn : LongInt;               { fonction native en cours }
  JxNewTgt : TJx;                  { new.target du natif en cours }
  JxNatDepth : LongInt;            { recursion Pascal (natifs -> JS) }
  JxWithDesc, JxSymFields, JxSymStaticFields, JxSymPrivBrand : LongInt;
  JxSteps : LongInt;               { budget (arret des boucles infinies) }
  JxStopReq : Boolean;             { arret demande par l'hote (JxTickHook) }
  JxTerm : Boolean;                { arret en cours : non rattrapable }
  JxTickHook : Procedure;          { appele tous les JX_TICK sauts arriere }

Const
  JX_TICK = 20000;

Procedure JxRun(Base : LongInt); Forward;
Function JxGetAsyncIterator(Var V : TJx; Var It, Nx : TJx) : Boolean; Forward;
Function JxCallFn(Var F, This_ : TJx; Argc, Argv : LongInt; Var R : TJx) : Boolean; Forward;
Function JxConstruct(Var F : TJx; Argc, Argv : LongInt; Var NT, R : TJx) : Boolean; Forward;
Function JxRegExpCreate(Pat, Fl : LongInt; Var R : TJx) : Boolean; Forward;
Function JxDirectEval(Var Src : TJx; Fi : LongInt; Var R : TJx) : Boolean; Forward;
Function JxGenStart(Fi : LongInt) : Boolean; Forward;
Function JxGenYield(Fi : LongInt; Var V : TJx; Kind : LongInt) : Boolean; Forward;
Function JxGenReturn(Fi : LongInt; Var V : TJx) : Boolean; Forward;
Function JxGenThrow(Fi : LongInt; Var R : TJx) : Boolean; Forward;
Function JxEvalDecl(D, Fi : LongInt) : Boolean; Forward;
Function JxHasOwnName(F : LongInt) : Boolean; Forward;
Procedure JxMakeArgsObj(Fi : LongInt; Var R : TJx); Forward;
Function JxProxyCall(O : LongInt; Var This_ : TJx; Argc, Argv : LongInt; Var R : TJx) : Boolean; Forward;
Function JxProxyConstruct(O, Argc, Argv : LongInt; Var NT, R : TJx) : Boolean; Forward;
Function JxRunElems(Ctor, Sym, O : LongInt) : Boolean; Forward;
Function JxImpDeref(Var T : TJx; Name : LongInt) : Boolean; Forward;
Procedure JxModPaused(Fi : LongInt); Forward;
Function JxImportMeta(Ref : LongInt) : LongInt; Forward;
Procedure JxDynImport(Ref : LongInt; Var Spec, R : TJx); Forward;

Function JxV(I : LongInt) : PJx;
Begin
  JxV := PJx(JxVs + I * 16);
End;

Function JxTop : PJx;
Begin
  JxTop := PJx(JxVs + (JxSp - 1) * 16);
End;

Procedure JxPush(Var V : TJx);
Begin
  PJx(JxVs + JxSp * 16)^ := V;
  Inc(JxSp);
End;

Procedure JxPushUndef;
Begin
  JxUndef(PJx(JxVs + JxSp * 16)^);
  Inc(JxSp);
End;

{ --- fonctions natives --- }
Function JxNatReg(P : TJxNat) : LongInt;
Begin
  JxNat[JxNatN] := P;
  JxNatReg := JxNatN;
  If JxNatN < JX_MAXNAT - 1 Then Inc(JxNatN);
End;

{ SetFunctionName : nom (atome ou symbole) et prefixe (get, set) }
Procedure JxSetFnName(F, Key : LongInt; Prefix : String);
Var N, D : LongInt; V : TJx;
Begin
  If JxIsSymKey(Key) Then
  Begin
    D := PJxL(Key + 4)^;
    If D = 0 Then N := JxAt[A_EMPTY]
    Else If (PJxL(Key + 8)^ And 4) <> 0 Then N := D
    Else N := JxCat3(JxStrP('['), D, JxStrP(']'));
  End
  Else N := Key;
  If Prefix <> '' Then N := JxConcat(JxStrP(Prefix + ' '), N);
  JxStrV(V, N);
  JxDefData(F, JxAt[A_NAME], V, JP_C);
End;

Function JxNewNative(Id, Name : LongInt; Len : LongInt; IsCtor : Boolean) : LongInt;
Var F : LongInt;
Begin
  F := JxObjNew(JC_NATIVE, JxIntr[JI_FUNCPROTO]);
  PJxL(F + JO_FL)^ := JF_EXT Or JF_CALL;
  If IsCtor Then PJxL(F + JO_FL)^ := PJxL(F + JO_FL)^ Or JF_CTOR;
  JxNum(JxSlot(F, 0)^, Id);
  JxDefNum(F, JxAt[A_LENGTH], Len, JP_C);
  If Name <> 0 Then JxSetFnName(F, Name, '') Else JxDefStr(F, JxAt[A_NAME], JxAt[A_EMPTY], JP_C);
  JxNewNative := F;
End;

{ objet fonction d'un code (fermeture) }
Function JxMakeFunction(Code, Env, Fi : LongInt) : LongInt;
Var F, Fl, P, Ctx, Pr : LongInt; V : TJx;
Begin
  Fl := PJxL(Code + JK_FL)^;
  If (Fl And CF_GEN) <> 0 Then
  Begin
    If (Fl And CF_ASYNC) <> 0 Then Pr := JxIntr[JI_ASYNCGENFUNCPROTO] Else Pr := JxIntr[JI_GENFUNCPROTO];
  End
  Else If (Fl And CF_ASYNC) <> 0 Then Pr := JxIntr[JI_ASYNCFUNCPROTO]
  Else Pr := JxIntr[JI_FUNCPROTO];
  F := JxObjNew(JC_FUNCTION, Pr);
  PJxL(F + JO_FL)^ := JF_EXT Or JF_CALL;
  If (Fl And CF_CTOR) <> 0 Then PJxL(F + JO_FL)^ := PJxL(F + JO_FL)^ Or JF_CTOR;
  If (Fl And CF_CLASSCTOR) <> 0 Then PJxL(F + JO_FL)^ := PJxL(F + JO_FL)^ Or JF_CLASSCTOR;
  If (Fl And CF_DERIVED) <> 0 Then PJxL(F + JO_FL)^ := PJxL(F + JO_FL)^ Or JF_DERIVED;
  JxSlot(F, 0)^.K := JX_INTERNAL; JxSlot(F, 0)^.P := Code;
  JxSlot(F, 1)^.K := JX_INTERNAL; JxSlot(F, 1)^.P := Env;
  If ((Fl And CF_ARROW) <> 0) And (Fi >= 0) Then
  Begin
    { contexte lexical : this, new.target, objet d'attache, fonction active }
    Ctx := JxValsNew(4);
    JxValAt(Ctx, 1)^ := JxFr[Fi].This;
    JxValAt(Ctx, 2)^ := JxFr[Fi].NewT;
    If (JxFr[Fi].Flags And FR_ARROW) <> 0 Then
    Begin
      P := JxSlot(JxFr[Fi].Fn, 2)^.P;
      JxValAt(Ctx, 0)^ := JxValAt(P, 0)^;
      JxValAt(Ctx, 3)^ := JxValAt(P, 3)^;
    End
    Else If JxFr[Fi].Fn <> 0 Then
    Begin
      JxValAt(Ctx, 0)^ := JxSlot(JxFr[Fi].Fn, 2)^;
      JxObjV(JxValAt(Ctx, 3)^, JxFr[Fi].Fn);
    End;
    JxSlot(F, 2)^.K := JX_INTERNAL; JxSlot(F, 2)^.P := Ctx;
  End;
  JxDefNum(F, JxAt[A_LENGTH], PJxL(Code + JK_LENGTH)^, JP_C);
  If PJxL(Code + JK_NAME)^ <> 0 Then JxDefStr(F, JxAt[A_NAME], PJxL(Code + JK_NAME)^, JP_C)
  Else If (Fl And CF_CLASSCTOR) = 0 Then JxDefStr(F, JxAt[A_NAME], JxAt[A_EMPTY], JP_C);
  { prototype des constructeurs ordinaires et des generateurs }
  If ((Fl And CF_GEN) <> 0) Then
  Begin
    If (Fl And CF_ASYNC) <> 0 Then P := JxObjNew(JC_OBJECT, JxIntr[JI_ASYNCGENPROTO])
    Else P := JxObjNew(JC_OBJECT, JxIntr[JI_GENPROTO]);
    JxDefObj(F, JxAt[A_PROTOTYPE], P, JP_W);
  End
  Else If ((Fl And CF_CTOR) <> 0) And ((Fl And CF_CLASSCTOR) = 0) Then
  Begin
    P := JxNewObject;
    JxDefObj(P, JxAt[A_CONSTRUCTOR], F, JP_WC);
    JxDefObj(F, JxAt[A_PROTOTYPE], P, JP_W);
  End;
  JxMakeFunction := F;
End;

{ objet d'attache (super) de la trame : methode, ou fleche (contexte) }
Function JxFrHome(Fi : LongInt) : LongInt;
Var F : LongInt; V : PJx;
Begin
  JxFrHome := 0;
  F := JxFr[Fi].Fn;
  If F = 0 Then Exit;
  If (JxFr[Fi].Flags And FR_ARROW) <> 0 Then V := JxValAt(JxSlot(F, 2)^.P, 0) Else V := JxSlot(F, 2);
  If V^.K = JX_OBJ Then JxFrHome := V^.P;
End;

{ fonction active (constructeur derive pour super()) }
Function JxFrActive(Fi : LongInt) : LongInt;
Var F : LongInt; V : PJx;
Begin
  F := JxFr[Fi].Fn;
  If (F <> 0) And ((JxFr[Fi].Flags And FR_ARROW) <> 0) Then
  Begin
    V := JxValAt(JxSlot(F, 2)^.P, 3);
    If V^.K = JX_OBJ Then F := V^.P Else F := 0;
  End;
  JxFrActive := F;
End;

{ GetPrototypeFromConstructor }
Function JxProtoFromCtor(Var NT : TJx; DefI : LongInt) : LongInt;
Var P : TJx;
Begin
  JxProtoFromCtor := JxIntr[DefI];
  If NT.K <> JX_OBJ Then Exit;
  If Not JxGet(NT.P, JxAt[A_PROTOTYPE], P) Then
  Begin
    JxProtoFromCtor := 0;
    Exit;
  End;
  If P.K = JX_OBJ Then JxProtoFromCtor := P.P;
End;

{ OrdinaryCreateFromConstructor }
Function JxCreateFromCtor(Var NT : TJx; Cls, DefI : LongInt) : LongInt;
Var P : LongInt;
Begin
  P := JxProtoFromCtor(NT, DefI);
  If JxExc Then
  Begin
    JxCreateFromCtor := 0;
    Exit;
  End;
  JxCreateFromCtor := JxObjNew(Cls, P);
End;

{ --- environnements --- }
Function JxEnvNew(Parent, Desc : LongInt) : LongInt;
Var N, E, I : LongInt;
Begin
  N := Trunc(JxValAt(Desc, 0)^.N);
  If N < 0 Then N := 1
  Else If JxValsCap(Desc) > 1 + 2 * N Then
  Begin
    { case de l'objet des var de eval }
    E := JxGcAlloc(16 + (N + 1) * 16, JT_ENV);
    PJxL(E + 4)^ := Parent; PJxL(E + 8)^ := Desc; PJxL(E + 12)^ := N + 1;
    For I := 0 To N - 1 Do
      If JxValAt(Desc, 2 + 2 * I)^.N <> 0 Then PJx(E + 16 + I * 16)^.K := JX_EMPTY;
    JxEnvNew := E;
    Exit;
  End;
  E := JxGcAlloc(16 + N * 16, JT_ENV);
  PJxL(E + 4)^ := Parent; PJxL(E + 8)^ := Desc; PJxL(E + 12)^ := N;
  If JxValAt(Desc, 0)^.N >= 0 Then
    For I := 0 To N - 1 Do
      If JxValAt(Desc, 2 + 2 * I)^.N <> 0 Then PJx(E + 16 + I * 16)^.K := JX_EMPTY;
  JxEnvNew := E;
End;

Function JxEnvSlot(E, Hops, Slot : LongInt) : PJx;
Begin
  While Hops > 0 Do
  Begin
    E := PJxL(E + 4)^;
    Dec(Hops);
  End;
  JxEnvSlot := PJx(E + 16 + Slot * 16);
End;

Function JxEnvIsWith(E : LongInt) : Boolean;
Begin
  JxEnvIsWith := JxValAt(PJxL(E + 8)^, 0)^.N < 0;
End;

{ --- recherche dynamique par nom (with, eval) ---
  Mode 0 : lecture ; renvoie 1 liaison (Slot), 2 objet (Obj), 0 absent }
Function JxDynFind(E, Name : LongInt; Var Slot : PJx; Var Obj : LongInt) : LongInt;
Var D, N, I : LongInt; U : TJx; Blocked : Boolean;
Begin
  JxDynFind := 0;
  While E <> 0 Do
  Begin
    D := PJxL(E + 8)^;
    If JxValAt(D, 0)^.N < 0 Then
    Begin
      Obj := PJx(E + 16)^.P;
      If JxHasProp(Obj, Name) Then
      Begin
        { @@unscopables }
        Blocked := False;
        If Not JxGet(Obj, JxWks[JW_UNSCOPABLES], U) Then Exit;
        If U.K = JX_OBJ Then
        Begin
          If Not JxGet(U.P, Name, U) Then Exit;
          Blocked := JxToBool(U);
        End;
        If Not Blocked Then
        Begin
          JxDynFind := 2;
          Exit;
        End;
      End;
      If JxExc Then Exit;
    End
    Else
    Begin
      N := Trunc(JxValAt(D, 0)^.N);
      For I := 0 To N - 1 Do
        If JxValAt(D, 1 + 2 * I)^.P = Name Then
        Begin
          Slot := PJx(E + 16 + I * 16);
          JxDynFind := 1;
          Exit;
        End;
      { objet des var de eval (derniere case en plus) }
      If (JxValsCap(D) > 1 + 2 * N) And (PJxL(E + 12)^ > N) Then
      Begin
        U := PJx(E + 16 + N * 16)^;
        If U.K = JX_OBJ Then
          If JxOwnEnt(U.P, Name) <> 0 Then
          Begin
            Obj := U.P;
            JxDynFind := 2;
            Exit;
          End;
      End;
    End;
    E := PJxL(E + 4)^;
  End;
End;

{ --- globales --- }
Function JxGlobal : LongInt;
Begin
  JxGlobal := JxIntr[JI_GLOBAL];
End;

Procedure JxTdzErr(Name : LongInt);
Begin
  JxThrowRef('Cannot access ''' + JxPStr(Name) + ''' before initialization');
End;

Function JxGetGlobal(Name : LongInt; Var R : TJx; Typeof : Boolean) : Boolean;
Var E, G : LongInt;
Begin
  JxGetGlobal := False;
  E := JxOwnEnt(JxIntr[JI_GLOBALLEX], Name);
  If E <> 0 Then
  Begin
    R := PJx(E + 8)^;
    If R.K = JX_EMPTY Then
    Begin
      JxTdzErr(Name);
      Exit;
    End;
    JxGetGlobal := True;
    Exit;
  End;
  G := JxGlobal;
  E := JxOwnEnt(G, Name);
  If (E <> 0) And ((PJxL(E + 4)^ And JP_ACC) = 0) Then
  Begin
    R := PJx(E + 8)^;
    JxGetGlobal := True;
    Exit;
  End;
  If Not JxHasProp(G, Name) Then
  Begin
    If JxExc Then Exit;
    If Typeof Then
    Begin
      JxUndef(R);
      JxGetGlobal := True;
      Exit;
    End;
    JxThrowRef(JxPStr(Name) + ' is not defined');
    Exit;
  End;
  JxGetGlobal := JxGet(G, Name, R);
End;

Function JxSetGlobal(Name : LongInt; Var V : TJx; Strict : Boolean) : Boolean;
Var E, G : LongInt;
Begin
  JxSetGlobal := False;
  E := JxOwnEnt(JxIntr[JI_GLOBALLEX], Name);
  If E <> 0 Then
  Begin
    If PJx(E + 8)^.K = JX_EMPTY Then
    Begin
      JxTdzErr(Name);
      Exit;
    End;
    If (PJxL(E + 4)^ And JP_W) = 0 Then
    Begin
      JxThrowType('Assignment to constant variable.');
      Exit;
    End;
    PJx(E + 8)^ := V;
    JxSetGlobal := True;
    Exit;
  End;
  G := JxGlobal;
  E := JxOwnEnt(G, Name);
  If (E <> 0) And ((PJxL(E + 4)^ And (JP_ACC Or JP_W)) = JP_W) Then
  Begin
    PJx(E + 8)^ := V;
    JxSetGlobal := True;
    Exit;
  End;
  If Strict And (E = 0) Then
    If Not JxHasProp(G, Name) Then
    Begin
      If Not JxExc Then JxThrowRef(JxPStr(Name) + ' is not defined');
      Exit;
    End;
  If Not JxSet(G, Name, V) Then
  Begin
    If Strict And Not JxExc Then JxThrowType('Cannot assign to read only property ''' + JxPStr(Name) + '''');
    If JxExc Then Exit;
  End;
  JxSetGlobal := True;
End;

{ --- appels --- }

{ this d'une fonction sloppy }
Procedure JxSloppyThis(Var T : TJx);
Var O : LongInt;
Begin
  If (T.K = JX_UNDEF) Or (T.K = JX_NULL) Then JxObjV(T, JxGlobal)
  Else If T.K <> JX_OBJ Then
  Begin
    If JxToObj(T, O) Then JxObjV(T, O);
  End;
End;

{ nouvelle trame pour un code : arguments deja sur la pile a partir de
  JxSp - Argc (fonction et this en dessous) }
Function JxPushFrame(F, Argc, Flags : LongInt; Var NT : TJx) : Boolean;
Var C, NA, NR, Bp, I, Fi, Fl, X : LongInt; T : PJx;
Begin
  JxPushFrame := False;
  C := JxSlot(F, 0)^.P;
  NA := PJxL(C + JK_NARGS)^; NR := PJxL(C + JK_NREGS)^;
  Fl := PJxL(C + JK_FL)^;
  Bp := JxSp - Argc;
  If (JxNFr >= JX_MAXFR - 2) Or (Bp + NR + PJxL(C + JK_MAXSTK)^ + 64 >= JxVsCap) Then
  Begin
    JxSp := Bp - 2;
    JxThrowRange('Maximum call stack size exceeded');
    Exit;
  End;
  Fi := JxNFr;
  JxFr[Fi].Extra := 0;
  If (Argc > NA) Then
  Begin
    If (Fl And (CF_ARGS Or CF_REST)) <> 0 Then
    Begin
      X := JxValsNew(Argc - NA);
      JxCopy(JxVs + (Bp + NA) * 16, X + 8, (Argc - NA) * 16);
      JxFr[Fi].Extra := X;
    End;
    JxSp := Bp + NA;
  End;
  While JxSp < Bp + NR Do
  Begin
    JxUndef(PJx(JxVs + JxSp * 16)^);
    Inc(JxSp);
  End;
  JxFr[Fi].Fn := F; JxFr[Fi].Code := C; JxFr[Fi].Pc := 0; JxFr[Fi].OpPc := 0; JxFr[Fi].Bp := Bp;
  JxFr[Fi].Env := JxSlot(F, 1)^.P; JxFr[Fi].Argc := Argc; JxFr[Fi].Flags := Flags; JxFr[Fi].Gen := 0;
  JxFr[Fi].Bc := PJxL(C + JK_BC)^ + 8; JxFr[Fi].Consts := PJxL(C + JK_CONSTS)^ + 8; JxFr[Fi].Mode := 0;
  T := PJx(JxVs + (Bp - 1) * 16);
  If (Fl And CF_ARROW) <> 0 Then
  Begin
    JxFr[Fi].Flags := JxFr[Fi].Flags Or FR_ARROW;
    JxFr[Fi].This := JxValAt(JxSlot(F, 2)^.P, 1)^;
    JxFr[Fi].NewT := JxValAt(JxSlot(F, 2)^.P, 2)^;
  End
  Else
  Begin
    If (Fl And CF_STRICT) = 0 Then JxSloppyThis(T^);
    JxFr[Fi].This := T^;
    JxFr[Fi].NewT := NT;
  End;
  JxNFr := Fi + 1;
  JxPushFrame := True;
End;

{ appel generique d'un objet appelable : arguments a Argv }
Function JxCallFn(Var F, This_ : TJx; Argc, Argv : LongInt; Var R : TJx) : Boolean;
Var O, I, Base, Id, L, N, Save : LongInt; NT, T, Ff : TJx; Nat : TJxNat;
Begin
  JxCallFn := False;
  If Not JxIsCallable(F) Then
  Begin
    JxThrowType('not a function');
    Exit;
  End;
  O := F.P;
  Case JxCls(O) Of
    JC_NATIVE :
      Begin
        If JxNatDepth > 300 Then
        Begin
          JxThrowRange('Maximum call stack size exceeded');
          Exit;
        End;
        Inc(JxNatDepth);
        Save := JxCurFn; NT := JxNewTgt;
        JxCurFn := O;
        JxUndef(JxNewTgt);
        Id := Trunc(JxSlot(O, 0)^.N);
        JxUndef(R);
        T := This_;
        Nat := JxNat[Id];
        Nat(Argc, Argv, T, R);
        JxCurFn := Save; JxNewTgt := NT;
        Dec(JxNatDepth);
        JxCallFn := Not JxExc;
      End;
    JC_FUNCTION :
      Begin
        If (PJxL(O + JO_FL)^ And JF_CLASSCTOR) <> 0 Then
        Begin
          JxThrowType('Class constructor cannot be invoked without ''new''');
          Exit;
        End;
        If JxNatDepth > 300 Then
        Begin
          JxThrowRange('Maximum call stack size exceeded');
          Exit;
        End;
        If JxSp + Argc + 2 >= JxVsCap - 64 Then
        Begin
          JxThrowRange('Maximum call stack size exceeded');
          Exit;
        End;
        Base := JxSp;
        JxPush(F); JxPush(This_);
        For I := 0 To Argc - 1 Do JxPush(PJx(Argv + I * 16)^);
        JxUndef(NT);
        If Not JxPushFrame(O, Argc, FR_BASE, NT) Then
        Begin
          JxSp := Base;
          Exit;
        End;
        Inc(JxNatDepth);
        JxRun(JxNFr - 1);
        Dec(JxNatDepth);
        If Not JxExc Then R := JxV(Base)^;
        JxSp := Base;
        JxCallFn := Not JxExc;
      End;
    JC_BOUND :
      Begin
        { cible, this lie, arguments lies }
        L := JxSlot(O, 2)^.P;
        N := JxValsCap(L);
        Base := JxSp;
        If JxSp + N + Argc >= JxVsCap - 64 Then
        Begin
          JxThrowRange('Maximum call stack size exceeded');
          Exit;
        End;
        For I := 0 To N - 1 Do JxPush(JxValAt(L, I)^);
        For I := 0 To Argc - 1 Do JxPush(PJx(Argv + I * 16)^);
        Ff := JxSlot(O, 0)^; T := JxSlot(O, 1)^;
        JxCallFn := JxCallFn(Ff, T, N + Argc, JxVs + Base * 16, R);
        JxSp := Base;
      End;
    JC_PROXY :
      Begin
        JxCallFn := JxProxyCall(O, This_, Argc, Argv, R);
      End;
  Else
    JxThrowType('not a function');
  End;
End;

Procedure JxCall(Var F, This_ : TJx; Argc, Argv : LongInt; Var R : TJx);
Begin
  JxCallFn(F, This_, Argc, Argv, R);
End;

{ [[Construct]] : NT = new.target }
Function JxConstruct(Var F : TJx; Argc, Argv : LongInt; Var NT, R : TJx) : Boolean;
Var O, I, Base, Id, L, N, Save, P, Fl : LongInt; T, SaveNT, Ff, Nt2 : TJx; Nat : TJxNat;
Begin
  JxConstruct := False;
  If Not JxIsCtor(F) Then
  Begin
    JxThrowType('not a constructor');
    Exit;
  End;
  O := F.P;
  Case JxCls(O) Of
    JC_NATIVE :
      Begin
        If JxNatDepth > 300 Then
        Begin
          JxThrowRange('Maximum call stack size exceeded');
          Exit;
        End;
        Inc(JxNatDepth);
        Save := JxCurFn; SaveNT := JxNewTgt;
        JxCurFn := O; JxNewTgt := NT;
        Id := Trunc(JxSlot(O, 0)^.N);
        JxUndef(R); JxUndef(T);
        Nat := JxNat[Id];
        Nat(Argc, Argv, T, R);
        JxCurFn := Save; JxNewTgt := SaveNT;
        Dec(JxNatDepth);
        JxConstruct := Not JxExc;
      End;
    JC_FUNCTION :
      Begin
        Fl := PJxL(O + JO_FL)^;
        If ((Fl And JF_DERIVED) <> 0) And
           ((PJxL(JxSlot(O, 0)^.P + JK_FL)^ And CF_DEFAULTCTOR) <> 0) Then
        Begin
          { constructeur par defaut derive : super(...args) puis champs }
          P := JxGetProtoOf(O);
          If JxExc Then Exit;
          JxObjV(Ff, P);
          If (P = 0) Or Not JxIsCtor(Ff) Then
          Begin
            JxThrowType('Super constructor is not a constructor');
            Exit;
          End;
          If Not JxConstruct(Ff, Argc, Argv, NT, R) Then Exit;
          If Not JxRunElems(O, JxSymFields, R.P) Then Exit;
          JxConstruct := True;
          Exit;
        End;
        If (Fl And JF_DERIVED) <> 0 Then T.K := JX_EMPTY
        Else
        Begin
          P := JxCreateFromCtor(NT, JC_OBJECT, JI_OBJPROTO);
          If JxExc Then Exit;
          JxObjV(T, P);
        End;
        If JxNatDepth > 300 Then
        Begin
          JxThrowRange('Maximum call stack size exceeded');
          Exit;
        End;
        Base := JxSp;
        JxPush(F); JxPush(T);
        For I := 0 To Argc - 1 Do JxPush(PJx(Argv + I * 16)^);
        If Not JxPushFrame(O, Argc, FR_BASE Or FR_CONSTRUCT, NT) Then
        Begin
          JxSp := Base;
          Exit;
        End;
        Inc(JxNatDepth);
        JxRun(JxNFr - 1);
        Dec(JxNatDepth);
        If Not JxExc Then R := JxV(Base)^;
        JxSp := Base;
        JxConstruct := Not JxExc;
      End;
    JC_BOUND :
      Begin
        L := JxSlot(O, 2)^.P;
        N := JxValsCap(L);
        Base := JxSp;
        For I := 0 To N - 1 Do JxPush(JxValAt(L, I)^);
        For I := 0 To Argc - 1 Do JxPush(PJx(Argv + I * 16)^);
        Ff := JxSlot(O, 0)^;
        If (NT.K = JX_OBJ) And (NT.P = O) Then Nt2 := Ff Else Nt2 := NT;
        JxConstruct := JxConstruct(Ff, N + Argc, JxVs + Base * 16, Nt2, R);
        JxSp := Base;
      End;
    JC_PROXY : JxConstruct := JxProxyConstruct(O, Argc, Argv, NT, R);
  Else
    JxThrowType('not a constructor');
  End;
End;

{ fonctions utilitaires pour les natifs }
Function JxCall0(Var F, T : TJx; Var R : TJx) : Boolean;
Begin
  JxCall0 := JxCallFn(F, T, 0, 0, R);
End;

Function JxCall1(Var F, T, A : TJx; Var R : TJx) : Boolean;
Begin
  JxCall1 := JxCallFn(F, T, 1, LongInt(@A), R);
End;

