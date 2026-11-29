{ ==================================================================== }
{ Moteur Jx : production du bytecode (expressions)                      }
{ ==================================================================== }

Const
  OP_DERIVEDRET = 181; OP_PUSHWITH = 182; OP_GLOBALDECL = 183; OP_EVALDECL = 184;
  OP_FUNCN = 185; OP_YSCALL = 186; OP_YIELDRAW = 187; OP_ITERDONEJ = 188; OP_ITERRETCALL = 189;
  OP_MODPAUSE = 190; OP_IMPREF = 191; OP_IMPORTMETA = 192;
  JX_INTERNAL = 9;                 { valeur interne (code, description) }
  { pile de controle }
  CT_SCOPE = 1; CT_FORIN = 2; CT_FOROF = 3; CT_FINALLY = 4; CT_TARGET = 5; CT_FORAWAIT = 6;
  JM_BREAK = 1; JM_CONT = 2; JM_RET = 3;
  { code : decalages de la cellule CODE }
  JK_BC = 4; JK_CONSTS = 8; JK_NAME = 12; JK_SRC = 16; JK_HAND = 24; JK_LINES = 28;
  JK_NARGS = 64; JK_NREGS = 68; JK_MAXSTK = 72; JK_FL = 76; JK_SRCST = 80; JK_SRCEN = 84;
  JK_BCLEN = 88; JK_NHAND = 92; JK_LENGTH = 96; JK_ARGSREG = 100; JK_RESTREG = 104;
  JK_NLINES = 108; JK_SIZE = 112; JK_REF = 32;
  { drapeaux du code }
  CF_STRICT = 1; CF_ARROW = 2; CF_GEN = 4; CF_ASYNC = 8; CF_METHOD = 16; CF_CLASSCTOR = 32;
  CF_DERIVED = 64; CF_ARGS = 128; CF_MAPPED = 256; CF_REST = 512; CF_SCRIPT = 1024;
  CF_EVAL = 2048; CF_GETTER = 4096; CF_SETTER = 8192; CF_CTOR = 16384; CF_FIELDINIT = 32768;
  CF_NOPROTO = 65536; CF_DEFAULTCTOR = $20000; CF_STATICBLK = $40000; CF_MODULE = $80000;

Type
  TJxCg = Record
    Buf, Len, Cap, Consts, NConst, Hand, NHand, HandCap, Lines, NLine, LineCap, LastLine : LongInt;
    Depth, MaxDepth, Fs, Scope, NReg, FnNode, RetReg, FinCode : LongInt;
    NCtl, NLab : LongInt;
    Strict, IsGen, IsAsync, Derived, IsScript, IsEval : Boolean;
    CtBase, ComplReg, CodeFl : LongInt;
  End;

Var
  Cg : TJxCg;
  CtKind, CtBreak, CtCont, CtContPc, CtKindReg, CtValReg, CtFinJmp, CtNComp, CtDepth : Array[0..255] Of LongInt;
  CtCompCode, CtCompTgt, CtCompMode : Array[0..255, 0..15] Of LongInt;
  CtIsLoop, CtIsSwitch : Array[0..255] Of Boolean;
  CgLabA, CgLabT : Array[0..255] Of LongInt;   { etiquettes : atome, entree de controle }
  CgPendLab : Array[0..31] Of LongInt;         { etiquettes en attente du prochain enonce }
  CgNPend : LongInt;
  CgSrcStr : LongInt;              { source du programme (Function.prototype.toString) }
  CgReferrer : LongInt;            { script ou module d origine (import dynamique) }
  JxStkEff : Array[0..255] Of LongInt;

Procedure CgError(Msg : String; N : LongInt);
Begin
  ScError(Msg, N);
End;

{ --- tampon du bytecode --- }
Procedure CgW(W : LongInt);
Var Nw : LongInt;
Begin
  If Cg.Len >= Cg.Cap Then
  Begin
    Nw := JxRawAlloc(Cg.Cap * 8);
    JxCopy(Cg.Buf, Nw, Cg.Len * 4);
    JxRawFree(Cg.Buf);
    Cg.Buf := Nw; Cg.Cap := Cg.Cap * 2;
  End;
  PJxL(Cg.Buf + Cg.Len * 4)^ := W;
  Inc(Cg.Len);
End;

Procedure CgAdj(D : LongInt);
Begin
  Cg.Depth := Cg.Depth + D;
  If Cg.Depth > Cg.MaxDepth Then Cg.MaxDepth := Cg.Depth;
End;

Procedure Op0(Op : LongInt);
Begin
  CgW(Op);
  CgAdj(JxStkEff[Op]);
End;

Procedure Op1(Op, A : LongInt);
Begin
  CgW(Op); CgW(A);
  CgAdj(JxStkEff[Op]);
End;

Procedure Op2(Op, A, B : LongInt);
Begin
  CgW(Op); CgW(A); CgW(B);
  CgAdj(JxStkEff[Op]);
End;

{ saut vers l'avant : renvoie la position de l'operande a corriger }
Function OpJ(Op : LongInt) : LongInt;
Begin
  CgW(Op);
  CgAdj(JxStkEff[Op]);
  OpJ := Cg.Len;
  CgW(-1);
End;

Procedure Patch(At : LongInt);
Begin
  If At >= 0 Then PJxL(Cg.Buf + At * 4)^ := Cg.Len;
End;

Procedure PatchTo(At, Target : LongInt);
Begin
  If At >= 0 Then PJxL(Cg.Buf + At * 4)^ := Target;
End;

