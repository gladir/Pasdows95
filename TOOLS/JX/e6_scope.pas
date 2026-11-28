{ ==================================================================== }
{ Moteur Jx : codes d'operation et analyse des portees                  }
{ ==================================================================== }
{ Deux passes sur l'arbre : 1) declarations et resolution des noms
  (liaisons capturees par une fonction interne -> environnement, sinon
  registre de la trame) ; 2) production du bytecode (e6b, e6c). }

Const
  { codes d'operation (operandes : mots de 32 bits qui suivent) }
  OP_GETR = 0; OP_PUTR = 1; OP_SETR = 2; OP_CONST = 3; OP_GETP = 4; OP_CALL = 5; OP_JF = 6;
  OP_JMP = 7; OP_POP = 8; OP_DUP = 9; OP_INT = 10; OP_GETE = 11; OP_SETE = 12; OP_GETI = 13;
  OP_SETP = 14; OP_SETI = 15; OP_ADD = 16; OP_SUB = 17; OP_LT = 18; OP_SEQ = 19; OP_JT = 20;
  OP_GETG = 21; OP_SETG = 22; OP_UNDEF = 23; OP_NULL = 24; OP_TRUE = 25; OP_FALSE = 26;
  OP_THIS = 27; OP_RET = 28; OP_RETUNDEF = 29; OP_INC = 30; OP_DEC = 31; OP_GETRC = 32;
  OP_SETRC = 33; OP_GETEC = 34; OP_SETEC = 35; OP_INITR = 36; OP_INITE = 37; OP_MUL = 38;
  OP_DIV = 39; OP_MOD = 40; OP_POW = 41; OP_SHL = 42; OP_SAR = 43; OP_SHR = 44; OP_BAND = 45;
  OP_BOR = 46; OP_BXOR = 47; OP_EQ = 48; OP_NE = 49; OP_SNE = 50; OP_GT = 51; OP_LE = 52;
  OP_GE = 53; OP_INSTANCEOF = 54; OP_IN = 55; OP_NEG = 56; OP_PLUS = 57; OP_NOT = 58; OP_BNOT = 59;
  OP_TYPEOF = 60; OP_TONUM = 61; OP_TOKEY = 62; OP_TOSTR = 63; OP_JTK = 64; OP_JFK = 65;
  OP_JNNK = 66; OP_JNUL = 67; OP_SWAP = 68; OP_ROT3 = 69; OP_OVER = 70; OP_DUP2 = 71;
  OP_NEWOBJ = 72; OP_NEWARR = 73; OP_ARRPUSH = 74; OP_ARRSPREAD = 75; OP_ARRHOLE = 76;
  OP_DEFP = 77; OP_DEFI = 78; OP_DEFGET = 79; OP_DEFSET = 80; OP_SETPROTO = 81; OP_COPYDATA = 82;
  OP_FUNC = 83; OP_REGEXP = 84; OP_TEMPLATE = 85; OP_THROW = 86; OP_NEW = 87; OP_CALLSPREAD = 88;
  OP_NEWSPREAD = 89; OP_DELP = 90; OP_DELI = 91; OP_TYPEOFG = 92; OP_DELG = 93; OP_PUSHENV = 94;
  OP_POPENV = 95; OP_COPYENV = 96; OP_SAVEENV = 97; OP_LOADENV = 98; OP_THROWCONST = 99;
  OP_GETITER = 100; OP_ITERSTEP = 101; OP_ITERCLOSE = 102; OP_FORINSTART = 103;
  OP_FORINNEXT = 104; OP_EMPTY = 105; OP_TOOBJ = 106; OP_JNUNDEF = 107; OP_ITERREST = 108;
  OP_OBJREST = 109; OP_DGET = 110; OP_DSET = 111; OP_DTYPEOF = 112; OP_DDEL = 113;
  OP_DCALLREF = 114; OP_EVAL = 115; OP_NEWTARGET = 116; OP_ARGUMENTS = 117; OP_REST = 118;
  OP_CLASS = 119; OP_DEFMETHOD = 120; OP_DEFFIELD = 121; OP_INITFIELDS = 122; OP_SUPERCALL = 123;
  OP_GETSUPER = 124; OP_SETSUPER = 125; OP_GETPRIV = 126; OP_SETPRIV = 127; OP_INPRIV = 128;
  OP_NEWPRIV = 129; OP_ADDPRIV = 130; OP_GENSTART = 131; OP_YIELD = 132; OP_AWAIT = 133;
  OP_YIELDSTAR = 134; OP_DEBUGGER = 135; OP_CALLEE = 136; OP_HOME = 137; OP_DECLVAR = 138;
  OP_GETARG = 139; OP_CHKOBJ = 140; OP_ITERNEXT = 141; OP_ITERVAL = 142; OP_SETFNAME = 143;
  OP_BINDTHIS = 144; OP_CHKTHIS = 145; OP_SUPERCALLSP = 146; OP_ITERDONE = 147; OP_PICK = 148;
  OP_ASYNCITER = 149; OP_TOPROPKEY = 150; OP_GETPRIVM = 151; OP_THROWREF = 152; OP_IMPORT = 153;
  OP_CHKCLASSPROTO = 154; OP_SETHOME = 155; OP_RESUMEMODE = 156; OP_ASYNCRET = 157;
  OP_GENRET = 158; OP_ITERRESULT = 159; OP_SRCLINE = 160; OP_CHKCALLABLE = 161; OP_STRICTSET = 162;
  OP_DEFGETI = 163; OP_DEFSETI = 164; OP_DEFMETHODI = 165; OP_GETSUPERI = 166; OP_SETSUPERI = 167;
  OP_INITCLASSFLD = 168; OP_DELSUPER = 169; OP_FINALLYRET = 170; OP_CHKITERRES = 171;
  OP_ASYNCYIELD = 172; OP_POPN = 173; OP_GETREST = 174; OP_NOP = 175; OP_DEFFIELDI = 176;
  OP_THROWTYPE = 177; OP_ROT4 = 178; OP_NEWPRIVM = 179; OP_DTHIS = 180;
  OP_N = 181;

  { genres de portees }
  SC_FUNC = 1; SC_BLOCK = 2; SC_CATCH = 3; SC_CLASS = 4; SC_WITH = 5; SC_SCRIPT = 6; SC_EVAL = 7;
  SC_BODY = 8; SC_FOR = 9; SC_SWITCH = 10;
  { genres de liaisons }
  BK_VAR = 1; BK_LET = 2; BK_CONST = 3; BK_CLASS = 4; BK_FUNC = 5; BK_PARAM = 6; BK_CATCH = 7;
  BK_CALLEE = 8; BK_BLOCKFN = 9; BK_ARGS = 10; BK_THIS = 11; BK_NEWT = 12; BK_HOME = 13;
  BK_FNOBJ = 14; BK_PRIV = 15; BK_CLASSIN = 16; BK_IMPORT = 17; BK_IMPNS = 18;

Type
  PJsc = ^TJsc;
  TJsc = Record
    Kind, Parent, Fn : LongInt;    { Fn : portee de fonction englobante (SC_FUNC/SCRIPT/EVAL) }
    Binds : LongInt;               { premiere liaison (liste) }
    NBind, NSlot : LongInt;
    HasEnv, Dyn, Strict : Boolean;
    Node : LongInt;                { noeud de l'arbre }
    FnNode : LongInt;              { fonction : noeud N_FUNC ou N_PROGRAM }
    NReg, MaxReg : LongInt;        { fonction : registres }
    Desc : LongInt;                { indice de la constante de description }
    IsArrow, HasEval, HasWith, ParamScope : Boolean;
    VarScope : LongInt;            { fonction : portee des var (corps) }
    ThisB, ArgsB, NewTB, HomeB, FnB : LongInt;  { liaisons implicites }
    Taint : Boolean;               { eval direct ou with : liaisons par nom }
    NextS : LongInt;               { portee suivante de la meme fonction }
    CalleeB : LongInt;             { expression de fonction nommee }
    EvalVarsB : LongInt;           { objet des var de eval (sloppy) }
    Code : LongInt;                { indice du code produit }
    IsModule : Boolean;            { portee d'un module }
  End;
  PJbd = ^TJbd;
  TJbd = Record
    Name, Kind, Scope, Next : LongInt;
    Captured, Used, Assigned : Boolean;
    Reg, Slot : LongInt;           { registre (-1 : environnement) ; case }
    Node : LongInt;
    Annex : LongInt;               { fonction de bloc : liaison var de l'annexe B }
  End;

Var
  ScErr : Boolean;
  ScEvalEnv : LongInt;                 { environnement d'un eval direct }
  ScCur : LongInt;                 { portee courante (analyse) }

Function ScNodeAlloc(N : LongInt) : LongInt;
Var B, P : LongInt;
Begin
  If JnArP + N > JnArEnd Then
  Begin
    B := JxRawAlloc(262144);
    PJxL(B)^ := JnArena;
    JnArena := B;
    JnArP := B + 8; JnArEnd := B + 262144;
  End;
  P := JnArP;
  JnArP := JnArP + ((N + 7) And Not 7);
  JxZero(P, N);
  ScNodeAlloc := P;
End;

Function ScNew(Kind, Parent, Node : LongInt) : LongInt;
Var S : LongInt;
Begin
  S := ScNodeAlloc(SizeOf(TJsc));
  PJsc(S)^.Kind := Kind; PJsc(S)^.Parent := Parent; PJsc(S)^.Node := Node;
  If (Kind = SC_FUNC) Or (Kind = SC_SCRIPT) Or (Kind = SC_EVAL) Then PJsc(S)^.Fn := S
  Else If Parent <> 0 Then PJsc(S)^.Fn := PJsc(Parent)^.Fn;
  If Parent <> 0 Then PJsc(S)^.Strict := PJsc(Parent)^.Strict;
  PJsc(S)^.ThisB := 0; PJsc(S)^.IsModule := False;
  ScNew := S;
End;

Function ScFind(S, Name : LongInt) : LongInt;
Var B : LongInt;
Begin
  ScFind := 0;
  B := PJsc(S)^.Binds;
  While B <> 0 Do
  Begin
    If PJbd(B)^.Name = Name Then
    Begin
      ScFind := B;
      Exit;
    End;
    B := PJbd(B)^.Next;
  End;
End;

Function ScAdd(S, Name, Kind, Node : LongInt) : LongInt;
Var B, L : LongInt;
Begin
  B := ScNodeAlloc(SizeOf(TJbd));
  PJbd(B)^.Name := Name; PJbd(B)^.Kind := Kind; PJbd(B)^.Scope := S; PJbd(B)^.Node := Node;
  PJbd(B)^.Reg := -1; PJbd(B)^.Slot := -1;
  { ordre de declaration conserve }
  L := PJsc(S)^.Binds;
  If L = 0 Then PJsc(S)^.Binds := B
  Else
  Begin
    While PJbd(L)^.Next <> 0 Do L := PJbd(L)^.Next;
    PJbd(L)^.Next := B;
  End;
  Inc(PJsc(S)^.NBind);
  ScAdd := B;
End;

Function IsLexKind(K : LongInt) : Boolean;
Begin
  IsLexKind := (K = BK_LET) Or (K = BK_CONST) Or (K = BK_CLASS) Or (K = BK_BLOCKFN) Or (K = BK_CLASSIN) Or
               (K = BK_IMPORT) Or (K = BK_IMPNS);
End;

Procedure ScError(Msg : String; Node : LongInt);
Begin
  If LxErr Then Exit;
  LxErr := True;
  LxErrMsg := Msg;
  If Node <> 0 Then
  Begin
    LxErrLine := PJn(Node)^.Line; LxErrCol := PJn(Node)^.Col;
  End;
End;

Procedure ScRedecl(Name, Node : LongInt);
Begin
  ScError('Identifier ''' + JxPStr(Name) + ''' has already been declared', Node);
End;

{ declaration lexicale dans la portee S }
Procedure DeclLex(S, Name, Kind, Node : LongInt);
Var B : LongInt;
Begin
  If Name = KW[K_LET] Then
  Begin
    ScError('let is disallowed as a lexically bound name', Node);
    Exit;
  End;
  B := ScFind(S, Name);
  If B <> 0 Then
  Begin
    { annexe B : fonctions de bloc en double (sloppy) }
    If (Kind = BK_BLOCKFN) And (PJbd(B)^.Kind = BK_BLOCKFN) And Not PJsc(S)^.Strict Then Exit;
    ScRedecl(Name, Node);
    Exit;
  End;
  ScAdd(S, Name, Kind, Node);
End;

{ declaration var depuis la portee S : remonte jusqu'a la portee des var }
Procedure DeclVar(S, Name, Kind, Node : LongInt);
Var T, B, V : LongInt;
Begin
  T := S;
  V := PJsc(PJsc(S)^.Fn)^.VarScope;
  If V = 0 Then V := PJsc(S)^.Fn;
  Repeat
    B := ScFind(T, Name);
    If B <> 0 Then
    Begin
      If IsLexKind(PJbd(B)^.Kind) Then
      Begin
        ScRedecl(Name, Node);
        Exit;
      End;
      { catch (e) avec var e : permis si le parametre est un identifiant }
      If (PJbd(B)^.Kind = BK_CATCH) And (PJsc(T)^.Node <> 0) Then
        If (PJn(PJsc(T)^.Node)^.B <> 0) And (PJn(PJn(PJsc(T)^.Node)^.B)^.T <> N_IDENT) Then
        Begin
          ScRedecl(Name, Node);
          Exit;
        End;
    End;
    If T = V Then Break;
    T := PJsc(T)^.Parent;
  Until T = 0;
  If T = 0 Then Exit;
  B := ScFind(V, Name);
  If B = 0 Then
  Begin
    { parametre du meme nom (portee des parametres separee) }
    ScAdd(V, Name, Kind, Node);
  End
  Else If (Kind = BK_FUNC) And ((PJbd(B)^.Kind = BK_VAR) Or (PJbd(B)^.Kind = BK_ARGS) Or
          (PJbd(B)^.Kind = BK_FUNC)) Then
  Begin
    PJbd(B)^.Kind := BK_FUNC;
    PJbd(B)^.Node := Node;          { la derniere declaration l'emporte }
  End;
End;

{ noms lies d'un motif }
Procedure DeclPattern(S, N, Kind : LongInt);
Var P : LongInt;
Begin
  If N = 0 Then Exit;
  Case PJn(N)^.T Of
    N_IDENT :
      If (Kind = BK_VAR) Or (Kind = BK_FUNC) Then DeclVar(S, PJn(N)^.S, Kind, N)
      Else If (Kind = BK_PARAM) Or (Kind = BK_CATCH) Then
      Begin
        If ScFind(S, PJn(N)^.S) = 0 Then ScAdd(S, PJn(N)^.S, Kind, N);
      End
      Else DeclLex(S, PJn(N)^.S, Kind, N);
    N_DEFAULT : DeclPattern(S, PJn(N)^.A, Kind);
    N_REST : DeclPattern(S, PJn(N)^.A, Kind);
    N_ARRPAT :
      Begin
        P := PJn(N)^.A;
        While P <> 0 Do
        Begin
          If PJn(P)^.T <> N_HOLE Then DeclPattern(S, P, Kind);
          P := PJn(P)^.Nx;
        End;
      End;
    N_OBJPAT :
      Begin
        P := PJn(N)^.A;
        While P <> 0 Do
        Begin
          If PJn(P)^.T = N_PATPROP Then DeclPattern(S, PJn(P)^.B, Kind) Else DeclPattern(S, P, Kind);
          P := PJn(P)^.Nx;
        End;
      End;
  End;
End;


Procedure ScLink(S : LongInt);
Var F : LongInt;
Begin
  F := PJsc(S)^.Fn;
  If (F <> 0) And (F <> S) Then
  Begin
    PJsc(S)^.NextS := PJsc(F)^.NextS;
    PJsc(F)^.NextS := S;
  End;
End;

Function ScNewIn(Kind, Parent, Node : LongInt) : LongInt;
Var S : LongInt;
Begin
  S := ScNew(Kind, Parent, Node);
  ScLink(S);
  ScNewIn := S;
End;

Procedure ScDeclWalk(S, L : LongInt); Forward;
Procedure ScDeclStmt(S, N : LongInt); Forward;
Procedure ScDeclExprL(S, L : LongInt); Forward;
Procedure ScFunction(S, F : LongInt); Forward;
Procedure ScClass(S, C : LongInt); Forward;

{ fonction declaree sous des etiquettes }
Function UnLabel(N : LongInt) : LongInt;
Begin
  While (N <> 0) And (PJn(N)^.T = N_LABEL) Do N := PJn(N)^.A;
  UnLabel := N;
End;

{ declarations lexicales d'une liste (et fonctions : var au niveau de
  la fonction, lexicales dans un bloc) }
Procedure ScDeclLexList(S, L : LongInt; FnTop : Boolean);
Var N, D, F : LongInt;
Begin
  While L <> 0 Do
  Begin
    N := UnLabel(L);
    If N <> 0 Then
      Case PJn(N)^.T Of
        N_VAR :
          If PJn(N)^.Op > 0 Then
          Begin
            D := PJn(N)^.A;
            While D <> 0 Do
            Begin
              If PJn(N)^.Op = 2 Then DeclPattern(S, PJn(D)^.A, BK_CONST)
              Else DeclPattern(S, PJn(D)^.A, BK_LET);
              D := PJn(D)^.Nx;
            End;
          End;
        N_CLASSDECL :
          If PJn(PJn(N)^.A)^.S <> 0 Then DeclLex(S, PJn(PJn(N)^.A)^.S, BK_CLASS, PJn(N)^.A);
        N_FUNCDECL :
          Begin
            F := PJn(N)^.A;
            If PJn(F)^.S <> 0 Then
            Begin
              If FnTop Then DeclVar(S, PJn(F)^.S, BK_FUNC, F)
              Else
              Begin
                { sloppy : doublons permis seulement entre fonctions simples }
                If PJsc(S)^.Strict Or ((PJn(F)^.Op And (FN_GEN Or FN_ASYNC)) <> 0) Then
                Begin
                  If ScFind(S, PJn(F)^.S) <> 0 Then ScRedecl(PJn(F)^.S, F)
                  Else ScAdd(S, PJn(F)^.S, BK_BLOCKFN, F);
                  If (PJn(F)^.Op And (FN_GEN Or FN_ASYNC)) <> 0 Then
                    PJbd(ScFind(S, PJn(F)^.S))^.Assigned := True;    { pas d'annexe B }
                End
                Else
                Begin
                  D := ScFind(S, PJn(F)^.S);
                  If D = 0 Then ScAdd(S, PJn(F)^.S, BK_BLOCKFN, F)
                  Else If (PJbd(D)^.Kind <> BK_BLOCKFN) Or PJbd(D)^.Assigned Then ScRedecl(PJn(F)^.S, F)
                  Else PJbd(D)^.Node := F;
                End;
              End;
            End;
          End;
      End;
    L := PJn(L)^.Nx;
  End;
End;

{ annexe B.3.3 : fonction de bloc (sloppy) -> aussi une var de la fonction }
Procedure ScAnnexB(S : LongInt);
Var B, T, V, X, Fs : LongInt; Ok : Boolean;
Begin
  If PJsc(S)^.Strict Then Exit;
  B := PJsc(S)^.Binds;
  While B <> 0 Do
  Begin
    If (PJbd(B)^.Kind = BK_BLOCKFN) And Not PJbd(B)^.Assigned Then
    Begin
      Fs := PJsc(S)^.Fn;
      V := PJsc(Fs)^.VarScope;
      If V = 0 Then V := Fs;
      Ok := True;
      T := PJsc(S)^.Parent;
      While T <> 0 Do
      Begin
        X := ScFind(T, PJbd(B)^.Name);
        If (X <> 0) And (IsLexKind(PJbd(X)^.Kind) Or (PJbd(X)^.Kind = BK_CATCH) And
           (PJn(PJsc(T)^.Node)^.B <> 0) And (PJn(PJn(PJsc(T)^.Node)^.B)^.T <> N_IDENT)) Then
        Begin
          { catch (e) : la fonction e est permise }
          Ok := False;
          Break;
        End;
        If T = V Then Break;
        T := PJsc(T)^.Parent;
      End;
      If Ok And (PJsc(Fs)^.ParamScope Or (PJsc(Fs)^.Kind = SC_FUNC)) Then
      Begin
        X := ScFind(Fs, PJbd(B)^.Name);
        If (X <> 0) And (PJbd(X)^.Kind = BK_PARAM) Then Ok := False;
      End;
      If Ok Then
      Begin
        X := ScFind(V, PJbd(B)^.Name);
        If X = 0 Then X := ScAdd(V, PJbd(B)^.Name, BK_VAR, PJbd(B)^.Node)
        Else If IsLexKind(PJbd(X)^.Kind) Then X := 0;
        PJbd(B)^.Annex := X;
      End;
    End;
    B := PJbd(B)^.Next;
  End;
End;

Procedure ScDeclBlockList(S, L : LongInt; FnTop : Boolean);
Begin
  ScDeclLexList(S, L, FnTop);
  ScAnnexB(S);
  ScDeclWalk(S, L);
End;

{ eval direct : toutes les portees englobantes passent par nom }
Procedure ScTaint(S : LongInt);
Begin
  While S <> 0 Do
  Begin
    PJsc(S)^.Taint := True;
    If PJsc(S)^.Kind = SC_FUNC Then PJsc(S)^.HasEval := True;
    S := PJsc(S)^.Parent;
  End;
End;

Procedure ScDeclExpr(S, N : LongInt);
Var C : LongInt;
Begin
  If N = 0 Then Exit;
  Case PJn(N)^.T Of
    N_FUNC :
      Begin
        ScFunction(S, N);
        Exit;
      End;
    N_CLASS :
      Begin
        ScClass(S, N);
        Exit;
      End;
    N_CALL :
      Begin
        C := PJn(N)^.A;
        If (C <> 0) And (PJn(C)^.T = N_IDENT) And (PJn(C)^.S = KW[K_EVAL]) And
           ((PJn(C)^.Fl And NF_PAREN) = 0) And ((PJn(N)^.Fl And NF_OPTIONAL) = 0) Then
        Begin
          PJn(N)^.Y := 1;
          ScTaint(S);
        End;
      End;
    N_NUM, N_STR, N_REGEX, N_BIGINT, N_IDENT, N_THIS, N_NULL, N_TRUE, N_FALSE, N_HOLE,
    N_NEWTARGET, N_QUASI : Exit;
  End;
  ScDeclExprL(S, PJn(N)^.A);
  ScDeclExprL(S, PJn(N)^.B);
  ScDeclExprL(S, PJn(N)^.C);
  ScDeclExprL(S, PJn(N)^.D);
End;

Procedure ScDeclExprL(S, L : LongInt);
Begin
  While L <> 0 Do
  Begin
    ScDeclExpr(S, L);
    L := PJn(L)^.Nx;
  End;
End;

{ sous-instruction (corps d'un if, d'une boucle) }
Procedure ScDeclSub(S, N : LongInt);
Var B : LongInt;
Begin
  If N = 0 Then Exit;
  If PJn(UnLabel(N))^.T = N_FUNCDECL Then
  Begin
    { function dans un if (annexe B) ou sous une etiquette : bloc implicite }
    B := ScNewIn(SC_BLOCK, S, N);
    PJn(N)^.X := B;
    ScDeclBlockList(B, N, False);
    Exit;
  End;
  ScDeclStmt(S, N);
End;

Procedure ScDeclStmt(S, N : LongInt);
Var D, B, C, P, X : LongInt;
Begin
  If (N = 0) Or LxErr Then Exit;
  Case PJn(N)^.T Of
    N_VAR :
      Begin
        D := PJn(N)^.A;
        While D <> 0 Do
        Begin
          If PJn(N)^.Op = 0 Then DeclPattern(S, PJn(D)^.A, BK_VAR);
          ScDeclExpr(S, PJn(D)^.A);
          ScDeclExpr(S, PJn(D)^.B);
          D := PJn(D)^.Nx;
        End;
      End;
    N_EXPRSTMT, N_THROW, N_RETURN : ScDeclExpr(S, PJn(N)^.A);
    N_IF :
      Begin
        ScDeclExpr(S, PJn(N)^.A);
        ScDeclSub(S, PJn(N)^.B);
        ScDeclSub(S, PJn(N)^.C);
      End;
    N_BLOCK :
      Begin
        B := ScNewIn(SC_BLOCK, S, N);
        PJn(N)^.X := B;
        ScDeclBlockList(B, PJn(N)^.A, False);
      End;
    N_FOR, N_FORIN, N_FOROF :
      Begin
        C := S;
        If (PJn(N)^.A <> 0) And (PJn(PJn(N)^.A)^.T = N_VAR) And (PJn(PJn(N)^.A)^.Op > 0) Then
        Begin
          C := ScNewIn(SC_FOR, S, N);
          PJn(N)^.X := C;
          ScDeclLexList(C, PJn(N)^.A, False);
          { for (let x ...) avec var x : conflit verifie par DeclVar }
        End;
        If (PJn(N)^.A <> 0) And (PJn(PJn(N)^.A)^.T = N_VAR) Then ScDeclStmt(C, PJn(N)^.A)
        Else ScDeclExpr(C, PJn(N)^.A);
        ScDeclExpr(C, PJn(N)^.B);
        ScDeclExpr(C, PJn(N)^.C);
        ScDeclSub(C, PJn(N)^.D);
      End;
    N_WHILE, N_DOWHILE :
      Begin
        ScDeclExpr(S, PJn(N)^.A);
        ScDeclSub(S, PJn(N)^.B);
      End;
    N_WITH :
      Begin
        ScDeclExpr(S, PJn(N)^.A);
        B := ScNewIn(SC_WITH, S, N);
        PJn(N)^.X := B;
        ScTaint(S);
        ScDeclSub(B, PJn(N)^.B);
      End;
    N_SWITCH :
      Begin
        ScDeclExpr(S, PJn(N)^.A);
        B := ScNewIn(SC_SWITCH, S, N);
        PJn(N)^.X := B;
        C := PJn(N)^.B;
        While C <> 0 Do
        Begin
          ScDeclLexList(B, PJn(C)^.B, False);
          C := PJn(C)^.Nx;
        End;
        ScAnnexB(B);
        C := PJn(N)^.B;
        While C <> 0 Do
        Begin
          ScDeclExpr(B, PJn(C)^.A);
          ScDeclWalk(B, PJn(C)^.B);
          C := PJn(C)^.Nx;
        End;
      End;
    N_TRY :
      Begin
        ScDeclStmt(S, PJn(N)^.A);
        If PJn(N)^.Fl <> 0 Then
        Begin
          C := ScNewIn(SC_CATCH, S, N);
          PJn(N)^.X := C;
          DeclPattern(C, PJn(N)^.B, BK_CATCH);
          ScDeclExpr(C, PJn(N)^.B);
          ScDeclStmt(C, PJn(N)^.C);
          { catch (e) avec let e dans le bloc : erreur }
          B := PJn(PJn(N)^.C)^.X;
          If B <> 0 Then
          Begin
            P := PJsc(B)^.Binds;
            While P <> 0 Do
            Begin
              X := ScFind(C, PJbd(P)^.Name);
              If (X <> 0) And IsLexKind(PJbd(P)^.Kind) Then ScRedecl(PJbd(P)^.Name, PJbd(P)^.Node);
              P := PJbd(P)^.Next;
            End;
          End;
        End;
        ScDeclStmt(S, PJn(N)^.D);
      End;
    N_LABEL : ScDeclStmt(S, PJn(N)^.A);
    N_FUNCDECL : ScFunction(S, PJn(N)^.A);
    N_CLASSDECL : ScClass(S, PJn(N)^.A);
  End;
End;

Procedure ScDeclWalk(S, L : LongInt);
Begin
  While (L <> 0) And Not LxErr Do
  Begin
    ScDeclStmt(S, L);
    L := PJn(L)^.Nx;
  End;
End;

Procedure ScFunction(S, F : LongInt);
Var Fs, Vs, Cs, P, B, X : LongInt;
Begin
  If LxErr Then Exit;
  If ((PJn(F)^.Op And FN_NAMEDEXPR) <> 0) And (PJn(F)^.S <> 0) Then
  Begin
    Cs := ScNewIn(SC_BLOCK, S, F);
    PJsc(Cs)^.CalleeB := ScAdd(Cs, PJn(F)^.S, BK_CALLEE, F);
    S := Cs;
  End;
  Fs := ScNew(SC_FUNC, S, F);
  PJsc(Fs)^.FnNode := F;
  PJsc(Fs)^.Strict := (PJn(F)^.Op And FN_STRICT) <> 0;
  PJsc(Fs)^.IsArrow := (PJn(F)^.Op And FN_ARROW) <> 0;
  PJn(F)^.X := Fs;
  P := PJn(F)^.A;
  While P <> 0 Do
  Begin
    DeclPattern(Fs, P, BK_PARAM);
    P := PJn(P)^.Nx;
  End;
  If (PJn(F)^.Op And FN_SIMPLE) = 0 Then
  Begin
    Vs := ScNewIn(SC_BODY, Fs, F);
    PJsc(Fs)^.VarScope := Vs;
    PJsc(Fs)^.ParamScope := True;
  End
  Else
  Begin
    Vs := Fs;
    PJsc(Fs)^.VarScope := Fs;
  End;
  If ((PJn(F)^.Op And FN_USEARGS) <> 0) And ((PJn(F)^.Op And (FN_ARROW Or FN_FIELDINIT Or FN_STATICBLK)) = 0) Then
    If ScFind(Fs, KW[K_ARGUMENTS]) = 0 Then
      PJsc(Fs)^.ArgsB := ScAdd(Fs, KW[K_ARGUMENTS], BK_ARGS, F);
  P := PJn(F)^.A;
  While P <> 0 Do
  Begin
    ScDeclExpr(Fs, P);
    P := PJn(P)^.Nx;
  End;
  If (PJn(F)^.Op And FN_EXPRBODY) <> 0 Then ScDeclExpr(Vs, PJn(F)^.B)
  Else
  Begin
    ScDeclLexList(Vs, PJn(F)^.B, True);
    { lexical du corps contre parametres (portee separee) }
    If Vs <> Fs Then
    Begin
      B := PJsc(Vs)^.Binds;
      While B <> 0 Do
      Begin
        X := ScFind(Fs, PJbd(B)^.Name);
        If (X <> 0) And IsLexKind(PJbd(B)^.Kind) And (PJbd(X)^.Kind = BK_PARAM) Then
          ScRedecl(PJbd(B)^.Name, PJbd(B)^.Node);
        B := PJbd(B)^.Next;
      End;
    End;
    ScAnnexB(Vs);
    ScDeclWalk(Vs, PJn(F)^.B);
  End;
End;

Procedure ScClass(S, C : LongInt);
Var Cs, M, K, B : LongInt;
Begin
  If LxErr Then Exit;
  Cs := ScNewIn(SC_CLASS, S, C);
  PJsc(Cs)^.Strict := True;
  PJn(C)^.X := Cs;
  If PJn(C)^.S <> 0 Then ScAdd(Cs, PJn(C)^.S, BK_CLASSIN, C);
  M := PJn(C)^.B;
  While M <> 0 Do
  Begin
    If (PJn(M)^.Fl And NF_PRIVATE) <> 0 Then
    Begin
      K := PJn(PJn(M)^.A)^.S;
      B := PJsc(Cs)^.Binds;
      While (B <> 0) And Not ((PJbd(B)^.Kind = BK_PRIV) And (PJbd(B)^.Name = K)) Do B := PJbd(B)^.Next;
      If B = 0 Then ScAdd(Cs, K, BK_PRIV, M);
    End;
    M := PJn(M)^.Nx;
  End;
  ScDeclExpr(Cs, PJn(C)^.A);
  M := PJn(C)^.B;
  While M <> 0 Do
  Begin
    If (PJn(M)^.Fl And NF_COMPUTED) <> 0 Then ScDeclExpr(Cs, PJn(M)^.A);
    If PJn(M)^.B <> 0 Then ScFunction(Cs, PJn(M)^.B);
    M := PJn(M)^.Nx;
  End;
End;

{ ==================================================================== }
{ Resolution des noms                                                    }
{ ==================================================================== }

Procedure ScResL(S, L : LongInt); Forward;
Function JxDynFind(E, Name : LongInt; Var Slot : PJx; Var Obj : LongInt) : LongInt; Forward;
Procedure ScRes(S, N : LongInt); Forward;

Function ScFindName(S, Name : LongInt) : LongInt;
Var B : LongInt;
Begin
  ScFindName := 0;
  B := PJsc(S)^.Binds;
  While B <> 0 Do
  Begin
    If (PJbd(B)^.Name = Name) And (PJbd(B)^.Kind <> BK_PRIV) Then
    Begin
      ScFindName := B;
      Exit;
    End;
    B := PJbd(B)^.Next;
  End;
End;

Function ScFindPrivB(S, Name : LongInt) : LongInt;
Var B : LongInt;
Begin
  ScFindPrivB := 0;
  B := PJsc(S)^.Binds;
  While B <> 0 Do
  Begin
    If (PJbd(B)^.Name = Name) And (PJbd(B)^.Kind = BK_PRIV) Then
    Begin
      ScFindPrivB := B;
      Exit;
    End;
    B := PJbd(B)^.Next;
  End;
End;

Procedure ScResolve(S, N : LongInt; IsWrite : Boolean);
Var T, B, Name : LongInt; CrossFn, Dyn : Boolean;
Begin
  Name := PJn(N)^.S;
  T := S; CrossFn := False; Dyn := False;
  While T <> 0 Do
  Begin
    If PJsc(T)^.Kind = SC_WITH Then Dyn := True;
    B := ScFindName(T, Name);
    If B <> 0 Then
    Begin
      If CrossFn Or Dyn Then PJbd(B)^.Captured := True;
      PJbd(B)^.Used := True;
      If IsWrite Then PJbd(B)^.Assigned := True;
      PJn(N)^.X := B;
      If Dyn Then PJn(N)^.Y := 1 Else PJn(N)^.Y := 0;
      Exit;
    End;
    { eval direct sloppy : des var peuvent apparaitre dans cette portee }
    If (T = PJsc(PJsc(T)^.Fn)^.VarScope) And PJsc(PJsc(T)^.Fn)^.HasEval And Not PJsc(T)^.Strict Then Dyn := True;
    If (PJsc(T)^.Kind = SC_FUNC) Then CrossFn := True;
    If PJsc(T)^.Kind = SC_EVAL Then Dyn := True;
    T := PJsc(T)^.Parent;
  End;
  PJn(N)^.X := 0;
  If Dyn Then PJn(N)^.Y := 1 Else PJn(N)^.Y := 0;
End;

{ this dans une fleche d'un constructeur derive : liaison partagee }
Procedure ScResThis(S, N : LongInt);
Var T : LongInt; CrossFn : Boolean;
Begin
  T := S; CrossFn := False;
  PJn(N)^.X := 0;
  While T <> 0 Do
  Begin
    If (PJsc(T)^.Kind = SC_FUNC) And Not PJsc(T)^.IsArrow Then
    Begin
      If (PJn(PJsc(T)^.FnNode)^.Op And FN_DERIVED) <> 0 Then
      Begin
        If PJsc(T)^.ThisB = 0 Then PJsc(T)^.ThisB := ScAdd(T, JxAt[A_THIS], BK_THIS, PJsc(T)^.FnNode);
        If CrossFn Then PJbd(PJsc(T)^.ThisB)^.Captured := True;
        PJn(N)^.X := PJsc(T)^.ThisB;
      End;
      Exit;
    End;
    If PJsc(T)^.Kind = SC_FUNC Then CrossFn := True;
    If (PJsc(T)^.Kind = SC_SCRIPT) Or (PJsc(T)^.Kind = SC_EVAL) Then Exit;
    T := PJsc(T)^.Parent;
  End;
End;

{ cibles d'un motif (ecriture) }
Procedure ScResPat(S, N : LongInt);
Var P : LongInt;
Begin
  If N = 0 Then Exit;
  Case PJn(N)^.T Of
    N_IDENT : ScResolve(S, N, True);
    N_DEFAULT :
      Begin
        ScResPat(S, PJn(N)^.A);
        ScRes(S, PJn(N)^.B);
      End;
    N_REST : ScResPat(S, PJn(N)^.A);
    N_ARRPAT :
      Begin
        P := PJn(N)^.A;
        While P <> 0 Do
        Begin
          If PJn(P)^.T <> N_HOLE Then ScResPat(S, P);
          P := PJn(P)^.Nx;
        End;
      End;
    N_OBJPAT :
      Begin
        P := PJn(N)^.A;
        While P <> 0 Do
        Begin
          If PJn(P)^.T = N_PATPROP Then
          Begin
            If (PJn(P)^.Fl And NF_COMPUTED) <> 0 Then ScRes(S, PJn(P)^.A);
            ScResPat(S, PJn(P)^.B);
          End
          Else ScResPat(S, P);
          P := PJn(P)^.Nx;
        End;
      End;
  Else
    ScRes(S, N);
  End;
End;

Procedure ScResFunc(S, F : LongInt);
Var Fs, Vs, P : LongInt;
Begin
  Fs := PJn(F)^.X;
  If Fs = 0 Then Exit;
  Vs := PJsc(Fs)^.VarScope;
  P := PJn(F)^.A;
  While P <> 0 Do
  Begin
    ScResPat(Fs, P);
    P := PJn(P)^.Nx;
  End;
  If (PJn(F)^.Op And FN_EXPRBODY) <> 0 Then ScRes(Vs, PJn(F)^.B)
  Else ScResL(Vs, PJn(F)^.B);
End;

Procedure ScResClass(S, C : LongInt);
Var Cs, M : LongInt;
Begin
  Cs := PJn(C)^.X;
  ScRes(Cs, PJn(C)^.A);
  M := PJn(C)^.B;
  While M <> 0 Do
  Begin
    If (PJn(M)^.Fl And NF_COMPUTED) <> 0 Then ScRes(Cs, PJn(M)^.A);
    If PJn(M)^.B <> 0 Then ScResFunc(Cs, PJn(M)^.B);
    M := PJn(M)^.Nx;
  End;
End;

{ resolution dans une expression ou une instruction }
Procedure ScRes(S, N : LongInt);
Var C, D, X, Ob : LongInt; Sl : PJx;
Begin
  If N = 0 Then Exit;
  Case PJn(N)^.T Of
    N_IDENT :
      Begin
        ScResolve(S, N, False);
        Exit;
      End;
    N_THIS :
      Begin
        ScResThis(S, N);
        Exit;
      End;
    N_SUPERCALL :
      Begin
        { super() : affecte this (constructeur derive) }
        C := JnNew(N_THIS);
        ScResThis(S, C);
        PJn(N)^.X := PJn(C)^.X;
        ScResL(S, PJn(N)^.B);
        Exit;
      End;
    N_FUNC :
      Begin
        ScResFunc(S, N);
        Exit;
      End;
    N_CLASS :
      Begin
        ScResClass(S, N);
        Exit;
      End;
    N_ASSIGN :
      Begin
        ScResPat(S, PJn(N)^.A);
        ScRes(S, PJn(N)^.B);
        Exit;
      End;
    N_UPDATE :
      Begin
        If PJn(PJn(N)^.A)^.T = N_IDENT Then ScResolve(S, PJn(N)^.A, True) Else ScRes(S, PJn(N)^.A);
        Exit;
      End;
    N_PRIVMEMBER, N_PRIVIN :
      Begin
        { nom prive : liaison de la classe englobante }
        C := S;
        PJn(N)^.X := 0;
        While C <> 0 Do
        Begin
          If PJsc(C)^.Kind = SC_CLASS Then
          Begin
            D := PJsc(C)^.Binds;
            While D <> 0 Do
            Begin
              If (PJbd(D)^.Kind = BK_PRIV) And (PJbd(D)^.Name = PJn(N)^.S) Then Break;
              D := PJbd(D)^.Next;
            End;
            If D <> 0 Then
            Begin
              PJn(N)^.X := D;
              If PJsc(C)^.Fn <> PJsc(S)^.Fn Then PJbd(D)^.Captured := True;
              Break;
            End;
          End;
          C := PJsc(C)^.Parent;
        End;
        If PJn(N)^.X = 0 Then
        Begin
          { eval direct : noms prives de l'environnement d'execution }
          If (ScEvalEnv <> 0) And (JxDynFind(ScEvalEnv, PJn(N)^.S, Sl, Ob) = 1) Then PJn(N)^.X := -1
          Else
          Begin
            ScError('Private field ''#' + JxPStr(PJn(N)^.S) + ''' must be declared in an enclosing class', N);
            Exit;
          End;
        End
        Else
        Begin
          { capture des que la reference est dans une autre fonction }
          X := S;
          While (X <> 0) And (X <> PJbd(PJn(N)^.X)^.Scope) Do
          Begin
            If PJsc(X)^.Kind = SC_FUNC Then PJbd(PJn(N)^.X)^.Captured := True;
            X := PJsc(X)^.Parent;
          End;
        End;
        ScRes(S, PJn(N)^.A);
        Exit;
      End;
    N_VAR :
      Begin
        D := PJn(N)^.A;
        While D <> 0 Do
        Begin
          ScResPat(S, PJn(D)^.A);
          ScRes(S, PJn(D)^.B);
          D := PJn(D)^.Nx;
        End;
        Exit;
      End;
    N_BLOCK :
      Begin
        ScResL(PJn(N)^.X, PJn(N)^.A);
        Exit;
      End;
    N_FOR, N_FORIN, N_FOROF :
      Begin
        C := S;
        If PJn(N)^.X <> 0 Then C := PJn(N)^.X;
        If (PJn(N)^.T <> N_FOR) And (PJn(N)^.A <> 0) And (PJn(PJn(N)^.A)^.T <> N_VAR) Then
          ScResPat(C, PJn(N)^.A)
        Else ScRes(C, PJn(N)^.A);
        ScRes(C, PJn(N)^.B);
        ScRes(C, PJn(N)^.C);
        If (PJn(N)^.D <> 0) And (PJn(PJn(N)^.D)^.X <> 0) And (PJn(PJn(N)^.D)^.T <> N_BLOCK) Then
          ScResL(PJn(PJn(N)^.D)^.X, PJn(N)^.D)
        Else ScRes(C, PJn(N)^.D);
        Exit;
      End;
    N_IF :
      Begin
        ScRes(S, PJn(N)^.A);
        For X := 0 To 1 Do
        Begin
          If X = 0 Then D := PJn(N)^.B Else D := PJn(N)^.C;
          If (D <> 0) And (PJn(D)^.X <> 0) And (PJn(D)^.T <> N_BLOCK) Then ScResL(PJn(D)^.X, D)
          Else ScRes(S, D);
        End;
        Exit;
      End;
    N_WHILE, N_DOWHILE :
      Begin
        ScRes(S, PJn(N)^.A);
        D := PJn(N)^.B;
        If (D <> 0) And (PJn(D)^.X <> 0) And (PJn(D)^.T <> N_BLOCK) Then ScResL(PJn(D)^.X, D)
        Else ScRes(S, D);
        Exit;
      End;
    N_LABEL :
      Begin
        D := PJn(N)^.A;
        If (D <> 0) And (PJn(N)^.X <> 0) Then ScResL(PJn(N)^.X, D)
        Else ScRes(S, D);
        Exit;
      End;
    N_WITH :
      Begin
        ScRes(S, PJn(N)^.A);
        ScRes(PJn(N)^.X, PJn(N)^.B);
        Exit;
      End;
    N_SWITCH :
      Begin
        ScRes(S, PJn(N)^.A);
        C := PJn(N)^.B;
        While C <> 0 Do
        Begin
          ScRes(PJn(N)^.X, PJn(C)^.A);
          ScResL(PJn(N)^.X, PJn(C)^.B);
          C := PJn(C)^.Nx;
        End;
        Exit;
      End;
    N_TRY :
      Begin
        ScRes(S, PJn(N)^.A);
        If PJn(N)^.X <> 0 Then
        Begin
          ScResPat(PJn(N)^.X, PJn(N)^.B);
          ScRes(PJn(N)^.X, PJn(N)^.C);
        End;
        ScRes(S, PJn(N)^.D);
        Exit;
      End;
    N_FUNCDECL :
      Begin
        { le nom de la declaration : liaison (ecriture a l'instanciation) }
        ScResFunc(S, PJn(N)^.A);
        Exit;
      End;
    N_CLASSDECL :
      Begin
        ScResClass(S, PJn(N)^.A);
        Exit;
      End;
    N_MEMBER :
      Begin
        ScRes(S, PJn(N)^.A);
        Exit;
      End;
    N_NUM, N_STR, N_REGEX, N_BIGINT, N_NULL, N_TRUE, N_FALSE, N_HOLE, N_NEWTARGET, N_QUASI,
    N_EMPTY, N_DEBUGGER, N_BREAK, N_CONTINUE : Exit;
    N_PROP :
      Begin
        If (PJn(N)^.Fl And NF_COMPUTED) <> 0 Then ScRes(S, PJn(N)^.A);
        ScRes(S, PJn(N)^.B);
        ScRes(S, PJn(N)^.C);
        Exit;
      End;
  End;
  ScResL(S, PJn(N)^.A);
  ScResL(S, PJn(N)^.B);
  ScResL(S, PJn(N)^.C);
  ScResL(S, PJn(N)^.D);
End;

Procedure ScResL(S, L : LongInt);
Begin
  While L <> 0 Do
  Begin
    ScRes(S, L);
    L := PJn(L)^.Nx;
  End;
End;

{ analyse d'un programme ; Kind : SC_SCRIPT ou SC_EVAL }
Function ScAnalyze(Prog, Kind : LongInt; Strict : Boolean) : LongInt;
Var S : LongInt;
Begin
  S := ScNew(Kind, 0, Prog);
  PJsc(S)^.FnNode := Prog;
  PJsc(S)^.Strict := Strict;
  PJsc(S)^.VarScope := S;
  PJn(Prog)^.X := S;
  ScDeclLexList(S, PJn(Prog)^.A, True);
  ScAnnexB(S);
  ScDeclWalk(S, PJn(Prog)^.A);
  If Not LxErr Then ScResL(S, PJn(Prog)^.A);
  ScAnalyze := S;
End;

{ --- modules --- }
Var ScStarDefault : LongInt;

{ analyse d'un module : imports, desucrage des exports, portee unique }
Function ScAnalyzeModule(Prog : LongInt) : LongInt;
Var S, L, Nx, N, D, F, Sp, MFirst, MLast, SFirst, SLast, V, Dc, Id, B : LongInt;
Begin
  ScStarDefault := JxAtomP('*default*');
  S := ScNew(SC_FUNC, 0, Prog);
  PJsc(S)^.FnNode := Prog;
  PJsc(S)^.Strict := True;
  PJsc(S)^.VarScope := S;
  PJsc(S)^.IsModule := True;
  PJn(Prog)^.X := S;
  { imports : liaisons lexicales immuables }
  L := PJn(Prog)^.A;
  While L <> 0 Do
  Begin
    If PJn(L)^.T = N_IMPORT Then
    Begin
      Sp := PJn(L)^.A;
      While Sp <> 0 Do
      Begin
        If PJn(Sp)^.Op = 1 Then DeclLex(S, PJn(Sp)^.S2, BK_IMPNS, Sp)
        Else DeclLex(S, PJn(Sp)^.S2, BK_IMPORT, Sp);
        Sp := PJn(Sp)^.Nx;
      End;
    End;
    L := PJn(L)^.Nx;
  End;
  { liste principale (instructions) et liste des entrees du module }
  MFirst := 0; MLast := 0; SFirst := 0; SLast := 0;
  L := PJn(Prog)^.A;
  While L <> 0 Do
  Begin
    Nx := PJn(L)^.Nx;
    PJn(L)^.Nx := 0;
    N := 0;
    If PJn(L)^.T = N_IMPORT Then
    Begin
      If SLast = 0 Then SFirst := L Else PJn(SLast)^.Nx := L;
      SLast := L;
    End
    Else If PJn(L)^.T = N_EXPORT Then
    Begin
      Case PJn(L)^.Op Of
        EX_DECL : N := PJn(L)^.A;
        EX_DFLTDECL :
          Begin
            D := PJn(L)^.A;
            F := PJn(D)^.A;
            If PJn(F)^.S = 0 Then
            Begin
              PJn(F)^.S := ScStarDefault;
              PJn(F)^.Fl := PJn(F)^.Fl And Not NF_ANON;
            End;
            N := D;
          End;
        EX_DFLTEXPR :
          Begin
            V := JnNew(N_VAR); PJn(V)^.Op := 2;
            Dc := JnNew(N_DECL);
            Id := JnNew(N_IDENT); PJn(Id)^.S := ScStarDefault;
            PJn(Id)^.Line := PJn(L)^.Line; PJn(Id)^.Col := PJn(L)^.Col;
            PJn(Dc)^.A := Id; PJn(Dc)^.B := PJn(L)^.A;
            PJn(V)^.A := Dc;
            PJn(V)^.Line := PJn(L)^.Line;
            N := V;
          End;
      End;
      If SLast = 0 Then SFirst := L Else PJn(SLast)^.Nx := L;
      SLast := L;
    End
    Else N := L;
    If N <> 0 Then
    Begin
      PJn(N)^.Nx := 0;
      If MLast = 0 Then MFirst := N Else PJn(MLast)^.Nx := N;
      MLast := N;
    End;
    L := Nx;
  End;
  PJn(Prog)^.A := MFirst;
  PJn(Prog)^.B := SFirst;
  ScDeclLexList(S, MFirst, False);
  ScDeclWalk(S, MFirst);
  If Not LxErr Then ScResL(S, MFirst);
  { toutes les liaisons du module vivent dans son environnement }
  B := PJsc(S)^.Binds;
  While B <> 0 Do
  Begin
    PJbd(B)^.Captured := True;
    B := PJbd(B)^.Next;
  End;
  { export de x : x doit etre declare dans le module }
  L := SFirst;
  While (L <> 0) And Not LxErr Do
  Begin
    If (PJn(L)^.T = N_EXPORT) And (PJn(L)^.Op = EX_NAMED) Then
    Begin
      Sp := PJn(L)^.A;
      While Sp <> 0 Do
      Begin
        If ScFind(S, PJn(Sp)^.S) = 0 Then
        Begin
          ScError('Export ''' + JxPStr(PJn(Sp)^.S) + ''' is not defined in module', Sp);
          Break;
        End;
        Sp := PJn(Sp)^.Nx;
      End;
    End;
    L := PJn(L)^.Nx;
  End;
  ScAnalyzeModule := S;
End;
