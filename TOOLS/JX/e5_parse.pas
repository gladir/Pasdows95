{ ==================================================================== }
{ Moteur Jx : analyse syntaxique (ECMAScript 2023) -> arbre             }
{ ==================================================================== }

Const
  { noeuds : expressions }
  N_NUM = 1; N_STR = 2; N_TPL = 3; N_TAGGED = 4; N_REGEX = 5; N_BIGINT = 6; N_IDENT = 7; N_THIS = 8;
  N_NEWTARGET = 10; N_NULL = 11; N_TRUE = 12; N_FALSE = 13; N_ARRAY = 14; N_HOLE = 15;
  N_OBJECT = 16; N_PROP = 17; N_FUNC = 18; N_CLASS = 19; N_CLSMEM = 20; N_MEMBER = 21;
  N_INDEX = 22; N_PRIVMEMBER = 23; N_CALL = 24; N_NEW = 25; N_UNARY = 26; N_UPDATE = 27;
  N_BINARY = 28; N_LOGICAL = 29; N_COND = 30; N_ASSIGN = 31; N_SEQ = 32; N_SPREAD = 33;
  N_YIELD = 34; N_AWAIT = 35; N_OPTCHAIN = 36; N_ARRPAT = 37; N_OBJPAT = 38; N_DEFAULT = 39;
  N_REST = 40; N_PATPROP = 41; N_PRIVIN = 42; N_IMPORTCALL = 43; N_IMPORTMETA = 44;
  N_SUPERCALL = 45; N_SUPERMEMBER = 46; N_QUASI = 47;
  { noeuds : instructions }
  N_VAR = 50; N_DECL = 51; N_EXPRSTMT = 52; N_BLOCK = 53; N_EMPTY = 54; N_IF = 55; N_FOR = 56;
  N_FORIN = 57; N_FOROF = 58; N_WHILE = 59; N_DOWHILE = 60; N_CONTINUE = 61; N_BREAK = 62;
  N_RETURN = 63; N_WITH = 64; N_SWITCH = 65; N_CASE = 66; N_LABEL = 67; N_THROW = 68; N_TRY = 69;
  N_DEBUGGER = 70; N_FUNCDECL = 71; N_CLASSDECL = 72; N_PROGRAM = 73;
  N_IMPORT = 74; N_IMPSPEC = 75; N_EXPORT = 76; N_EXPSPEC = 77;
  { genres d'export (Op de N_EXPORT) }
  EX_DECL = 1; EX_DFLTEXPR = 2; EX_DFLTDECL = 3; EX_NAMED = 4; EX_FROM = 5; EX_STAR = 6;
  { drapeaux communs des noeuds (Fl) }
  NF_PAREN = 1;                    { expression entre parentheses }
  NF_OPTIONAL = 2;                 { ?. }
  NF_COMPUTED = 4;                 { cle calculee }
  NF_STATIC = 8;
  NF_PRIVATE = 16;
  NF_PREFIX = 32;
  NF_DELEGATE = 64;                { yield* }
  NF_AWAIT = 128;                  { for await }
  NF_COVERINIT = 256;              { (a = 1) : seulement comme motif }
  NF_SHORTHAND = 512;
  NF_HASDUPPROTO = 1024;
  NF_DIRECTIVE = 2048;
  NF_ANON = 4096;                  { fonction / classe anonyme (nommage) }
  NF_TRAILCOMMA = 8192;
  { genres de proprietes et de membres }
  PK_INIT = 0; PK_GET = 1; PK_SET = 2; PK_METHOD = 3; PK_SPREAD = 4; PK_PROTO = 5;
  PK_FIELD = 6; PK_BLOCK = 7; PK_CTOR = 8;
  { fonctions (Op) }
  FN_ARROW = 1; FN_ASYNC = 2; FN_GEN = 4; FN_METHOD = 8; FN_GETTER = 16; FN_SETTER = 32;
  FN_CTOR = 64; FN_DERIVED = 128; FN_STRICT = 256; FN_SIMPLE = 512; FN_EXPRBODY = 1024;
  FN_DECL = 2048; FN_NAMEDEXPR = 4096; FN_FIELDINIT = 8192; FN_STATICBLK = 16384;
  FN_CLASSCTOR = 32768; FN_DEFAULTCTOR = 65536; FN_USEARGS = $20000; FN_DIRECTEVAL = $40000;
  FN_USETHIS = $80000; FN_HASSUPERPROP = $100000; FN_SCRIPT = $200000; FN_EVAL = $400000;
  FN_SUPERCALL = $800000; FN_MODULE = $1000000; FN_TLA = $2000000;
  { operateurs (Op des noeuds unaires/binaires : codes P_ du lexique) ;
    unaires supplementaires }
  UO_TYPEOF = 100; UO_VOID = 101; UO_DELETE = 102; UO_INSTANCEOF = 103; UO_IN = 104;
  { mots reserves }
  K_BREAK = 0; K_CASE = 1; K_CATCH = 2; K_CLASS = 3; K_CONST = 4; K_CONTINUE = 5; K_DEBUGGER = 6;
  K_DEFAULT = 7; K_DELETE = 8; K_DO = 9; K_ELSE = 10; K_ENUM = 11; K_EXPORT = 12; K_EXTENDS = 13;
  K_FALSE = 14; K_FINALLY = 15; K_FOR = 16; K_FUNCTION = 17; K_IF = 18; K_IMPORT = 19; K_IN = 20;
  K_INSTANCEOF = 21; K_NEW = 22; K_NULL = 23; K_RETURN = 24; K_SUPER = 25; K_SWITCH = 26;
  K_THIS = 27; K_THROW = 28; K_TRUE = 29; K_TRY = 30; K_TYPEOF = 31; K_VAR = 32; K_VOID = 33;
  K_WHILE = 34; K_WITH = 35;
  K_NRES = 36;                     { 0..35 : toujours reserves }
  K_IMPLEMENTS = 36; K_INTERFACE = 37; K_LET = 38; K_PACKAGE = 39; K_PRIVATE = 40;
  K_PROTECTED = 41; K_PUBLIC = 42; K_STATIC = 43; K_YIELD = 44;
  K_NSTRICT = 45;                  { 36..44 : reserves en mode strict }
  K_AWAIT = 45; K_ASYNC = 46; K_OF = 47; K_GET = 48; K_SET = 49; K_TARGET = 50; K_META = 51;
  K_FROM = 52; K_AS = 53; K_EVAL = 54; K_ARGUMENTS = 55; K_CONSTRUCTOR = 56; K_PROTO = 57;
  K_USESTRICT = 58; K_ACCESSOR = 59;
  K_N = 60;

Type
  PJn = ^TJn;
  TJn = Record
    T, Op, Fl : LongInt;
    A, B, C, D, Nx : LongInt;      { enfants, suivant dans une liste }
    N : Double;
    S, S2 : LongInt;               { atome / chaine }
    Pos, En, Line, Col : LongInt;  { source }
    X, Y : LongInt;                { analyse des portees, compilation }
  End;

Var
  JnArena, JnArP, JnArEnd : LongInt;  { blocs bruts chaines par [0] }
  KW : Array[0..K_N - 1] Of LongInt;
  { contexte de la fonction en cours d'analyse }
  PsStrict, PsGen, PsAsync, PsInFunc, PsMethod, PsCtorDerived, PsArrow, PsClassField,
  PsStaticBlk, PsModule, PsInClass, PsNewTargetOk, PsSuperCallOk, PsSuperPropOk : Boolean;
  PsIter, PsSwitch : LongInt;      { profondeur des boucles / switch (break, continue) }
  PsLabels : Array[0..63] Of LongInt;
  PsLabelLoop : Array[0..63] Of Boolean;
  PsNLabel, PsLabelBase : LongInt;
  PsDepth : LongInt;               { recursion (garde-fou) }
  PsAwaitIdentSeen, PsYieldSeen, PsAwaitSeen : Boolean;
  PsPrivNames : Array[0..255] Of LongInt;   { noms prives declares (classes imbriquees) }
  PsPrivUses : Array[0..511] Of LongInt;    { utilisations a verifier }
  PsNPriv, PsNPrivUse : LongInt;
  PsEval : Boolean;                { code de eval }
  PsFnNode : LongInt;              { noeud N_FUNC en cours (drapeaux d'usage) }
  PsInLit : Boolean;               { ParseAssign appele pour un element de litteral }

Function JnNew(T : LongInt) : LongInt;
Var B, P : LongInt;
Begin
  JnNew := 0;
  If JnArP + SizeOf(TJn) > JnArEnd Then
  Begin
    B := JxRawAlloc(262144);
    PJxL(B)^ := JnArena;
    JnArena := B;
    JnArP := B + 8; JnArEnd := B + 262144;
  End;
  P := JnArP;
  JnArP := JnArP + SizeOf(TJn);
  JxZero(P, SizeOf(TJn));
  PJn(P)^.T := T;
  PJn(P)^.Pos := LxTokS;
  PJn(P)^.Line := LxTokLine;
  PJn(P)^.Col := LxTokCol;
  JnNew := P;
End;

Procedure JnFreeAll;
Var B, Nx : LongInt;
Begin
  B := JnArena;
  While B <> 0 Do
  Begin
    Nx := PJxL(B)^;
    JxRawFree(B);
    B := Nx;
  End;
  JnArena := 0; JnArP := 0; JnArEnd := 0;
End;

Procedure ListAdd(Var First, Last : LongInt; N : LongInt);
Begin
  If N = 0 Then Exit;
  If First = 0 Then First := N Else PJn(Last)^.Nx := N;
  Last := N;
  While PJn(Last)^.Nx <> 0 Do Last := PJn(Last)^.Nx;
End;

Function ListLen(L : LongInt) : LongInt;
Var N : LongInt;
Begin
  ListLen := 0;
  N := 0;
  While L <> 0 Do
  Begin
    Inc(N);
    L := PJn(L)^.Nx;
  End;
  ListLen := N;
End;

Procedure PsInitKw;
Procedure PsKwDef(I : LongInt; S : String);
Begin
  KW[I] := JxAtomP(S);
End;
Begin
  PsKwDef(K_BREAK, 'break'); PsKwDef(K_CASE, 'case'); PsKwDef(K_CATCH, 'catch'); PsKwDef(K_CLASS, 'class');
  PsKwDef(K_CONST, 'const'); PsKwDef(K_CONTINUE, 'continue'); PsKwDef(K_DEBUGGER, 'debugger'); PsKwDef(K_DEFAULT, 'default');
  PsKwDef(K_DELETE, 'delete'); PsKwDef(K_DO, 'do'); PsKwDef(K_ELSE, 'else'); PsKwDef(K_ENUM, 'enum'); PsKwDef(K_EXPORT, 'export');
  PsKwDef(K_EXTENDS, 'extends'); PsKwDef(K_FALSE, 'false'); PsKwDef(K_FINALLY, 'finally'); PsKwDef(K_FOR, 'for');
  PsKwDef(K_FUNCTION, 'function'); PsKwDef(K_IF, 'if'); PsKwDef(K_IMPORT, 'import'); PsKwDef(K_IN, 'in');
  PsKwDef(K_INSTANCEOF, 'instanceof'); PsKwDef(K_NEW, 'new'); PsKwDef(K_NULL, 'null'); PsKwDef(K_RETURN, 'return');
  PsKwDef(K_SUPER, 'super'); PsKwDef(K_SWITCH, 'switch'); PsKwDef(K_THIS, 'this'); PsKwDef(K_THROW, 'throw');
  PsKwDef(K_TRUE, 'true'); PsKwDef(K_TRY, 'try'); PsKwDef(K_TYPEOF, 'typeof'); PsKwDef(K_VAR, 'var'); PsKwDef(K_VOID, 'void');
  PsKwDef(K_WHILE, 'while'); PsKwDef(K_WITH, 'with'); PsKwDef(K_IMPLEMENTS, 'implements'); PsKwDef(K_INTERFACE, 'interface');
  PsKwDef(K_LET, 'let'); PsKwDef(K_PACKAGE, 'package'); PsKwDef(K_PRIVATE, 'private'); PsKwDef(K_PROTECTED, 'protected');
  PsKwDef(K_PUBLIC, 'public'); PsKwDef(K_STATIC, 'static'); PsKwDef(K_YIELD, 'yield'); PsKwDef(K_AWAIT, 'await');
  PsKwDef(K_ASYNC, 'async'); PsKwDef(K_OF, 'of'); PsKwDef(K_GET, 'get'); PsKwDef(K_SET, 'set'); PsKwDef(K_TARGET, 'target');
  PsKwDef(K_META, 'meta'); PsKwDef(K_FROM, 'from'); PsKwDef(K_AS, 'as'); PsKwDef(K_EVAL, 'eval'); PsKwDef(K_ARGUMENTS, 'arguments');
  PsKwDef(K_CONSTRUCTOR, 'constructor'); PsKwDef(K_PROTO, '__proto__'); PsKwDef(K_USESTRICT, 'use strict');
  PsKwDef(K_ACCESSOR, 'accessor');
End;

{ --- utilitaires --- }
Procedure PsErr(Msg : String);
Begin
  LxError(Msg);
End;

Procedure PsUnexpected;
Begin
  If LxErr Then Exit;
  If LxTokT = T_EOF Then PsErr('Unexpected end of input')
  Else If LxTokT = T_ID Then PsErr('Unexpected identifier ''' + JxPStr(LxTokStr) + '''')
  Else If LxTokT = T_STR Then PsErr('Unexpected string')
  Else If LxTokT = T_NUM Then PsErr('Unexpected number')
  Else If LxTokT = T_TPL Then PsErr('Unexpected template string')
  Else PsErr('Unexpected token');
End;

{ mot (sans echappement) }
Function IsKw(K : LongInt) : Boolean;
Begin
  IsKw := (LxTokT = T_ID) And (LxTokStr = KW[K]) And ((LxTokFl And 1) = 0);
End;

{ mot ecrit avec des echappements : ne peut servir de mot cle }
Function IsKwEsc(K : LongInt) : Boolean;
Begin
  IsKwEsc := (LxTokT = T_ID) And (LxTokStr = KW[K]);
End;

Function IsP(Op : LongInt) : Boolean;
Begin
  IsP := (LxTokT = T_PUNC) And (LxTokOp = Op);
End;

Procedure Expect(Op : LongInt);
Begin
  If IsP(Op) Then LxNext Else PsUnexpected;
End;

Function Eat(Op : LongInt) : Boolean;
Begin
  Eat := False;
  If IsP(Op) Then
  Begin
    LxNext;
    Eat := True;
  End
  Else Eat := False;
End;

Procedure ExpectKw(K : LongInt);
Begin
  If IsKw(K) Then LxNext Else PsUnexpected;
End;

{ point-virgule automatique }
Procedure Semi;
Begin
  If IsP(P_SEMI) Then
  Begin
    LxNext;
    Exit;
  End;
  If IsP(P_RBRACE) Or (LxTokT = T_EOF) Or LxTokNL Then Exit;
  PsUnexpected;
End;

{ indice du mot reserve, -1 si l'atome n'en est pas un }
Function KwIndex(A : LongInt) : LongInt;
Var I : LongInt;
Begin
  KwIndex := -1;
  For I := 0 To K_NSTRICT - 1 Do
    If KW[I] = A Then
    Begin
      KwIndex := I;
      Exit;
    End;
End;

{ identifiant de reference / de liaison valide dans le contexte }
Function PsIdentOk(A : LongInt; Binding : Boolean) : Boolean;
Var I : LongInt;
Begin
  PsIdentOk := False;
  I := KwIndex(A);
  If (I >= 0) And (I < K_NRES) Then Exit;
  If PsStrict And (I >= K_NRES) Then Exit;
  If (A = KW[K_YIELD]) And (PsGen Or PsStrict) Then Exit;
  If (A = KW[K_AWAIT]) And (PsAsync Or PsModule Or PsStaticBlk) Then Exit;
  If Binding And PsStrict And ((A = KW[K_EVAL]) Or (A = KW[K_ARGUMENTS])) Then Exit;
  If PsClassField And (A = KW[K_ARGUMENTS]) And Not Binding Then Exit;
  PsIdentOk := True;
End;

Procedure PsCheckIdent(A : LongInt; Binding : Boolean);
Begin
  If Not PsIdentOk(A, Binding) Then
  Begin
    If (KwIndex(A) >= 0) And ((LxTokFl And 1) <> 0) Then PsErr('Keyword must not contain escaped characters')
    Else If Binding And ((A = KW[K_EVAL]) Or (A = KW[K_ARGUMENTS])) Then
      PsErr('Unexpected eval or arguments in strict mode')
    Else PsErr('Unexpected reserved word ''' + JxPStr(A) + '''');
  End;
  If A = KW[K_AWAIT] Then PsAwaitIdentSeen := True;
End;

{ le jeton courant est-il un identifiant (non reserve ici) ? }
Function IsIdent : Boolean;
Begin
  IsIdent := (LxTokT = T_ID) And PsIdentOk(LxTokStr, False);
End;

{ jeton suivant sans le consommer }
Var PkT, PkOp, PkStr : LongInt; PkNL : Boolean; PkFl : LongInt;

Procedure Peek;
Var S : TJxLexSave; E : Boolean; M : String;
Begin
  LxSave(S);
  E := LxErr; M := LxErrMsg;
  LxNext;
  PkT := LxTokT; PkOp := LxTokOp; PkStr := LxTokStr; PkNL := LxTokNL; PkFl := LxTokFl;
  LxRestore(S);
  LxErr := E; LxErrMsg := M;
End;

Function ParseAssign(NoIn : Boolean) : LongInt; Forward;
Function ParseExpr(NoIn : Boolean) : LongInt; Forward;
Function ParseUnary : LongInt; Forward;
Function ParseFunction(Kind, Flags : LongInt; IsDecl : Boolean) : LongInt; Forward;
Function ParseClass(IsDecl : Boolean) : LongInt; Forward;
Function ParseBindingTarget : LongInt; Forward;
Function ParseStatementList(EndOp : LongInt; Directives : Boolean) : LongInt; Forward;
Function ParseArrowRest(Params : LongInt; Flags, StartPos, StartLine : LongInt) : LongInt; Forward;
Function ParseParams(EndOp : LongInt; Var Simple : Boolean) : LongInt; Forward;
Function ParseTemplate(Tagged : Boolean) : LongInt; Forward;
Function ToPattern(N : LongInt; Binding : Boolean) : LongInt; Forward;
Function ParseLHS : LongInt; Forward;

{ nom de propriete : identifiant, chaine, nombre, [calcule], #prive }
Function ParsePropName(Var Fl : LongInt; AllowPriv : Boolean) : LongInt;
Var N : LongInt;
Begin
  ParsePropName := 0;
  N := 0;
  Fl := 0;
  If LxTokT = T_ID Then
  Begin
    N := JnNew(N_STR); PJn(N)^.S := LxTokStr;
    LxNext;
  End
  Else If LxTokT = T_STR Then
  Begin
    N := JnNew(N_STR); PJn(N)^.S := JxAtom(LxTokStr);
    If (LxTokFl And 2) <> 0 Then
      If PsStrict Then PsErr('Octal escape sequences are not allowed in strict mode');
    LxNext;
  End
  Else If LxTokT = T_NUM Then
  Begin
    If PsStrict And ((LxTokFl And 2) <> 0) Then PsErr('Octal literals are not allowed in strict mode');
    N := JnNew(N_STR); PJn(N)^.S := JxAtom(JxNumToStr(LxTokV)); PJn(N)^.N := LxTokV;
    LxNext;
  End
  Else If LxTokT = T_BIGINT Then
  Begin
    N := JnNew(N_BIGINT); PJn(N)^.S := LxTokStr; PJn(N)^.N := LxTokV;
    Fl := NF_COMPUTED;
    LxNext;
  End
  Else If (LxTokT = T_PRIV) And AllowPriv Then
  Begin
    N := JnNew(N_STR); PJn(N)^.S := LxTokStr;
    Fl := NF_PRIVATE;
    LxNext;
  End
  Else If IsP(P_LBRACK) Then
  Begin
    LxNext;
    N := ParseAssign(False);
    Expect(P_RBRACK);
    Fl := NF_COMPUTED;
  End
  Else PsUnexpected;
  ParsePropName := N;
End;

Function ParseArgs(EndOp : LongInt) : LongInt;
Var First, Last, N : LongInt;
Begin
  ParseArgs := 0;
  First := 0; Last := 0;
  While Not IsP(EndOp) And Not LxErr Do
  Begin
    If IsP(P_ELLIPSIS) Then
    Begin
      N := JnNew(N_SPREAD);
      LxNext;
      PJn(N)^.A := ParseAssign(False);
    End
    Else N := ParseAssign(False);
    ListAdd(First, Last, N);
    If Not IsP(EndOp) Then Expect(P_COMMA);
  End;
  Expect(EndOp);
  ParseArgs := First;
End;

Function ParseArrayLit : LongInt;
Var N, First, Last, E : LongInt;
Begin
  ParseArrayLit := 0;
  N := JnNew(N_ARRAY);
  LxNext;
  First := 0; Last := 0;
  While Not IsP(P_RBRACK) And Not LxErr Do
  Begin
    If IsP(P_COMMA) Then
    Begin
      E := JnNew(N_HOLE);
      LxNext;
      ListAdd(First, Last, E);
      Continue;
    End;
    If IsP(P_ELLIPSIS) Then
    Begin
      E := JnNew(N_SPREAD);
      LxNext;
      PsInLit := True;
      PJn(E)^.A := ParseAssign(False);
      If (PJn(E)^.A <> 0) And ((PJn(PJn(E)^.A)^.Fl And NF_COVERINIT) <> 0) Then PJn(N)^.Fl := PJn(N)^.Fl Or NF_COVERINIT;
      If IsP(P_COMMA) Then PJn(E)^.Fl := PJn(E)^.Fl Or NF_TRAILCOMMA;
    End
    Else
    Begin
      PsInLit := True;
      E := ParseAssign(False);
      If (E <> 0) And ((PJn(E)^.Fl And NF_COVERINIT) <> 0) Then PJn(N)^.Fl := PJn(N)^.Fl Or NF_COVERINIT;
    End;
    ListAdd(First, Last, E);
    If Not IsP(P_RBRACK) Then Expect(P_COMMA);
  End;
  PJn(N)^.En := LxTokE;
  Expect(P_RBRACK);
  PJn(N)^.A := First;
  ParseArrayLit := N;
End;

{ methode d'un litteral d'objet ou d'une classe : la cle est lue }
Function ParseMethod(Kind, Flags, StartPos, StartLine : LongInt) : LongInt;
Var F : LongInt;
Begin
  ParseMethod := 0;
  F := ParseFunction(Kind, Flags Or FN_METHOD, False);
  PJn(F)^.Pos := StartPos; PJn(F)^.Line := StartLine;
  ParseMethod := F;
End;

Function ParseObjectLit : LongInt;
Var N, First, Last, P, K, Fl, St, StL, Flags, ProtoN : LongInt; IsName : Boolean; A : LongInt;
Begin
  ParseObjectLit := 0;
  N := JnNew(N_OBJECT);
  LxNext;
  First := 0; Last := 0; ProtoN := 0;
  While Not IsP(P_RBRACE) And Not LxErr Do
  Begin
    P := JnNew(N_PROP);
    St := LxTokS; StL := LxTokLine;
    If IsP(P_ELLIPSIS) Then
    Begin
      LxNext;
      PJn(P)^.Op := PK_SPREAD;
      PJn(P)^.B := ParseAssign(False);
    End
    Else
    Begin
      Flags := 0;
      { async, get, set, * }
      If IsKw(K_ASYNC) Then
      Begin
        Peek;
        If Not ((PkT = T_PUNC) And ((PkOp = P_COMMA) Or (PkOp = P_COLON) Or (PkOp = P_LPAREN) Or
                (PkOp = P_RBRACE) Or (PkOp = P_ASSIGN))) And Not PkNL Then
        Begin
          LxNext;
          Flags := FN_ASYNC;
        End;
      End;
      If IsP(P_STAR) Then
      Begin
        LxNext;
        Flags := Flags Or FN_GEN;
      End;
      If (Flags = 0) And (IsKw(K_GET) Or IsKw(K_SET)) Then
      Begin
        Peek;
        If Not ((PkT = T_PUNC) And ((PkOp = P_COMMA) Or (PkOp = P_COLON) Or (PkOp = P_LPAREN) Or
                (PkOp = P_RBRACE) Or (PkOp = P_ASSIGN))) Then
        Begin
          If IsKw(K_GET) Then PJn(P)^.Op := PK_GET Else PJn(P)^.Op := PK_SET;
          LxNext;
          K := ParsePropName(Fl, False);
          PJn(P)^.A := K; PJn(P)^.Fl := Fl;
          If PJn(P)^.Op = PK_GET Then PJn(P)^.B := ParseMethod(0, FN_GETTER, St, StL)
          Else PJn(P)^.B := ParseMethod(0, FN_SETTER, St, StL);
          ListAdd(First, Last, P);
          If Not IsP(P_RBRACE) Then Expect(P_COMMA);
          Continue;
        End;
      End;
      IsName := (LxTokT = T_ID);
      A := LxTokStr;
      If IsName And ((LxTokFl And 1) <> 0) Then PJn(P)^.Y := 1;   { echappement }
      K := ParsePropName(Fl, False);
      PJn(P)^.A := K; PJn(P)^.Fl := Fl;
      If (Flags <> 0) Or IsP(P_LPAREN) Then
      Begin
        PJn(P)^.Op := PK_METHOD;
        PJn(P)^.B := ParseMethod(0, Flags, St, StL);
      End
      Else If IsP(P_COLON) Then
      Begin
        LxNext;
        PJn(P)^.Op := PK_INIT;
        PsInLit := True;
        PJn(P)^.B := ParseAssign(False);
        If (PJn(P)^.B <> 0) And ((PJn(PJn(P)^.B)^.Fl And NF_COVERINIT) <> 0) Then
          PJn(N)^.Fl := PJn(N)^.Fl Or NF_COVERINIT;
        If ((Fl And NF_COMPUTED) = 0) And (PJn(K)^.T = N_STR) And (PJn(K)^.S = KW[K_PROTO]) Then
        Begin
          PJn(P)^.Op := PK_PROTO;
          Inc(ProtoN);
        End;
      End
      Else If IsName Then
      Begin
        { raccourci a ou a = 1 (motif) }
        If Not PsIdentOk(A, False) Then
        Begin
          If (A = KW[K_AWAIT]) And (PsAsync Or PsModule) Then PsErr('Unexpected reserved word')
          Else If PsStrict Or (KwIndex(A) >= 0) And (KwIndex(A) < K_NRES) Then PsErr('Unexpected reserved word ''' + JxPStr(A) + '''')
          Else If (A = KW[K_YIELD]) Then PsErr('Unexpected reserved word')
          Else PsErr('Unexpected token');
        End;
        If A = KW[K_AWAIT] Then PsAwaitIdentSeen := True;
        PJn(P)^.Op := PK_INIT;
        PJn(P)^.Fl := PJn(P)^.Fl Or NF_SHORTHAND;
        PJn(P)^.B := JnNew(N_IDENT);
        PJn(PJn(P)^.B)^.S := A;
        PJn(PJn(P)^.B)^.Pos := PJn(K)^.Pos; PJn(PJn(P)^.B)^.Line := PJn(K)^.Line;
        If IsP(P_ASSIGN) Then
        Begin
          LxNext;
          PJn(P)^.Fl := PJn(P)^.Fl Or NF_COVERINIT;
          PJn(N)^.Fl := PJn(N)^.Fl Or NF_COVERINIT;
          PJn(P)^.C := ParseAssign(False);
        End;
      End
      Else PsUnexpected;
    End;
    ListAdd(First, Last, P);
    If Not IsP(P_RBRACE) Then Expect(P_COMMA);
  End;
  PJn(N)^.En := LxTokE;
  Expect(P_RBRACE);
  PJn(N)^.A := First;
  If ProtoN > 1 Then PJn(N)^.Fl := PJn(N)^.Fl Or NF_HASDUPPROTO Or NF_COVERINIT;
  ParseObjectLit := N;
End;

{ ( ... ) => : parcours des jetons equilibres jusqu'a la ) fermante }
Function ArrowAhead : Boolean;
Var S : TJxLexSave; Depth : LongInt; E, Rx : Boolean; M : String;
    Stk : Array[0..63] Of Byte;
Begin
  ArrowAhead := False;
  LxSave(S);
  E := LxErr; M := LxErrMsg;
  Depth := 0; Rx := True;
  Repeat
    If LxTokT = T_PUNC Then
    Begin
      If (LxTokOp = P_LPAREN) Or (LxTokOp = P_LBRACK) Or (LxTokOp = P_LBRACE) Then
      Begin
        If Depth < 64 Then Stk[Depth] := 0;
        Inc(Depth);
        Rx := True;
      End
      Else If (LxTokOp = P_RPAREN) Or (LxTokOp = P_RBRACK) Or (LxTokOp = P_RBRACE) Then
      Begin
        Dec(Depth);
        If Depth = 0 Then
        Begin
          LxNext;
          ArrowAhead := IsP(P_ARROW) And Not LxTokNL;
          Break;
        End;
        If (LxTokOp = P_RBRACE) And (Depth < 64) And (Stk[Depth] = 1) Then
        Begin
          LxTplCont;
          If LxErr Then Break;
          If LxTokOp = TP_MIDDLE Then
          Begin
            Stk[Depth] := 1;
            Inc(Depth);
            Rx := True;
          End
          Else Rx := False;
        End
        Else Rx := False;
      End
      Else If ((LxTokOp = P_DIV) Or (LxTokOp = P_DIVA)) And Rx Then
      Begin
        LxRegex;
        If LxErr Then Break;
        Rx := False;
      End
      Else Rx := True;
    End
    Else If LxTokT = T_TPL Then
    Begin
      If LxTokOp = TP_HEAD Then
      Begin
        If Depth < 64 Then Stk[Depth] := 1;
        Inc(Depth);
        Rx := True;
      End
      Else Rx := False;
    End
    Else If LxTokT = T_EOF Then Break
    Else If LxTokT = T_ID Then
      Rx := (LxTokStr = KW[K_RETURN]) Or (LxTokStr = KW[K_TYPEOF]) Or (LxTokStr = KW[K_IN]) Or
            (LxTokStr = KW[K_VOID]) Or (LxTokStr = KW[K_DELETE]) Or (LxTokStr = KW[K_INSTANCEOF]) Or
            (LxTokStr = KW[K_NEW]) Or (LxTokStr = KW[K_YIELD]) Or (LxTokStr = KW[K_AWAIT])
    Else Rx := False;
    LxNext;
  Until LxErr;
  LxRestore(S);
  LxErr := E; LxErrMsg := M;
End;

Function ParsePrimary : LongInt;
Var N, St, StL, Fl : LongInt; A : LongInt; Simple : Boolean;
Begin
  ParsePrimary := 0;
  N := 0;
  ParsePrimary := 0;
  Inc(PsDepth);
  If PsDepth > 400 Then
  Begin
    PsErr('Maximum nesting depth exceeded');
    Exit;
  End;
  Case LxTokT Of
    T_NUM :
      Begin
        If PsStrict And ((LxTokFl And 2) <> 0) Then
        Begin
          PsErr('Octal literals are not allowed in strict mode');
          Exit;
        End;
        N := JnNew(N_NUM); PJn(N)^.N := LxTokV;
        If (LxTokFl And 2) <> 0 Then PJn(N)^.Y := 1;
        LxNext;
      End;
    T_BIGINT :
      Begin
        N := JnNew(N_BIGINT); PJn(N)^.S := LxTokStr; PJn(N)^.N := LxTokV;
        LxNext;
      End;
    T_STR :
      Begin
        N := JnNew(N_STR); PJn(N)^.S := LxTokStr;
        If (LxTokFl And 10) <> 0 Then
        Begin
          PJn(N)^.Y := 1;
          If PsStrict Then
          Begin
            PsErr('Octal escape sequences are not allowed in strict mode');
            Exit;
          End;
        End;
        PJn(N)^.En := LxTokE;
        LxNext;
      End;
    T_TPL : N := ParseTemplate(False);
    T_PRIV :
      Begin
        { #x in obj }
        N := JnNew(N_PRIVIN); PJn(N)^.S := LxTokStr;
        LxNext;
        If Not IsKw(K_IN) Then
        Begin
          PsUnexpected;
          Exit;
        End;
        If PsNPrivUse < 512 Then
        Begin
          PsPrivUses[PsNPrivUse] := PJn(N)^.S; Inc(PsNPrivUse);
        End;
      End;
    T_PUNC :
      Case LxTokOp Of
        P_LPAREN :
          Begin
            St := LxTokS; StL := LxTokLine;
            If ArrowAhead Then
            Begin
              LxNext;
              A := ParseParams(P_RPAREN, Simple);
              Fl := 0;
              If Simple Then Fl := FN_SIMPLE;
              N := ParseArrowRest(A, Fl, St, StL);
            End
            Else
            Begin
              LxNext;
              N := ParseExpr(False);
              Expect(P_RPAREN);
              If N <> 0 Then PJn(N)^.Fl := PJn(N)^.Fl Or NF_PAREN;
            End;
          End;
        P_LBRACK : N := ParseArrayLit;
        P_LBRACE : N := ParseObjectLit;
        P_DIV, P_DIVA :
          Begin
            LxRegex;
            N := JnNew(N_REGEX); PJn(N)^.S := LxTokStr; PJn(N)^.S2 := LxTokRaw;
            LxNext;
          End;
      Else
        PsUnexpected;
      End;
    T_ID :
      Begin
        A := LxTokStr;
        If (LxTokFl And 1) = 0 Then
        Begin
          If A = KW[K_FUNCTION] Then
          Begin
            N := ParseFunction(0, 0, False);
            Dec(PsDepth);
            ParsePrimary := N;
            Exit;
          End;
          If A = KW[K_CLASS] Then
          Begin
            N := ParseClass(False);
            Dec(PsDepth);
            ParsePrimary := N;
            Exit;
          End;
          If A = KW[K_THIS] Then
          Begin
            N := JnNew(N_THIS);
            LxNext;
            Dec(PsDepth);
            ParsePrimary := N;
            Exit;
          End;
          If A = KW[K_NULL] Then
          Begin
            N := JnNew(N_NULL); LxNext;
            Dec(PsDepth); ParsePrimary := N; Exit;
          End;
          If A = KW[K_TRUE] Then
          Begin
            N := JnNew(N_TRUE); LxNext;
            Dec(PsDepth); ParsePrimary := N; Exit;
          End;
          If A = KW[K_FALSE] Then
          Begin
            N := JnNew(N_FALSE); LxNext;
            Dec(PsDepth); ParsePrimary := N; Exit;
          End;
          If A = KW[K_ASYNC] Then
          Begin
            Peek;
            If (PkT = T_ID) And (PkStr = KW[K_FUNCTION]) And ((PkFl And 1) = 0) And Not PkNL Then
            Begin
              St := LxTokS; StL := LxTokLine;
              LxNext;
              N := ParseFunction(0, FN_ASYNC, False);
              PJn(N)^.Pos := St; PJn(N)^.Line := StL;
              Dec(PsDepth); ParsePrimary := N; Exit;
            End;
            { async x => / async (x) => }
            If (PkT = T_ID) And Not PkNL Then
            Begin
              St := LxTokS; StL := LxTokLine;
              LxNext;
              A := LxTokStr;
              Peek;
              If (PkT = T_PUNC) And (PkOp = P_ARROW) And Not PkNL Then
              Begin
                N := JnNew(N_IDENT); PJn(N)^.S := A;
                If (A = KW[K_AWAIT]) Then PsErr('Unexpected reserved word');
                PsCheckIdent(A, True);
                LxNext;
                N := ParseArrowRest(N, FN_ASYNC Or FN_SIMPLE, St, StL);
                Dec(PsDepth); ParsePrimary := N; Exit;
              End;
              PsUnexpected;
              Exit;
            End;
            If (PkT = T_PUNC) And (PkOp = P_LPAREN) And Not PkNL Then
            Begin
              St := LxTokS; StL := LxTokLine;
              LxNext;
              If ArrowAhead Then
              Begin
                LxNext;
                PsAwaitIdentSeen := False;
                A := ParseParams(P_RPAREN, Simple);
                If PsAwaitIdentSeen Then PsErr('Unexpected reserved word ''await''');
                Fl := FN_ASYNC;
                If Simple Then Fl := Fl Or FN_SIMPLE;
                N := ParseArrowRest(A, Fl, St, StL);
                Dec(PsDepth); ParsePrimary := N; Exit;
              End;
              { appel de la fonction async }
              N := JnNew(N_IDENT); PJn(N)^.S := KW[K_ASYNC];
              PJn(N)^.Pos := St; PJn(N)^.Line := StL;
              Dec(PsDepth); ParsePrimary := N; Exit;
            End;
          End;
          If A = KW[K_NEW] Then
          Begin
            PsUnexpected;
            Exit;
          End;
        End;
        If Not PsIdentOk(A, False) Then
        Begin
          PsCheckIdent(A, False);
          Exit;
        End;
        If A = KW[K_AWAIT] Then PsAwaitIdentSeen := True;
        If (A = KW[K_ARGUMENTS]) And (PsFnNode <> 0) Then
          PJn(PsFnNode)^.Op := PJn(PsFnNode)^.Op Or FN_USEARGS;
        N := JnNew(N_IDENT); PJn(N)^.S := A;
        PJn(N)^.En := LxTokE;
        LxNext;
        { x => }
        If IsP(P_ARROW) And Not LxTokNL Then
        Begin
          PsCheckIdent(A, True);
          N := ParseArrowRest(N, FN_SIMPLE, PJn(N)^.Pos, PJn(N)^.Line);
        End;
      End;
  Else
    PsUnexpected;
  End;
  Dec(PsDepth);
  ParsePrimary := N;
End;

{ gabarit : le jeton courant est T_TPL (tete ou complet) }
Function ParseTemplate(Tagged : Boolean) : LongInt;
Var N, QF, QL, EF, EL, Q, E : LongInt;
Begin
  ParseTemplate := 0;
  N := JnNew(N_TPL);
  QF := 0; QL := 0; EF := 0; EL := 0;
  Repeat
    Q := JnNew(N_QUASI);
    PJn(Q)^.S := LxTokStr; PJn(Q)^.S2 := LxTokRaw;
    If ((LxTokFl And 4) <> 0) And Not Tagged Then
    Begin
      PsErr('Invalid escape sequence in template');
      Exit;
    End;
    ListAdd(QF, QL, Q);
    If (LxTokOp = TP_FULL) Or (LxTokOp = TP_TAIL) Then
    Begin
      LxNext;
      Break;
    End;
    LxNext;
    E := ParseExpr(False);
    ListAdd(EF, EL, E);
    If Not IsP(P_RBRACE) Then
    Begin
      PsUnexpected;
      Exit;
    End;
    LxTplCont;
    If LxErr Then Exit;
  Until LxErr;
  PJn(N)^.A := QF; PJn(N)^.B := EF;
  ParseTemplate := N;
End;

{ super.x, super[x], super(...) }
Function ParseSuper : LongInt;
Var N : LongInt;
Begin
  ParseSuper := 0;
  N := 0;
  LxNext;
  If IsP(P_LPAREN) Then
  Begin
    If Not PsSuperCallOk Then
    Begin
      PsErr('''super'' keyword unexpected here');
      ParseSuper := 0;
      Exit;
    End;
    N := JnNew(N_SUPERCALL);
    LxNext;
    PJn(N)^.B := ParseArgs(P_RPAREN);
    If PsFnNode <> 0 Then PJn(PsFnNode)^.Op := PJn(PsFnNode)^.Op Or FN_SUPERCALL Or FN_USETHIS;
  End
  Else If IsP(P_DOT) Or IsP(P_LBRACK) Then
  Begin
    If Not PsSuperPropOk Then
    Begin
      PsErr('''super'' keyword unexpected here');
      ParseSuper := 0;
      Exit;
    End;
    N := JnNew(N_SUPERMEMBER);
    If PsFnNode <> 0 Then PJn(PsFnNode)^.Op := PJn(PsFnNode)^.Op Or FN_HASSUPERPROP Or FN_USETHIS;
    If Eat(P_DOT) Then
    Begin
      If LxTokT <> T_ID Then
      Begin
        PsUnexpected;
        ParseSuper := 0;
        Exit;
      End;
      PJn(N)^.S := LxTokStr;
      LxNext;
    End
    Else
    Begin
      LxNext;
      PJn(N)^.A := ParseExpr(False);
      PJn(N)^.Fl := NF_COMPUTED;
      Expect(P_RBRACK);
    End;
  End
  Else PsErr('''super'' keyword unexpected here');
  ParseSuper := N;
End;

{ suite des membres, appels et gabarits etiquetes ; NoCall : apres new }
Function ParseMemberRest(N : LongInt; NoCall : Boolean) : LongInt;
Var M, Chain : LongInt; InChain : Boolean;
Begin
  ParseMemberRest := 0;
  InChain := False;
  Repeat
    If LxErr Then Break;
    If IsP(P_DOT) Then
    Begin
      LxNext;
      If LxTokT = T_PRIV Then
      Begin
        M := JnNew(N_PRIVMEMBER); PJn(M)^.A := N; PJn(M)^.S := LxTokStr;
        If PsNPrivUse < 512 Then
        Begin
          PsPrivUses[PsNPrivUse] := LxTokStr; Inc(PsNPrivUse);
        End;
        LxNext;
      End
      Else
      Begin
        If LxTokT <> T_ID Then
        Begin
          PsUnexpected;
          Break;
        End;
        M := JnNew(N_MEMBER); PJn(M)^.A := N; PJn(M)^.S := LxTokStr;
        LxNext;
      End;
      PJn(M)^.Pos := PJn(N)^.Pos;
      N := M;
    End
    Else If IsP(P_LBRACK) Then
    Begin
      LxNext;
      M := JnNew(N_INDEX); PJn(M)^.A := N;
      PJn(M)^.B := ParseExpr(False);
      Expect(P_RBRACK);
      PJn(M)^.Pos := PJn(N)^.Pos;
      N := M;
    End
    Else If LxTokT = T_TPL Then
    Begin
      If InChain Then
      Begin
        PsErr('Invalid tagged template on optional chain');
        Break;
      End;
      M := JnNew(N_TAGGED); PJn(M)^.A := N;
      PJn(M)^.B := ParseTemplate(True);
      PJn(M)^.Pos := PJn(N)^.Pos;
      N := M;
    End
    Else If IsP(P_LPAREN) And Not NoCall Then
    Begin
      M := JnNew(N_CALL); PJn(M)^.A := N;
      LxNext;
      PJn(M)^.B := ParseArgs(P_RPAREN);
      PJn(M)^.Pos := PJn(N)^.Pos;
      N := M;
    End
    Else If IsP(P_OPTCHAIN) And Not NoCall Then
    Begin
      LxNext;
      InChain := True;
      If IsP(P_LPAREN) Then
      Begin
        M := JnNew(N_CALL); PJn(M)^.A := N; PJn(M)^.Fl := NF_OPTIONAL;
        LxNext;
        PJn(M)^.B := ParseArgs(P_RPAREN);
      End
      Else If IsP(P_LBRACK) Then
      Begin
        M := JnNew(N_INDEX); PJn(M)^.A := N; PJn(M)^.Fl := NF_OPTIONAL;
        LxNext;
        PJn(M)^.B := ParseExpr(False);
        Expect(P_RBRACK);
      End
      Else If LxTokT = T_PRIV Then
      Begin
        M := JnNew(N_PRIVMEMBER); PJn(M)^.A := N; PJn(M)^.S := LxTokStr; PJn(M)^.Fl := NF_OPTIONAL;
        If PsNPrivUse < 512 Then
        Begin
          PsPrivUses[PsNPrivUse] := LxTokStr; Inc(PsNPrivUse);
        End;
        LxNext;
      End
      Else If LxTokT = T_ID Then
      Begin
        M := JnNew(N_MEMBER); PJn(M)^.A := N; PJn(M)^.S := LxTokStr; PJn(M)^.Fl := NF_OPTIONAL;
        LxNext;
      End
      Else
      Begin
        PsUnexpected;
        Break;
      End;
      PJn(M)^.Pos := PJn(N)^.Pos;
      N := M;
    End
    Else Break;
  Until False;
  If InChain Then
  Begin
    Chain := JnNew(N_OPTCHAIN);
    PJn(Chain)^.A := N; PJn(Chain)^.Pos := PJn(N)^.Pos;
    N := Chain;
  End;
  ParseMemberRest := N;
End;

{ new X(args) / new.target }
Function ParseNew : LongInt;
Var N, C, St, StL : LongInt;
Begin
  ParseNew := 0;
  St := LxTokS; StL := LxTokLine;
  LxNext;
  If IsP(P_DOT) Then
  Begin
    LxNext;
    If Not IsKw(K_TARGET) Then
    Begin
      PsUnexpected;
      ParseNew := 0;
      Exit;
    End;
    If Not PsNewTargetOk Then PsErr('new.target expression is not allowed here');
    N := JnNew(N_NEWTARGET);
    PJn(N)^.Pos := St;
    LxNext;
    ParseNew := ParseMemberRest(N, True);
    Exit;
  End;
  N := JnNew(N_NEW);
  PJn(N)^.Pos := St; PJn(N)^.Line := StL;
  If IsKw(K_NEW) Then C := ParseNew
  Else If IsKw(K_SUPER) Then C := ParseMemberRest(ParseSuper, True)
  Else If IsKw(K_IMPORT) Then
  Begin
    Peek;
    If (PkT = T_PUNC) And (PkOp = P_DOT) Then C := ParseMemberRest(ParsePrimary, True)
    Else
    Begin
      PsErr('Cannot use new with import');
      C := 0;
    End;
  End
  Else C := ParseMemberRest(ParsePrimary, True);
  If (C <> 0) And (PJn(C)^.T = N_OPTCHAIN) Then PsErr('Invalid optional chain from new expression');
  PJn(N)^.A := C;
  If IsP(P_LPAREN) Then
  Begin
    LxNext;
    PJn(N)^.B := ParseArgs(P_RPAREN);
  End;
  ParseNew := N;
End;

Function ParseLHS : LongInt;
Var N : LongInt;
Begin
  ParseLHS := 0;
  If IsKw(K_NEW) Then
  Begin
    N := ParseNew;
    N := ParseMemberRest(N, False);
  End
  Else If IsKw(K_SUPER) Then N := ParseMemberRest(ParseSuper, False)
  Else If IsKw(K_IMPORT) Then
  Begin
    LxNext;
    If IsP(P_LPAREN) Then
    Begin
      N := JnNew(N_IMPORTCALL);
      LxNext;
      PJn(N)^.A := ParseAssign(False);
      Expect(P_RPAREN);
    End
    Else If IsP(P_DOT) Then
    Begin
      LxNext;
      If Not IsKw(K_META) Or Not PsModule Then PsUnexpected;
      N := JnNew(N_IMPORTMETA);
      LxNext;
    End
    Else
    Begin
      PsUnexpected;
      N := 0;
    End;
    N := ParseMemberRest(N, False);
  End
  Else N := ParseMemberRest(ParsePrimary, False);
  ParseLHS := N;
End;

{ cible simple d'une affectation ou d'une mise a jour }
Function IsSimpleTarget(N : LongInt) : Boolean;
Begin
  IsSimpleTarget := False;
  If N = 0 Then Exit;
  Case PJn(N)^.T Of
    N_IDENT :
      IsSimpleTarget := Not (PsStrict And ((PJn(N)^.S = KW[K_EVAL]) Or (PJn(N)^.S = KW[K_ARGUMENTS])));
    N_MEMBER, N_INDEX, N_PRIVMEMBER, N_SUPERMEMBER : IsSimpleTarget := True;
    N_CALL :
      { f() = 1 : erreur a l'execution (annexe B), pas en mode strict... }
      IsSimpleTarget := False;
  End;
End;

Function ParsePostfix : LongInt;
Var N, U : LongInt;
Begin
  ParsePostfix := 0;
  N := ParseLHS;
  If (IsP(P_INC) Or IsP(P_DEC)) And Not LxTokNL Then
  Begin
    If Not IsSimpleTarget(N) Then
    Begin
      PsErr('Invalid left-hand side expression in postfix operation');
      ParsePostfix := 0;
      Exit;
    End;
    U := JnNew(N_UPDATE); PJn(U)^.Op := LxTokOp; PJn(U)^.A := N;
    PJn(U)^.Pos := PJn(N)^.Pos;
    LxNext;
    N := U;
  End;
  ParsePostfix := N;
End;

Function ParseUnary : LongInt;
Var N, Op : LongInt;
Begin
  ParseUnary := 0;
  N := 0;
  If LxTokT = T_PUNC Then
  Begin
    Op := LxTokOp;
    If (Op = P_NOT) Or (Op = P_TILDE) Or (Op = P_PLUS) Or (Op = P_MINUS) Then
    Begin
      N := JnNew(N_UNARY); PJn(N)^.Op := Op;
      LxNext;
      PJn(N)^.A := ParseUnary;
      ParseUnary := N;
      Exit;
    End;
    If (Op = P_INC) Or (Op = P_DEC) Then
    Begin
      N := JnNew(N_UPDATE); PJn(N)^.Op := Op; PJn(N)^.Fl := NF_PREFIX;
      LxNext;
      PJn(N)^.A := ParseUnary;
      If Not IsSimpleTarget(PJn(N)^.A) Then PsErr('Invalid left-hand side expression in prefix operation');
      ParseUnary := N;
      Exit;
    End;
  End
  Else If (LxTokT = T_ID) And ((LxTokFl And 1) = 0) Then
  Begin
    Op := 0;
    If LxTokStr = KW[K_TYPEOF] Then Op := UO_TYPEOF
    Else If LxTokStr = KW[K_VOID] Then Op := UO_VOID
    Else If LxTokStr = KW[K_DELETE] Then Op := UO_DELETE;
    If Op <> 0 Then
    Begin
      N := JnNew(N_UNARY); PJn(N)^.Op := Op;
      LxNext;
      PJn(N)^.A := ParseUnary;
      If (Op = UO_DELETE) And (PJn(N)^.A <> 0) Then
      Begin
        If PsStrict And (PJn(PJn(N)^.A)^.T = N_IDENT) Then
          PsErr('Delete of an unqualified identifier in strict mode.');
        If PJn(PJn(N)^.A)^.T = N_PRIVMEMBER Then PsErr('Private fields can not be deleted');
      End;
      ParseUnary := N;
      Exit;
    End;
    If (LxTokStr = KW[K_AWAIT]) And (PsAsync Or (PsModule And Not PsInFunc)) Then
    Begin
      If PsClassField Then PsErr('Unexpected await');
      N := JnNew(N_AWAIT);
      LxNext;
      PJn(N)^.A := ParseUnary;
      PsAwaitSeen := True;
      ParseUnary := N;
      Exit;
    End;
  End;
  ParseUnary := ParsePostfix;
End;

Function BinPrec(NoIn : Boolean) : LongInt;
Begin
  BinPrec := -1;
  If LxTokT = T_PUNC Then
    Case LxTokOp Of
      P_NULLISH : BinPrec := 1;
      P_OR : BinPrec := 2;
      P_AND : BinPrec := 3;
      P_BAR : BinPrec := 4;
      P_CARET : BinPrec := 5;
      P_AMP : BinPrec := 6;
      P_EQ, P_NE, P_SEQ, P_SNE : BinPrec := 7;
      P_LT, P_GT, P_LE, P_GE : BinPrec := 8;
      P_SHL, P_SAR, P_SHR : BinPrec := 9;
      P_PLUS, P_MINUS : BinPrec := 10;
      P_STAR, P_DIV, P_PERCENT : BinPrec := 11;
      P_POW : BinPrec := 12;
    End
  Else If (LxTokT = T_ID) And ((LxTokFl And 1) = 0) Then
  Begin
    If LxTokStr = KW[K_INSTANCEOF] Then BinPrec := 8
    Else If (LxTokStr = KW[K_IN]) And Not NoIn Then BinPrec := 8;
  End;
End;

Function ParseBinary(MinPrec : LongInt; NoIn : Boolean) : LongInt;
Var L, R, N, Pr, Op, T : LongInt;
Begin
  ParseBinary := 0;
  If (LxTokT = T_PRIV) Then
  Begin
    { #x in obj : seulement en operande gauche de in }
    L := ParsePrimary;
    If (L <> 0) And Not NoIn Then
    Begin
      LxNext;
      PJn(L)^.A := ParseBinary(9, NoIn);
    End
    Else PsUnexpected;
  End
  Else L := ParseUnary;
  Repeat
    If LxErr Then Break;
    Pr := BinPrec(NoIn);
    If (Pr < 0) Or (Pr < MinPrec) Then Break;
    If LxTokT = T_PUNC Then Op := LxTokOp
    Else If LxTokStr = KW[K_IN] Then Op := UO_IN
    Else Op := UO_INSTANCEOF;
    { ** : l'operande gauche ne peut etre une expression unaire }
    If (Op = P_POW) And (L <> 0) And ((PJn(L)^.Fl And NF_PAREN) = 0) And
       ((PJn(L)^.T = N_UNARY) Or (PJn(L)^.T = N_AWAIT)) Then
    Begin
      PsErr('Unary operator used immediately before exponentiation expression');
      Break;
    End;
    LxNext;
    If Op = P_POW Then R := ParseBinary(Pr, NoIn)
    Else R := ParseBinary(Pr + 1, NoIn);
    If (Op = P_AND) Or (Op = P_OR) Or (Op = P_NULLISH) Then T := N_LOGICAL Else T := N_BINARY;
    { ?? ne se melange pas a && et || sans parentheses }
    If (Op = P_NULLISH) And (R <> 0) And (L <> 0) Then
    Begin
      If ((PJn(L)^.T = N_LOGICAL) And (PJn(L)^.Op <> P_NULLISH) And ((PJn(L)^.Fl And NF_PAREN) = 0)) Or
         ((PJn(R)^.T = N_LOGICAL) And (PJn(R)^.Op <> P_NULLISH) And ((PJn(R)^.Fl And NF_PAREN) = 0)) Then
        PsErr('Unexpected token ''??''');
    End;
    If ((Op = P_AND) Or (Op = P_OR)) And (R <> 0) And (L <> 0) Then
    Begin
      If ((PJn(L)^.T = N_LOGICAL) And (PJn(L)^.Op = P_NULLISH) And ((PJn(L)^.Fl And NF_PAREN) = 0)) Or
         ((PJn(R)^.T = N_LOGICAL) And (PJn(R)^.Op = P_NULLISH) And ((PJn(R)^.Fl And NF_PAREN) = 0)) Then
        PsErr('Unexpected token');
    End;
    N := JnNew(T); PJn(N)^.Op := Op; PJn(N)^.A := L; PJn(N)^.B := R;
    If L <> 0 Then
    Begin
      PJn(N)^.Pos := PJn(L)^.Pos; PJn(N)^.Line := PJn(L)^.Line;
    End;
    L := N;
  Until False;
  ParseBinary := L;
End;

Function ParseCond(NoIn : Boolean) : LongInt;
Var T, N : LongInt;
Begin
  ParseCond := 0;
  T := ParseBinary(1, NoIn);
  If IsP(P_QUESTION) And Not LxErr Then
  Begin
    N := JnNew(N_COND); PJn(N)^.A := T;
    If T <> 0 Then PJn(N)^.Pos := PJn(T)^.Pos;
    LxNext;
    PJn(N)^.B := ParseAssign(False);
    Expect(P_COLON);
    PJn(N)^.C := ParseAssign(NoIn);
    T := N;
  End;
  ParseCond := T;
End;

Function IsAssignOp : Boolean;
Begin
  IsAssignOp := (LxTokT = T_PUNC) And (((LxTokOp >= P_ASSIGN) And (LxTokOp <= P_NULLA)) Or (LxTokOp = P_DIVA));
End;

{ verifie qu'aucun a = 1 (raccourci) ne subsiste hors d'un motif }
Procedure CheckNoCoverInit(N : LongInt);
Var P : LongInt;
Begin
  If (N = 0) Or LxErr Then Exit;
  If (PJn(N)^.T = N_OBJECT) And ((PJn(N)^.Fl And NF_COVERINIT) <> 0) Then
  Begin
    PsErr('Invalid shorthand property initializer');
    Exit;
  End;
  If (PJn(N)^.T = N_OBJECT) And ((PJn(N)^.Fl And NF_HASDUPPROTO) <> 0) Then
  Begin
    PsErr('Duplicate __proto__ fields are not allowed in object literals');
    Exit;
  End;
  If PJn(N)^.T = N_OBJECT Then
  Begin
    P := PJn(N)^.A;
    While P <> 0 Do
    Begin
      If PJn(P)^.B <> 0 Then CheckNoCoverInit(PJn(P)^.B);
      P := PJn(P)^.Nx;
    End;
  End
  Else If PJn(N)^.T = N_ARRAY Then
  Begin
    P := PJn(N)^.A;
    While P <> 0 Do
    Begin
      If PJn(P)^.T = N_SPREAD Then CheckNoCoverInit(PJn(P)^.A) Else CheckNoCoverInit(P);
      P := PJn(P)^.Nx;
    End;
  End;
End;

Function ParseYield(NoIn : Boolean) : LongInt;
Var N : LongInt;
Begin
  ParseYield := 0;
  N := JnNew(N_YIELD);
  If PsClassField Then PsErr('Yield expression not allowed in formal parameter');
  PsYieldSeen := True;
  LxNext;
  If IsP(P_STAR) And Not LxTokNL Then
  Begin
    PJn(N)^.Fl := NF_DELEGATE;
    LxNext;
    PJn(N)^.A := ParseAssign(NoIn);
  End
  Else If Not LxTokNL And Not (IsP(P_RPAREN) Or IsP(P_RBRACK) Or IsP(P_RBRACE) Or IsP(P_COMMA) Or
          IsP(P_SEMI) Or IsP(P_COLON) Or (LxTokT = T_EOF) Or IsKw(K_IN) Or
          ((LxTokT = T_TPL) And ((LxTokOp = TP_MIDDLE) Or (LxTokOp = TP_TAIL)))) Then
    PJn(N)^.A := ParseAssign(NoIn);
  ParseYield := N;
End;

Function ParseAssign(NoIn : Boolean) : LongInt;
Var L, N, Op : LongInt; Lit : Boolean;
Begin
  ParseAssign := 0;
  Lit := PsInLit;
  PsInLit := False;
  If IsKw(K_YIELD) And PsGen Then
  Begin
    ParseAssign := ParseYield(NoIn);
    Exit;
  End;
  L := ParseCond(NoIn);
  If IsAssignOp And Not LxErr Then
  Begin
    Op := LxTokOp;
    N := JnNew(N_ASSIGN); PJn(N)^.Op := Op;
    If L <> 0 Then
    Begin
      PJn(N)^.Pos := PJn(L)^.Pos; PJn(N)^.Line := PJn(L)^.Line;
    End;
    If (Op = P_ASSIGN) And (L <> 0) And (((PJn(L)^.T = N_OBJECT) Or (PJn(L)^.T = N_ARRAY)) And
       ((PJn(L)^.Fl And NF_PAREN) = 0)) Then
      L := ToPattern(L, False)
    Else If Not IsSimpleTarget(L) Then
    Begin
      If (L <> 0) And (PJn(L)^.T = N_CALL) And Not PsStrict And (Op = P_ASSIGN) Then
        { annexe B : f() = x leve ReferenceError a l'execution }
      Else
      Begin
        PsErr('Invalid left-hand side in assignment');
        ParseAssign := 0;
        Exit;
      End;
    End;
    If (Op >= P_LANDA) And (Op <= P_NULLA) And (L <> 0) And (PJn(L)^.T = N_CALL) Then
      PsErr('Invalid left-hand side in assignment');
    If (Op <> P_ASSIGN) And (L <> 0) And (PJn(L)^.T = N_CALL) Then
    Begin
      If PsStrict Then PsErr('Invalid left-hand side in assignment');
    End;
    PJn(N)^.A := L;
    LxNext;
    PJn(N)^.B := ParseAssign(NoIn);
    CheckNoCoverInit(PJn(N)^.B);
    L := N;
  End
  Else If Not Lit Then CheckNoCoverInit(L);
  ParseAssign := L;
End;

Function ParseExpr(NoIn : Boolean) : LongInt;
Var E, N, First, Last : LongInt;
Begin
  ParseExpr := 0;
  E := ParseAssign(NoIn);
  If IsP(P_COMMA) Then
  Begin
    N := JnNew(N_SEQ);
    If E <> 0 Then PJn(N)^.Pos := PJn(E)^.Pos;
    First := 0; Last := 0;
    ListAdd(First, Last, E);
    While Eat(P_COMMA) And Not LxErr Do
      ListAdd(First, Last, ParseAssign(NoIn));
    PJn(N)^.A := First;
    E := N;
  End;
  ParseExpr := E;
End;

{ --- motifs (destructuration) --- }

{ conversion d'une expression (litteral) en motif d'affectation }
Function ToPattern(N : LongInt; Binding : Boolean) : LongInt;
Var P, R, E, Q, First, Last, T : LongInt;
Begin
  ToPattern := 0;
  If (N = 0) Or LxErr Then Exit;
  Case PJn(N)^.T Of
    N_ARRAY :
      Begin
        If (PJn(N)^.Fl And NF_PAREN) <> 0 Then
        Begin
          PsErr('Invalid destructuring assignment target');
          Exit;
        End;
        R := JnNew(N_ARRPAT); PJn(R)^.Pos := PJn(N)^.Pos; PJn(R)^.Line := PJn(N)^.Line;
        First := 0; Last := 0;
        E := PJn(N)^.A;
        While E <> 0 Do
        Begin
          P := PJn(E)^.Nx;
          PJn(E)^.Nx := 0;
          If PJn(E)^.T = N_HOLE Then Q := E
          Else If PJn(E)^.T = N_SPREAD Then
          Begin
            If (P <> 0) Or ((PJn(E)^.Fl And NF_TRAILCOMMA) <> 0) Then
            Begin
              PsErr('Rest element must be last element');
              Exit;
            End;
            Q := JnNew(N_REST);
            T := PJn(E)^.A;
            If (T <> 0) And (PJn(T)^.T = N_ASSIGN) Then
            Begin
              PsErr('Invalid destructuring assignment target');
              Exit;
            End;
            PJn(Q)^.A := ToPattern(T, Binding);
          End
          Else Q := ToPattern(E, Binding);
          ListAdd(First, Last, Q);
          E := P;
        End;
        PJn(R)^.A := First;
        ToPattern := R;
      End;
    N_OBJECT :
      Begin
        If (PJn(N)^.Fl And NF_PAREN) <> 0 Then
        Begin
          PsErr('Invalid destructuring assignment target');
          Exit;
        End;
        R := JnNew(N_OBJPAT); PJn(R)^.Pos := PJn(N)^.Pos; PJn(R)^.Line := PJn(N)^.Line;
        First := 0; Last := 0;
        E := PJn(N)^.A;
        While E <> 0 Do
        Begin
          P := PJn(E)^.Nx;
          If PJn(E)^.Op = PK_SPREAD Then
          Begin
            If P <> 0 Then
            Begin
              PsErr('Rest element must be last element');
              Exit;
            End;
            Q := JnNew(N_REST);
            T := PJn(E)^.B;
            If (T = 0) Or Not ((PJn(T)^.T = N_IDENT) Or (Not Binding And
               ((PJn(T)^.T = N_MEMBER) Or (PJn(T)^.T = N_INDEX) Or (PJn(T)^.T = N_PRIVMEMBER) Or
                (PJn(T)^.T = N_SUPERMEMBER)))) Then
            Begin
              PsErr('`...` must be followed by an assignable reference in assignment contexts');
              Exit;
            End;
            PJn(Q)^.A := ToPattern(T, Binding);
          End
          Else If (PJn(E)^.Op = PK_INIT) Or (PJn(E)^.Op = PK_PROTO) Then
          Begin
            Q := JnNew(N_PATPROP);
            PJn(Q)^.A := PJn(E)^.A; PJn(Q)^.Fl := PJn(E)^.Fl And (NF_COMPUTED Or NF_SHORTHAND);
            T := ToPattern(PJn(E)^.B, Binding);
            If (PJn(E)^.Fl And NF_COVERINIT) <> 0 Then
            Begin
              { a = 1 }
              PJn(Q)^.B := JnNew(N_DEFAULT);
              PJn(PJn(Q)^.B)^.A := T;
              PJn(PJn(Q)^.B)^.B := PJn(E)^.C;
            End
            Else PJn(Q)^.B := T;
            If ((PJn(E)^.Fl And NF_SHORTHAND) <> 0) And (T <> 0) And (PJn(T)^.T = N_IDENT) Then
            Begin
              If PsStrict And ((PJn(T)^.S = KW[K_EVAL]) Or (PJn(T)^.S = KW[K_ARGUMENTS])) Then
                PsErr('Unexpected eval or arguments in strict mode');
            End;
          End
          Else
          Begin
            PsErr('Invalid destructuring assignment target');
            Exit;
          End;
          ListAdd(First, Last, Q);
          E := P;
        End;
        PJn(R)^.A := First;
        ToPattern := R;
      End;
    N_ASSIGN :
      Begin
        If (PJn(N)^.Op <> P_ASSIGN) Or ((PJn(N)^.Fl And NF_PAREN) <> 0) Then
        Begin
          PsErr('Invalid destructuring assignment target');
          Exit;
        End;
        R := JnNew(N_DEFAULT);
        PJn(R)^.A := ToPattern(PJn(N)^.A, Binding);
        PJn(R)^.B := PJn(N)^.B;
        ToPattern := R;
      End;
    N_IDENT :
      Begin
        If PsStrict And ((PJn(N)^.S = KW[K_EVAL]) Or (PJn(N)^.S = KW[K_ARGUMENTS])) Then
        Begin
          PsErr('Unexpected eval or arguments in strict mode');
          Exit;
        End;
        ToPattern := N;
      End;
    N_ARRPAT, N_OBJPAT, N_DEFAULT : ToPattern := N;
    N_MEMBER, N_INDEX, N_PRIVMEMBER, N_SUPERMEMBER :
      If Binding Then PsErr('Invalid destructuring assignment target') Else ToPattern := N;
  Else
    PsErr('Invalid destructuring assignment target');
  End;
End;

{ motif de liaison : identifiant, [..], objet }
Function ParseBindingElem : LongInt;
Var T, D : LongInt;
Begin
  ParseBindingElem := 0;
  T := ParseBindingTarget;
  If IsP(P_ASSIGN) Then
  Begin
    D := JnNew(N_DEFAULT); PJn(D)^.A := T;
    LxNext;
    PJn(D)^.B := ParseAssign(False);
    T := D;
  End;
  ParseBindingElem := T;
End;

Function ParseBindingTarget : LongInt;
Var N, First, Last, E, P, K, Fl, A : LongInt;
Begin
  ParseBindingTarget := 0;
  N := 0;
  If IsP(P_LBRACK) Then
  Begin
    N := JnNew(N_ARRPAT);
    LxNext;
    First := 0; Last := 0;
    While Not IsP(P_RBRACK) And Not LxErr Do
    Begin
      If IsP(P_COMMA) Then
      Begin
        ListAdd(First, Last, JnNew(N_HOLE));
        LxNext;
        Continue;
      End;
      If IsP(P_ELLIPSIS) Then
      Begin
        E := JnNew(N_REST);
        LxNext;
        PJn(E)^.A := ParseBindingTarget;
        ListAdd(First, Last, E);
        If Not IsP(P_RBRACK) Then PsErr('Rest element must be last element');
        Break;
      End;
      ListAdd(First, Last, ParseBindingElem);
      If Not IsP(P_RBRACK) Then Expect(P_COMMA);
    End;
    Expect(P_RBRACK);
    PJn(N)^.A := First;
  End
  Else If IsP(P_LBRACE) Then
  Begin
    N := JnNew(N_OBJPAT);
    LxNext;
    First := 0; Last := 0;
    While Not IsP(P_RBRACE) And Not LxErr Do
    Begin
      If IsP(P_ELLIPSIS) Then
      Begin
        E := JnNew(N_REST);
        LxNext;
        If LxTokT <> T_ID Then
        Begin
          PsUnexpected;
          Break;
        End;
        PsCheckIdent(LxTokStr, True);
        PJn(E)^.A := JnNew(N_IDENT); PJn(PJn(E)^.A)^.S := LxTokStr;
        LxNext;
        ListAdd(First, Last, E);
        If Not IsP(P_RBRACE) Then PsErr('Rest element must be last element');
        Break;
      End;
      P := JnNew(N_PATPROP);
      A := LxTokStr;
      If (LxTokT = T_ID) Then
      Begin
        Peek;
        If Not ((PkT = T_PUNC) And (PkOp = P_COLON)) Then
        Begin
          { raccourci }
          PsCheckIdent(A, True);
          K := JnNew(N_STR); PJn(K)^.S := A;
          PJn(P)^.A := K; PJn(P)^.Fl := NF_SHORTHAND;
          E := JnNew(N_IDENT); PJn(E)^.S := A;
          LxNext;
          If IsP(P_ASSIGN) Then
          Begin
            PJn(P)^.B := JnNew(N_DEFAULT); PJn(PJn(P)^.B)^.A := E;
            LxNext;
            PJn(PJn(P)^.B)^.B := ParseAssign(False);
          End
          Else PJn(P)^.B := E;
          ListAdd(First, Last, P);
          If Not IsP(P_RBRACE) Then Expect(P_COMMA);
          Continue;
        End;
      End;
      K := ParsePropName(Fl, False);
      PJn(P)^.A := K; PJn(P)^.Fl := Fl;
      Expect(P_COLON);
      PJn(P)^.B := ParseBindingElem;
      ListAdd(First, Last, P);
      If Not IsP(P_RBRACE) Then Expect(P_COMMA);
    End;
    Expect(P_RBRACE);
    PJn(N)^.A := First;
  End
  Else If LxTokT = T_ID Then
  Begin
    PsCheckIdent(LxTokStr, True);
    If (LxTokStr = KW[K_LET]) Then
    Begin
      { let n'est jamais un nom lexical : verifie par l'appelant }
    End;
    N := JnNew(N_IDENT); PJn(N)^.S := LxTokStr;
    LxNext;
  End
  Else PsUnexpected;
  ParseBindingTarget := N;
End;