{ listes chainees de sauts a corriger : l'operande garde le precedent }
Procedure JList(Var Head : LongInt; At : LongInt);
Begin
  PJxL(Cg.Buf + At * 4)^ := Head;
  Head := At;
End;

Procedure JListPatch(Head, Target : LongInt);
Var Nx : LongInt;
Begin
  While Head >= 0 Do
  Begin
    Nx := PJxL(Cg.Buf + Head * 4)^;
    PJxL(Cg.Buf + Head * 4)^ := Target;
    Head := Nx;
  End;
End;

Procedure OpJmpTo(Op, Target : LongInt);
Begin
  CgW(Op);
  CgAdj(JxStkEff[Op]);
  CgW(Target);
End;

{ --- constantes --- }
Function CgConstV(Var V : TJx) : LongInt;
Var I, Nw, Cap : LongInt; P : PJx;
Begin
  { reutilise les chaines (atomes) et les nombres identiques }
  If (V.K = JX_STR) Or (V.K = JX_NUM) Then
    For I := 0 To Cg.NConst - 1 Do
    Begin
      P := JxValAt(Cg.Consts, I);
      If (P^.K = V.K) And (P^.P = V.P) And ((V.K <> JX_NUM) Or ((P^.N = V.N) And
         (JxIsNegZero(P^.N) = JxIsNegZero(V.N)))) Then
      Begin
        If (V.K = JX_STR) Or Not JxIsNaN(V.N) Then
        Begin
          CgConstV := I;
          Exit;
        End;
      End;
    End;
  Cap := JxValsCap(Cg.Consts);
  If Cg.NConst >= Cap Then
  Begin
    Nw := JxValsNew(Cap * 2 + 8);
    JxCopy(Cg.Consts + 8, Nw + 8, Cg.NConst * 16);
    Cg.Consts := Nw;
  End;
  JxValAt(Cg.Consts, Cg.NConst)^ := V;
  CgConstV := Cg.NConst;
  Inc(Cg.NConst);
End;

{ constante toujours nouvelle (non partagee) }
Function CgConstNew(Var V : TJx) : LongInt;
Var Nw, Cap : LongInt;
Begin
  Cap := JxValsCap(Cg.Consts);
  If Cg.NConst >= Cap Then
  Begin
    Nw := JxValsNew(Cap * 2 + 8);
    JxCopy(Cg.Consts + 8, Nw + 8, Cg.NConst * 16);
    Cg.Consts := Nw;
  End;
  JxValAt(Cg.Consts, Cg.NConst)^ := V;
  CgConstNew := Cg.NConst;
  Inc(Cg.NConst);
End;

Function CgStr(S : LongInt) : LongInt;
Var V : TJx;
Begin
  JxStrV(V, S);
  CgStr := CgConstV(V);
End;

Function CgNumC(D : Double) : LongInt;
Var V : TJx;
Begin
  JxNum(V, D);
  CgNumC := CgConstV(V);
End;

Function CgCell(P : LongInt) : LongInt;
Var V : TJx;
Begin
  V.K := JX_INTERNAL; V.N := 0; V.P := P;
  CgCell := CgConstV(V);
End;

Procedure CgLine(N : LongInt);
Var L, Nw : LongInt;
Begin
  If N = 0 Then Exit;
  L := PJn(N)^.Line;
  If (L = 0) Or (L = Cg.LastLine) Then Exit;
  Cg.LastLine := L;
  If Cg.NLine >= Cg.LineCap Then
  Begin
    Nw := JxRawAlloc(Cg.LineCap * 16);
    JxCopy(Cg.Lines, Nw, Cg.NLine * 8);
    JxRawFree(Cg.Lines);
    Cg.Lines := Nw; Cg.LineCap := Cg.LineCap * 2;
  End;
  PJxL(Cg.Lines + Cg.NLine * 8)^ := Cg.Len;
  PJxL(Cg.Lines + Cg.NLine * 8 + 4)^ := L;
  Inc(Cg.NLine);
End;

Procedure CgHandler(St, En, H, Dp : LongInt);
Var Nw : LongInt;
Begin
  If Cg.NHand >= Cg.HandCap Then
  Begin
    Nw := JxRawAlloc(Cg.HandCap * 32);
    JxCopy(Cg.Hand, Nw, Cg.NHand * 16);
    JxRawFree(Cg.Hand);
    Cg.Hand := Nw; Cg.HandCap := Cg.HandCap * 2;
  End;
  PJxL(Cg.Hand + Cg.NHand * 16)^ := St;
  PJxL(Cg.Hand + Cg.NHand * 16 + 4)^ := En;
  PJxL(Cg.Hand + Cg.NHand * 16 + 8)^ := H;
  PJxL(Cg.Hand + Cg.NHand * 16 + 12)^ := Dp;
  Inc(Cg.NHand);
End;

Function NewReg : LongInt;
Begin
  NewReg := Cg.NReg;
  Inc(Cg.NReg);
End;

{ --- pile de controle --- }
Function CtPush(Kind : LongInt) : LongInt;
Begin
  CtKind[Cg.NCtl] := Kind; CtBreak[Cg.NCtl] := -1; CtCont[Cg.NCtl] := -1; CtContPc[Cg.NCtl] := -1;
  CtIsLoop[Cg.NCtl] := False; CtIsSwitch[Cg.NCtl] := False; CtNComp[Cg.NCtl] := 0; CtFinJmp[Cg.NCtl] := -1;
  CtDepth[Cg.NCtl] := Cg.Depth;
  CtPush := Cg.NCtl;
  If Cg.NCtl < 255 Then Inc(Cg.NCtl);
End;

Procedure CtPop;
Begin
  If Cg.NCtl > 0 Then Dec(Cg.NCtl);
  While (Cg.NLab > 0) And (CgLabT[Cg.NLab - 1] >= Cg.NCtl) Do Dec(Cg.NLab);
End;

{ cible d'un saut : etiquette (0 : la plus proche boucle / switch) }
Function CtFindTarget(Lab : LongInt; Cont : Boolean) : LongInt;
Var I : LongInt;
Begin
  CtFindTarget := -1;
  If Lab <> 0 Then
  Begin
    For I := Cg.NLab - 1 DownTo 0 Do
      If (CgLabA[I] = Lab) And (CgLabT[I] >= Cg.CtBase) Then
      Begin
        CtFindTarget := CgLabT[I];
        Exit;
      End;
    Exit;
  End;
  For I := Cg.NCtl - 1 DownTo Cg.CtBase Do
    If (CtKind[I] = CT_TARGET) And (CtIsLoop[I] Or (Not Cont And CtIsSwitch[I])) Then
    Begin
      CtFindTarget := I;
      Exit;
    End;
End;

Procedure GenExpr(N : LongInt); Forward;
Procedure GenJumpOut(Tgt, Mode : LongInt); Forward;

{ --- liaisons --- }

{ environnements a remonter de la portee courante jusqu'a la portee B }
Function CgHops(B : LongInt) : LongInt;
Var S, H, Target : LongInt;
Begin
  Target := PJbd(B)^.Scope;
  S := Cg.Scope; H := 0;
  While (S <> 0) And (S <> Target) Do
  Begin
    If PJsc(S)^.HasEnv Then Inc(H);
    S := PJsc(S)^.Parent;
  End;
  CgHops := H;
End;

{ liaison accedee comme une globale (niveau du script, var de eval) }
Function IsGlobalBind(B : LongInt) : Boolean;
Var S : LongInt;
Begin
  S := PJbd(B)^.Scope;
  IsGlobalBind := (PJsc(S)^.Kind = SC_SCRIPT) Or
                  ((PJsc(S)^.Kind = SC_EVAL) And Not PJsc(S)^.Strict And
                   ((PJbd(B)^.Kind = BK_VAR) Or (PJbd(B)^.Kind = BK_FUNC)));
End;

Function NeedsTdz(B : LongInt) : Boolean;
Var K : LongInt;
Begin
  K := PJbd(B)^.Kind;
  NeedsTdz := (K = BK_LET) Or (K = BK_CONST) Or (K = BK_CLASS) Or (K = BK_CLASSIN) Or (K = BK_THIS) Or
              ((K = BK_PARAM) And PJsc(PJbd(B)^.Scope)^.ParamScope);
End;

Procedure GenGetBind(B, Name : LongInt; Chk : Boolean);
Begin
  If B = -1 Then
  Begin
    Op1(OP_DGET, CgStr(Name));
    Exit;
  End;
  If IsGlobalBind(B) Then
  Begin
    If PJsc(PJbd(B)^.Scope)^.Kind = SC_EVAL Then Op1(OP_DGET, CgStr(Name))
    Else Op1(OP_GETG, CgStr(Name));
    Exit;
  End;
  If PJbd(B)^.Kind = BK_IMPORT Then
  Begin
    { liaison importee : reference vers l'environnement d'un autre module }
    CgW(OP_GETE); CgW(CgHops(B)); CgW(PJbd(B)^.Slot);
    CgAdj(1);
    Op1(OP_IMPREF, CgStr(Name));
    Exit;
  End;
  Chk := Chk And NeedsTdz(B);
  If PJbd(B)^.Reg >= 0 Then
  Begin
    If Chk Then Op2(OP_GETRC, PJbd(B)^.Reg, CgStr(Name)) Else Op1(OP_GETR, PJbd(B)^.Reg);
  End
  Else
  Begin
    If Chk Then
    Begin
      CgW(OP_GETEC); CgW(CgHops(B)); CgW(PJbd(B)^.Slot); CgW(CgStr(Name));
    End
    Else
    Begin
      CgW(OP_GETE); CgW(CgHops(B)); CgW(PJbd(B)^.Slot);
    End;
    CgAdj(1);
  End;
End;

{ ecriture dans une liaison (la valeur reste sur la pile) ; Init :
  initialisation d'une declaration }
Procedure GenSetBind(B, Name : LongInt; Init : Boolean);
Var K : LongInt;
Begin
  K := PJbd(B)^.Kind;
  If IsGlobalBind(B) Then
  Begin
    If PJsc(PJbd(B)^.Scope)^.Kind = SC_EVAL Then Op1(OP_DSET, CgStr(Name))
    Else If Init And ((K = BK_LET) Or (K = BK_CONST) Or (K = BK_CLASS)) Then
      Op1(OP_DECLVAR, CgStr(Name))          { initialisation lexicale globale }
    Else Op1(OP_SETG, CgStr(Name));
    If Not Init And (K = BK_CONST) Then ;   { verifie par le registre global }
    Exit;
  End;
  If Not Init And ((K = BK_IMPORT) Or (K = BK_IMPNS)) Then
  Begin
    GenGetBind(B, Name, True);
    Op0(OP_POP);
    Op1(OP_THROWCONST, CgStr(Name));
    Exit;
  End;
  If Not Init Then
  Begin
    If (K = BK_CONST) Or (K = BK_CLASSIN) Then
    Begin
      { TDZ d'abord, puis TypeError }
      GenGetBind(B, Name, True);
      Op0(OP_POP);
      Op1(OP_THROWCONST, CgStr(Name));
      Exit;
    End;
    If K = BK_CALLEE Then
    Begin
      If Cg.Strict Then Op1(OP_THROWCONST, CgStr(Name));
      Exit;
    End;
  End;
  If PJbd(B)^.Reg >= 0 Then
  Begin
    If Init Then Op1(OP_SETR, PJbd(B)^.Reg)
    Else If NeedsTdz(B) Then Op2(OP_SETRC, PJbd(B)^.Reg, CgStr(Name))
    Else Op1(OP_SETR, PJbd(B)^.Reg);
  End
  Else
  Begin
    If Init Then
    Begin
      CgW(OP_SETE); CgW(CgHops(B)); CgW(PJbd(B)^.Slot);
    End
    Else If NeedsTdz(B) Then
    Begin
      CgW(OP_SETEC); CgW(CgHops(B)); CgW(PJbd(B)^.Slot); CgW(CgStr(Name));
    End
    Else
    Begin
      CgW(OP_SETE); CgW(CgHops(B)); CgW(PJbd(B)^.Slot);
    End;
  End;
End;

{ lecture d'un identifiant }
Procedure GenIdent(N : LongInt);
Begin
  If PJn(N)^.Y = 1 Then Op1(OP_DGET, CgStr(PJn(N)^.S))
  Else If PJn(N)^.X = 0 Then Op1(OP_GETG, CgStr(PJn(N)^.S))
  Else GenGetBind(PJn(N)^.X, PJn(N)^.S, True);
End;

{ ecriture d'un identifiant (valeur sur la pile, conservee) }
Procedure GenStoreIdent(N : LongInt; Init : Boolean);
Begin
  If (PJn(N)^.Y = 1) And Not Init Then
  Begin
    If Cg.Strict Then Op1(OP_STRICTSET, CgStr(PJn(N)^.S)) Else Op1(OP_DSET, CgStr(PJn(N)^.S));
  End
  Else If PJn(N)^.X = 0 Then
  Begin
    If Cg.Strict Then Op1(OP_STRICTSET, CgStr(PJn(N)^.S)) Else Op1(OP_SETG, CgStr(PJn(N)^.S));
  End
  Else GenSetBind(PJn(N)^.X, PJn(N)^.S, Init);
End;

{ fonction ou classe anonyme : son nom vient de la cible }
Function IsAnonFn(N : LongInt) : Boolean;
Begin
  IsAnonFn := False;
  If N = 0 Then Exit;
  If ((PJn(N)^.T = N_FUNC) Or (PJn(N)^.T = N_CLASS)) And (PJn(N)^.S = 0) Then IsAnonFn := True;
End;

Procedure GenFunc(F, NameAtom : LongInt); Forward;
Procedure GenClass(C, NameAtom : LongInt; NameOnStack : Boolean); Forward;

{ valeur avec nommage des fonctions anonymes (NameAtom : 0 aucun) }
Procedure GenNamed(N, NameAtom : LongInt);
Begin
  If IsAnonFn(N) And (NameAtom <> 0) Then
  Begin
    If PJn(N)^.T = N_FUNC Then GenFunc(N, NameAtom) Else GenClass(N, NameAtom, False);
  End
  Else GenExpr(N);
End;

Procedure GenArgs(L : LongInt; Var Argc : LongInt; Var Spread : Boolean);
Var P : LongInt;
Begin
  Spread := False;
  P := L;
  While P <> 0 Do
  Begin
    If PJn(P)^.T = N_SPREAD Then Spread := True;
    P := PJn(P)^.Nx;
  End;
  Argc := 0;
  If Spread Then
  Begin
    Op1(OP_NEWARR, 0);
    P := L;
    While P <> 0 Do
    Begin
      If PJn(P)^.T = N_SPREAD Then
      Begin
        GenExpr(PJn(P)^.A);
        Op0(OP_ARRSPREAD);
      End
      Else
      Begin
        GenExpr(P);
        Op0(OP_ARRPUSH);
      End;
      P := PJn(P)^.Nx;
    End;
    Exit;
  End;
  P := L;
  While P <> 0 Do
  Begin
    GenExpr(P);
    Inc(Argc);
    P := PJn(P)^.Nx;
  End;
End;

Procedure GenCallOp(Argc : LongInt; Spread : Boolean);
Begin
  If Spread Then Op0(OP_CALLSPREAD)
  Else
  Begin
    CgW(OP_CALL); CgW(Argc);
    CgAdj(-(Argc + 1));
  End;
End;

{ partie d'une chaine optionnelle : valeur au sommet ; si null/undefined,
  depile Extra valeurs supplementaires et donne undefined }
Var CgChainEnd : LongInt;          { liste des sauts vers la fin de la chaine }

Procedure GenOptCheck(Extra : LongInt);
Var J, K : LongInt;
Begin
  J := OpJ(OP_JNNK);
  Op0(OP_POP);
  For K := 1 To Extra Do Op0(OP_POP);
  Op0(OP_UNDEF);
  K := OpJ(OP_JMP);
  JList(CgChainEnd, K);
  Cg.Depth := Cg.Depth + Extra;
  Patch(J);
End;

{ appel : callee et this sur la pile }
Procedure GenCallee(C : LongInt);
Var T : LongInt;
Begin
  T := PJn(C)^.T;
  If (PJn(C)^.Fl And NF_PAREN) <> 0 Then
  Begin
    { (a.b)() garde this ; (a, b)() non }
    If (T <> N_MEMBER) And (T <> N_INDEX) And (T <> N_PRIVMEMBER) And (T <> N_SUPERMEMBER) Then
    Begin
      GenExpr(C);
      Op0(OP_UNDEF);
      Exit;
    End;
  End;
  Case T Of
    N_MEMBER :
      Begin
        GenExpr(PJn(C)^.A);
        If (PJn(C)^.Fl And NF_OPTIONAL) <> 0 Then GenOptCheck(0);
        Op0(OP_DUP);
        Op1(OP_GETP, CgStr(PJn(C)^.S));
        Op0(OP_SWAP);
      End;
    N_INDEX :
      Begin
        GenExpr(PJn(C)^.A);
        If (PJn(C)^.Fl And NF_OPTIONAL) <> 0 Then GenOptCheck(0);
        Op0(OP_DUP);
        GenExpr(PJn(C)^.B);
        Op0(OP_GETI);
        Op0(OP_SWAP);
      End;
    N_PRIVMEMBER :
      Begin
        GenExpr(PJn(C)^.A);
        If (PJn(C)^.Fl And NF_OPTIONAL) <> 0 Then GenOptCheck(0);
        Op0(OP_DUP);
        GenGetBind(PJn(C)^.X, PJn(C)^.S, False);
        Op0(OP_GETPRIV);
        Op0(OP_SWAP);
      End;
    N_SUPERMEMBER :
      Begin
        If (PJn(C)^.Fl And NF_COMPUTED) <> 0 Then
        Begin
          GenExpr(PJn(C)^.A);
          Op0(OP_TOPROPKEY);
          Op0(OP_GETSUPERI);
        End
        Else Op1(OP_GETSUPER, CgStr(PJn(C)^.S));
        Op0(OP_DTHIS);
      End;
    N_IDENT :
      If PJn(C)^.Y = 1 Then Op1(OP_DCALLREF, CgStr(PJn(C)^.S))
      Else
      Begin
        GenIdent(C);
        Op0(OP_UNDEF);
      End;
  Else
    GenExpr(C);
    Op0(OP_UNDEF);
  End;
End;

Procedure GenCall(N : LongInt);
Var Argc : LongInt; Spread : Boolean;
Begin
  GenCallee(PJn(N)^.A);
  If (PJn(N)^.Fl And NF_OPTIONAL) <> 0 Then
  Begin
    { f?.() : f sous this }
    Op0(OP_SWAP);
    GenOptCheck(1);
    Op0(OP_SWAP);
  End;
  GenArgs(PJn(N)^.B, Argc, Spread);
  CgLine(N);
  If (PJn(N)^.Y = 1) And Not Spread Then
  Begin
    { eval direct possible }
    CgW(OP_EVAL); CgW(Argc);
    CgAdj(-(Argc + 1));
  End
  Else GenCallOp(Argc, Spread);
End;

Procedure GenTemplateLit(N : LongInt);
Var Q, E : LongInt; First : Boolean;
Begin
  Q := PJn(N)^.A; E := PJn(N)^.B;
  Op1(OP_CONST, CgStr(PJn(Q)^.S));
  Q := PJn(Q)^.Nx;
  First := True;
  While E <> 0 Do
  Begin
    GenExpr(E);
    Op0(OP_TOSTR);
    Op0(OP_ADD);
    If (Q <> 0) And (JxSLen(PJn(Q)^.S) > 0) Then
    Begin
      Op1(OP_CONST, CgStr(PJn(Q)^.S));
      Op0(OP_ADD);
    End;
    If Q <> 0 Then Q := PJn(Q)^.Nx;
    E := PJn(E)^.Nx;
  End;
End;

{ objet gabarit (cache par site) : constante VALS [cuits..., bruts...] }
Function CgTemplateSite(Tpl : LongInt) : LongInt;
Var Q, N, I, L : LongInt; V : TJx;
Begin
  N := ListLen(PJn(Tpl)^.A);
  L := JxValsNew(2 * N + 1);
  Q := PJn(Tpl)^.A; I := 0;
  While Q <> 0 Do
  Begin
    If PJn(Q)^.S <> 0 Then JxStrV(JxValAt(L, I)^, PJn(Q)^.S) Else JxUndef(JxValAt(L, I)^);
    JxStrV(JxValAt(L, N + I)^, PJn(Q)^.S2);
    Inc(I);
    Q := PJn(Q)^.Nx;
  End;
  JxNum(JxValAt(L, 2 * N)^, N);
  V.K := JX_INTERNAL; V.N := 0; V.P := L;
  CgTemplateSite := CgConstNew(V);
End;

Procedure GenTagged(N : LongInt);
Var Tpl, E, Argc : LongInt; Spread : Boolean;
Begin
  GenCallee(PJn(N)^.A);
  Tpl := PJn(N)^.B;
  Op1(OP_TEMPLATE, CgTemplateSite(Tpl));
  Argc := 1;
  E := PJn(Tpl)^.B;
  While E <> 0 Do
  Begin
    GenExpr(E);
    Inc(Argc);
    E := PJn(E)^.Nx;
  End;
  CgLine(N);
  GenCallOp(Argc, False);
End;

Procedure GenArrayLit(N : LongInt);
Var E : LongInt;
Begin
  Op1(OP_NEWARR, 0);
  E := PJn(N)^.A;
  While E <> 0 Do
  Begin
    If PJn(E)^.T = N_HOLE Then Op0(OP_ARRHOLE)
    Else If PJn(E)^.T = N_SPREAD Then
    Begin
      GenExpr(PJn(E)^.A);
      Op0(OP_ARRSPREAD);
    End
    Else
    Begin
      GenExpr(E);
      Op0(OP_ARRPUSH);
    End;
    E := PJn(E)^.Nx;
  End;
End;

{ cle d'une propriete : constante (atome) ou calculee sur la pile }
Function PropKeyConst(K, Fl : LongInt) : LongInt;
Begin
  If (Fl And NF_COMPUTED) <> 0 Then PropKeyConst := -1
  Else PropKeyConst := CgStr(PJn(K)^.S);
End;

Procedure GenObjectLit(N : LongInt);
Var P, K, Kc, V, Fl, Op : LongInt;
Begin
  Op0(OP_NEWOBJ);
  P := PJn(N)^.A;
  While P <> 0 Do
  Begin
    K := PJn(P)^.A; V := PJn(P)^.B; Fl := PJn(P)^.Fl;
    Case PJn(P)^.Op Of
      PK_SPREAD :
        Begin
          GenExpr(V);
          Op0(OP_COPYDATA);
        End;
      PK_PROTO :
        Begin
          GenExpr(V);
          Op0(OP_SETPROTO);
        End;
      PK_INIT :
        Begin
          Kc := PropKeyConst(K, Fl);
          If Kc >= 0 Then
          Begin
            GenNamed(V, PJn(K)^.S);
            Op1(OP_DEFP, Kc);
          End
          Else
          Begin
            GenExpr(K);
            Op0(OP_TOPROPKEY);
            If IsAnonFn(V) Then
            Begin
              GenExpr(V);
              Op0(OP_SETFNAME);
            End
            Else GenExpr(V);
            Op0(OP_DEFI);
          End;
        End;
      PK_GET, PK_SET, PK_METHOD :
        Begin
          Kc := PropKeyConst(K, Fl);
          If PJn(P)^.Op = PK_GET Then Op := OP_DEFGET
          Else If PJn(P)^.Op = PK_SET Then Op := OP_DEFSET
          Else Op := OP_DEFMETHOD;
          If Kc >= 0 Then
          Begin
            GenFunc(V, 0);
            Op2(Op, Kc, 0);
          End
          Else
          Begin
            GenExpr(K);
            Op0(OP_TOPROPKEY);
            GenFunc(V, 0);
            If Op = OP_DEFGET Then Op1(OP_DEFGETI, 0)
            Else If Op = OP_DEFSET Then Op1(OP_DEFSETI, 0)
            Else Op1(OP_DEFMETHODI, 0);
          End;
        End;
    End;
    P := PJn(P)^.Nx;
  End;
End;

{ operateurs binaires : code P_ -> code d'operation }
Function BinOp(Op : LongInt) : LongInt;
Begin
  Case Op Of
    P_PLUS, P_ADDA : BinOp := OP_ADD;
    P_MINUS, P_SUBA : BinOp := OP_SUB;
    P_STAR, P_MULA : BinOp := OP_MUL;
    P_DIV, P_DIVA : BinOp := OP_DIV;
    P_PERCENT, P_MODA : BinOp := OP_MOD;
    P_POW, P_POWA : BinOp := OP_POW;
    P_SHL, P_SHLA : BinOp := OP_SHL;
    P_SAR, P_SARA : BinOp := OP_SAR;
    P_SHR, P_SHRA : BinOp := OP_SHR;
    P_AMP, P_ANDA : BinOp := OP_BAND;
    P_BAR, P_ORA : BinOp := OP_BOR;
    P_CARET, P_XORA : BinOp := OP_BXOR;
    P_EQ : BinOp := OP_EQ;
    P_NE : BinOp := OP_NE;
    P_SEQ : BinOp := OP_SEQ;
    P_SNE : BinOp := OP_SNE;
    P_LT : BinOp := OP_LT;
    P_GT : BinOp := OP_GT;
    P_LE : BinOp := OP_LE;
    P_GE : BinOp := OP_GE;
    UO_INSTANCEOF : BinOp := OP_INSTANCEOF;
    UO_IN : BinOp := OP_IN;
  Else
    BinOp := OP_NOP;
  End;
End;

{ affectation (simple, composee, logique) ; resultat sur la pile }
Procedure GenPatternAssign(P : LongInt; Init : Boolean); Forward;

Procedure GenAssign(N : LongInt);
Var T, Op, J, J2 : LongInt; Logical : Boolean;
Begin
  T := PJn(N)^.A; Op := PJn(N)^.Op;
  Logical := (Op = P_LANDA) Or (Op = P_LORA) Or (Op = P_NULLA);
  If (PJn(T)^.T = N_ARRPAT) Or (PJn(T)^.T = N_OBJPAT) Then
  Begin
    GenExpr(PJn(N)^.B);
    Op0(OP_DUP);
    GenPatternAssign(T, False);
    Exit;
  End;
  Case PJn(T)^.T Of
    N_IDENT :
      Begin
        If Op = P_ASSIGN Then
        Begin
          { cible resolue avant la valeur : avec et eval (reference dynamique) }
          If (PJn(T)^.Fl And NF_PAREN) <> 0 Then GenExpr(PJn(N)^.B) Else GenNamed(PJn(N)^.B, PJn(T)^.S);
          GenStoreIdent(T, False);
        End
        Else If Logical Then
        Begin
          GenIdent(T);
          If Op = P_LANDA Then J := OpJ(OP_JFK) Else If Op = P_LORA Then J := OpJ(OP_JTK) Else J := OpJ(OP_JNNK);
          Op0(OP_POP);
          If (PJn(T)^.Fl And NF_PAREN) <> 0 Then GenExpr(PJn(N)^.B) Else GenNamed(PJn(N)^.B, PJn(T)^.S);
          GenStoreIdent(T, False);
          Patch(J);
        End
        Else
        Begin
          GenIdent(T);
          GenExpr(PJn(N)^.B);
          Op0(BinOp(Op));
          GenStoreIdent(T, False);
        End;
      End;
    N_MEMBER :
      Begin
        GenExpr(PJn(T)^.A);
        If Op = P_ASSIGN Then
        Begin
          GenExpr(PJn(N)^.B);
          Op1(OP_SETP, CgStr(PJn(T)^.S));
        End
        Else If Logical Then
        Begin
          Op0(OP_DUP);
          Op1(OP_GETP, CgStr(PJn(T)^.S));
          If Op = P_LANDA Then J := OpJ(OP_JFK) Else If Op = P_LORA Then J := OpJ(OP_JTK) Else J := OpJ(OP_JNNK);
          Op0(OP_POP);
          GenExpr(PJn(N)^.B);
          Op1(OP_SETP, CgStr(PJn(T)^.S));
          J2 := OpJ(OP_JMP);
          Patch(J);
          { [obj, valeur] -> [valeur] }
          Op0(OP_SWAP); Op0(OP_POP);
          Patch(J2);
        End
        Else
        Begin
          Op0(OP_DUP);
          Op1(OP_GETP, CgStr(PJn(T)^.S));
          GenExpr(PJn(N)^.B);
          Op0(BinOp(Op));
          Op1(OP_SETP, CgStr(PJn(T)^.S));
        End;
      End;
    N_INDEX :
      Begin
        GenExpr(PJn(T)^.A);
        GenExpr(PJn(T)^.B);
        If Op = P_ASSIGN Then
        Begin
          GenExpr(PJn(N)^.B);
          Op0(OP_SETI);
        End
        Else
        Begin
          Op0(OP_TOPROPKEY);
          Op0(OP_DUP2);
          Op0(OP_GETI);
          If Logical Then
          Begin
            If Op = P_LANDA Then J := OpJ(OP_JFK) Else If Op = P_LORA Then J := OpJ(OP_JTK) Else J := OpJ(OP_JNNK);
            Op0(OP_POP);
            GenExpr(PJn(N)^.B);
            Op0(OP_SETI);
            J2 := OpJ(OP_JMP);
            Patch(J);
            Op0(OP_ROT3); Op0(OP_POP); Op0(OP_POP);
            Patch(J2);
          End
          Else
          Begin
            GenExpr(PJn(N)^.B);
            Op0(BinOp(Op));
            Op0(OP_SETI);
          End;
        End;
      End;
    N_PRIVMEMBER :
      Begin
        GenExpr(PJn(T)^.A);
        If Op = P_ASSIGN Then
        Begin
          GenExpr(PJn(N)^.B);
          GenGetBind(PJn(T)^.X, PJn(T)^.S, False);
          Op0(OP_SETPRIV);
        End
        Else
        Begin
          Op0(OP_DUP);
          GenGetBind(PJn(T)^.X, PJn(T)^.S, False);
          Op0(OP_GETPRIV);
          If Logical Then
          Begin
            If Op = P_LANDA Then J := OpJ(OP_JFK) Else If Op = P_LORA Then J := OpJ(OP_JTK) Else J := OpJ(OP_JNNK);
            Op0(OP_POP);
            GenExpr(PJn(N)^.B);
            GenGetBind(PJn(T)^.X, PJn(T)^.S, False);
            Op0(OP_SETPRIV);
            J2 := OpJ(OP_JMP);
            Patch(J);
            Op0(OP_SWAP); Op0(OP_POP);
            Patch(J2);
          End
          Else
          Begin
            GenExpr(PJn(N)^.B);
            Op0(BinOp(Op));
            GenGetBind(PJn(T)^.X, PJn(T)^.S, False);
            Op0(OP_SETPRIV);
          End;
        End;
      End;
    N_SUPERMEMBER :
      Begin
        { super.x = v : [cle] valeur -> SETSUPER }
        If (PJn(T)^.Fl And NF_COMPUTED) <> 0 Then
        Begin
          GenExpr(PJn(T)^.A);
          Op0(OP_TOPROPKEY);
        End
        Else Op1(OP_CONST, CgStr(PJn(T)^.S));
        If Op = P_ASSIGN Then GenExpr(PJn(N)^.B)
        Else
        Begin
          Op0(OP_DUP);
          Op0(OP_GETSUPERI);
          If Logical Then
          Begin
            If Op = P_LANDA Then J := OpJ(OP_JFK) Else If Op = P_LORA Then J := OpJ(OP_JTK) Else J := OpJ(OP_JNNK);
            Op0(OP_POP);
            GenExpr(PJn(N)^.B);
            Op0(OP_SETSUPERI);
            J2 := OpJ(OP_JMP);
            Patch(J);
            Op0(OP_SWAP); Op0(OP_POP);
            Patch(J2);
            Exit;
          End;
          GenExpr(PJn(N)^.B);
          Op0(BinOp(Op));
        End;
        Op0(OP_SETSUPERI);
      End;
    N_CALL :
      Begin
        { f() = v : ReferenceError a l'execution (annexe B) }
        GenExpr(T);
        Op0(OP_POP);
        Op1(OP_THROWREF, CgStr(JxStrP('Invalid left-hand side in assignment')));
        Op0(OP_UNDEF);
      End;
  Else
    CgError('Invalid assignment target', N);
  End;
End;

Procedure GenUpdate(N : LongInt);
Var T, Op : LongInt; Post : Boolean;
Begin
  T := PJn(N)^.A;
  If PJn(N)^.Op = P_INC Then Op := OP_INC Else Op := OP_DEC;
  Post := (PJn(N)^.Fl And NF_PREFIX) = 0;
  Case PJn(T)^.T Of
    N_IDENT :
      Begin
        GenIdent(T);
        Op0(OP_TONUM);
        If Post Then Op0(OP_DUP);
        Op0(Op);
        GenStoreIdent(T, False);
        If Post Then Op0(OP_POP);
      End;
    N_MEMBER :
      Begin
        GenExpr(PJn(T)^.A);
        Op0(OP_DUP);
        Op1(OP_GETP, CgStr(PJn(T)^.S));
        Op0(OP_TONUM);
        If Post Then
        Begin
          Op0(OP_DUP); Op0(OP_ROT3);
        End;
        Op0(Op);
        Op1(OP_SETP, CgStr(PJn(T)^.S));
        If Post Then Op0(OP_POP);
      End;
    N_INDEX :
      Begin
        GenExpr(PJn(T)^.A);
        GenExpr(PJn(T)^.B);
        Op0(OP_TOPROPKEY);
        Op0(OP_DUP2);
        Op0(OP_GETI);
        Op0(OP_TONUM);
        If Post Then
        Begin
          Op0(OP_DUP); Op0(OP_ROT4);
        End;
        Op0(Op);
        Op0(OP_SETI);
        If Post Then Op0(OP_POP);
      End;
    N_PRIVMEMBER :
      Begin
        GenExpr(PJn(T)^.A);
        Op0(OP_DUP);
        GenGetBind(PJn(T)^.X, PJn(T)^.S, False);
        Op0(OP_GETPRIV);
        Op0(OP_TONUM);
        If Post Then
        Begin
          Op0(OP_DUP); Op0(OP_ROT3);
        End;
        Op0(Op);
        GenGetBind(PJn(T)^.X, PJn(T)^.S, False);
        Op0(OP_SETPRIV);
        If Post Then Op0(OP_POP);
      End;
    N_SUPERMEMBER :
      Begin
        If (PJn(T)^.Fl And NF_COMPUTED) <> 0 Then
        Begin
          GenExpr(PJn(T)^.A);
          Op0(OP_TOPROPKEY);
        End
        Else Op1(OP_CONST, CgStr(PJn(T)^.S));
        Op0(OP_DUP);
        Op0(OP_GETSUPERI);
        Op0(OP_TONUM);
        If Post Then
        Begin
          Op0(OP_DUP); Op0(OP_ROT3);
        End;
        Op0(Op);
        Op0(OP_SETSUPERI);
        If Post Then Op0(OP_POP);
      End;
    N_CALL :
      Begin
        GenExpr(T);
        Op0(OP_POP);
        Op1(OP_THROWREF, CgStr(JxStrP('Invalid left-hand side expression in postfix operation')));
        Op0(OP_UNDEF);
      End;
  End;
End;

Procedure GenDelete(N : LongInt);
Var A : LongInt;
Begin
  A := PJn(N)^.A;
  If (PJn(A)^.Fl And NF_PAREN) = 0 Then
    Case PJn(A)^.T Of
      N_MEMBER :
        Begin
          GenExpr(PJn(A)^.A);
          Op1(OP_DELP, CgStr(PJn(A)^.S));
          Exit;
        End;
      N_INDEX :
        Begin
          GenExpr(PJn(A)^.A);
          GenExpr(PJn(A)^.B);
          Op0(OP_DELI);
          Exit;
        End;
      N_IDENT :
        Begin
          If PJn(A)^.Y = 1 Then Op1(OP_DDEL, CgStr(PJn(A)^.S))
          Else If (PJn(A)^.X = 0) Or IsGlobalBind(PJn(A)^.X) Then Op1(OP_DELG, CgStr(PJn(A)^.S))
          Else Op0(OP_FALSE);
          Exit;
        End;
      N_SUPERMEMBER :
        Begin
          Op0(OP_DELSUPER);
          Exit;
        End;
      N_OPTCHAIN :
        Begin
          { delete a?.b }
          CgChainEnd := -1;
          A := PJn(A)^.A;
          If (PJn(A)^.T = N_MEMBER) Or (PJn(A)^.T = N_INDEX) Then
          Begin
            GenExpr(PJn(A)^.A);
            If (PJn(A)^.Fl And NF_OPTIONAL) <> 0 Then
            Begin
              GenOptCheck(0);
              Op0(OP_POP); Op0(OP_TRUE);
              Cg.Depth := Cg.Depth - 1;
            End;
            If PJn(A)^.T = N_MEMBER Then Op1(OP_DELP, CgStr(PJn(A)^.S))
            Else
            Begin
              GenExpr(PJn(A)^.B);
              Op0(OP_DELI);
            End;
          End
          Else
          Begin
            GenExpr(A);
            Op0(OP_POP);
            Op0(OP_TRUE);
          End;
          JListPatch(CgChainEnd, Cg.Len);
          Exit;
        End;
    End;
  If (PJn(A)^.T = N_IDENT) Then
  Begin
    { delete (x) }
    If PJn(A)^.Y = 1 Then Op1(OP_DDEL, CgStr(PJn(A)^.S))
    Else If (PJn(A)^.X = 0) Or IsGlobalBind(PJn(A)^.X) Then Op1(OP_DELG, CgStr(PJn(A)^.S))
    Else Op0(OP_FALSE);
    Exit;
  End;
  GenExpr(A);
  Op0(OP_POP);
  Op0(OP_TRUE);
End;

Procedure GenUnary(N : LongInt);
Var A : LongInt;
Begin
  A := PJn(N)^.A;
  Case PJn(N)^.Op Of
    UO_TYPEOF :
      If (PJn(A)^.T = N_IDENT) Then
      Begin
        If PJn(A)^.Y = 1 Then Op1(OP_DTYPEOF, CgStr(PJn(A)^.S))
        Else If (PJn(A)^.X = 0) Or IsGlobalBind(PJn(A)^.X) Then Op1(OP_TYPEOFG, CgStr(PJn(A)^.S))
        Else
        Begin
          GenIdent(A);
          Op0(OP_TYPEOF);
        End;
      End
      Else
      Begin
        GenExpr(A);
        Op0(OP_TYPEOF);
      End;
    UO_VOID :
      Begin
        GenExpr(A);
        Op0(OP_POP);
        Op0(OP_UNDEF);
      End;
    UO_DELETE : GenDelete(N);
    P_NOT :
      Begin
        GenExpr(A);
        Op0(OP_NOT);
      End;
    P_TILDE :
      Begin
        GenExpr(A);
        Op0(OP_BNOT);
      End;
    P_MINUS :
      Begin
        If (PJn(A)^.T = N_NUM) And ((PJn(A)^.Fl And NF_PAREN) = 0) Then Op1(OP_CONST, CgNumC(-PJn(A)^.N))
        Else
        Begin
          GenExpr(A);
          Op0(OP_NEG);
        End;
      End;
    P_PLUS :
      Begin
        GenExpr(A);
        Op0(OP_PLUS);
      End;
  End;
End;

{ chaine optionnelle a?.b.c : un point d'arret par ?. }
Procedure GenChainElem(N : LongInt);
Var Argc : LongInt; Spread : Boolean;
Begin
  Case PJn(N)^.T Of
    N_MEMBER :
      Begin
        GenChainElem(PJn(N)^.A);
        If (PJn(N)^.Fl And NF_OPTIONAL) <> 0 Then GenOptCheck(0);
        Op1(OP_GETP, CgStr(PJn(N)^.S));
      End;
    N_INDEX :
      Begin
        GenChainElem(PJn(N)^.A);
        If (PJn(N)^.Fl And NF_OPTIONAL) <> 0 Then GenOptCheck(0);
        GenExpr(PJn(N)^.B);
        Op0(OP_GETI);
      End;
    N_PRIVMEMBER :
      Begin
        GenChainElem(PJn(N)^.A);
        If (PJn(N)^.Fl And NF_OPTIONAL) <> 0 Then GenOptCheck(0);
        GenGetBind(PJn(N)^.X, PJn(N)^.S, False);
        Op0(OP_GETPRIV);
      End;
    N_CALL :
      Begin
        { callee dans la chaine }
        Case PJn(PJn(N)^.A)^.T Of
          N_MEMBER, N_INDEX, N_PRIVMEMBER :
            If (PJn(PJn(N)^.A)^.Fl And NF_PAREN) = 0 Then
            Begin
              GenChainElem(PJn(PJn(N)^.A)^.A);
              If (PJn(PJn(N)^.A)^.Fl And NF_OPTIONAL) <> 0 Then GenOptCheck(0);
              Op0(OP_DUP);
              If PJn(PJn(N)^.A)^.T = N_MEMBER Then Op1(OP_GETP, CgStr(PJn(PJn(N)^.A)^.S))
              Else If PJn(PJn(N)^.A)^.T = N_INDEX Then
              Begin
                GenExpr(PJn(PJn(N)^.A)^.B);
                Op0(OP_GETI);
              End
              Else
              Begin
                GenGetBind(PJn(PJn(N)^.A)^.X, PJn(PJn(N)^.A)^.S, False);
                Op0(OP_GETPRIV);
              End;
              Op0(OP_SWAP);
            End
            Else
            Begin
              GenChainElem(PJn(N)^.A);
              Op0(OP_UNDEF);
            End;
        Else
          GenCallee(PJn(N)^.A);
        End;
        If (PJn(N)^.Fl And NF_OPTIONAL) <> 0 Then
        Begin
          Op0(OP_SWAP);
          GenOptCheck(1);
          Op0(OP_SWAP);
        End;
        GenArgs(PJn(N)^.B, Argc, Spread);
        CgLine(N);
        GenCallOp(Argc, Spread);
      End;
  Else
    GenExpr(N);
  End;
End;

Procedure GenOptChain(N : LongInt);
Var Save : LongInt;
Begin
  Save := CgChainEnd;
  CgChainEnd := -1;
  GenChainElem(PJn(N)^.A);
  JListPatch(CgChainEnd, Cg.Len);
  CgChainEnd := Save;
End;

Procedure GenYield(N : LongInt); Forward;
Procedure GenAwait(N : LongInt); Forward;

Procedure GenExpr(N : LongInt);
Var J, J2, Argc, T, I : LongInt; Spread : Boolean; V : TJx;
Begin
  If (N = 0) Or LxErr Then
  Begin
    Op0(OP_UNDEF);
    Exit;
  End;
  Case PJn(N)^.T Of
    N_NUM :
      If (PJn(N)^.N = Int(PJn(N)^.N)) And (Abs(PJn(N)^.N) < 1000000000.0) And Not JxIsNegZero(PJn(N)^.N) Then
        Op1(OP_INT, Trunc(PJn(N)^.N))
      Else Op1(OP_CONST, CgNumC(PJn(N)^.N));
    N_STR : Op1(OP_CONST, CgStr(PJn(N)^.S));
    N_TPL : GenTemplateLit(N);
    N_TAGGED : GenTagged(N);
    N_REGEX :
      Begin
        JxStrV(V, PJn(N)^.S);
        I := CgConstNew(V);
        JxStrV(V, PJn(N)^.S2);
        CgConstNew(V);
        Op1(OP_REGEXP, I);
      End;
    N_BIGINT :
      Begin
        If JxStrToBig(PJn(N)^.S, V) Then ;
        If PJn(N)^.N <> 10 Then
        Begin
          { base 16, 8, 2 : prefixe pour la conversion }
          If PJn(N)^.N = 16 Then JxStrToBig(JxConcat(JxStrP('0x'), PJn(N)^.S), V)
          Else If PJn(N)^.N = 8 Then JxStrToBig(JxConcat(JxStrP('0o'), PJn(N)^.S), V)
          Else JxStrToBig(JxConcat(JxStrP('0b'), PJn(N)^.S), V);
        End;
        Op1(OP_CONST, CgConstV(V));
      End;
    N_IDENT : GenIdent(N);
    N_THIS :
      If PJn(N)^.X <> 0 Then
      Begin
        If PJbd(PJn(N)^.X)^.Reg >= 0 Then Op1(OP_GETR, PJbd(PJn(N)^.X)^.Reg)
        Else
        Begin
          CgW(OP_GETE); CgW(CgHops(PJn(N)^.X)); CgW(PJbd(PJn(N)^.X)^.Slot);
          CgAdj(1);
        End;
        Op0(OP_CHKTHIS);
      End
      Else Op0(OP_THIS);
    N_NULL : Op0(OP_NULL);
    N_TRUE : Op0(OP_TRUE);
    N_FALSE : Op0(OP_FALSE);
    N_NEWTARGET : Op0(OP_NEWTARGET);
    N_ARRAY : GenArrayLit(N);
    N_OBJECT : GenObjectLit(N);
    N_FUNC : GenFunc(N, 0);
    N_CLASS : GenClass(N, 0, False);
    N_MEMBER :
      Begin
        GenExpr(PJn(N)^.A);
        Op1(OP_GETP, CgStr(PJn(N)^.S));
      End;
    N_INDEX :
      Begin
        GenExpr(PJn(N)^.A);
        GenExpr(PJn(N)^.B);
        Op0(OP_GETI);
      End;
    N_PRIVMEMBER :
      Begin
        GenExpr(PJn(N)^.A);
        GenGetBind(PJn(N)^.X, PJn(N)^.S, False);
        Op0(OP_GETPRIV);
      End;
    N_SUPERMEMBER :
      If (PJn(N)^.Fl And NF_COMPUTED) <> 0 Then
      Begin
        GenExpr(PJn(N)^.A);
        Op0(OP_TOPROPKEY);
        Op0(OP_GETSUPERI);
      End
      Else Op1(OP_GETSUPER, CgStr(PJn(N)^.S));
    N_CALL : GenCall(N);
    N_NEW :
      Begin
        GenExpr(PJn(N)^.A);
        Op0(OP_DUP);
        GenArgs(PJn(N)^.B, Argc, Spread);
        CgLine(N);
        If Spread Then Op0(OP_NEWSPREAD)
        Else
        Begin
          CgW(OP_NEW); CgW(Argc);
          CgAdj(-(Argc + 1));
        End;
      End;
    N_SUPERCALL :
      Begin
        GenArgs(PJn(N)^.B, Argc, Spread);
        If Spread Then Op0(OP_SUPERCALLSP)
        Else
        Begin
          CgW(OP_SUPERCALL); CgW(Argc);
          CgAdj(1 - Argc);
        End;
        { liaison this du constructeur derive }
        If PJn(N)^.X <> 0 Then
        Begin
          If PJbd(PJn(N)^.X)^.Reg >= 0 Then Op1(OP_BINDTHIS, PJbd(PJn(N)^.X)^.Reg)
          Else
          Begin
            CgW(OP_BINDTHIS); CgW(-1 - CgHops(PJn(N)^.X)); CgW(PJbd(PJn(N)^.X)^.Slot);
          End;
        End;
        Op0(OP_INITFIELDS);
      End;
    N_UNARY : GenUnary(N);
    N_UPDATE : GenUpdate(N);
    N_BINARY :
      Begin
        GenExpr(PJn(N)^.A);
        GenExpr(PJn(N)^.B);
        Op0(BinOp(PJn(N)^.Op));
      End;
    N_PRIVIN :
      Begin
        GenExpr(PJn(N)^.A);
        GenGetBind(PJn(N)^.X, PJn(N)^.S, False);
        Op0(OP_INPRIV);
      End;
    N_LOGICAL :
      Begin
        GenExpr(PJn(N)^.A);
        If PJn(N)^.Op = P_AND Then J := OpJ(OP_JFK)
        Else If PJn(N)^.Op = P_OR Then J := OpJ(OP_JTK)
        Else J := OpJ(OP_JNNK);
        Op0(OP_POP);
        GenExpr(PJn(N)^.B);
        Patch(J);
      End;
    N_COND :
      Begin
        GenExpr(PJn(N)^.A);
        J := OpJ(OP_JF);
        GenExpr(PJn(N)^.B);
        J2 := OpJ(OP_JMP);
        Cg.Depth := Cg.Depth - 1;
        Patch(J);
        GenExpr(PJn(N)^.C);
        Patch(J2);
      End;
    N_ASSIGN : GenAssign(N);
    N_SEQ :
      Begin
        T := PJn(N)^.A;
        While T <> 0 Do
        Begin
          GenExpr(T);
          If PJn(T)^.Nx <> 0 Then Op0(OP_POP);
          T := PJn(T)^.Nx;
        End;
      End;
    N_OPTCHAIN : GenOptChain(N);
    N_YIELD : GenYield(N);
    N_AWAIT : GenAwait(N);
    N_IMPORTCALL :
      Begin
        GenExpr(PJn(N)^.A);
        Op0(OP_IMPORT);
      End;
    N_IMPORTMETA : Op0(OP_IMPORTMETA);
  Else
    CgError('Unsupported expression', N);
    Op0(OP_UNDEF);
  End;
End;
