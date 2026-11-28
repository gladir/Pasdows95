{ ==================================================================== }
{ Moteur Jx : analyse des instructions, fonctions et classes            }
{ ==================================================================== }

Type
  TJxPsCtx = Record
    Strict, Gen, Async, InFunc, Method, CtorDerived, Arrow, ClassField, StaticBlk,
    NewTargetOk, SuperCallOk, SuperPropOk, YieldSeen, AwaitSeen, AwaitIdentSeen : Boolean;
    Iter, Switch, NLabel, LabelBase, FnNode : LongInt;
  End;

Procedure PsSaveCtx(Var C : TJxPsCtx);
Begin
  C.Strict := PsStrict; C.Gen := PsGen; C.Async := PsAsync; C.InFunc := PsInFunc;
  C.Method := PsMethod; C.CtorDerived := PsCtorDerived; C.Arrow := PsArrow;
  C.ClassField := PsClassField; C.StaticBlk := PsStaticBlk; C.NewTargetOk := PsNewTargetOk;
  C.SuperCallOk := PsSuperCallOk; C.SuperPropOk := PsSuperPropOk; C.YieldSeen := PsYieldSeen;
  C.AwaitSeen := PsAwaitSeen; C.AwaitIdentSeen := PsAwaitIdentSeen;
  C.Iter := PsIter; C.Switch := PsSwitch; C.NLabel := PsNLabel; C.LabelBase := PsLabelBase;
  C.FnNode := PsFnNode;
End;

Procedure PsRestoreCtx(Var C : TJxPsCtx);
Begin
  PsStrict := C.Strict; PsGen := C.Gen; PsAsync := C.Async; PsInFunc := C.InFunc;
  PsMethod := C.Method; PsCtorDerived := C.CtorDerived; PsArrow := C.Arrow;
  PsClassField := C.ClassField; PsStaticBlk := C.StaticBlk; PsNewTargetOk := C.NewTargetOk;
  PsSuperCallOk := C.SuperCallOk; PsSuperPropOk := C.SuperPropOk; PsYieldSeen := C.YieldSeen;
  PsAwaitSeen := C.AwaitSeen; PsAwaitIdentSeen := C.AwaitIdentSeen;
  PsIter := C.Iter; PsSwitch := C.Switch; PsNLabel := C.NLabel; PsLabelBase := C.LabelBase;
  PsFnNode := C.FnNode;
End;

{ noms lies par un motif -> tableau (verification des doublons) }
Var
  PsNames : Array[0..1023] Of LongInt;
  PsNNames : LongInt;

Procedure CollectNames(N : LongInt);
Var P : LongInt;
Begin
  If N = 0 Then Exit;
  Case PJn(N)^.T Of
    N_IDENT :
      If PsNNames < 1024 Then
      Begin
        PsNames[PsNNames] := PJn(N)^.S;
        Inc(PsNNames);
      End;
    N_DEFAULT : CollectNames(PJn(N)^.A);
    N_REST : CollectNames(PJn(N)^.A);
    N_ARRPAT :
      Begin
        P := PJn(N)^.A;
        While P <> 0 Do
        Begin
          If PJn(P)^.T <> N_HOLE Then CollectNames(P);
          P := PJn(P)^.Nx;
        End;
      End;
    N_OBJPAT :
      Begin
        P := PJn(N)^.A;
        While P <> 0 Do
        Begin
          If PJn(P)^.T = N_PATPROP Then CollectNames(PJn(P)^.B) Else CollectNames(P);
          P := PJn(P)^.Nx;
        End;
      End;
  End;
End;

Function HasDupNames : Boolean;
Var I, J : LongInt;
Begin
  HasDupNames := True;
  For I := 0 To PsNNames - 1 Do
    For J := I + 1 To PsNNames - 1 Do
      If PsNames[I] = PsNames[J] Then Exit;
  HasDupNames := False;
End;

Function ParseParams(EndOp : LongInt; Var Simple : Boolean) : LongInt;
Var First, Last, E : LongInt;
Begin
  ParseParams := 0;
  First := 0; Last := 0;
  Simple := True;
  While Not IsP(EndOp) And Not LxErr Do
  Begin
    If IsP(P_ELLIPSIS) Then
    Begin
      E := JnNew(N_REST);
      LxNext;
      PJn(E)^.A := ParseBindingTarget;
      Simple := False;
      ListAdd(First, Last, E);
      If IsP(P_ASSIGN) Then PsErr('Rest parameter may not have a default initializer');
      If Not IsP(EndOp) Then PsErr('Rest parameter must be last formal parameter');
      Break;
    End;
    E := ParseBindingElem;
    If (E <> 0) And (PJn(E)^.T <> N_IDENT) Then Simple := False;
    ListAdd(First, Last, E);
    If Not IsP(EndOp) Then Expect(P_COMMA);
  End;
  Expect(EndOp);
  ParseParams := First;
End;

{ verifications des parametres apres le corps (mode strict connu) }
Procedure CheckParams(Params : LongInt; Strict, Simple, NoDup : Boolean);
Var P, I : LongInt;
Begin
  PsNNames := 0;
  P := Params;
  While P <> 0 Do
  Begin
    CollectNames(P);
    P := PJn(P)^.Nx;
  End;
  If (Strict Or Not Simple Or NoDup) And HasDupNames Then
    PsErr('Duplicate parameter name not allowed in this context');
  If Strict Then
    For I := 0 To PsNNames - 1 Do
    Begin
      If (PsNames[I] = KW[K_EVAL]) Or (PsNames[I] = KW[K_ARGUMENTS]) Then
        PsErr('Unexpected eval or arguments in strict mode')
      Else If (KwIndex(PsNames[I]) >= K_NRES) And (KwIndex(PsNames[I]) < K_NSTRICT) Then
        PsErr('Unexpected strict mode reserved word');
    End;
End;

{ corps entre accolades : instructions avec prologue de directives }
Var PsUseStrictHere : Boolean;

Function ParseFuncBody : LongInt;
Var L : LongInt;
Begin
  ParseFuncBody := 0;
  Expect(P_LBRACE);
  L := ParseStatementList(P_RBRACE, True);
  ParseFuncBody := L;
End;

