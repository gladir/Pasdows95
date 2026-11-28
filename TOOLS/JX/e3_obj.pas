{ ==================================================================== }
{ Moteur Jx : objets, proprietes, tableaux, symboles                    }
{ ==================================================================== }

Const
  { classes d'objets }
  JC_OBJECT = 0; JC_ARRAY = 1; JC_FUNCTION = 2; JC_NATIVE = 3; JC_BOUND = 4; JC_ERROR = 5;
  JC_BOOLEAN = 6; JC_NUMBER = 7; JC_STRING = 8; JC_SYMBOL = 9; JC_DATE = 10; JC_REGEXP = 11;
  JC_ARGUMENTS = 12; JC_MAP = 13; JC_SET = 14; JC_WEAKMAP = 15; JC_WEAKSET = 16; JC_PROMISE = 17;
  JC_PROXY = 18; JC_GENERATOR = 19; JC_ASYNCGEN = 20; JC_ARRAYBUFFER = 21; JC_TYPEDARRAY = 22;
  JC_DATAVIEW = 23; JC_ITER = 24; JC_BIGINTOBJ = 25; JC_WEAKREF = 26; JC_FINREG = 27; JC_GLOBAL = 28;
  JC_HOST = 29; JC_ASYNCFN = 30; JC_FORIN = 31; JC_WITHVARS = 32; JC_MODNS = 33;
  { drapeaux d'objet ([8]) }
  JF_EXT = 1; JF_CALL = 2; JF_CTOR = 4; JF_EXOTIC = 8; JF_LENRO = 16; JF_CLASSCTOR = 32;
  JF_DERIVED = 64; JF_MAPPED = 128; JF_SLOWARR = 256; JF_FROZENARR = 512; JF_SHAREDAB = 1024;
  JF_DETACHED = 2048; JF_HTMLDDA = 4096;
  { attributs des proprietes }
  JP_W = 1; JP_E = 2; JP_C = 4; JP_ACC = 8;
  JP_WEC = 7; JP_WC = 5;
  { champs presents d'un descripteur }
  JD_VALUE = 1; JD_W = 2; JD_GET = 4; JD_SET = 8; JD_E = 16; JD_C = 32;
  { decalages des objets }
  JO_CLS = 4; JO_FL = 8; JO_PROTO = 12; JO_PROPS = 16; JO_NPROP = 20; JO_IDX = 24; JO_ELEMS = 28;
  JO_NEL = 32; JO_LEN = 40; JO_S1 = 48; JO_S2 = 64; JO_S3 = 80; JO_SIZE = 96;

  { intrinseques }
  JI_OBJPROTO = 0; JI_FUNCPROTO = 1; JI_ARRPROTO = 2; JI_ERRPROTO = 3; JI_TYPEERR = 4; JI_RANGEERR = 5;
  JI_REFERR = 6; JI_SYNTAXERR = 7; JI_EVALERR = 8; JI_URIERR = 9; JI_AGGERR = 10; JI_STRPROTO = 11;
  JI_NUMPROTO = 12; JI_BOOLPROTO = 13; JI_SYMPROTO = 14; JI_BIGINTPROTO = 15; JI_DATEPROTO = 16;
  JI_REGEXPPROTO = 17; JI_MAPPROTO = 18; JI_SETPROTO = 19; JI_WEAKMAPPROTO = 20; JI_WEAKSETPROTO = 21;
  JI_PROMISEPROTO = 22; JI_GENPROTO = 23; JI_GENFUNCPROTO = 24; JI_ASYNCFUNCPROTO = 25;
  JI_ASYNCGENPROTO = 26; JI_ASYNCGENFUNCPROTO = 27; JI_ITERPROTO = 28; JI_ASYNCITERPROTO = 29;
  JI_ARRITERPROTO = 30; JI_MAPITERPROTO = 31; JI_SETITERPROTO = 32; JI_STRITERPROTO = 33;
  JI_RXSTRITERPROTO = 34; JI_ABPROTO = 35; JI_TAPROTO = 36; JI_DVPROTO = 37; JI_GLOBAL = 38;
  JI_THROWER = 39; JI_ARRAYCTOR = 40; JI_OBJECTCTOR = 41; JI_FUNCCTOR = 42; JI_PROMISECTOR = 43;
  JI_WEAKREFPROTO = 44; JI_FINREGPROTO = 45; JI_ASYNCFROMSYNCPROTO = 46; JI_SABPROTO = 47;
  JI_TA0 = 48;                     { 48..59 : prototypes des tableaux types }
  JI_TACTOR0 = 60;                 { 60..71 : constructeurs des tableaux types }
  JI_GLOBALLEX = 72;               { declarations lexicales globales (objet) }
  JI_ARRVALUES = 73; JI_EVAL = 74; JI_PROMRESOLVE = 75; JI_PROMTHEN = 76; JI_TACTOR = 77;
  JI_ERRCTOR = 78; JI_REGEXPCTOR = 79; JI_SYMCTOR = 80; JI_STRCTOR = 81; JI_NUMCTOR = 82;
  JI_BOOLCTOR = 83; JI_MAPCTOR = 84; JI_SETCTOR = 85; JI_DATECTOR = 86; JI_ABCTOR = 87;
  JI_ARRSPROTOVALUES = 88; JI_REFLECT = 89; JI_PROXYCTOR = 90; JI_BIGINTCTOR = 91;
  JI_ITERCTOR = 92; JI_ITERHELPERPROTO = 93; JI_WRAPITERPROTO = 94;
  JI_N = 128;

  { symboles bien connus }
  JW_ITERATOR = 0; JW_ASYNCITERATOR = 1; JW_HASINSTANCE = 2; JW_ISCONCATSPREADABLE = 3;
  JW_MATCH = 4; JW_MATCHALL = 5; JW_REPLACE = 6; JW_SEARCH = 7; JW_SPECIES = 8; JW_SPLIT = 9;
  JW_TOPRIMITIVE = 10; JW_TOSTRINGTAG = 11; JW_UNSCOPABLES = 12; JW_N = 13;

  { atomes courants }
  A_LENGTH = 0; A_PROTOTYPE = 1; A_CONSTRUCTOR = 2; A_NAME = 3; A_MESSAGE = 4; A_VALUE = 5;
  A_WRITABLE = 6; A_GET = 7; A_SET = 8; A_ENUMERABLE = 9; A_CONFIGURABLE = 10; A_TOSTRING = 11;
  A_VALUEOF = 12; A_CALLEE = 13; A_CALLER = 14; A_ARGUMENTS = 15; A_DONE = 16; A_NEXT = 17;
  A_RETURN = 18; A_THROW = 19; A_THEN = 20; A_LASTINDEX = 21; A_INDEX = 22; A_INPUT = 23;
  A_GROUPS = 24; A_DEFAULT = 25; A_EMPTY = 26; A_UNDEFINED = 27; A_NULL = 28; A_TRUE = 29;
  A_FALSE = 30; A_OBJECT = 31; A_FUNCTION = 32; A_STRING = 33; A_NUMBER = 34; A_BOOLEAN = 35;
  A_SYMBOL = 36; A_BIGINT = 37; A_CAUSE = 38; A_ERRORS = 39; A_STACK = 40; A_RAW = 41;
  A_JOIN = 42; A_FLAGS = 43; A_SOURCE = 44; A_EXEC = 45; A_GLOBAL = 46; A_UNICODE = 47;
  A_STICKY = 48; A_IGNORECASE = 49; A_MULTILINE = 50; A_DOTALL = 51; A_HASINDICES = 52;
  A_INDICES = 53; A_NAN = 54; A_INFINITY = 55; A_STATUS = 56; A_REASON = 57; A_FULFILLED = 58;
  A_REJECTED = 59; A_EVAL = 60; A_TOJSON = 61; A_ADD = 62; A_DELETE = 63; A_HAS = 64;
  A_SIZE = 65; A_KEYS = 66; A_VALUES = 67; A_ENTRIES = 68; A_LET = 69; A_STATIC = 70;
  A_YIELD = 71; A_AWAIT = 72; A_ASYNC = 73; A_OF = 74; A_ANONYMOUS = 75; A_STAR = 76;
  A_THIS = 77; A_SUPER = 78; A_TARGET = 79; A_META = 80; A_UNICODESETS = 81; A_CALL = 82;
  A_APPLY = 83; A_CONSTRUCT = 84; A_DEFINEPROPERTY = 85; A_DELETEPROPERTY = 86;
  A_GETOWNPROPERTYDESCRIPTOR = 87; A_GETPROTOTYPEOF = 88; A_SETPROTOTYPEOF = 89;
  A_ISEXTENSIBLE = 90; A_PREVENTEXTENSIONS = 91; A_OWNKEYS = 92; A_PROTO = 93; A_RESOLVE = 94;
  A_REJECT = 95; A_BYTELENGTH = 96; A_BYTEOFFSET = 97; A_BUFFER = 98; A_GLOBALTHIS = 99;
  A_N = 100;

Type
  TJxDesc = Record
    Fl : LongInt;                  { JD_* presents }
    A : LongInt;                   { JP_W, JP_E, JP_C }
    V, G, S : TJx;
  End;

Var
  JxIntr : Array[0..JI_N - 1] Of LongInt;
  JxWks : Array[0..JW_N - 1] Of LongInt;
  JxAt : Array[0..A_N - 1] Of LongInt;
  JxIdxAt : LongInt;               { atomes de 0 .. 1023 }
  JxExc : Boolean;                 { exception en cours }
  JxExcV : TJx;
  JxExcLine : LongInt;             { ligne ou l'exception en cours est apparue }
  JxExcLineSet : Boolean;
  JxUndefV : TJx;                  { constante undefined }
  JxStrict : Boolean;              { code appelant en mode strict (natifs) }

{ appel d'une valeur (machine virtuelle) }
Procedure JxCall(Var F, This_ : TJx; Argc, Argv : LongInt; Var R : TJx); Forward;
{ objets exotiques (Proxy, String, arguments, tableaux types, hote) }
Function JxExoGetOwn(O, K : LongInt; Var D : TJxDesc) : Boolean; Forward;
Function JxExoDefine(O, K : LongInt; Var D : TJxDesc; Var Handled : Boolean) : Boolean; Forward;
Function JxExoHas(O, K : LongInt; Var Handled : Boolean) : Boolean; Forward;
Function JxExoGet(O, K : LongInt; Var Recv, R : TJx; Var Handled : Boolean) : Boolean; Forward;
Function JxExoSet(O, K : LongInt; Var V, Recv : TJx; Var Handled : Boolean) : Boolean; Forward;
Function JxExoDelete(O, K : LongInt; Var Handled : Boolean) : Boolean; Forward;
Function JxExoKeys(O : LongInt; Var Handled : Boolean) : LongInt; Forward;
Function JxProxyGetProto(O : LongInt) : LongInt; Forward;
Function JxProxySetProto(O, P : LongInt) : Boolean; Forward;
Function JxProxyIsExt(O : LongInt) : Boolean; Forward;
Function JxProxyPrevent(O : LongInt) : Boolean; Forward;

Function JxCls(O : LongInt) : LongInt;
Begin
  JxCls := PJxL(O + JO_CLS)^;
End;

Function JxFl(O : LongInt) : LongInt;
Begin
  JxFl := PJxL(O + JO_FL)^;
End;

Function JxProto(O : LongInt) : LongInt;
Begin
  JxProto := PJxL(O + JO_PROTO)^;
End;

Function JxObjNew(Cls, Proto : LongInt) : LongInt;
Var O : LongInt;
Begin
  JxObjNew := 0;
  O := JxGcAlloc(JO_SIZE, JT_OBJ);
  PJxL(O + JO_CLS)^ := Cls;
  PJxL(O + JO_FL)^ := JF_EXT;
  PJxL(O + JO_PROTO)^ := Proto;
  JxObjNew := O;
End;

Function JxNewObject : LongInt;
Begin
  JxNewObject := JxObjNew(JC_OBJECT, JxIntr[JI_OBJPROTO]);
End;

Function JxSlot(O, I : LongInt) : PJx;
Begin
  JxSlot := PJx(O + JO_S1 + I * 16);
End;

Function JxIsObj(Var V : TJx) : Boolean;
Begin
  JxIsObj := V.K = JX_OBJ;
End;

Function JxIsCallable(Var V : TJx) : Boolean;
Begin
  JxIsCallable := (V.K = JX_OBJ) And ((PJxL(V.P + JO_FL)^ And JF_CALL) <> 0);
End;

Function JxIsCtor(Var V : TJx) : Boolean;
Begin
  JxIsCtor := (V.K = JX_OBJ) And ((PJxL(V.P + JO_FL)^ And JF_CTOR) <> 0);
End;

{ --- VALS : tableau de valeurs --- }
Function JxValsNew(N : LongInt) : LongInt;
Var P : LongInt;
Begin
  JxValsNew := 0;
  If N < 0 Then N := 0;
  P := JxGcAlloc(8 + N * 16, JT_VALS);
  PJxL(P + 4)^ := N;
  JxValsNew := P;
End;

Function JxValAt(P, I : LongInt) : PJx;
Begin
  JxValAt := PJx(P + 8 + I * 16);
End;

Function JxValsCap(P : LongInt) : LongInt;
Begin
  JxValsCap := 0;
  If P = 0 Then JxValsCap := 0 Else JxValsCap := PJxL(P + 4)^;
End;

{ --- symboles --- }
Function JxSymNew(Desc : LongInt) : LongInt;
Var S : LongInt;
Begin
  JxSymNew := 0;
  S := JxGcAlloc(16, JT_SYM);
  PJxL(S + 4)^ := Desc;
  JxSymNew := S;
End;

Function JxIsSymKey(K : LongInt) : Boolean;
Begin
  JxIsSymKey := (PJxL(K)^ And 255) = JT_SYM;
End;

Function JxKeyHash(K : LongInt) : LongInt;
Begin
  JxKeyHash := 0;
  If (PJxL(K)^ And 255) = JT_STR Then JxKeyHash := JxStrHash(K)
  Else JxKeyHash := ((K Shr 4) * 31) And $7FFFFFFF;
End;

{ atome de l'indice I (>= 0) }
Function JxIdxKey(I : LongInt) : LongInt;
Var P : LongInt;
Begin
  JxIdxKey := 0;
  If (I >= 0) And (I < 1024) Then
  Begin
    P := PJxL(JxIdxAt + I * 4)^;
    If P = 0 Then
    Begin
      P := JxAtomP(IStr(I));
      PJxL(JxIdxAt + I * 4)^ := P;
    End;
    JxIdxKey := P;
  End
  Else JxIdxKey := JxAtomP(IStr(I));
End;

{ cle d'un nombre (indices et autres) }
Function JxNumKey(D : Double) : LongInt;
Begin
  JxNumKey := 0;
  If (D >= 0) And (D < 2147483647.0) And (D = Int(D)) Then JxNumKey := JxIdxKey(Trunc(D))
  Else JxNumKey := JxAtomP(JxNumToPStr(D));
End;

{ indice (< 2^31) d'une cle, -1 sinon }
Function JxKeyIdx(K : LongInt) : LongInt;
Begin
  JxKeyIdx := 0;
  If (PJxL(K)^ And 255) <> JT_STR Then JxKeyIdx := -1
  Else JxKeyIdx := JxStrIndex(K);
End;

Function JxKeyIdxD(K : LongInt) : Double;
Begin
  JxKeyIdxD := 0;
  If (PJxL(K)^ And 255) <> JT_STR Then JxKeyIdxD := -1
  Else JxKeyIdxD := JxStrIndexD(K);
End;

{ atome existant pour la chaine P (0 si jamais interne) }
Function JxAtomFind(P : LongInt) : LongInt;
Var H, I, Q : LongInt;
Begin
  JxAtomFind := 0;
  If (PJxL(P + 12)^ And 1) <> 0 Then
  Begin
    JxAtomFind := P;
    Exit;
  End;
  If JxAtCap = 0 Then Exit;
  H := JxStrHash(P);
  I := H And (JxAtCap - 1);
  Repeat
    Q := PJxL(JxAtTab + I * 4)^;
    If Q = 0 Then Exit;
    If (PJxL(Q + 8)^ = H) And JxStrEq(Q, P) Then
    Begin
      JxAtomFind := Q;
      Exit;
    End;
    I := (I + 1) And (JxAtCap - 1);
  Until False;
End;

{ --- table des proprietes propres --- }
Function JxPEnt(O, I : LongInt) : LongInt;
Begin
  JxPEnt := PJxL(O + JO_PROPS)^ + 8 + I * 24;
End;

Procedure JxIdxRebuild(O : LongInt);
Var N, Cap, T, I, K, H, E : LongInt;
Begin
  N := PJxL(O + JO_NPROP)^;
  If N <= 8 Then
  Begin
    PJxL(O + JO_IDX)^ := 0;
    Exit;
  End;
  Cap := 16;
  While Cap < PJxL(PJxL(O + JO_PROPS)^ + 4)^ * 2 Do Cap := Cap * 2;
  T := JxGcAlloc(8 + Cap * 4, JT_RAW);
  PJxL(T + 4)^ := Cap;
  For I := 0 To N - 1 Do
  Begin
    E := JxPEnt(O, I);
    K := PJxL(E)^;
    If K = 0 Then Continue;
    H := JxKeyHash(K) And (Cap - 1);
    While PJxL(T + 8 + H * 4)^ <> 0 Do H := (H + 1) And (Cap - 1);
    PJxL(T + 8 + H * 4)^ := I + 1;
  End;
  PJxL(O + JO_IDX)^ := T;
End;

{ entree de la propriete propre K (table ordinaire), 0 si absente }
Function JxOwnEnt(O, K : LongInt) : LongInt;
Var N, I, T, Cap, H, X, E : LongInt;
Begin
  JxOwnEnt := 0;
  N := PJxL(O + JO_NPROP)^;
  If N = 0 Then Exit;
  T := PJxL(O + JO_IDX)^;
  If T = 0 Then
  Begin
    E := PJxL(O + JO_PROPS)^ + 8;
    For I := 0 To N - 1 Do
    Begin
      If PJxL(E)^ = K Then
      Begin
        JxOwnEnt := E;
        Exit;
      End;
      E := E + 24;
    End;
    Exit;
  End;
  Cap := PJxL(T + 4)^;
  H := JxKeyHash(K) And (Cap - 1);
  Repeat
    X := PJxL(T + 8 + H * 4)^;
    If X = 0 Then Exit;
    E := JxPEnt(O, X - 1);
    If PJxL(E)^ = K Then
    Begin
      JxOwnEnt := E;
      Exit;
    End;
    H := (H + 1) And (Cap - 1);
  Until False;
End;

{ nouvelle propriete propre (K absente) }
Function JxPropAdd(O, K, Fl : LongInt; Var V : TJx) : LongInt;
Var P, N, Cap, Nw, I, J, E, T, H : LongInt;
Begin
  JxPropAdd := 0;
  P := PJxL(O + JO_PROPS)^;
  N := PJxL(O + JO_NPROP)^;
  If P = 0 Then Cap := 0 Else Cap := PJxL(P + 4)^;
  If N >= Cap Then
  Begin
    { compacte les entrees supprimees et agrandit }
    J := 0;
    For I := 0 To N - 1 Do
      If PJxL(P + 8 + I * 24)^ <> 0 Then Inc(J);
    If J < N Div 2 Then Cap := N Else If Cap = 0 Then Cap := 4 Else Cap := Cap * 2;
    If Cap < J + 1 Then Cap := (J + 1) * 2;
    Nw := JxGcAlloc(8 + Cap * 24, JT_PROPS);
    PJxL(Nw + 4)^ := Cap;
    J := 0;
    For I := 0 To N - 1 Do
      If PJxL(P + 8 + I * 24)^ <> 0 Then
      Begin
        JxCopy(P + 8 + I * 24, Nw + 8 + J * 24, 24);
        Inc(J);
      End;
    PJxL(O + JO_PROPS)^ := Nw;
    N := J;
    PJxL(O + JO_NPROP)^ := N;
    JxIdxRebuild(O);
    P := Nw;
  End;
  E := P + 8 + N * 24;
  PJxL(E)^ := K; PJxL(E + 4)^ := Fl;
  PJx(E + 8)^ := V;
  PJxL(O + JO_NPROP)^ := N + 1;
  T := PJxL(O + JO_IDX)^;
  If T <> 0 Then
  Begin
    Cap := PJxL(T + 4)^;
    If (N + 1) * 2 > Cap Then JxIdxRebuild(O)
    Else
    Begin
      H := JxKeyHash(K) And (Cap - 1);
      While PJxL(T + 8 + H * 4)^ <> 0 Do H := (H + 1) And (Cap - 1);
      PJxL(T + 8 + H * 4)^ := N + 1;
    End;
  End
  Else If N + 1 > 8 Then JxIdxRebuild(O);
  JxPropAdd := E;
End;

Procedure JxPropDelEnt(O, E : LongInt);
Begin
  PJxL(E)^ := 0; PJxL(E + 4)^ := 0;
  JxUndef(PJx(E + 8)^);
  { l'index garde l'entree (cle 0 : jamais egale) }
End;

{ definit (ou remplace) une propriete de donnees propre : bibliotheque }
Procedure JxDefData(O, K : LongInt; Var V : TJx; Fl : LongInt);
Var E : LongInt;
Begin
  E := JxOwnEnt(O, K);
  If E = 0 Then E := JxPropAdd(O, K, Fl, V)
  Else
  Begin
    PJxL(E + 4)^ := Fl;
    PJx(E + 8)^ := V;
  End;
End;

Procedure JxDefNum(O, K : LongInt; D : Double; Fl : LongInt);
Var V : TJx;
Begin
  JxNum(V, D);
  JxDefData(O, K, V, Fl);
End;

Procedure JxDefStr(O, K, S, Fl : LongInt);
Var V : TJx;
Begin
  JxStrV(V, S);
  JxDefData(O, K, V, Fl);
End;

Procedure JxDefObj(O, K, P, Fl : LongInt);
Var V : TJx;
Begin
  JxObjV(V, P);
  JxDefData(O, K, V, Fl);
End;

{ accesseur : G, S objets (ou 0) }
Procedure JxDefAcc(O, K, G, S, Fl : LongInt);
Var V : TJx; A : LongInt;
Begin
  A := JxValsNew(2);
  If G <> 0 Then JxObjV(JxValAt(A, 0)^, G);
  If S <> 0 Then JxObjV(JxValAt(A, 1)^, S);
  V.K := JX_OBJ; V.N := 0; V.P := A;
  JxDefData(O, K, V, Fl Or JP_ACC);
End;

{ --- elements des tableaux (denses) --- }
Function JxElNum(O : LongInt) : LongInt;
Begin
  JxElNum := PJxL(O + JO_NEL)^;
End;

Function JxEl(O, I : LongInt) : PJx;
Begin
  JxEl := PJx(PJxL(O + JO_ELEMS)^ + 8 + I * 16);
End;

Function JxArrLen(O : LongInt) : Double;
Begin
  JxArrLen := PJxD(O + JO_LEN)^;
End;

Procedure JxSetArrLenF(O : LongInt; D : Double);
Begin
  PJxD(O + JO_LEN)^ := D;
End;

{ capacite >= N (cases nouvelles : trous) }
Procedure JxElGrow(O, N : LongInt);
Var P, Cap, Nw, I : LongInt;
Begin
  P := PJxL(O + JO_ELEMS)^;
  If P = 0 Then Cap := 0 Else Cap := PJxL(P + 4)^;
  If N <= Cap Then Exit;
  If Cap < 4 Then Cap := 4;
  While Cap < N Do Cap := Cap * 2;
  Nw := JxValsNew(Cap);
  If P <> 0 Then JxCopy(P + 8, Nw + 8, PJxL(O + JO_NEL)^ * 16);
  For I := PJxL(O + JO_NEL)^ To Cap - 1 Do JxValAt(Nw, I)^.K := JX_EMPTY;
  PJxL(O + JO_ELEMS)^ := Nw;
End;

{ nombre d'elements denses -> N (trous ajoutes, ou retires) }
Procedure JxElSetNum(O, N : LongInt);
Var I, Old : LongInt;
Begin
  Old := PJxL(O + JO_NEL)^;
  If N > Old Then
  Begin
    JxElGrow(O, N);
    For I := Old To N - 1 Do JxEl(O, I)^.K := JX_EMPTY;
  End
  Else
    For I := N To Old - 1 Do
    Begin
      JxEl(O, I)^.K := JX_EMPTY; JxEl(O, I)^.P := 0;
    End;
  PJxL(O + JO_NEL)^ := N;
End;

Function JxNewArray(N : LongInt) : LongInt;
Var O : LongInt;
Begin
  JxNewArray := 0;
  O := JxObjNew(JC_ARRAY, JxIntr[JI_ARRPROTO]);
  If N > 0 Then JxElSetNum(O, N);
  JxSetArrLenF(O, N);
  JxNewArray := O;
End;

{ ajoute V a la fin d'un tableau dense (construction interne) }
Procedure JxArrPush(O : LongInt; Var V : TJx);
Var N : LongInt;
Begin
  N := PJxL(O + JO_NEL)^;
  If (PJxL(O + JO_FL)^ And JF_SLOWARR) <> 0 Then
  Begin
    JxDefData(O, JxNumKey(JxArrLen(O)), V, JP_WEC);
    JxSetArrLenF(O, JxArrLen(O) + 1);
    Exit;
  End;
  JxElGrow(O, N + 1);
  JxEl(O, N)^ := V;
  PJxL(O + JO_NEL)^ := N + 1;
  If JxArrLen(O) < N + 1 Then JxSetArrLenF(O, N + 1);
End;

{ tableau lent : les elements deviennent des proprietes ordinaires }
Procedure JxArrSlow(O : LongInt);
Var N, I : LongInt; V : TJx;
Begin
  If (PJxL(O + JO_FL)^ And JF_SLOWARR) <> 0 Then Exit;
  N := PJxL(O + JO_NEL)^;
  PJxL(O + JO_FL)^ := PJxL(O + JO_FL)^ Or JF_SLOWARR;
  PJxL(O + JO_NEL)^ := 0;
  For I := 0 To N - 1 Do
  Begin
    V := JxEl(O, I)^;
    If V.K <> JX_EMPTY Then JxPropAdd(O, JxIdxKey(I), JP_WEC, V);
  End;
  PJxL(O + JO_ELEMS)^ := 0;
End;

{ --- erreurs --- }
Function JxMakeErr(ProtoI : LongInt; Msg : LongInt) : LongInt;
Var O : LongInt; V : TJx;
Begin
  JxMakeErr := 0;
  O := JxObjNew(JC_ERROR, JxIntr[ProtoI]);
  If Msg <> 0 Then
  Begin
    JxStrV(V, Msg);
    JxPropAdd(O, JxAt[A_MESSAGE], JP_WC, V);
  End;
  JxMakeErr := O;
End;

Procedure JxThrowV(Var V : TJx);
Begin
  JxExc := True;
  JxExcV := V;
  JxExcLineSet := False; JxExcLine := 0;
End;

Procedure JxThrowErr(ProtoI : LongInt; Msg : String);
Var V : TJx;
Begin
  JxObjV(V, JxMakeErr(ProtoI, JxStrP(Msg)));
  JxThrowV(V);
End;

Procedure JxThrowType(Msg : String);
Begin
  JxThrowErr(JI_TYPEERR, Msg);
End;

Procedure JxThrowRange(Msg : String);
Begin
  JxThrowErr(JI_RANGEERR, Msg);
End;

Procedure JxThrowRef(Msg : String);
Begin
  JxThrowErr(JI_REFERR, Msg);
End;

Procedure JxThrowSyntax(Msg : String);
Begin
  JxThrowErr(JI_SYNTAXERR, Msg);
End;

{ nom lisible d'une cle (messages) }
Function JxKeyPStr(K : LongInt) : String;
Begin
  If K = 0 Then JxKeyPStr := '?'
  Else If JxIsSymKey(K) Then
  Begin
    If PJxL(K + 4)^ <> 0 Then JxKeyPStr := 'Symbol(' + JxPStr(PJxL(K + 4)^) + ')'
    Else JxKeyPStr := 'Symbol()';
  End
  Else JxKeyPStr := JxPStr(K);
End;

{ ==================================================================== }
{ Methodes internes (ordinaires, avec renvoi aux objets exotiques)       }
{ ==================================================================== }

Procedure JxDescClear(Var D : TJxDesc);
Begin
  D.Fl := 0; D.A := 0;
  JxUndef(D.V); JxUndef(D.G); JxUndef(D.S);
End;

{ descripteur complet d'une entree de table }
Procedure JxEntDesc(E : LongInt; Var D : TJxDesc);
Var F, A : LongInt;
Begin
  F := PJxL(E + 4)^;
  D.A := F And JP_WEC;
  If (F And JP_ACC) <> 0 Then
  Begin
    A := PJx(E + 8)^.P;
    D.G := JxValAt(A, 0)^; D.S := JxValAt(A, 1)^;
    JxUndef(D.V);
    D.Fl := JD_GET Or JD_SET Or JD_E Or JD_C;
    D.A := D.A And Not JP_W;
  End
  Else
  Begin
    D.V := PJx(E + 8)^;
    JxUndef(D.G); JxUndef(D.S);
    D.Fl := JD_VALUE Or JD_W Or JD_E Or JD_C;
  End;
End;

{ [[GetOwnProperty]] des objets ordinaires et des tableaux }
Function JxOrdGetOwn(O, K : LongInt; Var D : TJxDesc) : Boolean;
Var I, E : LongInt;
Begin
  JxOrdGetOwn := False;
  If JxCls(O) = JC_ARRAY Then
  Begin
    If K = JxAt[A_LENGTH] Then
    Begin
      JxNum(D.V, JxArrLen(O));
      D.Fl := JD_VALUE Or JD_W Or JD_E Or JD_C;
      If (PJxL(O + JO_FL)^ And JF_LENRO) <> 0 Then D.A := 0 Else D.A := JP_W;
      JxUndef(D.G); JxUndef(D.S);
      JxOrdGetOwn := True;
      Exit;
    End;
    If PJxL(O + JO_NEL)^ > 0 Then
    Begin
      I := JxKeyIdx(K);
      If (I >= 0) And (I < PJxL(O + JO_NEL)^) Then
      Begin
        If JxEl(O, I)^.K = JX_EMPTY Then Exit;
        D.V := JxEl(O, I)^;
        D.Fl := JD_VALUE Or JD_W Or JD_E Or JD_C;
        D.A := JP_WEC;
        JxUndef(D.G); JxUndef(D.S);
        JxOrdGetOwn := True;
        Exit;
      End;
    End;
  End;
  E := JxOwnEnt(O, K);
  If E = 0 Then Exit;
  JxEntDesc(E, D);
  JxOrdGetOwn := True;
End;

Function JxGetOwn(O, K : LongInt; Var D : TJxDesc) : Boolean;
Begin
  JxGetOwn := False;
  If (PJxL(O + JO_FL)^ And JF_EXOTIC) <> 0 Then JxGetOwn := JxExoGetOwn(O, K, D)
  Else JxGetOwn := JxOrdGetOwn(O, K, D);
End;

Function JxSameValue(Var A, B : TJx) : Boolean; Forward;

Function JxIsExtensible(O : LongInt) : Boolean;
Begin
  JxIsExtensible := False;
  If JxCls(O) = JC_PROXY Then JxIsExtensible := JxProxyIsExt(O)
  Else JxIsExtensible := (PJxL(O + JO_FL)^ And JF_EXT) <> 0;
End;

{ ecrit le descripteur D dans l'entree (nouvelle ou existante) E }
Procedure JxEntApply(O, K, E : LongInt; Var D : TJxDesc; IsNew : Boolean);
Var F, A : LongInt; V : TJx; Acc : Boolean;
Begin
  If IsNew Then
  Begin
    F := 0;
    If (D.Fl And JD_E) <> 0 Then F := F Or (D.A And JP_E);
    If (D.Fl And JD_C) <> 0 Then F := F Or (D.A And JP_C);
    If (D.Fl And (JD_GET Or JD_SET)) <> 0 Then
    Begin
      A := JxValsNew(2);
      If (D.Fl And JD_GET) <> 0 Then JxValAt(A, 0)^ := D.G;
      If (D.Fl And JD_SET) <> 0 Then JxValAt(A, 1)^ := D.S;
      V.K := JX_OBJ; V.N := 0; V.P := A;
      JxPropAdd(O, K, F Or JP_ACC, V);
    End
    Else
    Begin
      If (D.Fl And JD_W) <> 0 Then F := F Or (D.A And JP_W);
      If (D.Fl And JD_VALUE) <> 0 Then V := D.V Else JxUndef(V);
      JxPropAdd(O, K, F, V);
    End;
    Exit;
  End;
  F := PJxL(E + 4)^;
  Acc := (F And JP_ACC) <> 0;
  If (D.Fl And (JD_GET Or JD_SET)) <> 0 Then
  Begin
    If Not Acc Then
    Begin
      A := JxValsNew(2);
      PJx(E + 8)^.K := JX_OBJ; PJx(E + 8)^.P := A;
      F := (F And (JP_E Or JP_C)) Or JP_ACC;
    End;
    A := PJx(E + 8)^.P;
    If (D.Fl And JD_GET) <> 0 Then JxValAt(A, 0)^ := D.G;
    If (D.Fl And JD_SET) <> 0 Then JxValAt(A, 1)^ := D.S;
  End
  Else If (D.Fl And (JD_VALUE Or JD_W)) <> 0 Then
  Begin
    If Acc Then
    Begin
      F := F And (JP_E Or JP_C);
      JxUndef(PJx(E + 8)^);
    End;
    If (D.Fl And JD_VALUE) <> 0 Then PJx(E + 8)^ := D.V;
    If (D.Fl And JD_W) <> 0 Then F := (F And Not JP_W) Or (D.A And JP_W);
  End;
  If (D.Fl And JD_E) <> 0 Then F := (F And Not JP_E) Or (D.A And JP_E);
  If (D.Fl And JD_C) <> 0 Then F := (F And Not JP_C) Or (D.A And JP_C);
  PJxL(E + 4)^ := F;
End;

{ ValidateAndApplyPropertyDescriptor : Cur (Has) = propriete existante }
Function JxValidate(Ext, Has : Boolean; Var D, Cur : TJxDesc) : Boolean;
Var CurAcc, DAcc, DData : Boolean;
Begin
  JxValidate := False;
  If Not Has Then
  Begin
    JxValidate := Ext;
    Exit;
  End;
  CurAcc := (Cur.Fl And JD_GET) <> 0;
  DAcc := (D.Fl And (JD_GET Or JD_SET)) <> 0;
  DData := (D.Fl And (JD_VALUE Or JD_W)) <> 0;
  If (Cur.A And JP_C) = 0 Then
  Begin
    If ((D.Fl And JD_C) <> 0) And ((D.A And JP_C) <> 0) Then Exit;
    If ((D.Fl And JD_E) <> 0) And ((D.A And JP_E) <> (Cur.A And JP_E)) Then Exit;
    If (DAcc And Not CurAcc) Or (DData And CurAcc) Then Exit;
    If CurAcc Then
    Begin
      If ((D.Fl And JD_GET) <> 0) And Not JxSameValue(D.G, Cur.G) Then Exit;
      If ((D.Fl And JD_SET) <> 0) And Not JxSameValue(D.S, Cur.S) Then Exit;
    End
    Else If (Cur.A And JP_W) = 0 Then
    Begin
      If ((D.Fl And JD_W) <> 0) And ((D.A And JP_W) <> 0) Then Exit;
      If ((D.Fl And JD_VALUE) <> 0) And Not JxSameValue(D.V, Cur.V) Then Exit;
    End;
  End;
  JxValidate := True;
End;

Function JxArrSetLength(O : LongInt; Var D : TJxDesc) : Boolean; Forward;

{ [[DefineOwnProperty]] ordinaire (tableaux compris) }
Function JxOrdDefine(O, K : LongInt; Var D : TJxDesc) : Boolean;
Var Cur : TJxDesc; Has : Boolean; E, I, N : LongInt; Ix, Len : Double;
Begin
  JxOrdDefine := False;
  If JxCls(O) = JC_ARRAY Then
  Begin
    If K = JxAt[A_LENGTH] Then
    Begin
      JxOrdDefine := JxArrSetLength(O, D);
      Exit;
    End;
    Ix := JxKeyIdxD(K);
    If Ix >= 0 Then
    Begin
      Len := JxArrLen(O);
      If (Ix >= Len) And ((PJxL(O + JO_FL)^ And JF_LENRO) <> 0) Then Exit;
      N := PJxL(O + JO_NEL)^;
      { element dense ordinaire : ecriture directe }
      If ((PJxL(O + JO_FL)^ And JF_SLOWARR) = 0) And (Ix < 2147483647.0) Then
      Begin
        I := Trunc(Ix);
        If (I < N) Or ((I < N + 64) And (I < 1000000) And (JxOwnEnt(O, K) = 0)) Then
        Begin
          Has := (I < N) And (JxEl(O, I)^.K <> JX_EMPTY);
          If Not Has And Not JxIsExtensible(O) Then Exit;
          { attributs par defaut seulement ; sinon le tableau devient lent }
          If ((D.Fl And (JD_GET Or JD_SET)) = 0) And
             ((Has And (((D.Fl And JD_W) = 0) Or ((D.A And JP_W) <> 0)) And
                       (((D.Fl And JD_E) = 0) Or ((D.A And JP_E) <> 0)) And
                       (((D.Fl And JD_C) = 0) Or ((D.A And JP_C) <> 0))) Or
              (Not Has And ((D.Fl And (JD_W Or JD_E Or JD_C)) = (JD_W Or JD_E Or JD_C)) And
                        ((D.A And JP_WEC) = JP_WEC))) Then
          Begin
            If I >= N Then JxElSetNum(O, I + 1);
            If (D.Fl And JD_VALUE) <> 0 Then JxEl(O, I)^ := D.V
            Else If Not Has Then JxUndef(JxEl(O, I)^);
            If Ix >= Len Then JxSetArrLenF(O, Ix + 1);
            JxOrdDefine := True;
            Exit;
          End;
        End;
        JxArrSlow(O);
      End
      Else If (PJxL(O + JO_FL)^ And JF_SLOWARR) = 0 Then JxArrSlow(O);
      Has := JxOrdGetOwn(O, K, Cur);
      If Not JxValidate(JxIsExtensible(O), Has, D, Cur) Then Exit;
      E := JxOwnEnt(O, K);
      JxEntApply(O, K, E, D, E = 0);
      If Ix >= Len Then JxSetArrLenF(O, Ix + 1);
      JxOrdDefine := True;
      Exit;
    End;
  End;
  E := JxOwnEnt(O, K);
  Has := E <> 0;
  If Has Then JxEntDesc(E, Cur);
  If Not JxValidate(JxIsExtensible(O), Has, D, Cur) Then Exit;
  JxEntApply(O, K, E, D, Not Has);
  JxOrdDefine := True;
End;

Function JxDefine(O, K : LongInt; Var D : TJxDesc) : Boolean;
Var H : Boolean; R : Boolean;
Begin
  JxDefine := False;
  If (PJxL(O + JO_FL)^ And JF_EXOTIC) <> 0 Then
  Begin
    H := False;
    R := JxExoDefine(O, K, D, H);
    If H Then
    Begin
      JxDefine := R;
      Exit;
    End;
  End;
  JxDefine := JxOrdDefine(O, K, D);
End;

{ CreateDataProperty }
Function JxCreateData(O, K : LongInt; Var V : TJx) : Boolean;
Var D : TJxDesc;
Begin
  JxCreateData := False;
  D.Fl := JD_VALUE Or JD_W Or JD_E Or JD_C; D.A := JP_WEC; D.V := V;
  JxUndef(D.G); JxUndef(D.S);
  JxCreateData := JxDefine(O, K, D);
End;

Function JxCreateDataOrThrow(O, K : LongInt; Var V : TJx) : Boolean;
Var Ok : Boolean;
Begin
  JxCreateDataOrThrow := False;
  Ok := JxCreateData(O, K, V);
  JxCreateDataOrThrow := Ok;
  If Not Ok And Not JxExc Then
    JxThrowType('Cannot define property ' + JxKeyPStr(K));
End;

Function JxDefineOrThrow(O, K : LongInt; Var D : TJxDesc) : Boolean;
Var Ok : Boolean;
Begin
  JxDefineOrThrow := False;
  Ok := JxDefine(O, K, D);
  JxDefineOrThrow := Ok;
  If Not Ok And Not JxExc Then
    JxThrowType('Cannot redefine property: ' + JxKeyPStr(K));
End;

Function JxGetProtoOf(O : LongInt) : LongInt;
Begin
  JxGetProtoOf := 0;
  If JxCls(O) = JC_PROXY Then JxGetProtoOf := JxProxyGetProto(O)
  Else JxGetProtoOf := PJxL(O + JO_PROTO)^;
End;

{ [[SetPrototypeOf]] ordinaire }
Function JxSetProtoOf(O, P : LongInt) : Boolean;
Var Q : LongInt;
Begin
  JxSetProtoOf := False;
  If JxCls(O) = JC_PROXY Then
  Begin
    JxSetProtoOf := JxProxySetProto(O, P);
    Exit;
  End;
  JxSetProtoOf := True;
  If PJxL(O + JO_PROTO)^ = P Then Exit;
  JxSetProtoOf := False;
  If (PJxL(O + JO_FL)^ And JF_EXT) = 0 Then Exit;
  { prototype immuable : Object.prototype }
  If O = JxIntr[JI_OBJPROTO] Then Exit;
  Q := P;
  While Q <> 0 Do
  Begin
    If Q = O Then Exit;
    If JxCls(Q) = JC_PROXY Then Break;
    Q := PJxL(Q + JO_PROTO)^;
  End;
  PJxL(O + JO_PROTO)^ := P;
  JxSetProtoOf := True;
End;

Function JxPreventExt(O : LongInt) : Boolean;
Begin
  JxPreventExt := False;
  If JxCls(O) = JC_PROXY Then
  Begin
    JxPreventExt := JxProxyPrevent(O);
    Exit;
  End;
  { tableaux types de longueur variable : refus (non pris en charge ici) }
  PJxL(O + JO_FL)^ := PJxL(O + JO_FL)^ And Not JF_EXT;
  JxPreventExt := True;
End;

Function JxHasProp(O, K : LongInt) : Boolean;
Var D : TJxDesc; H, R : Boolean;
Begin
  JxHasProp := False;
  While O <> 0 Do
  Begin
    If (PJxL(O + JO_FL)^ And JF_EXOTIC) <> 0 Then
    Begin
      H := False;
      R := JxExoHas(O, K, H);
      If H Then
      Begin
        JxHasProp := R;
        Exit;
      End;
      If JxExoGetOwn(O, K, D) Then
      Begin
        JxHasProp := True;
        Exit;
      End;
    End
    Else If JxOrdGetOwn(O, K, D) Then
    Begin
      JxHasProp := True;
      Exit;
    End;
    If JxExc Then Exit;
    O := JxGetProtoOf(O);
    If JxExc Then Exit;
  End;
End;

Function JxHasOwn(O, K : LongInt) : Boolean;
Var D : TJxDesc;
Begin
  JxHasOwn := JxGetOwn(O, K, D);
End;

{ [[Get]] : R := O.K (Recv : this des accesseurs) ; False si exception }
Function JxGetV(O, K : LongInt; Var Recv, R : TJx) : Boolean;
Var E, I, F, A : LongInt; H, Ok : Boolean; G : TJx;
Begin
  JxGetV := True;
  While O <> 0 Do
  Begin
    F := PJxL(O + JO_FL)^;
    If (F And JF_EXOTIC) <> 0 Then
    Begin
      H := False;
      Ok := JxExoGet(O, K, Recv, R, H);
      If H Then
      Begin
        JxGetV := Ok;
        Exit;
      End;
    End;
    If (PJxL(O + JO_CLS)^ = JC_ARRAY) Then
    Begin
      If PJxL(O + JO_NEL)^ > 0 Then
      Begin
        I := JxKeyIdx(K);
        If (I >= 0) And (I < PJxL(O + JO_NEL)^) And (JxEl(O, I)^.K <> JX_EMPTY) Then
        Begin
          R := JxEl(O, I)^;
          Exit;
        End;
      End;
      If K = JxAt[A_LENGTH] Then
      Begin
        JxNum(R, JxArrLen(O));
        Exit;
      End;
    End;
    E := JxOwnEnt(O, K);
    If E <> 0 Then
    Begin
      If (PJxL(E + 4)^ And JP_ACC) = 0 Then R := PJx(E + 8)^
      Else
      Begin
        A := PJx(E + 8)^.P;
        G := JxValAt(A, 0)^;
        If G.K = JX_OBJ Then
        Begin
          JxCall(G, Recv, 0, 0, R);
          JxGetV := Not JxExc;
        End
        Else JxUndef(R);
      End;
      Exit;
    End;
    If (F And JF_EXOTIC) <> 0 Then O := JxGetProtoOf(O) Else O := PJxL(O + JO_PROTO)^;
    If JxExc Then
    Begin
      JxGetV := False;
      Exit;
    End;
  End;
  JxUndef(R);
End;

Function JxGet(O, K : LongInt; Var R : TJx) : Boolean;
Var Recv : TJx;
Begin
  JxGet := False;
  JxObjV(Recv, O);
  JxGet := JxGetV(O, K, Recv, R);
End;

{ OrdinarySetWithOwnDescriptor (generale) }
Function JxSetSlow(O, K : LongInt; Var V, Recv : TJx; Var OwnD : TJxDesc; HasOwn : Boolean) : Boolean;
Var P : LongInt; ExD, D : TJxDesc; S : TJx; H, Ok : Boolean;
Begin
  JxSetSlow := False;
  If Not HasOwn Then
  Begin
    P := JxGetProtoOf(O);
    If JxExc Then Exit;
    If P <> 0 Then
    Begin
      If (PJxL(P + JO_FL)^ And JF_EXOTIC) <> 0 Then
      Begin
        H := False;
        Ok := JxExoSet(P, K, V, Recv, H);
        If H Then
        Begin
          JxSetSlow := Ok;
          Exit;
        End;
      End;
      HasOwn := JxGetOwn(P, K, OwnD);
      If JxExc Then Exit;
      JxSetSlow := JxSetSlow(P, K, V, Recv, OwnD, HasOwn);
      Exit;
    End;
    OwnD.Fl := JD_VALUE Or JD_W Or JD_E Or JD_C; OwnD.A := JP_WEC;
    JxUndef(OwnD.V);
  End;
  If (OwnD.Fl And JD_GET) = 0 Then
  Begin
    If (OwnD.A And JP_W) = 0 Then Exit;
    If Recv.K <> JX_OBJ Then Exit;
    If JxGetOwn(Recv.P, K, ExD) Then
    Begin
      If (ExD.Fl And JD_GET) <> 0 Then Exit;
      If (ExD.A And JP_W) = 0 Then Exit;
      D.Fl := JD_VALUE; D.V := V;
      JxSetSlow := JxDefine(Recv.P, K, D);
    End
    Else
    Begin
      If JxExc Then Exit;
      JxSetSlow := JxCreateData(Recv.P, K, V);
    End;
    Exit;
  End;
  S := OwnD.S;
  If S.K <> JX_OBJ Then Exit;
  JxCall(S, Recv, 1, LongInt(@V), D.V);
  JxSetSlow := Not JxExc;
End;

{ [[Set]] ; False : echec (exception si JxExc) }
Function JxSetV(O, K : LongInt; Var V, Recv : TJx) : Boolean;
Var E, I, F, N : LongInt; D : TJxDesc; H, Ok : Boolean; Q : LongInt;
Begin
  JxSetV := False;
  F := PJxL(O + JO_FL)^;
  If (F And JF_EXOTIC) <> 0 Then
  Begin
    H := False;
    Ok := JxExoSet(O, K, V, Recv, H);
    If H Then
    Begin
      JxSetV := Ok;
      Exit;
    End;
  End;
  { chemins rapides : propriete propre de donnees ecrivable, recepteur = O }
  If (Recv.K = JX_OBJ) And (Recv.P = O) Then
  Begin
    If (PJxL(O + JO_CLS)^ = JC_ARRAY) And ((F And JF_SLOWARR) = 0) Then
    Begin
      I := JxKeyIdx(K);
      N := PJxL(O + JO_NEL)^;
      If (I >= 0) And (I < N) And (JxEl(O, I)^.K <> JX_EMPTY) Then
      Begin
        JxEl(O, I)^ := V;
        JxSetV := True;
        Exit;
      End;
    End;
    E := JxOwnEnt(O, K);
    If (E <> 0) And ((PJxL(E + 4)^ And (JP_W Or JP_ACC)) = JP_W) Then
    Begin
      PJx(E + 8)^ := V;
      JxSetV := True;
      Exit;
    End;
    { absente partout et objet extensible ordinaire : ajout direct }
    If (E = 0) And (PJxL(O + JO_CLS)^ <> JC_ARRAY) Then
    Begin
      Q := PJxL(O + JO_PROTO)^;
      While Q <> 0 Do
      Begin
        If (PJxL(Q + JO_FL)^ And JF_EXOTIC) <> 0 Then Break;
        If (PJxL(Q + JO_CLS)^ = JC_ARRAY) Then Break;
        If JxOwnEnt(Q, K) <> 0 Then Break;
        Q := PJxL(Q + JO_PROTO)^;
      End;
      If (Q = 0) And ((F And (JF_EXT Or JF_EXOTIC)) = JF_EXT) Then
      Begin
        JxPropAdd(O, K, JP_WEC, V);
        JxSetV := True;
        Exit;
      End;
    End;
  End;
  H := JxGetOwn(O, K, D);
  If JxExc Then
  Begin
    JxSetV := False;
    Exit;
  End;
  JxSetV := JxSetSlow(O, K, V, Recv, D, H);
End;

Function JxSet(O, K : LongInt; Var V : TJx) : Boolean;
Var Recv : TJx;
Begin
  JxSet := False;
  JxObjV(Recv, O);
  JxSet := JxSetV(O, K, V, Recv);
End;

{ Set(O, K, V, true) : exception si echec }
Function JxSetOrThrow(O, K : LongInt; Var V : TJx) : Boolean;
Var Ok : Boolean;
Begin
  JxSetOrThrow := False;
  Ok := JxSet(O, K, V);
  JxSetOrThrow := Ok;
  If Not Ok And Not JxExc Then
    JxThrowType('Cannot assign to read only property ''' + JxKeyPStr(K) + '''');
End;

{ [[Delete]] }
Function JxDelete(O, K : LongInt) : Boolean;
Var E, I, N : LongInt; H, R : Boolean;
Begin
  JxDelete := True;
  If (PJxL(O + JO_FL)^ And JF_EXOTIC) <> 0 Then
  Begin
    H := False;
    R := JxExoDelete(O, K, H);
    If H Then
    Begin
      JxDelete := R;
      Exit;
    End;
  End;
  If JxCls(O) = JC_ARRAY Then
  Begin
    If K = JxAt[A_LENGTH] Then
    Begin
      JxDelete := False;
      Exit;
    End;
    N := PJxL(O + JO_NEL)^;
    I := JxKeyIdx(K);
    If (I >= 0) And (I < N) Then
    Begin
      If I = N - 1 Then
      Begin
        JxEl(O, I)^.K := JX_EMPTY; JxEl(O, I)^.P := 0;
        Dec(N);
        While (N > 0) And (JxEl(O, N - 1)^.K = JX_EMPTY) Do Dec(N);
        PJxL(O + JO_NEL)^ := N;
      End
      Else
      Begin
        JxEl(O, I)^.K := JX_EMPTY; JxEl(O, I)^.P := 0;
      End;
      Exit;
    End;
  End;
  E := JxOwnEnt(O, K);
  If E = 0 Then Exit;
  If (PJxL(E + 4)^ And JP_C) = 0 Then
  Begin
    JxDelete := False;
    Exit;
  End;
  JxPropDelEnt(O, E);
End;

{ ArraySetLength }
Function JxArrSetLength(O : LongInt; Var D : TJxDesc) : Boolean;
Var NewLen, OldLen, Ix : Double; N, I, K, E, Best : LongInt; Ro : Boolean;
    Cur : TJxDesc; Kd : Double;
Begin
  JxArrSetLength := False;
  Ro := (PJxL(O + JO_FL)^ And JF_LENRO) <> 0;
  OldLen := JxArrLen(O);
  { attributs de length : jamais configurable ni enumerable }
  If ((D.Fl And JD_C) <> 0) And ((D.A And JP_C) <> 0) Then Exit;
  If ((D.Fl And JD_E) <> 0) And ((D.A And JP_E) <> 0) Then Exit;
  If (D.Fl And (JD_GET Or JD_SET)) <> 0 Then Exit;
  If (D.Fl And JD_VALUE) = 0 Then
  Begin
    If ((D.Fl And JD_W) <> 0) Then
    Begin
      If (D.A And JP_W) <> 0 Then
      Begin
        If Ro Then Exit;
      End
      Else PJxL(O + JO_FL)^ := PJxL(O + JO_FL)^ Or JF_LENRO;
    End;
    JxArrSetLength := True;
    Exit;
  End;
  { la valeur est deja convertie (ToUint32 verifie par l'appelant) }
  NewLen := D.V.N;
  If NewLen = OldLen Then
  Begin
    If ((D.Fl And JD_W) <> 0) And ((D.A And JP_W) <> 0) And Ro Then Exit;
    If ((D.Fl And JD_W) <> 0) And ((D.A And JP_W) = 0) Then
      PJxL(O + JO_FL)^ := PJxL(O + JO_FL)^ Or JF_LENRO;
    JxArrSetLength := True;
    Exit;
  End;
  If Ro Then Exit;
  If NewLen > OldLen Then
  Begin
    JxSetArrLenF(O, NewLen);
    If ((D.Fl And JD_W) <> 0) And ((D.A And JP_W) = 0) Then
      PJxL(O + JO_FL)^ := PJxL(O + JO_FL)^ Or JF_LENRO;
    JxArrSetLength := True;
    Exit;
  End;
  { reduction : elements denses puis proprietes d'indice >= NewLen, du
    plus grand au plus petit, arret sur une non configurable }
  N := PJxL(O + JO_NEL)^;
  If NewLen < N Then JxElSetNum(O, Trunc(NewLen));
  Repeat
    Best := 0; Ix := -1;
    For I := 0 To PJxL(O + JO_NPROP)^ - 1 Do
    Begin
      E := JxPEnt(O, I);
      K := PJxL(E)^;
      If K = 0 Then Continue;
      Kd := JxKeyIdxD(K);
      If (Kd >= NewLen) And (Kd > Ix) Then
      Begin
        Ix := Kd; Best := E;
      End;
    End;
    If Best = 0 Then Break;
    If (PJxL(Best + 4)^ And JP_C) = 0 Then
    Begin
      JxSetArrLenF(O, Ix + 1);
      If ((D.Fl And JD_W) <> 0) And ((D.A And JP_W) = 0) Then
        PJxL(O + JO_FL)^ := PJxL(O + JO_FL)^ Or JF_LENRO;
      Exit;
    End;
    JxPropDelEnt(O, Best);
  Until False;
  JxSetArrLenF(O, NewLen);
  If ((D.Fl And JD_W) <> 0) And ((D.A And JP_W) = 0) Then
    PJxL(O + JO_FL)^ := PJxL(O + JO_FL)^ Or JF_LENRO;
  JxArrSetLength := True;
End;

{ --- cles propres : VALS (cap = nombre exact) --- }
Var
  JxKeyBuf : LongInt;              { VALS de travail }

Procedure JxKeySortIdx(L, N : LongInt);
Var I, J : LongInt; T : TJx; A, B : Double;
Begin
  { tri par insertion des cles d'indice (souvent deja triees) }
  For I := 1 To N - 1 Do
  Begin
    T := JxValAt(L, I)^;
    A := JxKeyIdxD(T.P);
    J := I - 1;
    While J >= 0 Do
    Begin
      B := JxKeyIdxD(JxValAt(L, J)^.P);
      If B <= A Then Break;
      JxValAt(L, J + 1)^ := JxValAt(L, J)^;
      Dec(J);
    End;
    JxValAt(L, J + 1)^ := T;
  End;
End;

{ [[OwnPropertyKeys]] ordinaire : indices croissants, chaines, symboles }
Function JxOrdKeys(O : LongInt) : LongInt;
Var N, I, C, NI, E, K, L, NP, Pass : LongInt; IsArr : Boolean;
Begin
  JxOrdKeys := 0;
  IsArr := JxCls(O) = JC_ARRAY;
  N := 0;
  If IsArr Then
  Begin
    For I := 0 To PJxL(O + JO_NEL)^ - 1 Do
      If JxEl(O, I)^.K <> JX_EMPTY Then Inc(N);
    Inc(N);                        { length }
  End;
  NP := PJxL(O + JO_NPROP)^;
  For I := 0 To NP - 1 Do
    If PJxL(JxPEnt(O, I))^ <> 0 Then
    Begin
      K := PJxL(JxPEnt(O, I))^;
      If Not (JxIsSymKey(K) And ((PJxL(K + 8)^ And 2) <> 0)) Then Inc(N);
    End;
  L := JxValsNew(N);
  C := 0;
  If IsArr Then
    For I := 0 To PJxL(O + JO_NEL)^ - 1 Do
      If JxEl(O, I)^.K <> JX_EMPTY Then
      Begin
        JxStrV(JxValAt(L, C)^, JxIdxKey(I));
        Inc(C);
      End;
  { indices des proprietes }
  NI := C;
  For I := 0 To NP - 1 Do
  Begin
    K := PJxL(JxPEnt(O, I))^;
    If (K <> 0) And (JxKeyIdxD(K) >= 0) Then
    Begin
      JxStrV(JxValAt(L, C)^, K);
      Inc(C);
    End;
  End;
  If C - NI > 1 Then JxKeySortIdx(L + NI * 16, C - NI);
  If NI > 0 Then
    If C - NI > 0 Then JxKeySortIdx(L, C);
  If IsArr Then
  Begin
    JxStrV(JxValAt(L, C)^, JxAt[A_LENGTH]);
    Inc(C);
  End;
  For Pass := 0 To 1 Do
    For I := 0 To NP - 1 Do
    Begin
      E := JxPEnt(O, I);
      K := PJxL(E)^;
      If K = 0 Then Continue;
      If JxIsSymKey(K) Then
      Begin
        If (Pass = 1) And ((PJxL(K + 8)^ And 2) = 0) Then
        Begin
          JxValAt(L, C)^.K := JX_SYM; JxValAt(L, C)^.P := K;
          Inc(C);
        End;
      End
      Else If (Pass = 0) And (JxKeyIdxD(K) < 0) Then
      Begin
        JxStrV(JxValAt(L, C)^, K);
        Inc(C);
      End;
    End;
  PJxL(L + 4)^ := C;
  JxOrdKeys := L;
End;

Function JxOwnKeys(O : LongInt) : LongInt;
Var H : Boolean; R : LongInt;
Begin
  JxOwnKeys := 0;
  If (PJxL(O + JO_FL)^ And JF_EXOTIC) <> 0 Then
  Begin
    H := False;
    R := JxExoKeys(O, H);
    If H Then
    Begin
      JxOwnKeys := R;
      Exit;
    End;
  End;
  JxOwnKeys := JxOrdKeys(O);
End;

Procedure JxObjInit;
Var K : LongInt;
Procedure JxObjAtDef(I : LongInt; S : String);
Begin
  JxAt[I] := JxAtomP(S);
End;
Begin
  JxExc := False; JxUndef(JxExcV); JxUndef(JxUndefV);
  JxStrict := False;
  JxRoot(LongInt(@JxIntr), JI_N, 1);
  JxRoot(LongInt(@JxWks), JW_N, 1);
  JxRoot(LongInt(@JxExcV), 1, 0);
  For K := 0 To JI_N - 1 Do JxIntr[K] := 0;
  JxIdxAt := JxRawAlloc(1024 * 4);
  JxObjAtDef(A_LENGTH, 'length'); JxObjAtDef(A_PROTOTYPE, 'prototype'); JxObjAtDef(A_CONSTRUCTOR, 'constructor');
  JxObjAtDef(A_NAME, 'name'); JxObjAtDef(A_MESSAGE, 'message'); JxObjAtDef(A_VALUE, 'value'); JxObjAtDef(A_WRITABLE, 'writable');
  JxObjAtDef(A_GET, 'get'); JxObjAtDef(A_SET, 'set'); JxObjAtDef(A_ENUMERABLE, 'enumerable'); JxObjAtDef(A_CONFIGURABLE, 'configurable');
  JxObjAtDef(A_TOSTRING, 'toString'); JxObjAtDef(A_VALUEOF, 'valueOf'); JxObjAtDef(A_CALLEE, 'callee'); JxObjAtDef(A_CALLER, 'caller');
  JxObjAtDef(A_ARGUMENTS, 'arguments'); JxObjAtDef(A_DONE, 'done'); JxObjAtDef(A_NEXT, 'next'); JxObjAtDef(A_RETURN, 'return');
  JxObjAtDef(A_THROW, 'throw'); JxObjAtDef(A_THEN, 'then'); JxObjAtDef(A_LASTINDEX, 'lastIndex'); JxObjAtDef(A_INDEX, 'index');
  JxObjAtDef(A_INPUT, 'input'); JxObjAtDef(A_GROUPS, 'groups'); JxObjAtDef(A_DEFAULT, 'default'); JxObjAtDef(A_EMPTY, '');
  JxObjAtDef(A_UNDEFINED, 'undefined'); JxObjAtDef(A_NULL, 'null'); JxObjAtDef(A_TRUE, 'true'); JxObjAtDef(A_FALSE, 'false');
  JxObjAtDef(A_OBJECT, 'object'); JxObjAtDef(A_FUNCTION, 'function'); JxObjAtDef(A_STRING, 'string'); JxObjAtDef(A_NUMBER, 'number');
  JxObjAtDef(A_BOOLEAN, 'boolean'); JxObjAtDef(A_SYMBOL, 'symbol'); JxObjAtDef(A_BIGINT, 'bigint'); JxObjAtDef(A_CAUSE, 'cause');
  JxObjAtDef(A_ERRORS, 'errors'); JxObjAtDef(A_STACK, 'stack'); JxObjAtDef(A_RAW, 'raw'); JxObjAtDef(A_JOIN, 'join');
  JxObjAtDef(A_FLAGS, 'flags'); JxObjAtDef(A_SOURCE, 'source'); JxObjAtDef(A_EXEC, 'exec'); JxObjAtDef(A_GLOBAL, 'global');
  JxObjAtDef(A_UNICODE, 'unicode'); JxObjAtDef(A_STICKY, 'sticky'); JxObjAtDef(A_IGNORECASE, 'ignoreCase');
  JxObjAtDef(A_MULTILINE, 'multiline'); JxObjAtDef(A_DOTALL, 'dotAll'); JxObjAtDef(A_HASINDICES, 'hasIndices');
  JxObjAtDef(A_INDICES, 'indices'); JxObjAtDef(A_NAN, 'NaN'); JxObjAtDef(A_INFINITY, 'Infinity'); JxObjAtDef(A_STATUS, 'status');
  JxObjAtDef(A_REASON, 'reason'); JxObjAtDef(A_FULFILLED, 'fulfilled'); JxObjAtDef(A_REJECTED, 'rejected'); JxObjAtDef(A_EVAL, 'eval');
  JxObjAtDef(A_TOJSON, 'toJSON'); JxObjAtDef(A_ADD, 'add'); JxObjAtDef(A_DELETE, 'delete'); JxObjAtDef(A_HAS, 'has'); JxObjAtDef(A_SIZE, 'size');
  JxObjAtDef(A_KEYS, 'keys'); JxObjAtDef(A_VALUES, 'values'); JxObjAtDef(A_ENTRIES, 'entries'); JxObjAtDef(A_LET, 'let');
  JxObjAtDef(A_STATIC, 'static'); JxObjAtDef(A_YIELD, 'yield'); JxObjAtDef(A_AWAIT, 'await'); JxObjAtDef(A_ASYNC, 'async');
  JxObjAtDef(A_OF, 'of'); JxObjAtDef(A_ANONYMOUS, 'anonymous'); JxObjAtDef(A_STAR, '*default*'); JxObjAtDef(A_THIS, 'this');
  JxObjAtDef(A_SUPER, 'super'); JxObjAtDef(A_TARGET, 'target'); JxObjAtDef(A_META, 'meta'); JxObjAtDef(A_UNICODESETS, 'unicodeSets');
  JxObjAtDef(A_CALL, 'call'); JxObjAtDef(A_APPLY, 'apply'); JxObjAtDef(A_CONSTRUCT, 'construct');
  JxObjAtDef(A_DEFINEPROPERTY, 'defineProperty'); JxObjAtDef(A_DELETEPROPERTY, 'deleteProperty');
  JxObjAtDef(A_GETOWNPROPERTYDESCRIPTOR, 'getOwnPropertyDescriptor'); JxObjAtDef(A_GETPROTOTYPEOF, 'getPrototypeOf');
  JxObjAtDef(A_SETPROTOTYPEOF, 'setPrototypeOf'); JxObjAtDef(A_ISEXTENSIBLE, 'isExtensible');
  JxObjAtDef(A_PREVENTEXTENSIONS, 'preventExtensions'); JxObjAtDef(A_OWNKEYS, 'ownKeys'); JxObjAtDef(A_PROTO, '__proto__');
  JxObjAtDef(A_RESOLVE, 'resolve'); JxObjAtDef(A_REJECT, 'reject'); JxObjAtDef(A_BYTELENGTH, 'byteLength');
  JxObjAtDef(A_BYTEOFFSET, 'byteOffset'); JxObjAtDef(A_BUFFER, 'buffer'); JxObjAtDef(A_GLOBALTHIS, 'globalThis');
  { symboles bien connus }
  JxWks[JW_ITERATOR] := JxSymNew(JxAtomP('Symbol.iterator'));
  JxWks[JW_ASYNCITERATOR] := JxSymNew(JxAtomP('Symbol.asyncIterator'));
  JxWks[JW_HASINSTANCE] := JxSymNew(JxAtomP('Symbol.hasInstance'));
  JxWks[JW_ISCONCATSPREADABLE] := JxSymNew(JxAtomP('Symbol.isConcatSpreadable'));
  JxWks[JW_MATCH] := JxSymNew(JxAtomP('Symbol.match'));
  JxWks[JW_MATCHALL] := JxSymNew(JxAtomP('Symbol.matchAll'));
  JxWks[JW_REPLACE] := JxSymNew(JxAtomP('Symbol.replace'));
  JxWks[JW_SEARCH] := JxSymNew(JxAtomP('Symbol.search'));
  JxWks[JW_SPECIES] := JxSymNew(JxAtomP('Symbol.species'));
  JxWks[JW_SPLIT] := JxSymNew(JxAtomP('Symbol.split'));
  JxWks[JW_TOPRIMITIVE] := JxSymNew(JxAtomP('Symbol.toPrimitive'));
  JxWks[JW_TOSTRINGTAG] := JxSymNew(JxAtomP('Symbol.toStringTag'));
  JxWks[JW_UNSCOPABLES] := JxSymNew(JxAtomP('Symbol.unscopables'));
End;
