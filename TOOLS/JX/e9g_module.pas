{ ==================================================================== }
{ Moteur Jx : modules ECMAScript (chargement, liaison, evaluation)      }
{ enregistrement de module : VALS de MR_N champs                         }
{ ==================================================================== }

Const
  MR_STATUS = 0; MR_URL = 1; MR_CODE = 2; MR_ENV = 3; MR_REQ = 4; MR_LOADED = 5;
  MR_IMP = 6; MR_LOC = 7; MR_IND = 8; MR_STAR = 9; MR_NS = 10; MR_DFS = 11; MR_ANC = 12;
  MR_ERR = 13; MR_HASERR = 14; MR_CO = 15; MR_TLA = 16; MR_ASYNC = 17; MR_ORDER = 18;
  MR_PEND = 19; MR_PARENTS = 20; MR_CAP = 21; MR_ROOT = 22; MR_META = 23; MR_FN = 24;
  MR_N = 25;
  MS_NEW = 1; MS_LINKING = 2; MS_LINKED = 3; MS_EVALUATING = 4; MS_EVALASYNC = 5; MS_EVALUATED = 6;

Type
  TJxModResolve = Function(Base, Spec : LongInt) : LongInt;
  TJxModFetch = Function(Url : LongInt) : LongInt;

Var
  JxModResolveHook : TJxModResolve;
  JxModFetchHook : TJxModFetch;
  JxModReg : LongInt;              { liste des modules (CmNewList) }
  JxModInit : LongInt;             { module en cours d'initialisation }
  JxModOrder : LongInt;
  JxModBaseUrl : LongInt;          { URL de base des scripts }
  JxNatModFul, JxNatModRej, JxNatDynFul, JxNatDynRej : LongInt;
  JxResRec, JxResName : Array[0..1023] Of LongInt;
  JxResN : LongInt;
  JxModSess : LongInt;             { modules crees pendant un chargement }

Function MrF(R, I : LongInt) : PJx; Begin MrF := JxValAt(R, I); End;
Function MrNum(R, I : LongInt) : LongInt; Begin MrNum := Trunc(JxValAt(R, I)^.N); End;
Procedure MrSetNum(R, I : LongInt; D : Double); Begin JxNum(JxValAt(R, I)^, D); End;
Function MrPtr(R, I : LongInt) : LongInt;
Begin
  If JxValAt(R, I)^.K = JX_UNDEF Then MrPtr := 0 Else MrPtr := JxValAt(R, I)^.P;
End;
Procedure MrSetPtr(R, I, P : LongInt);
Begin
  JxValAt(R, I)^.K := JX_INTERNAL; JxValAt(R, I)^.P := P; JxValAt(R, I)^.N := 0;
End;

{ listes : [0] compteur, puis les elements }
Function LsN(L : LongInt) : LongInt; Begin LsN := Trunc(JxValAt(L, 0)^.N); End;
Function LsAt(L, I : LongInt) : PJx; Begin LsAt := JxValAt(L, I + 1); End;
Procedure LsPushPtr(Var L : LongInt; P : LongInt);
Var V : TJx;
Begin
  V.K := JX_INTERNAL; V.P := P; V.N := 0;
  CmPush(L, V);
End;

Function MrIsRecord(P : LongInt) : Boolean;
Begin
  MrIsRecord := (P <> 0) And ((PJxL(P)^ And 255) = JT_VALS) And (JxValsCap(P) = MR_N);
End;

Function JxDefaultResolve(Base, Spec : LongInt) : LongInt;
Begin
  JxDefaultResolve := Spec;
End;

Function JxDefaultFetch(Url : LongInt) : LongInt;
Begin
  JxThrowType('Cannot load module ''' + JxPStr(Url) + '''');
  JxDefaultFetch := 0;
End;

Function MrLoaded(R, I : LongInt) : LongInt;
Begin
  MrLoaded := JxValAt(MrPtr(R, MR_LOADED), I)^.P;
End;

{ --- analyse et compilation d'un module --- }
Function JxModParse(Url, Src : LongInt) : LongInt;
Var R, Prog, Sc, Code, Meta, SaveSrc, SaveRef, I, L : LongInt;
Begin
  JxModParse := 0;
  R := JxValsNew(MR_N);
  For I := 0 To MR_N - 1 Do JxUndef(JxValAt(R, I)^);
  MrSetNum(R, MR_STATUS, MS_NEW);
  JxStrV(JxValAt(R, MR_URL)^, Url);
  Inc(JxNoGc);
  SaveSrc := CgSrcStr; SaveRef := CgReferrer;
  CgSrcStr := Src; CgReferrer := R;
  Code := 0; Meta := 0;
  PsModWant := True;
  Prog := ParseProgram(Src, True, False, False, False, False, False, False);
  PsModWant := False;
  If Not LxErr Then
  Begin
    Sc := ScAnalyzeModule(Prog);
    If Not LxErr Then Code := CompileModule(Prog, Sc, Meta);
  End;
  CgSrcStr := SaveSrc; CgReferrer := SaveRef;
  JnFreeAll;
  Dec(JxNoGc);
  If LxErr Then
  Begin
    JxSyntaxFromParse;
    Exit;
  End;
  MrSetPtr(R, MR_CODE, Code);
  MrSetPtr(R, MR_REQ, JxValAt(Meta, 0)^.P);
  L := JxValsNew(Trunc(JxValAt(Meta, 0)^.N) + 1);
  MrSetPtr(R, MR_LOADED, L);
  MrSetPtr(R, MR_IMP, JxValAt(Meta, 1)^.P);
  MrSetPtr(R, MR_LOC, JxValAt(Meta, 2)^.P);
  MrSetPtr(R, MR_IND, JxValAt(Meta, 3)^.P);
  MrSetPtr(R, MR_STAR, JxValAt(Meta, 4)^.P);
  JxBool(JxValAt(R, MR_TLA)^, JxValAt(Meta, 5)^.N <> 0);
  JxBool(JxValAt(R, MR_HASERR)^, False);
  JxBool(JxValAt(R, MR_ASYNC)^, False);
  MrSetPtr(R, MR_PARENTS, CmNewList);
  JxModParse := R;
End;

Function MrNReq(R : LongInt) : LongInt;
Begin
  MrNReq := JxValsCap(MrPtr(R, MR_LOADED)) - 1;
End;

Function JxModFind(Url : LongInt) : LongInt;
Var I, R : LongInt;
Begin
  JxModFind := 0;
  For I := 0 To LsN(JxModReg) - 1 Do
  Begin
    R := LsAt(JxModReg, I)^.P;
    If JxStrEq(JxValAt(R, MR_URL)^.P, Url) Then
    Begin
      JxModFind := R;
      Exit;
    End;
  End;
End;

Function MrBaseOf(Ref : LongInt) : LongInt;
Begin
  If MrIsRecord(Ref) Then MrBaseOf := JxValAt(Ref, MR_URL)^.P
  Else If (Ref <> 0) And ((PJxL(Ref)^ And 255) = JT_STR) Then MrBaseOf := Ref
  Else MrBaseOf := JxModBaseUrl;
End;

{ HostLoadImportedModule et LoadRequestedModules (synchrone) }
Function JxModLoad(Base, Spec : LongInt; Var Rec : LongInt) : Boolean;
Var Url, Src, R, I, D : LongInt;
Begin
  JxModLoad := False;
  If Base = 0 Then Base := JxAt[A_EMPTY];
  Url := JxModResolveHook(Base, Spec);
  If JxExc Or (Url = 0) Then
  Begin
    If Not JxExc Then JxThrowType('Cannot resolve module specifier ''' + JxPStr(Spec) + '''');
    Exit;
  End;
  R := JxModFind(Url);
  If R <> 0 Then
  Begin
    Rec := R;
    JxModLoad := True;
    Exit;
  End;
  Src := JxModFetchHook(Url);
  If JxExc Or (Src = 0) Then
  Begin
    If Not JxExc Then JxThrowType('Cannot load module ''' + JxPStr(Url) + '''');
    Exit;
  End;
  R := JxModParse(Url, Src);
  If R = 0 Then Exit;
  LsPushPtr(JxModReg, R);
  LsPushPtr(JxModSess, R);
  For I := 0 To MrNReq(R) - 1 Do
  Begin
    If Not JxModLoad(Url, JxValAt(MrPtr(R, MR_REQ), I)^.P, D) Then Exit;
    MrSetPtr(MrPtr(R, MR_LOADED), I, D);
  End;
  Rec := R;
  JxModLoad := True;
End;

{ chargement complet ; en cas d'echec les modules crees sont oublies }
Function JxModLoadGraph(Base, Spec : LongInt; Var Rec : LongInt) : Boolean;
Var I, J, R, Ok, SaveSs : LongInt; Res : Boolean;
Begin
  SaveSs := JxModSess;
  JxModSess := CmNewList;
  Res := JxModLoad(Base, Spec, Rec);
  If Not Res Then
  Begin
    { retirer du registre les modules de cette session }
    For I := 0 To LsN(JxModSess) - 1 Do
    Begin
      R := LsAt(JxModSess, I)^.P;
      For J := 0 To LsN(JxModReg) - 1 Do
        If LsAt(JxModReg, J)^.P = R Then
        Begin
          LsAt(JxModReg, J)^ := LsAt(JxModReg, LsN(JxModReg) - 1)^;
          JxNum(JxValAt(JxModReg, 0)^, LsN(JxModReg) - 1);
          Break;
        End;
    End;
  End;
  JxModSess := SaveSs;
  JxModLoadGraph := Res;
End;

{ --- ResolveExport : Res module (0 nul), Slot (-1 espace de noms, -2 ambigu) --- }
Procedure JxResolveExport(M, Name : LongInt; Var Res, Slot : LongInt);
Var I, L, N, Sr, Ss, R2, S2 : LongInt;
Begin
  Res := 0; Slot := 0;
  For I := 0 To JxResN - 1 Do
    If (JxResRec[I] = M) And (JxResName[I] = Name) Then Exit;
  If JxResN < 1024 Then
  Begin
    JxResRec[JxResN] := M; JxResName[JxResN] := Name;
    Inc(JxResN);
  End;
  L := MrPtr(M, MR_LOC);
  N := LsN(L) Div 2;
  For I := 0 To N - 1 Do
    If LsAt(L, 2 * I)^.P = Name Then
    Begin
      Res := M; Slot := Trunc(LsAt(L, 2 * I + 1)^.N);
      Exit;
    End;
  L := MrPtr(M, MR_IND);
  N := LsN(L) Div 3;
  For I := 0 To N - 1 Do
    If LsAt(L, 3 * I)^.P = Name Then
    Begin
      R2 := MrLoaded(M, Trunc(LsAt(L, 3 * I + 1)^.N));
      If LsAt(L, 3 * I + 2)^.K = JX_NULL Then
      Begin
        Res := R2; Slot := -1;
        Exit;
      End;
      JxResolveExport(R2, LsAt(L, 3 * I + 2)^.P, Res, Slot);
      Exit;
    End;
  If JxStrEqP(Name, 'default') Then Exit;
  Sr := 0; Ss := 0;
  L := MrPtr(M, MR_STAR);
  For I := 0 To LsN(L) - 1 Do
  Begin
    R2 := MrLoaded(M, Trunc(LsAt(L, I)^.N));
    JxResolveExport(R2, Name, R2, S2);
    If (R2 <> 0) And (S2 = -2) Then
    Begin
      Res := R2; Slot := -2;
      Exit;
    End;
    If R2 <> 0 Then
    Begin
      If Sr = 0 Then
      Begin
        Sr := R2; Ss := S2;
      End
      Else If (Sr <> R2) Or (Ss <> S2) Then
      Begin
        Res := R2; Slot := -2;
        Exit;
      End;
    End;
  End;
  Res := Sr; Slot := Ss;
End;

Procedure JxResolve(M, Name : LongInt; Var Res, Slot : LongInt);
Begin
  JxResN := 0;
  JxResolveExport(M, Name, Res, Slot);
End;

{ --- noms exportes --- }
Var JxStarSet : Array[0..1023] Of LongInt; JxStarN : LongInt;

Procedure JxExportedNames(M : LongInt; Var Out : LongInt);
Var I, J, L, N, R2, K : LongInt; Found : Boolean; Sub : LongInt;
Begin
  For I := 0 To JxStarN - 1 Do
    If JxStarSet[I] = M Then Exit;
  If JxStarN < 1024 Then
  Begin
    JxStarSet[JxStarN] := M;
    Inc(JxStarN);
  End;
  L := MrPtr(M, MR_LOC);
  For I := 0 To LsN(L) Div 2 - 1 Do CmPushStr(Out, LsAt(L, 2 * I)^.P);
  L := MrPtr(M, MR_IND);
  For I := 0 To LsN(L) Div 3 - 1 Do CmPushStr(Out, LsAt(L, 3 * I)^.P);
  L := MrPtr(M, MR_STAR);
  For I := 0 To LsN(L) - 1 Do
  Begin
    R2 := MrLoaded(M, Trunc(LsAt(L, I)^.N));
    Sub := CmNewList;
    JxExportedNames(R2, Sub);
    For J := 0 To LsN(Sub) - 1 Do
    Begin
      K := LsAt(Sub, J)^.P;
      If JxStrEqP(K, 'default') Then Continue;
      Found := False;
      For N := 0 To LsN(Out) - 1 Do
        If LsAt(Out, N)^.P = K Then
        Begin
          Found := True;
          Break;
        End;
      If Not Found Then CmPushStr(Out, K);
    End;
  End;
End;

{ espace de noms d'un module }
Function JxModNamespace(M : LongInt) : LongInt;
Var Names, U, I, J, K, N, Res, Slot, O : LongInt; T : TJx;
Begin
  If JxValAt(M, MR_NS)^.K = JX_OBJ Then
  Begin
    JxModNamespace := JxValAt(M, MR_NS)^.P;
    Exit;
  End;
  Names := CmNewList;
  JxStarN := 0;
  JxExportedNames(M, Names);
  { noms non ambigus, tries par unites de code }
  N := 0;
  U := JxValsNew(LsN(Names) + 1);
  For I := 0 To LsN(Names) - 1 Do
  Begin
    K := LsAt(Names, I)^.P;
    JxResolve(M, K, Res, Slot);
    If (Res <> 0) And (Slot <> -2) Then
    Begin
      J := N;
      While (J > 0) And (JxStrCmp(JxValAt(U, J - 1)^.P, K) > 0) Do
      Begin
        JxValAt(U, J)^ := JxValAt(U, J - 1)^;
        Dec(J);
      End;
      JxStrV(JxValAt(U, J)^, K);
      Inc(N);
    End;
  End;
  PJxL(U + 4)^ := N;
  O := JxObjNew(JC_MODNS, 0);
  PJxL(O + JO_FL)^ := (PJxL(O + JO_FL)^ Or JF_EXOTIC) And Not JF_EXT;
  JxSlot(O, 0)^.K := JX_INTERNAL; JxSlot(O, 0)^.P := M;
  JxSlot(O, 1)^.K := JX_INTERNAL; JxSlot(O, 1)^.P := U;
  JxStrV(T, JxAtomP('Module'));
  JxPropAdd(O, JxWks[JW_TOSTRINGTAG], 0, T);
  JxObjV(JxValAt(M, MR_NS)^, O);
  JxModNamespace := O;
End;

{ valeur d'une liaison resolue }
Function JxModBindValue(Res, Slot, Name : LongInt; Var R : TJx) : Boolean;
Var E : LongInt; P : PJx;
Begin
  JxModBindValue := False;
  If Slot = -1 Then
  Begin
    JxObjV(R, JxModNamespace(Res));
    JxModBindValue := True;
    Exit;
  End;
  E := MrPtr(Res, MR_ENV);
  If E = 0 Then
  Begin
    JxThrowRef('Cannot access ''' + JxPStr(Name) + ''' before initialization');
    Exit;
  End;
  P := JxEnvSlot(E, 0, Slot);
  If P^.K = JX_EMPTY Then
  Begin
    JxThrowRef('Cannot access ''' + JxPStr(Name) + ''' before initialization');
    Exit;
  End;
  R := P^;
  JxModBindValue := True;
End;

{ liaison importee (case : reference [module, case]) }
Function JxImpDeref(Var T : TJx; Name : LongInt) : Boolean;
Var Rec : LongInt;
Begin
  JxImpDeref := True;
  If T.K <> JX_INTERNAL Then Exit;
  Rec := JxValAt(T.P, 0)^.P;
  JxImpDeref := JxModBindValue(Rec, Trunc(JxValAt(T.P, 1)^.N), Name, T);
End;

{ --- objet espace de noms (crochets exotiques) --- }
Function NsIndex(O, K : LongInt) : LongInt;
Var U, I : LongInt;
Begin
  NsIndex := -1;
  If JxIsSymKey(K) Then Exit;
  U := JxSlot(O, 1)^.P;
  For I := 0 To PJxL(U + 4)^ - 1 Do
    If JxStrEq(JxValAt(U, I)^.P, K) Then
    Begin
      NsIndex := I;
      Exit;
    End;
End;

Function NsGetVal(O, K : LongInt; Var R : TJx) : Boolean;
Var Res, Slot : LongInt;
Begin
  JxResolve(JxSlot(O, 0)^.P, K, Res, Slot);
  NsGetVal := JxModBindValue(Res, Slot, K, R);
End;

Function JxNsGetOwn(O, K : LongInt; Var D : TJxDesc; Var Handled : Boolean) : Boolean;
Begin
  JxNsGetOwn := False;
  If JxIsSymKey(K) Then Exit;
  Handled := True;
  If NsIndex(O, K) < 0 Then Exit;
  If Not NsGetVal(O, K, D.V) Then Exit;
  D.Fl := JD_VALUE Or JD_W Or JD_E Or JD_C; D.A := JP_W Or JP_E;
  JxNsGetOwn := True;
End;

Function JxNsDefine(O, K : LongInt; Var D : TJxDesc; Var Handled : Boolean) : Boolean;
Var Cur : TJx;
Begin
  JxNsDefine := False;
  If JxIsSymKey(K) Then Exit;
  Handled := True;
  If NsIndex(O, K) < 0 Then Exit;
  If Not NsGetVal(O, K, Cur) Then Exit;
  If ((D.Fl And JD_C) <> 0) And ((D.A And JP_C) <> 0) Then Exit;
  If ((D.Fl And JD_E) <> 0) And ((D.A And JP_E) = 0) Then Exit;
  If (D.Fl And (JD_GET Or JD_SET)) <> 0 Then Exit;
  If ((D.Fl And JD_W) <> 0) And ((D.A And JP_W) = 0) Then Exit;
  If (D.Fl And JD_VALUE) <> 0 Then
  Begin
    JxNsDefine := JxSameValue(D.V, Cur);
    Exit;
  End;
  JxNsDefine := True;
End;

Function JxNsHas(O, K : LongInt; Var Handled : Boolean) : Boolean;
Begin
  JxNsHas := False;
  If JxIsSymKey(K) Then Exit;
  Handled := True;
  JxNsHas := NsIndex(O, K) >= 0;
End;

Function JxNsGet(O, K : LongInt; Var R : TJx; Var Handled : Boolean) : Boolean;
Begin
  JxNsGet := True;
  If JxIsSymKey(K) Then Exit;
  Handled := True;
  If NsIndex(O, K) < 0 Then
  Begin
    JxUndef(R);
    Exit;
  End;
  JxNsGet := NsGetVal(O, K, R);
End;

Function JxNsSet(O, K : LongInt; Var V, Recv : TJx; Var Handled : Boolean) : Boolean;
Begin
  Handled := True;
  JxNsSet := False;
End;

Function JxNsDelete(O, K : LongInt; Var Handled : Boolean) : Boolean;
Begin
  JxNsDelete := True;
  If JxIsSymKey(K) Then Exit;
  Handled := True;
  JxNsDelete := NsIndex(O, K) < 0;
End;

Function JxNsKeys(O : LongInt) : LongInt;
Var U, Ok, L, I, N, M : LongInt;
Begin
  U := JxSlot(O, 1)^.P;
  N := PJxL(U + 4)^;
  Ok := JxOrdKeys(O);
  M := PJxL(Ok + 4)^;
  L := JxValsNew(N + M);
  For I := 0 To N - 1 Do JxValAt(L, I)^ := JxValAt(U, I)^;
  For I := 0 To M - 1 Do JxValAt(L, N + I)^ := JxValAt(Ok, I)^;
  PJxL(L + 4)^ := N + M;
  JxNsKeys := L;
End;

{ --- liaison --- }
Procedure JxModPaused(Fi : LongInt);
Begin
  If JxModInit = 0 Then Exit;
  JxObjV(JxValAt(JxModInit, MR_CO)^, JxFr[Fi].Gen);
  If JxFr[Fi].Env <> 0 Then MrSetPtr(JxModInit, MR_ENV, JxFr[Fi].Env);
End;

Function JxModInitEnv(M : LongInt) : Boolean;
Var L, I, N, Res, Slot, F, Ref, E, Save : LongInt; Fv, R, U, V : TJx; Nm : LongInt;
Begin
  JxModInitEnv := False;
  { exports indirects resolus }
  L := MrPtr(M, MR_IND);
  For I := 0 To LsN(L) Div 3 - 1 Do
  Begin
    Nm := LsAt(L, 3 * I)^.P;
    JxResolve(M, Nm, Res, Slot);
    If (Res = 0) Or (Slot = -2) Then
    Begin
      If Res = 0 Then JxThrowSyntax('The requested module does not provide an export named ''' + JxPStr(Nm) + '''')
      Else JxThrowSyntax('The requested module contains conflicting star exports for name ''' + JxPStr(Nm) + '''');
      Exit;
    End;
  End;
  { imports resolus }
  L := MrPtr(M, MR_IMP);
  For I := 0 To LsN(L) Div 3 - 1 Do
    If LsAt(L, 3 * I + 1)^.K <> JX_NULL Then
    Begin
      Nm := LsAt(L, 3 * I + 1)^.P;
      JxResolve(MrLoaded(M, Trunc(LsAt(L, 3 * I)^.N)), Nm, Res, Slot);
      If (Res = 0) Or (Slot = -2) Then
      Begin
        If Res = 0 Then JxThrowSyntax('The requested module does not provide an export named ''' + JxPStr(Nm) + '''')
        Else JxThrowSyntax('The requested module contains conflicting star exports for name ''' + JxPStr(Nm) + '''');
        Exit;
      End;
    End;
  { environnement et fonctions : execution jusqu'a MODPAUSE }
  F := JxMakeFunction(MrPtr(M, MR_CODE), 0, -1);
  JxObjV(JxValAt(M, MR_FN)^, F);
  JxObjV(Fv, F);
  JxUndef(U);
  Save := JxModInit;
  JxModInit := M;
  If Not JxCallFn(Fv, U, 0, 0, R) Then
  Begin
    JxModInit := Save;
    Exit;
  End;
  JxModInit := Save;
  E := MrPtr(M, MR_ENV);
  { remplissage des cases d'import }
  For I := 0 To LsN(L) Div 3 - 1 Do
  Begin
    Slot := Trunc(LsAt(L, 3 * I + 2)^.N);
    If (E = 0) Or (Slot < 0) Then Continue;
    N := MrLoaded(M, Trunc(LsAt(L, 3 * I)^.N));
    If LsAt(L, 3 * I + 1)^.K = JX_NULL Then JxObjV(JxEnvSlot(E, 0, Slot)^, JxModNamespace(N))
    Else
    Begin
      JxResolve(N, LsAt(L, 3 * I + 1)^.P, Res, Ref);
      If Ref = -1 Then JxObjV(JxEnvSlot(E, 0, Slot)^, JxModNamespace(Res))
      Else
      Begin
        V.K := JX_INTERNAL; V.N := 0; V.P := JxValsNew(2);
        JxValAt(V.P, 0)^.K := JX_INTERNAL; JxValAt(V.P, 0)^.P := Res;
        JxNum(JxValAt(V.P, 1)^, Ref);
        JxEnvSlot(E, 0, Slot)^ := V;
      End;
    End;
  End;
  JxModInitEnv := True;
End;

Var JxModStack : LongInt;

Procedure JxModPush(M : LongInt); Begin LsPushPtr(JxModStack, M); End;
Function JxModPop : LongInt;
Var N : LongInt;
Begin
  N := LsN(JxModStack);
  JxModPop := LsAt(JxModStack, N - 1)^.P;
  JxNum(JxValAt(JxModStack, 0)^, N - 1);
End;

Function JxInnerLink(M, Index : LongInt; Var Res : LongInt) : Boolean;
Var St, I, R, D : LongInt;
Begin
  JxInnerLink := False;
  St := MrNum(M, MR_STATUS);
  If (St = MS_LINKING) Or (St = MS_LINKED) Or (St = MS_EVALASYNC) Or (St = MS_EVALUATED) Or
     (St = MS_EVALUATING) Then
  Begin
    Res := Index;
    JxInnerLink := True;
    Exit;
  End;
  MrSetNum(M, MR_STATUS, MS_LINKING);
  MrSetNum(M, MR_DFS, Index); MrSetNum(M, MR_ANC, Index);
  Inc(Index);
  JxModPush(M);
  For I := 0 To MrNReq(M) - 1 Do
  Begin
    R := MrLoaded(M, I);
    If Not JxInnerLink(R, Index, Index) Then Exit;
    If MrNum(R, MR_STATUS) = MS_LINKING Then
      If MrNum(R, MR_ANC) < MrNum(M, MR_ANC) Then MrSetNum(M, MR_ANC, MrNum(R, MR_ANC));
  End;
  If Not JxModInitEnv(M) Then Exit;
  If MrNum(M, MR_ANC) = MrNum(M, MR_DFS) Then
    Repeat
      D := JxModPop;
      MrSetNum(D, MR_STATUS, MS_LINKED);
    Until D = M;
  Res := Index;
  JxInnerLink := True;
End;

Function JxModLink(M : LongInt) : Boolean;
Var I, R, SaveSt : LongInt;
Begin
  SaveSt := JxModStack;
  JxModStack := CmNewList;
  JxModLink := JxInnerLink(M, 0, R);
  If JxExc Then
  Begin
    For I := 0 To LsN(JxModStack) - 1 Do
    Begin
      R := LsAt(JxModStack, I)^.P;
      MrSetNum(R, MR_STATUS, MS_NEW);
      JxUndef(JxValAt(R, MR_ENV)^);
      JxUndef(JxValAt(R, MR_CO)^);
    End;
    JxModLink := False;
  End;
  JxModStack := SaveSt;
End;

{ --- evaluation --- }
Function MrBool(M, I : LongInt) : Boolean; Begin MrBool := JxValAt(M, I)^.N <> 0; End;
Procedure MrSetBool(M, I : LongInt; B : Boolean); Begin JxBool(JxValAt(M, I)^, B); End;

{ execution synchrone du corps ; False et exception si erreur }
Function JxModExec(M : LongInt) : Boolean;
Var Co, P : LongInt; U, R : TJx;
Begin
  JxModExec := False;
  Co := JxValAt(M, MR_CO)^.P;
  JxUndef(U);
  If Not JxCoResume(Co, GM_NEXT, U, R, 0) Then Exit;
  P := JxSlot(Co, 2)^.P;
  If JxSlot(P, 0)^.N = PS_REJECTED Then
  Begin
    PJxL(P + 36)^ := 1;            { rejet traite }
    JxThrowV(JxSlot(P, 1)^);
    Exit;
  End;
  JxModExec := True;
End;

Procedure JxModAsyncRejected(M : LongInt; Var E : TJx); Forward;
Procedure JxModAsyncFulfilled(M : LongInt); Forward;

Procedure JxModExecAsync(M : LongInt);
Var Co, P, F, G : LongInt; U, R, OnF, OnR : TJx;
Begin
  Co := JxValAt(M, MR_CO)^.P;
  JxUndef(U);
  JxCoResume(Co, GM_NEXT, U, R, 0);
  If JxExc Then
  Begin
    R := JxExcV; JxExc := False;
    JxModAsyncRejected(M, R);
    Exit;
  End;
  P := JxSlot(Co, 2)^.P;
  F := JxNewNative(JxNatModFul, 0, 1, False);
  JxSlot(F, 1)^.K := JX_INTERNAL; JxSlot(F, 1)^.P := M;
  G := JxNewNative(JxNatModRej, 0, 1, False);
  JxSlot(G, 1)^.K := JX_INTERNAL; JxSlot(G, 1)^.P := M;
  JxObjV(OnF, F); JxObjV(OnR, G);
  JxPromiseThen(P, OnF, OnR, 0);
End;

Procedure NatModFul(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxModAsyncFulfilled(JxSlot(JxCurFn, 1)^.P);
End;

Procedure NatModRej(Argc, Argv : LongInt; Var This_, R : TJx);
Var E : TJx;
Begin
  E := JxArg(Argc, Argv, 0)^;
  JxModAsyncRejected(JxSlot(JxCurFn, 1)^.P, E);
End;

Procedure JxModCapResolve(M : LongInt);
Var U : TJx;
Begin
  JxUndef(U);
  If JxValAt(M, MR_CAP)^.K = JX_OBJ Then JxFulfill(JxValAt(M, MR_CAP)^.P, U);
End;

Function MrRoot(M : LongInt) : LongInt;
Begin
  If JxValAt(M, MR_ROOT)^.K = JX_INTERNAL Then MrRoot := JxValAt(M, MR_ROOT)^.P Else MrRoot := M;
End;

Procedure JxGatherAncestors(M : LongInt; Var L : LongInt);
Var I, J, P : LongInt; Found : Boolean;
Begin
  For I := 0 To LsN(MrPtr(M, MR_PARENTS)) - 1 Do
  Begin
    P := LsAt(MrPtr(M, MR_PARENTS), I)^.P;
    Found := False;
    For J := 0 To LsN(L) - 1 Do
      If LsAt(L, J)^.P = P Then Found := True;
    If Found Or MrBool(MrRoot(P), MR_HASERR) Then Continue;
    MrSetNum(P, MR_PEND, MrNum(P, MR_PEND) - 1);
    If MrNum(P, MR_PEND) = 0 Then
    Begin
      LsPushPtr(L, P);
      If Not MrBool(P, MR_TLA) Then JxGatherAncestors(P, L);
    End;
  End;
End;

Procedure JxModAsyncFulfilled(M : LongInt);
Var L, I, J, N, T, X : LongInt; E : TJx; V : TJx;
Begin
  If MrNum(M, MR_STATUS) = MS_EVALUATED Then Exit;
  MrSetBool(M, MR_ASYNC, False);
  MrSetNum(M, MR_STATUS, MS_EVALUATED);
  JxModCapResolve(M);
  L := CmNewList;
  JxGatherAncestors(M, L);
  { tri par ordre d'evaluation asynchrone }
  N := LsN(L);
  For I := 1 To N - 1 Do
  Begin
    V := LsAt(L, I)^;
    J := I - 1;
    While (J >= 0) And (MrNum(LsAt(L, J)^.P, MR_ORDER) > MrNum(V.P, MR_ORDER)) Do
    Begin
      LsAt(L, J + 1)^ := LsAt(L, J)^;
      Dec(J);
    End;
    LsAt(L, J + 1)^ := V;
  End;
  For I := 0 To N - 1 Do
  Begin
    X := LsAt(L, I)^.P;
    If MrNum(X, MR_STATUS) = MS_EVALUATED Then Continue;
    If MrBool(X, MR_TLA) Then JxModExecAsync(X)
    Else
    Begin
      If Not JxModExec(X) Then
      Begin
        E := JxExcV; JxExc := False;
        JxModAsyncRejected(X, E);
      End
      Else
      Begin
        MrSetBool(X, MR_ASYNC, False);
        MrSetNum(X, MR_STATUS, MS_EVALUATED);
        JxModCapResolve(X);
      End;
    End;
  End;
End;

Procedure JxModAsyncRejected(M : LongInt; Var E : TJx);
Var I : LongInt;
Begin
  If MrNum(M, MR_STATUS) = MS_EVALUATED Then Exit;
  JxValAt(M, MR_ERR)^ := E;
  MrSetBool(M, MR_HASERR, True);
  MrSetNum(M, MR_STATUS, MS_EVALUATED);
  For I := 0 To LsN(MrPtr(M, MR_PARENTS)) - 1 Do
    JxModAsyncRejected(LsAt(MrPtr(M, MR_PARENTS), I)^.P, E);
  If JxValAt(M, MR_CAP)^.K = JX_OBJ Then JxRejectP(JxValAt(M, MR_CAP)^.P, E);
End;

Function JxInnerEval(M, Index : LongInt; Var Res : LongInt) : Boolean;
Var St, I, R, D : LongInt; Pl : LongInt;
Begin
  JxInnerEval := False;
  St := MrNum(M, MR_STATUS);
  If (St = MS_EVALASYNC) Or (St = MS_EVALUATED) Then
  Begin
    If MrBool(M, MR_HASERR) Then
    Begin
      JxThrowV(JxValAt(M, MR_ERR)^);
      Exit;
    End;
    Res := Index;
    JxInnerEval := True;
    Exit;
  End;
  If St = MS_EVALUATING Then
  Begin
    Res := Index;
    JxInnerEval := True;
    Exit;
  End;
  MrSetNum(M, MR_STATUS, MS_EVALUATING);
  MrSetNum(M, MR_DFS, Index); MrSetNum(M, MR_ANC, Index);
  MrSetNum(M, MR_PEND, 0);
  Inc(Index);
  JxModPush(M);
  For I := 0 To MrNReq(M) - 1 Do
  Begin
    R := MrLoaded(M, I);
    If Not JxInnerEval(R, Index, Index) Then Exit;
    If MrNum(R, MR_STATUS) = MS_EVALUATING Then
    Begin
      If MrNum(R, MR_ANC) < MrNum(M, MR_ANC) Then MrSetNum(M, MR_ANC, MrNum(R, MR_ANC));
    End
    Else
    Begin
      R := MrRoot(R);
      If MrBool(R, MR_HASERR) Then
      Begin
        JxThrowV(JxValAt(R, MR_ERR)^);
        Exit;
      End;
    End;
    If MrBool(R, MR_ASYNC) Then
    Begin
      MrSetNum(M, MR_PEND, MrNum(M, MR_PEND) + 1);
      Pl := MrPtr(R, MR_PARENTS);
      LsPushPtr(Pl, M);
      MrSetPtr(R, MR_PARENTS, Pl);
    End;
  End;
  If (MrNum(M, MR_PEND) > 0) Or MrBool(M, MR_TLA) Then
  Begin
    MrSetBool(M, MR_ASYNC, True);
    Inc(JxModOrder);
    MrSetNum(M, MR_ORDER, JxModOrder);
    If MrNum(M, MR_PEND) = 0 Then JxModExecAsync(M);
  End
  Else If Not JxModExec(M) Then Exit;
  If MrNum(M, MR_ANC) = MrNum(M, MR_DFS) Then
    Repeat
      D := JxModPop;
      If Not MrBool(D, MR_ASYNC) Then MrSetNum(D, MR_STATUS, MS_EVALUATED)
      Else MrSetNum(D, MR_STATUS, MS_EVALASYNC);
      MrSetPtr(D, MR_ROOT, M);
    Until D = M;
  Res := Index;
  JxInnerEval := True;
End;

{ Evaluate() : promesse }
Function JxModEvaluate(M : LongInt) : LongInt;
Var P, I, R, St, SaveSt : LongInt; E, U : TJx;
Begin
  St := MrNum(M, MR_STATUS);
  If (St = MS_EVALASYNC) Or (St = MS_EVALUATED) Then M := MrRoot(M);
  If JxValAt(M, MR_CAP)^.K = JX_OBJ Then
  Begin
    JxModEvaluate := JxValAt(M, MR_CAP)^.P;
    Exit;
  End;
  SaveSt := JxModStack;
  JxModStack := CmNewList;
  P := JxPromiseNew(JxIntr[JI_PROMISEPROTO]);
  JxObjV(JxValAt(M, MR_CAP)^, P);
  If Not JxInnerEval(M, 0, R) Then
  Begin
    E := JxExcV; JxExc := False;
    For I := 0 To LsN(JxModStack) - 1 Do
    Begin
      R := LsAt(JxModStack, I)^.P;
      MrSetNum(R, MR_STATUS, MS_EVALUATED);
      JxValAt(R, MR_ERR)^ := E;
      MrSetBool(R, MR_HASERR, True);
    End;
    JxRejectP(P, E);
  End
  Else If Not MrBool(M, MR_ASYNC) Then
  Begin
    JxUndef(U);
    JxFulfill(P, U);
  End;
  JxModStack := SaveSt;
  JxModEvaluate := P;
End;

{ --- import dynamique --- }
Procedure NatDynFul(Argc, Argv : LongInt; Var This_, R : TJx);
Var V : TJx;
Begin
  JxObjV(V, JxModNamespace(JxSlot(JxCurFn, 2)^.P));
  JxResolveP(JxSlot(JxCurFn, 1)^.P, V);
End;

Procedure NatDynRej(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxRejectP(JxSlot(JxCurFn, 1)^.P, JxArg(Argc, Argv, 0)^);
End;

Procedure JxDynImport(Ref : LongInt; Var Spec, R : TJx);
Var P, S, M, Ev, F, G : LongInt; E, OnF, OnR : TJx;
Begin
  P := JxPromiseNew(JxIntr[JI_PROMISEPROTO]);
  JxObjV(R, P);
  If Not JxToStr(Spec, S) Then
  Begin
    E := JxExcV; JxExc := False;
    JxRejectP(P, E);
    Exit;
  End;
  If Not JxModLoadGraph(MrBaseOf(Ref), S, M) Then
  Begin
    E := JxExcV; JxExc := False;
    JxRejectP(P, E);
    Exit;
  End;
  If Not JxModLink(M) Then
  Begin
    E := JxExcV; JxExc := False;
    JxRejectP(P, E);
    Exit;
  End;
  Ev := JxModEvaluate(M);
  F := JxNewNative(JxNatDynFul, 0, 1, False);
  JxObjV(JxSlot(F, 1)^, P);
  JxSlot(F, 2)^.K := JX_INTERNAL; JxSlot(F, 2)^.P := M;
  G := JxNewNative(JxNatDynRej, 0, 1, False);
  JxObjV(JxSlot(G, 1)^, P);
  JxObjV(OnF, F); JxObjV(OnR, G);
  JxPromiseThen(Ev, OnF, OnR, 0);
End;

Function JxImportMeta(Ref : LongInt) : LongInt;
Var O : LongInt; V : TJx;
Begin
  If Not MrIsRecord(Ref) Then
  Begin
    JxImportMeta := JxObjNew(JC_OBJECT, 0);
    Exit;
  End;
  If JxValAt(Ref, MR_META)^.K = JX_OBJ Then
  Begin
    JxImportMeta := JxValAt(Ref, MR_META)^.P;
    Exit;
  End;
  O := JxObjNew(JC_OBJECT, 0);
  JxStrV(V, JxValAt(Ref, MR_URL)^.P);
  JxPropAdd(O, JxAtomP('url'), JP_WEC, V);
  JxObjV(JxValAt(Ref, MR_META)^, O);
  JxImportMeta := O;
End;

{ execution d'un module principal : False et exception en cas d'echec }
Function JxRunModule(Spec : LongInt) : Boolean;
Var M, P : LongInt;
Begin
  JxRunModule := False;
  JxExc := False;
  If Not JxModLoadGraph(JxModBaseUrl, Spec, M) Then Exit;
  If Not JxModLink(M) Then Exit;
  P := JxModEvaluate(M);
  JxRunJobs;
  If JxSlot(P, 0)^.N = PS_REJECTED Then
  Begin
    JxThrowV(JxSlot(P, 1)^);
    Exit;
  End;
  JxRunModule := True;
End;

Procedure JxInitModules;
Begin
  If @JxModResolveHook = Nil Then JxModResolveHook := JxDefaultResolve;
  If @JxModFetchHook = Nil Then JxModFetchHook := JxDefaultFetch;
  JxModReg := CmNewList;
  JxModStack := 0; JxModSess := 0; JxModInit := 0;
  JxRoot(LongInt(@JxModReg), 1, 1);
  JxRoot(LongInt(@JxModStack), 1, 1);
  JxRoot(LongInt(@JxModSess), 1, 1);
  JxRoot(LongInt(@JxModBaseUrl), 1, 1);
  JxNatModFul := JxNatReg(NatModFul);
  JxNatModRej := JxNatReg(NatModRej);
  JxNatDynFul := JxNatReg(NatDynFul);
  JxNatDynRej := JxNatReg(NatDynRej);
End;