{ suite d'une fonction flechee : le jeton courant est => }
Function ParseArrowRest(Params : LongInt; Flags, StartPos, StartLine : LongInt) : LongInt;
Var F : LongInt; C : TJxPsCtx; Simple, WasStrict : Boolean;
Begin
  ParseArrowRest := 0;
  F := JnNew(N_FUNC);
  PJn(F)^.Pos := StartPos; PJn(F)^.Line := StartLine;
  PJn(F)^.Op := Flags Or FN_ARROW;
  PJn(F)^.A := Params;
  PJn(F)^.Fl := NF_ANON;
  Simple := (Flags And FN_SIMPLE) <> 0;
  If Not IsP(P_ARROW) Or LxTokNL Then
  Begin
    PsUnexpected;
    ParseArrowRest := F;
    Exit;
  End;
  LxNext;
  PsSaveCtx(C);
  PsArrow := True; PsGen := False; PsAsync := (Flags And FN_ASYNC) <> 0; PsInFunc := True;
  PsIter := 0; PsSwitch := 0; PsLabelBase := PsNLabel;
  PsFnNode := F;
  WasStrict := PsStrict;
  PsUseStrictHere := False;
  If IsP(P_LBRACE) Then
  Begin
    PJn(F)^.B := ParseFuncBody;
    If PsUseStrictHere And Not Simple Then
      PsErr('Illegal ''use strict'' directive in function with non-simple parameter list');
    PJn(F)^.En := LxTokE;
    Expect(P_RBRACE);
  End
  Else
  Begin
    PJn(F)^.Op := PJn(F)^.Op Or FN_EXPRBODY;
    PJn(F)^.B := ParseAssign(False);
    PJn(F)^.En := LxTokS;
    If PJn(F)^.B <> 0 Then
      If LxTokS > PJn(F)^.Pos Then PJn(F)^.En := LxTokS;
  End;
  If PsStrict Then PJn(F)^.Op := PJn(F)^.Op Or FN_STRICT;
  CheckParams(Params, PsStrict, Simple, True);
  { usages remontant au parent (this, arguments, super) }
  If (PJn(F)^.Op And (FN_USEARGS Or FN_USETHIS Or FN_HASSUPERPROP Or FN_SUPERCALL Or FN_DIRECTEVAL)) <> 0 Then
    If C.FnNode <> 0 Then
      PJn(C.FnNode)^.Op := PJn(C.FnNode)^.Op Or
        (PJn(F)^.Op And (FN_USEARGS Or FN_USETHIS Or FN_HASSUPERPROP Or FN_SUPERCALL Or FN_DIRECTEVAL));
  PsRestoreCtx(C);
  PsStrict := WasStrict;
  ParseArrowRest := F;
End;

{ fonction : declaration, expression ou methode (le jeton courant est
  'function' ou, pour une methode, '(') }
Function ParseFunction(Kind, Flags : LongInt; IsDecl : Boolean) : LongInt;
Var F, Name, Params, NameLine : LongInt; C : TJxPsCtx; Simple, IsMethod, NameEsc : Boolean;
Begin
  ParseFunction := 0;
  F := JnNew(N_FUNC);
  IsMethod := (Flags And (FN_METHOD Or FN_GETTER Or FN_SETTER)) <> 0;
  Name := 0; NameEsc := False; NameLine := 0;
  If Not IsMethod Then
  Begin
    LxNext;                        { function }
    If IsP(P_STAR) Then
    Begin
      Flags := Flags Or FN_GEN;
      LxNext;
    End;
    If LxTokT = T_ID Then
    Begin
      Name := LxTokStr; NameEsc := (LxTokFl And 1) <> 0;
      NameLine := LxTokLine;
      { le nom d'une expression suit les regles de la fonction elle-meme }
      If IsDecl Then PsCheckIdent(Name, True)
      Else
      Begin
        If ((Flags And FN_GEN) <> 0) And (Name = KW[K_YIELD]) Then PsErr('Unexpected reserved word ''yield''')
        Else If ((Flags And FN_ASYNC) <> 0) And (Name = KW[K_AWAIT]) Then PsErr('Unexpected reserved word ''await''')
        Else If (Name = KW[K_YIELD]) And Not PsStrict And Not ((Flags And FN_GEN) <> 0) Then
        Begin
          If PsGen And IsDecl Then PsCheckIdent(Name, True);
        End
        Else If (Name = KW[K_AWAIT]) And Not PsModule And Not ((Flags And FN_ASYNC) <> 0) Then
        Begin
        End
        Else PsCheckIdent(Name, True);
      End;
      LxNext;
    End
    Else If IsDecl And (Kind <> 1) Then
    Begin
      PsUnexpected;
      ParseFunction := F;
      Exit;
    End;
    If Not IsDecl Then
    Begin
      If Name <> 0 Then Flags := Flags Or FN_NAMEDEXPR;
    End
    Else Flags := Flags Or FN_DECL;
  End;
  If Name = 0 Then PJn(F)^.Fl := NF_ANON;
  PJn(F)^.S := Name;
  PsSaveCtx(C);
  PsGen := (Flags And FN_GEN) <> 0;
  PsAsync := (Flags And FN_ASYNC) <> 0;
  PsInFunc := True; PsArrow := False; PsClassField := False; PsStaticBlk := False;
  PsIter := 0; PsSwitch := 0; PsLabelBase := PsNLabel;
  PsNewTargetOk := True;
  PsSuperPropOk := IsMethod;
  PsSuperCallOk := (Flags And FN_DERIVED) <> 0;
  PsMethod := IsMethod;
  PsFnNode := F;
  PJn(F)^.Op := Flags;
  If Not IsP(P_LPAREN) Then
  Begin
    PsUnexpected;
    PsRestoreCtx(C);
    ParseFunction := F;
    Exit;
  End;
  LxNext;
  PsYieldSeen := False; PsAwaitSeen := False;
  Params := ParseParams(P_RPAREN, Simple);
  If PsGen And PsYieldSeen Then PsErr('Yield expression not allowed in formal parameter');
  If PsAsync And PsAwaitSeen Then PsErr('Illegal await-expression in formal parameters of async function');
  PJn(F)^.A := Params;
  If Simple Then PJn(F)^.Op := PJn(F)^.Op Or FN_SIMPLE;
  If ((Flags And FN_GETTER) <> 0) And (Params <> 0) Then PsErr('Getter must not have any formal parameters.');
  If ((Flags And FN_SETTER) <> 0) And ((ListLen(Params) <> 1) Or (PJn(Params)^.T = N_REST)) Then
    PsErr('Setter must have exactly one formal parameter.');
  PsUseStrictHere := False;
  PJn(F)^.B := ParseFuncBody;
  If PsUseStrictHere And Not Simple Then
    PsErr('Illegal ''use strict'' directive in function with non-simple parameter list');
  PJn(F)^.En := LxTokE;
  If Not LxErr Then
  Begin
    If PsStrict Then PJn(F)^.Op := PJn(F)^.Op Or FN_STRICT;
    CheckParams(Params, PsStrict, Simple, IsMethod Or ((Flags And FN_CLASSCTOR) <> 0));
    If PsStrict And (Name <> 0) And ((Name = KW[K_EVAL]) Or (Name = KW[K_ARGUMENTS])) Then
      PsErr('Unexpected eval or arguments in strict mode');
    If PsStrict And (Name <> 0) And (KwIndex(Name) >= K_NRES) And (KwIndex(Name) < K_NSTRICT) Then
      PsErr('Unexpected strict mode reserved word');
  End;
  PsRestoreCtx(C);
  { accolade finale }
  LxNext;
  ParseFunction := F;
End;

{ --- classes --- }
Function ParseClassMember(Derived : Boolean; Var Ctor : LongInt; PrivBase : LongInt) : LongInt;
Var M, K, Fl, Flags, St, StL, Kind, I : LongInt; IsStatic, IsName : Boolean; A : LongInt;
    C : TJxPsCtx; F : LongInt;
Begin
  ParseClassMember := 0;
  M := JnNew(N_CLSMEM);
  St := LxTokS; StL := LxTokLine;
  IsStatic := False;
  Flags := 0;
  Kind := PK_METHOD;
  If IsKw(K_STATIC) Then
  Begin
    Peek;
    If (PkT = T_PUNC) And (PkOp = P_LBRACE) Then
    Begin
      { bloc statique }
      LxNext;
      PJn(M)^.Op := PK_BLOCK; PJn(M)^.Fl := NF_STATIC;
      F := JnNew(N_FUNC);
      PJn(F)^.Op := FN_METHOD Or FN_STATICBLK Or FN_STRICT Or FN_SIMPLE;
      PsSaveCtx(C);
      PsInFunc := False; PsGen := False; PsAsync := False; PsArrow := False;
      PsStaticBlk := True; PsClassField := True; PsSuperPropOk := True; PsSuperCallOk := False;
      PsNewTargetOk := True; PsIter := 0; PsSwitch := 0; PsLabelBase := PsNLabel;
      PsFnNode := F;
      LxNext;
      PJn(F)^.B := ParseStatementList(P_RBRACE, False);
      PsRestoreCtx(C);
      LxNext;
      PJn(M)^.B := F;
      ParseClassMember := M;
      Exit;
    End;
    If Not ((PkT = T_PUNC) And ((PkOp = P_LPAREN) Or (PkOp = P_ASSIGN) Or (PkOp = P_SEMI) Or
            (PkOp = P_RBRACE))) And Not ((PkNL) And Not ((PkT = T_ID) Or (PkT = T_STR) Or
            (PkT = T_NUM) Or (PkT = T_PRIV) Or ((PkT = T_PUNC) And ((PkOp = P_LBRACK) Or (PkOp = P_STAR))))) Then
    Begin
      IsStatic := True;
      LxNext;
    End;
  End;
  If IsKw(K_ASYNC) Then
  Begin
    Peek;
    If Not ((PkT = T_PUNC) And ((PkOp = P_LPAREN) Or (PkOp = P_ASSIGN) Or (PkOp = P_SEMI) Or
            (PkOp = P_RBRACE))) And Not PkNL Then
    Begin
      Flags := FN_ASYNC;
      LxNext;
    End;
  End;
  If IsP(P_STAR) Then
  Begin
    Flags := Flags Or FN_GEN;
    LxNext;
  End;
  If (Flags = 0) And (IsKw(K_GET) Or IsKw(K_SET)) Then
  Begin
    Peek;
    If Not ((PkT = T_PUNC) And ((PkOp = P_LPAREN) Or (PkOp = P_ASSIGN) Or (PkOp = P_SEMI) Or
            (PkOp = P_RBRACE))) And Not (PkNL And Not ((PkT = T_ID) Or (PkT = T_STR) Or (PkT = T_NUM) Or
            (PkT = T_PRIV) Or ((PkT = T_PUNC) And (PkOp = P_LBRACK)))) Then
    Begin
      If IsKw(K_GET) Then Kind := PK_GET Else Kind := PK_SET;
      LxNext;
    End;
  End;
  IsName := LxTokT = T_ID;
  A := LxTokStr;
  K := ParsePropName(Fl, True);
  If LxErr Then Exit;
  If IsStatic Then Fl := Fl Or NF_STATIC;
  PJn(M)^.A := K; PJn(M)^.Fl := Fl;
  If (Fl And NF_PRIVATE) <> 0 Then
  Begin
    If PJn(K)^.S = KW[K_CONSTRUCTOR] Then PsErr('Classes may not have a private field named ''#constructor''');
    { doublons : seule une paire get/set de meme genre est permise }
    For I := PrivBase To PsNPriv - 1 Do
      If (PsPrivNames[I] And Not 3) = PJn(K)^.S Then
      Begin
        If Not (((Kind = PK_GET) Or (Kind = PK_SET)) And ((PsPrivNames[I] And 3) <> 0) And
               ((PsPrivNames[I] And 3) <> Kind)) Then
          PsErr('Identifier ''#' + JxPStr(PJn(K)^.S) + ''' has already been declared');
      End;
    { atomes alignes sur 8 : 2 bits libres pour le genre ; statique distingue
      par un enregistrement separe (simplifie) }
    If PsNPriv < 256 Then
    Begin
      If (Kind = PK_GET) Or (Kind = PK_SET) Then PsPrivNames[PsNPriv] := PJn(K)^.S Or Kind
      Else PsPrivNames[PsNPriv] := PJn(K)^.S;
      Inc(PsNPriv);
    End;
  End;
  If IsP(P_LPAREN) Then
  Begin
    { methode }
    If ((Fl And (NF_COMPUTED Or NF_PRIVATE Or NF_STATIC)) = 0) And (PJn(K)^.T = N_STR) And
       (PJn(K)^.S = KW[K_CONSTRUCTOR]) Then
    Begin
      If (Kind <> PK_METHOD) Or (Flags <> 0) Then PsErr('Class constructor may not be an accessor')
      Else If Ctor <> 0 Then PsErr('A class may only have one constructor');
      Kind := PK_CTOR;
      Flags := FN_CLASSCTOR;
      If Derived Then Flags := Flags Or FN_DERIVED;
      Ctor := M;
    End;
    If ((Fl And (NF_COMPUTED Or NF_PRIVATE)) = 0) And IsStatic And (PJn(K)^.T = N_STR) And
       (PJn(K)^.S = JxAt[A_PROTOTYPE]) Then
      PsErr('Classes may not have a static property named ''prototype''');
    If Kind = PK_GET Then Flags := Flags Or FN_GETTER
    Else If Kind = PK_SET Then Flags := Flags Or FN_SETTER;
    PJn(M)^.Op := Kind;
    PJn(M)^.B := ParseMethod(0, Flags, St, StL);
  End
  Else
  Begin
    { champ }
    If (Kind <> PK_METHOD) Or (Flags <> 0) Then
    Begin
      PsUnexpected;
      Exit;
    End;
    If ((Fl And (NF_COMPUTED Or NF_PRIVATE)) = 0) And (PJn(K)^.T = N_STR) And
       ((PJn(K)^.S = KW[K_CONSTRUCTOR]) Or (IsStatic And (PJn(K)^.S = JxAt[A_PROTOTYPE]))) Then
      PsErr('Classes may not have a field named ''constructor''');
    PJn(M)^.Op := PK_FIELD;
    If IsP(P_ASSIGN) Then
    Begin
      LxNext;
      F := JnNew(N_FUNC);
      PJn(F)^.Op := FN_METHOD Or FN_FIELDINIT Or FN_STRICT Or FN_SIMPLE Or FN_EXPRBODY;
      PsSaveCtx(C);
      PsInFunc := True; PsGen := False; PsAsync := False; PsArrow := False;
      PsClassField := True; PsSuperPropOk := True; PsSuperCallOk := False; PsNewTargetOk := True;
      PsIter := 0; PsSwitch := 0; PsLabelBase := PsNLabel;
      PsFnNode := F;
      PJn(F)^.Pos := LxTokS;
      PJn(F)^.B := ParseAssign(False);
      PJn(F)^.En := LxTokS;
      PsRestoreCtx(C);
      PJn(M)^.B := F;
    End;
    Semi;
  End;
  ParseClassMember := M;
End;

Function ParseClass(IsDecl : Boolean) : LongInt;
Var N, First, Last, M, Ctor, PrivBase, UseBase, I, J, K : LongInt; C : TJxPsCtx; Found, WasIn : Boolean;
Begin
  ParseClass := 0;
  N := JnNew(N_CLASS);
  LxNext;
  PsSaveCtx(C);
  PsStrict := True;
  If (LxTokT = T_ID) And Not IsKw(K_EXTENDS) Then
  Begin
    PsCheckIdent(LxTokStr, True);
    If LxTokStr = KW[K_LET] Then PsErr('let is disallowed as a lexically bound name');
    PJn(N)^.S := LxTokStr;
    LxNext;
  End
  Else If IsDecl Then
  Begin
    PsUnexpected;
    ParseClass := N;
    Exit;
  End;
  If PJn(N)^.S = 0 Then PJn(N)^.Fl := NF_ANON;
  If IsKw(K_EXTENDS) Then
  Begin
    LxNext;
    PJn(N)^.A := ParseLHS;
  End;
  Expect(P_LBRACE);
  First := 0; Last := 0; Ctor := 0;
  PrivBase := PsNPriv; UseBase := PsNPrivUse;
  WasIn := PsInClass;
  PsInClass := True;
  While Not IsP(P_RBRACE) And Not LxErr Do
  Begin
    If Eat(P_SEMI) Then Continue;
    M := ParseClassMember(PJn(N)^.A <> 0, Ctor, PrivBase);
    ListAdd(First, Last, M);
  End;
  PJn(N)^.En := LxTokE;
  Expect(P_RBRACE);
  PJn(N)^.B := First; PJn(N)^.C := Ctor;
  { noms prives utilises : declares ici ou dans une classe englobante }
  J := UseBase;
  For I := UseBase To PsNPrivUse - 1 Do
  Begin
    Found := False;
    For K := PrivBase To PsNPriv - 1 Do
      If (PsPrivNames[K] And Not 3) = PsPrivUses[I] Then Found := True;
    If Not Found Then
    Begin
      PsPrivUses[J] := PsPrivUses[I];
      Inc(J);
    End;
  End;
  PsNPrivUse := J;
  PsNPriv := PrivBase;
  PsInClass := WasIn;
  If Not PsInClass And (PsNPrivUse > 0) And Not PsEval Then
    PsErr('Private field ''#' + JxPStr(PsPrivUses[0]) + ''' must be declared in an enclosing class');
  PsRestoreCtx(C);
  ParseClass := N;
End;

{ --- instructions --- }
Function ParseStatement(Kind : LongInt) : LongInt; Forward;
{ Kind : 0 liste (declarations permises), 1 corps simple (if, boucles),
  2 corps d'une etiquette }

Function ParseVarDecl(Op : LongInt; NoIn, InFor : Boolean) : LongInt;
Var N, First, Last, D, T : LongInt;
Begin
  ParseVarDecl := 0;
  N := JnNew(N_VAR); PJn(N)^.Op := Op;
  First := 0; Last := 0;
  Repeat
    D := JnNew(N_DECL);
    If (Op > 0) And IsKwEsc(K_LET) Then PsErr('let is disallowed as a lexically bound name');
    T := ParseBindingTarget;
    PJn(D)^.A := T;
    If Eat(P_ASSIGN) Then PJn(D)^.B := ParseAssign(NoIn)
    Else If Not InFor Then
    Begin
      If (Op = 2) Then PsErr('Missing initializer in const declaration')
      Else If (T <> 0) And (PJn(T)^.T <> N_IDENT) Then PsErr('Missing initializer in destructuring declaration');
    End;
    ListAdd(First, Last, D);
  Until Not Eat(P_COMMA) Or LxErr;
  PJn(N)^.A := First;
  ParseVarDecl := N;
End;

{ let suivi d'un debut de liaison : declaration }
Function LetDecl : Boolean;
Begin
  LetDecl := False;
  If Not IsKw(K_LET) Then Exit;
  Peek;
  If (PkT = T_PUNC) And ((PkOp = P_LBRACK) Or (PkOp = P_LBRACE)) Then LetDecl := True
  Else If (PkT = T_ID) And Not (PkNL And ((PkStr = KW[K_IN]) Or (PkStr = KW[K_INSTANCEOF]))) Then
  Begin
    If (PkStr = KW[K_IN]) Or (PkStr = KW[K_INSTANCEOF]) Or (PkStr = KW[K_OF]) Then Exit;
    LetDecl := True;
  End;
End;

Procedure PushLabel(A : LongInt; IsLoop : Boolean);
Var I : LongInt;
Begin
  For I := PsLabelBase To PsNLabel - 1 Do
    If PsLabels[I] = A Then
    Begin
      PsErr('Label ''' + JxPStr(A) + ''' has already been declared');
      Exit;
    End;
  If PsNLabel < 64 Then
  Begin
    PsLabels[PsNLabel] := A; PsLabelLoop[PsNLabel] := IsLoop;
    Inc(PsNLabel);
  End;
End;

Function FindLabel(A : LongInt; NeedLoop : Boolean) : Boolean;
Var I : LongInt;
Begin
  FindLabel := False;
  For I := PsNLabel - 1 DownTo PsLabelBase Do
    If PsLabels[I] = A Then
    Begin
      FindLabel := Not NeedLoop Or PsLabelLoop[I];
      Exit;
    End;
End;

Function IsLoopStart : Boolean;
Begin
  IsLoopStart := IsKw(K_FOR) Or IsKw(K_WHILE) Or IsKw(K_DO);
End;

Function ParseBlock : LongInt;
Var N : LongInt;
Begin
  ParseBlock := 0;
  N := JnNew(N_BLOCK);
  Expect(P_LBRACE);
  PJn(N)^.A := ParseStatementList(P_RBRACE, False);
  LxNext;
  ParseBlock := N;
End;

Function ParseFor : LongInt;
Var N, Init, Op, St, StL, T : LongInt; IsAwait, IsDecl, StartLet, StartAsync : Boolean;
Begin
  ParseFor := 0;
  St := LxTokS; StL := LxTokLine;
  LxNext;
  IsAwait := False;
  If IsKw(K_AWAIT) Then
  Begin
    If Not PsAsync And Not (PsModule And Not PsInFunc) Then
    Begin
      PsUnexpected;
      ParseFor := 0;
      Exit;
    End;
    IsAwait := True;
    PsAwaitSeen := True;
    LxNext;
  End;
  Expect(P_LPAREN);
  Init := 0; IsDecl := False;
  StartLet := IsKw(K_LET); StartAsync := IsKw(K_ASYNC);
  If IsP(P_SEMI) Then
  Else If IsKw(K_VAR) Then
  Begin
    LxNext;
    Init := ParseVarDecl(0, True, True);
    IsDecl := True;
  End
  Else If IsKw(K_CONST) Or LetDecl Then
  Begin
    If IsKw(K_CONST) Then Op := 2 Else Op := 1;
    LxNext;
    Init := ParseVarDecl(Op, True, True);
    IsDecl := True;
  End
  Else
  Begin
    PsInLit := True;
    Init := ParseExpr(True);
    PsInLit := False;
  End;
  If LxErr Then
  Begin
    ParseFor := 0;
    Exit;
  End;
  If IsKw(K_OF) Or (IsKw(K_IN) And Not IsAwait) Then
  Begin
    If IsKw(K_OF) Then N := JnNew(N_FOROF) Else N := JnNew(N_FORIN);
    PJn(N)^.Pos := St; PJn(N)^.Line := StL;
    If IsAwait Then PJn(N)^.Fl := NF_AWAIT;
    If IsDecl Then
    Begin
      If ListLen(PJn(Init)^.A) <> 1 Then PsErr('Invalid left-hand side in for-loop: must have a single binding.');
      If PJn(PJn(Init)^.A)^.B <> 0 Then
      Begin
        { for (var x = 1 in o) : annexe B, sloppy, var, identifiant }
        If (PJn(N)^.T = N_FOROF) Or PsStrict Or (PJn(Init)^.Op <> 0) Or
           (PJn(PJn(PJn(Init)^.A)^.A)^.T <> N_IDENT) Then
          PsErr('for-in loop variable declaration may not have an initializer.');
      End;
    End
    Else
    Begin
      If (PJn(N)^.T = N_FOROF) And StartLet Then PsErr('The left-hand side of a for-of loop may not be ''let''.');
      If (PJn(N)^.T = N_FOROF) And StartAsync And Not IsAwait And (PJn(Init)^.T = N_IDENT) And
         ((PJn(Init)^.Fl And NF_PAREN) = 0) Then
        PsErr('The left-hand side of a for-of loop may not be ''async''.');
      T := PJn(Init)^.T;
      If ((T = N_OBJECT) Or (T = N_ARRAY)) And ((PJn(Init)^.Fl And NF_PAREN) = 0) Then Init := ToPattern(Init, False)
      Else If Not IsSimpleTarget(Init) Then
      Begin
        If (T = N_CALL) And Not PsStrict Then
        Else PsErr('Invalid left-hand side in for-loop');
      End;
    End;
    PJn(N)^.A := Init;
    LxNext;
    If PJn(N)^.T = N_FOROF Then PJn(N)^.B := ParseAssign(False) Else PJn(N)^.B := ParseExpr(False);
    Expect(P_RPAREN);
    Inc(PsIter);
    PJn(N)^.D := ParseStatement(1);
    Dec(PsIter);
    ParseFor := N;
    Exit;
  End;
  If IsAwait Then PsUnexpected;
  N := JnNew(N_FOR);
  PJn(N)^.Pos := St; PJn(N)^.Line := StL;
  If IsDecl Then
  Begin
    { const sans initialiseur, motif sans initialiseur }
    T := PJn(Init)^.A;
    While T <> 0 Do
    Begin
      If PJn(T)^.B = 0 Then
        If (PJn(Init)^.Op = 2) Or (PJn(PJn(T)^.A)^.T <> N_IDENT) Then
          PsErr('Missing initializer in declaration');
      T := PJn(T)^.Nx;
    End;
  End
  Else CheckNoCoverInit(Init);
  PJn(N)^.A := Init;
  Expect(P_SEMI);
  If Not IsP(P_SEMI) Then PJn(N)^.B := ParseExpr(False);
  Expect(P_SEMI);
  If Not IsP(P_RPAREN) Then PJn(N)^.C := ParseExpr(False);
  Expect(P_RPAREN);
  Inc(PsIter);
  PJn(N)^.D := ParseStatement(1);
  Dec(PsIter);
  ParseFor := N;
End;

Function ParseSwitch : LongInt;
Var N, First, Last, C, BF, BL, S : LongInt; HasDef : Boolean;
Begin
  ParseSwitch := 0;
  N := JnNew(N_SWITCH);
  LxNext;
  Expect(P_LPAREN);
  PJn(N)^.A := ParseExpr(False);
  Expect(P_RPAREN);
  Expect(P_LBRACE);
  First := 0; Last := 0; HasDef := False;
  Inc(PsSwitch);
  While Not IsP(P_RBRACE) And Not LxErr Do
  Begin
    C := JnNew(N_CASE);
    If IsKw(K_CASE) Then
    Begin
      LxNext;
      PJn(C)^.A := ParseExpr(False);
    End
    Else If IsKw(K_DEFAULT) Then
    Begin
      If HasDef Then PsErr('More than one default clause in switch statement');
      HasDef := True;
      PJn(C)^.Fl := 1;
      LxNext;
    End
    Else
    Begin
      PsUnexpected;
      Break;
    End;
    Expect(P_COLON);
    BF := 0; BL := 0;
    While Not IsP(P_RBRACE) And Not IsKw(K_CASE) And Not IsKw(K_DEFAULT) And Not LxErr Do
    Begin
      S := ParseStatement(0);
      ListAdd(BF, BL, S);
    End;
    PJn(C)^.B := BF;
    ListAdd(First, Last, C);
  End;
  Dec(PsSwitch);
  Expect(P_RBRACE);
  PJn(N)^.B := First;
  ParseSwitch := N;
End;

Function ParseTry : LongInt;
Var N : LongInt;
Begin
  ParseTry := 0;
  N := JnNew(N_TRY);
  LxNext;
  PJn(N)^.A := ParseBlock;
  If IsKw(K_CATCH) Then
  Begin
    LxNext;
    PJn(N)^.Fl := 1;
    If Eat(P_LPAREN) Then
    Begin
      PJn(N)^.B := ParseBindingTarget;
      Expect(P_RPAREN);
      { doublons dans le motif du catch }
      PsNNames := 0;
      CollectNames(PJn(N)^.B);
      If HasDupNames Then PsErr('Identifier has already been declared');
    End;
    PJn(N)^.C := ParseBlock;
  End;
  If IsKw(K_FINALLY) Then
  Begin
    LxNext;
    PJn(N)^.D := ParseBlock;
  End;
  If (PJn(N)^.Fl = 0) And (PJn(N)^.D = 0) Then PsErr('Missing catch or finally after try');
  ParseTry := N;
End;

Function ParseStatement(Kind : LongInt) : LongInt;
Var N, A, Op, E, Save : LongInt; IsLoop : Boolean;
Begin
  ParseStatement := 0;
  N := 0;
  ParseStatement := 0;
  If LxErr Then Exit;
  Inc(PsDepth);
  If PsDepth > 400 Then
  Begin
    PsErr('Maximum nesting depth exceeded');
    Exit;
  End;
  If LxTokT = T_PUNC Then
  Begin
    If LxTokOp = P_LBRACE Then N := ParseBlock
    Else If LxTokOp = P_SEMI Then
    Begin
      N := JnNew(N_EMPTY);
      LxNext;
    End;
  End
  Else If (LxTokT = T_ID) And ((LxTokFl And 1) = 0) Then
  Begin
    A := LxTokStr;
    If A = KW[K_VAR] Then
    Begin
      LxNext;
      N := ParseVarDecl(0, False, False);
      Semi;
    End
    Else If (A = KW[K_CONST]) Or ((A = KW[K_LET]) And (Kind = 0) And LetDecl) Then
    Begin
      If Kind <> 0 Then
      Begin
        PsErr('Lexical declaration cannot appear in a single-statement context');
        Exit;
      End;
      If A = KW[K_CONST] Then Op := 2 Else Op := 1;
      LxNext;
      N := ParseVarDecl(Op, False, False);
      Semi;
    End
    Else If A = KW[K_IF] Then
    Begin
      N := JnNew(N_IF);
      LxNext;
      Expect(P_LPAREN);
      PJn(N)^.A := ParseExpr(False);
      Expect(P_RPAREN);
      { annexe B : function dans if (sloppy) }
      If IsKw(K_FUNCTION) And Not PsStrict Then PJn(N)^.B := ParseStatement(3)
      Else PJn(N)^.B := ParseStatement(1);
      If IsKw(K_ELSE) Then
      Begin
        LxNext;
        If IsKw(K_FUNCTION) And Not PsStrict Then PJn(N)^.C := ParseStatement(3)
        Else PJn(N)^.C := ParseStatement(1);
      End;
    End
    Else If A = KW[K_FOR] Then N := ParseFor
    Else If A = KW[K_WHILE] Then
    Begin
      N := JnNew(N_WHILE);
      LxNext;
      Expect(P_LPAREN);
      PJn(N)^.A := ParseExpr(False);
      Expect(P_RPAREN);
      Inc(PsIter);
      PJn(N)^.B := ParseStatement(1);
      Dec(PsIter);
    End
    Else If A = KW[K_DO] Then
    Begin
      N := JnNew(N_DOWHILE);
      LxNext;
      Inc(PsIter);
      PJn(N)^.B := ParseStatement(1);
      Dec(PsIter);
      ExpectKw(K_WHILE);
      Expect(P_LPAREN);
      PJn(N)^.A := ParseExpr(False);
      Expect(P_RPAREN);
      Eat(P_SEMI);
    End
    Else If (A = KW[K_CONTINUE]) Or (A = KW[K_BREAK]) Then
    Begin
      If A = KW[K_CONTINUE] Then N := JnNew(N_CONTINUE) Else N := JnNew(N_BREAK);
      LxNext;
      If (LxTokT = T_ID) And Not LxTokNL And Not IsKw(K_CASE) And Not IsKw(K_DEFAULT) Then
      Begin
        PJn(N)^.S := LxTokStr;
        If Not FindLabel(LxTokStr, PJn(N)^.T = N_CONTINUE) Then
          PsErr('Undefined label ''' + JxPStr(LxTokStr) + '''');
        LxNext;
      End
      Else If PJn(N)^.T = N_CONTINUE Then
      Begin
        If PsIter = 0 Then PsErr('Illegal continue statement: no surrounding iteration statement');
      End
      Else If (PsIter = 0) And (PsSwitch = 0) Then PsErr('Illegal break statement');
      Semi;
    End
    Else If A = KW[K_RETURN] Then
    Begin
      If Not PsInFunc Then PsErr('Illegal return statement');
      N := JnNew(N_RETURN);
      LxNext;
      If Not IsP(P_SEMI) And Not IsP(P_RBRACE) And (LxTokT <> T_EOF) And Not LxTokNL Then
        PJn(N)^.A := ParseExpr(False);
      Semi;
    End
    Else If A = KW[K_WITH] Then
    Begin
      If PsStrict Then PsErr('Strict mode code may not include a with statement');
      N := JnNew(N_WITH);
      LxNext;
      Expect(P_LPAREN);
      PJn(N)^.A := ParseExpr(False);
      Expect(P_RPAREN);
      PJn(N)^.B := ParseStatement(1);
    End
    Else If A = KW[K_SWITCH] Then N := ParseSwitch
    Else If A = KW[K_THROW] Then
    Begin
      N := JnNew(N_THROW);
      LxNext;
      If LxTokNL Then PsErr('Illegal newline after throw');
      PJn(N)^.A := ParseExpr(False);
      Semi;
    End
    Else If A = KW[K_TRY] Then N := ParseTry
    Else If A = KW[K_DEBUGGER] Then
    Begin
      N := JnNew(N_DEBUGGER);
      LxNext;
      Semi;
    End
    Else If A = KW[K_FUNCTION] Then
    Begin
      If (Kind = 1) Or ((Kind = 2) And PsStrict) Then
      Begin
        PsErr('In strict mode code, functions can only be declared at top level or inside a block.');
        Exit;
      End;
      N := JnNew(N_FUNCDECL);
      PJn(N)^.A := ParseFunction(0, 0, True);
      If (Kind >= 2) And ((PJn(PJn(N)^.A)^.Op And (FN_GEN Or FN_ASYNC)) <> 0) Then
        PsErr('Generators can only be declared at the top level or inside a block');
      If Kind = 3 Then PJn(N)^.Fl := 1;     { dans un if (annexe B) }
    End
    Else If (A = KW[K_ASYNC]) Then
    Begin
      Peek;
      If (PkT = T_ID) And (PkStr = KW[K_FUNCTION]) And ((PkFl And 1) = 0) And Not PkNL Then
      Begin
        If Kind <> 0 Then
        Begin
          PsErr('Async functions can only be declared at the top level or inside a block.');
          Exit;
        End;
        Save := LxTokS;
        LxNext;
        N := JnNew(N_FUNCDECL);
        PJn(N)^.A := ParseFunction(0, FN_ASYNC, True);
        PJn(PJn(N)^.A)^.Pos := Save;
      End;
    End
    Else If A = KW[K_CLASS] Then
    Begin
      If Kind <> 0 Then
      Begin
        PsErr('Unexpected token ''class''');
        Exit;
      End;
      N := JnNew(N_CLASSDECL);
      PJn(N)^.A := ParseClass(True);
    End
    Else If (A = KW[K_IMPORT]) Then
    Begin
      Peek;
      If Not ((PkT = T_PUNC) And ((PkOp = P_LPAREN) Or (PkOp = P_DOT))) Then
      Begin
        PsErr('Cannot use import statement outside a module');
        Exit;
      End;
    End
    Else If (A = KW[K_EXPORT]) Then
    Begin
      PsErr('Unexpected token ''export''');
      Exit;
    End
    Else If (A = KW[K_LET]) And (Kind <> 0) Then
    Begin
      { let [ en tete d'instruction : interdit }
      Peek;
      If (PkT = T_PUNC) And (PkOp = P_LBRACK) Then
      Begin
        PsErr('Lexical declaration cannot appear in a single-statement context');
        Exit;
      End;
    End;
    If (N = 0) And Not LxErr And IsIdent Then
    Begin
      { etiquette ? }
      Peek;
      If (PkT = T_PUNC) And (PkOp = P_COLON) Then
      Begin
        A := LxTokStr;
        PsCheckIdent(A, False);
        If (A = KW[K_YIELD]) And (PsGen Or PsStrict) Then PsErr('Unexpected reserved word');
        LxNext; LxNext;
        N := JnNew(N_LABEL); PJn(N)^.S := A;
        IsLoop := IsLoopStart;
        PushLabel(A, IsLoop);
        If IsKw(K_FUNCTION) Then
        Begin
          If PsStrict Or (Kind = 1) Then
          Begin
            PsErr('In strict mode code, functions can only be declared at top level or inside a block.');
            Exit;
          End;
          PJn(N)^.A := ParseStatement(2);
        End
        Else PJn(N)^.A := ParseStatement(1);
        Dec(PsNLabel);
        Dec(PsDepth);
        ParseStatement := N;
        Exit;
      End;
    End;
  End;
  If (N = 0) And Not LxErr Then
  Begin
    { instruction d'expression }
    E := ParseExpr(False);
    N := JnNew(N_EXPRSTMT);
    PJn(N)^.A := E;
    If E <> 0 Then
    Begin
      PJn(N)^.Pos := PJn(E)^.Pos; PJn(N)^.Line := PJn(E)^.Line;
    End;
    Semi;
  End;
  Dec(PsDepth);
  ParseStatement := N;
End;

{ liste d'instructions jusqu'a EndOp (non consomme) ou la fin ;
  Directives : prologue ("use strict") }
Function ParseStatementList(EndOp : LongInt; Directives : Boolean) : LongInt;
Var First, Last, S, E : LongInt; InPro, OctSeen : Boolean;
Begin
  ParseStatementList := 0;
  First := 0; Last := 0;
  InPro := Directives; OctSeen := False;
  While Not LxErr Do
  Begin
    If EndOp = 0 Then
    Begin
      If LxTokT = T_EOF Then Break;
    End
    Else If IsP(EndOp) Then Break
    Else If LxTokT = T_EOF Then
    Begin
      PsUnexpected;
      Break;
    End;
    S := ParseStatement(0);
    If S = 0 Then Break;
    If InPro Then
    Begin
      E := PJn(S)^.A;
      If (PJn(S)^.T = N_EXPRSTMT) And (E <> 0) And (PJn(E)^.T = N_STR) And ((PJn(E)^.Fl And NF_PAREN) = 0) Then
      Begin
        PJn(S)^.Fl := NF_DIRECTIVE;
        If PJn(E)^.Y <> 0 Then OctSeen := True;
        If (PJn(E)^.En - PJn(E)^.Pos = 12) And JxStrEqP(PJn(E)^.S, 'use strict') Then
        Begin
          If OctSeen Then PsErr('Octal escape sequences are not allowed in strict mode');
          PsStrict := True;
          PsUseStrictHere := True;
        End;
      End
      Else InPro := False;
    End;
    ListAdd(First, Last, S);
  End;
  ParseStatementList := First;
End;

{ ==================================================================== }
{ modules : import / export                                              }
{ ==================================================================== }
Var
  PsModWant : Boolean;             { analyser le prochain programme comme un module }
  PsExpNames : Array[0..4095] Of LongInt;
  PsNExp : LongInt;
  PsDefaultAtom : LongInt;

{ chaine bien formee (pas de substitut isole) }
Function PsWellFormed(S : LongInt) : Boolean;
Var I, C, D : LongInt;
Begin
  PsWellFormed := False;
  I := 0;
  While I < JxSLen(S) Do
  Begin
    C := JxSCh(S, I);
    If (C >= $D800) And (C <= $DBFF) Then
    Begin
      If I + 1 >= JxSLen(S) Then Exit;
      D := JxSCh(S, I + 1);
      If (D < $DC00) Or (D > $DFFF) Then Exit;
      Inc(I);
    End
    Else If (C >= $DC00) And (C <= $DFFF) Then Exit;
    Inc(I);
  End;
  PsWellFormed := True;
End;

Procedure PsAddExport(A : LongInt);
Var I : LongInt;
Begin
  For I := 0 To PsNExp - 1 Do
    If PsExpNames[I] = A Then
    Begin
      PsErr('Duplicate export of ''' + JxPStr(A) + '''');
      Exit;
    End;
  If PsNExp < 4096 Then
  Begin
    PsExpNames[PsNExp] := A;
    Inc(PsNExp);
  End;
End;

{ ModuleExportName : nom ou chaine ; IsStr indique une chaine }
Function PsModExportName(Var IsStr : Boolean) : LongInt;
Var A : LongInt;
Begin
  PsModExportName := 0;
  IsStr := False;
  If LxTokT = T_STR Then
  Begin
    If Not PsWellFormed(LxTokStr) Then
    Begin
      PsErr('Invalid module export name: contains unpaired surrogate');
      Exit;
    End;
    A := JxAtom(LxTokStr);
    IsStr := True;
  End
  Else If LxTokT = T_ID Then A := LxTokStr
  Else
  Begin
    PsUnexpected;
    Exit;
  End;
  LxNext;
  PsModExportName := A;
End;

Function PsModSpecifier : LongInt;
Begin
  PsModSpecifier := 0;
  If LxTokT <> T_STR Then
  Begin
    PsUnexpected;
    Exit;
  End;
  PsModSpecifier := JxAtom(LxTokStr);
  LxNext;
End;

{ attributs d'import : with ... (ignores) }
Procedure PsSkipAttributes;
Var Depth : LongInt;
Begin
  If Not IsKw(K_WITH) Then Exit;
  LxNext;
  If Not IsP(P_LBRACE) Then
  Begin
    PsUnexpected;
    Exit;
  End;
  Depth := 0;
  Repeat
    If IsP(P_LBRACE) Then Inc(Depth)
    Else If IsP(P_RBRACE) Then Dec(Depth);
    LxNext;
  Until (Depth = 0) Or LxErr Or (LxTokT = T_EOF);
End;

Function PsImpSpec(Imp, Local : LongInt; Ns : Boolean) : LongInt;
Var N : LongInt;
Begin
  N := JnNew(N_IMPSPEC);
  PJn(N)^.S := Imp; PJn(N)^.S2 := Local;
  If Ns Then PJn(N)^.Op := 1;
  PsImpSpec := N;
End;

Function ParseImportDecl : LongInt;
Var N, First, Last, A, L : LongInt; IsStr : Boolean;
Begin
  N := JnNew(N_IMPORT);
  ParseImportDecl := N;
  LxNext;
  First := 0; Last := 0;
  If LxTokT = T_STR Then
  Begin
    PJn(N)^.S := PsModSpecifier;
    PsSkipAttributes;
    Semi;
    Exit;
  End;
  If (LxTokT = T_ID) And Not IsP(P_LBRACE) Then
  Begin
    PsCheckIdent(LxTokStr, True);
    ListAdd(First, Last, PsImpSpec(PsDefaultAtom, LxTokStr, False));
    LxNext;
    If Not Eat(P_COMMA) Then
    Begin
      If Not IsKw(K_FROM) Then
      Begin
        PsUnexpected;
        Exit;
      End;
    End
    Else If Not (IsP(P_STAR) Or IsP(P_LBRACE)) Then
    Begin
      PsUnexpected;
      Exit;
    End;
  End;
  If IsP(P_STAR) Then
  Begin
    LxNext;
    ExpectKw(K_AS);
    If LxTokT <> T_ID Then
    Begin
      PsUnexpected;
      Exit;
    End;
    PsCheckIdent(LxTokStr, True);
    ListAdd(First, Last, PsImpSpec(0, LxTokStr, True));
    LxNext;
  End
  Else If IsP(P_LBRACE) Then
  Begin
    LxNext;
    While Not IsP(P_RBRACE) And Not LxErr Do
    Begin
      A := PsModExportName(IsStr);
      If LxErr Then Exit;
      If IsKw(K_AS) Then
      Begin
        LxNext;
        If LxTokT <> T_ID Then
        Begin
          PsUnexpected;
          Exit;
        End;
        L := LxTokStr;
        PsCheckIdent(L, True);
        LxNext;
      End
      Else
      Begin
        If IsStr Then
        Begin
          PsErr('Unexpected string: an import name given as a string requires as');
          Exit;
        End;
        L := A;
        PsCheckIdent(L, True);
      End;
      ListAdd(First, Last, PsImpSpec(A, L, False));
      If Not Eat(P_COMMA) Then Break;
    End;
    Expect(P_RBRACE);
  End;
  If LxErr Then Exit;
  ExpectKw(K_FROM);
  PJn(N)^.S := PsModSpecifier;
  PJn(N)^.A := First;
  PsSkipAttributes;
  Semi;
End;

{ noms lies par une declaration exportee }
Procedure PsExportDeclNames(D : LongInt);
Var P, I : LongInt;
Begin
  Case PJn(D)^.T Of
    N_VAR :
      Begin
        PsNNames := 0;
        P := PJn(D)^.A;
        While P <> 0 Do
        Begin
          CollectNames(PJn(P)^.A);
          P := PJn(P)^.Nx;
        End;
        For I := 0 To PsNNames - 1 Do PsAddExport(PsNames[I]);
      End;
    N_FUNCDECL : PsAddExport(PJn(PJn(D)^.A)^.S);
    N_CLASSDECL : PsAddExport(PJn(PJn(D)^.A)^.S);
  End;
End;

Function ParseExportDecl : LongInt;
Var N, First, Last, A, B, Sp, Save, D : LongInt; IsStr, IsStr2, BadLocal : Boolean;
Begin
  N := JnNew(N_EXPORT);
  ParseExportDecl := N;
  LxNext;
  First := 0; Last := 0;
  If IsP(P_STAR) Then
  Begin
    LxNext;
    PJn(N)^.Op := EX_STAR;
    If IsKw(K_AS) Then
    Begin
      LxNext;
      A := PsModExportName(IsStr);
      If LxErr Then Exit;
      PJn(N)^.S2 := A;
      PsAddExport(A);
    End;
    ExpectKw(K_FROM);
    PJn(N)^.S := PsModSpecifier;
    PsSkipAttributes;
    Semi;
    Exit;
  End;
  If IsP(P_LBRACE) Then
  Begin
    LxNext;
    BadLocal := False;
    While Not IsP(P_RBRACE) And Not LxErr Do
    Begin
      If (LxTokT = T_ID) And (KwIndex(LxTokStr) >= 0) Then BadLocal := True;
      A := PsModExportName(IsStr);
      If LxErr Then Exit;
      If IsStr Then BadLocal := True;
      B := A;
      If IsKw(K_AS) Then
      Begin
        LxNext;
        B := PsModExportName(IsStr2);
        If LxErr Then Exit;
      End;
      Sp := JnNew(N_EXPSPEC);
      PJn(Sp)^.S := A; PJn(Sp)^.S2 := B;
      ListAdd(First, Last, Sp);
      PsAddExport(B);
      If Not Eat(P_COMMA) Then Break;
    End;
    Expect(P_RBRACE);
    If LxErr Then Exit;
    PJn(N)^.A := First;
    If IsKw(K_FROM) Then
    Begin
      LxNext;
      PJn(N)^.Op := EX_FROM;
      PJn(N)^.S := PsModSpecifier;
      PsSkipAttributes;
    End
    Else
    Begin
      PJn(N)^.Op := EX_NAMED;
      If BadLocal Then
      Begin
        PsErr('A reserved word or a string cannot be exported as a local binding');
        Exit;
      End;
    End;
    Semi;
    Exit;
  End;
  If IsKw(K_DEFAULT) Then
  Begin
    LxNext;
    PsAddExport(PsDefaultAtom);
    If IsKw(K_FUNCTION) Then
    Begin
      D := JnNew(N_FUNCDECL);
      PJn(D)^.A := ParseFunction(1, 0, True);
      PJn(N)^.Op := EX_DFLTDECL; PJn(N)^.A := D;
      Exit;
    End;
    If IsKw(K_ASYNC) Then
    Begin
      Peek;
      If (PkT = T_ID) And (PkStr = KW[K_FUNCTION]) And ((PkFl And 1) = 0) And Not PkNL Then
      Begin
        Save := LxTokS;
        LxNext;
        D := JnNew(N_FUNCDECL);
        PJn(D)^.A := ParseFunction(1, FN_ASYNC, True);
        PJn(PJn(D)^.A)^.Pos := Save;
        PJn(N)^.Op := EX_DFLTDECL; PJn(N)^.A := D;
        Exit;
      End;
    End;
    If IsKw(K_CLASS) Then
    Begin
      Peek;
      D := JnNew(N_CLASSDECL);
      If (PkT = T_ID) And (PkStr <> KW[K_EXTENDS]) Then PJn(D)^.A := ParseClass(True)
      Else PJn(D)^.A := ParseClass(False);
      PJn(N)^.Op := EX_DFLTDECL; PJn(N)^.A := D;
      Exit;
    End;
    PJn(N)^.Op := EX_DFLTEXPR;
    PJn(N)^.A := ParseAssign(False);
    Semi;
    Exit;
  End;
  If IsKw(K_VAR) Or IsKw(K_LET) Or IsKw(K_CONST) Or IsKw(K_FUNCTION) Or IsKw(K_CLASS) Or IsKw(K_ASYNC) Then
  Begin
    D := ParseStatement(0);
    If LxErr Then Exit;
    If (D = 0) Or Not ((PJn(D)^.T = N_VAR) Or (PJn(D)^.T = N_FUNCDECL) Or (PJn(D)^.T = N_CLASSDECL)) Then
    Begin
      PsErr('Unexpected token after export');
      Exit;
    End;
    PJn(N)^.Op := EX_DECL; PJn(N)^.A := D;
    PsExportDeclNames(D);
    Exit;
  End;
  PsUnexpected;
End;

Function ParseModuleItems : LongInt;
Var First, Last, S : LongInt;
Begin
  First := 0; Last := 0;
  While Not LxErr And (LxTokT <> T_EOF) Do
  Begin
    S := 0;
    If IsKw(K_IMPORT) Then
    Begin
      Peek;
      If Not ((PkT = T_PUNC) And ((PkOp = P_LPAREN) Or (PkOp = P_DOT))) Then S := ParseImportDecl;
    End
    Else If IsKw(K_EXPORT) Then S := ParseExportDecl;
    If S = 0 Then S := ParseStatement(0);
    If S = 0 Then Break;
    ListAdd(First, Last, S);
  End;
  ParseModuleItems := First;
End;

{ programme (script ou code de eval) ; Src : chaine du moteur }
Function ParseProgram(Src : LongInt; Strict, IsEval, InFunc, Method, Derived, NewTargetOk,
                      InClassField : Boolean) : LongInt;
Var N : LongInt;
Begin
  ParseProgram := 0;
  LxInit(Src);
  LxModule := PsModWant;
  PsStrict := Strict; PsGen := False; PsAsync := False; PsInFunc := False; PsMethod := Method;
  PsCtorDerived := Derived; PsArrow := False; PsClassField := InClassField; PsStaticBlk := False;
  PsModule := False; PsInClass := False; PsNewTargetOk := NewTargetOk; PsSuperCallOk := Derived;
  PsSuperPropOk := Method; PsIter := 0; PsSwitch := 0; PsNLabel := 0; PsLabelBase := 0;
  PsDepth := 0; PsNPriv := 0; PsNPrivUse := 0; PsEval := IsEval; PsFnNode := 0;
  PsAwaitSeen := False; PsYieldSeen := False; PsAwaitIdentSeen := False;
  N := JnNew(N_PROGRAM);
  PsFnNode := N;
  LxNext;
  PsUseStrictHere := False;
  If PsModWant Then
  Begin
    PsModWant := False;
    PsModule := True; PsStrict := True; PsNExp := 0;
    PsDefaultAtom := JxAtomP('default');
    PJn(N)^.A := ParseModuleItems;
    PJn(N)^.Op := FN_STRICT Or FN_MODULE;
    If PsAwaitSeen Then PJn(N)^.Op := PJn(N)^.Op Or FN_TLA;
    PJn(N)^.En := LxLen;
    ParseProgram := N;
    Exit;
  End;
  PJn(N)^.A := ParseStatementList(0, True);
  If PsStrict Then PJn(N)^.Op := FN_STRICT;
  PJn(N)^.En := LxLen;
  ParseProgram := N;
End;
