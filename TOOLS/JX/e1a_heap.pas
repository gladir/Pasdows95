{ ==================================================================== }
{ Moteur JavaScript Jx : valeurs et tas a ramasse-miettes               }
{ ==================================================================== }
{ Ce moteur remplace l'interpreteur d'origine (sous-ensemble d'ES5) par
  une implementation de la specification ECMAScript : objets a
  prototypes, proprietes a attributs et accesseurs, chaines UTF-16,
  analyseur ES2023 compile en bytecode, generateurs et fonctions async,
  bibliotheque standard. Mesure avec la suite officielle test262.
  Le tas est ramasse par marquage-balayage : racines declarees, pile
  de la machine virtuelle et pile du processeur (examen conservatif). }

Const
  { genres de valeurs }
  JX_UNDEF = 0; JX_NULL = 1; JX_BOOL = 2; JX_NUM = 3; JX_STR = 4; JX_SYM = 5; JX_OBJ = 6;
  JX_EMPTY = 7;                    { trou de tableau, liaison non initialisee (TDZ) }
  JX_BIGINT = 8;
  { types des cellules du tas }
  JT_STR = 1; JT_SYM = 2; JT_OBJ = 3; JT_VALS = 4; JT_PROPS = 5; JT_RAW = 6; JT_ENV = 7;
  JT_CODE = 8; JT_BIG = 9;
  JH_MARK = $100; JH_PIN = $200;
  JX_CH = 65536;                   { morceau du tas }
  JX_CHHDR = 64;
  JX_MAXSMALL = 32736;
  JX_NCLS = 36;
  JX_REGCH = 128;                  { morceaux par region, au plus (8 Mo) }
  JX_REGCH0 = 16;                  { premiere region : 1 Mo, puis a la demande }
  JX_KEEPCH = 128;                 { gardes d'une page a l'autre : 8 Mo }
  JX_MAXREG = 64;

Type
  TJx = Record
    N : Double;                    { nombre, booleen (0/1) }
    K : LongInt;                   { JX_* }
    P : LongInt;                   { chaine, symbole, objet : adresse }
  End;
  PJx = ^TJx;
  PJxL = ^LongInt;
  PJxW = ^Word;
  PJxB = ^Byte;
  PJxD = ^Double;

Var
  JxChTab : LongInt;               { 65536 LongInt : morceau de chaque adresse }
  JxRegB, JxRegN, JxRegO : Array[0..JX_MAXREG - 1] Of LongInt;
  JxNReg : LongInt;
  JxClsSz : Array[0..JX_NCLS - 1] Of LongInt;
  JxClsOf : Array[0..128] Of LongInt;    { (taille + 7) shr 3 -> classe (<= 1024) }
  JxFreeHd, JxCurCh : Array[0..JX_NCLS - 1] Of LongInt;
  JxAllocBytes, JxGcLimit, JxLiveBytes, JxGcCount : LongInt;
  JxNoGc : LongInt;
  JxOutOfMem : Boolean;            { tas plein : le script en cours s'arrete }
  JxSysFull : Boolean;             { le systeme a refuse une region : ne plus redemander }
  JxScratch : LongInt;             { memoire de secours (1 Mo) si le tas est plein }
  JxStackTop : LongInt;            { haut de la pile du processeur (debut du programme) }
  { racines : 0 = TJx[c], 1 = LongInt[c] (pointeurs), 2 = TJx dont le
    nombre est dans la variable LongInt d'adresse c }
  JxRootA, JxRootC, JxRootT : Array[0..255] Of LongInt;
  JxRootN : LongInt;
  JxMkStk, JxMkCap, JxMkN : LongInt;
  JxHeapTotal : LongInt;

{$IFDEF WPC}
{ WPC : une fonction Assembler rend sa variable resultat (pas EAX) ; le
  code de WPC ne garde pas de pointeurs dans EBX, ESI, EDI d'un appel a
  l'autre (temporaires empiles) : l'adresse d'une locale suffit }
Function JxGetSp : LongInt;
Var X : LongInt;
Begin
  X := 0;
  JxGetSp := LongInt(@X) - 64;
End;

Function JxGetBx : LongInt; Begin JxGetBx := 0; End;
Function JxGetSi : LongInt; Begin JxGetSi := 0; End;
Function JxGetDi : LongInt; Begin JxGetDi := 0; End;
{$ELSE}
Function JxGetSp : LongInt; Assembler;
Asm
  mov eax, esp
End;

Function JxGetBx : LongInt; Assembler;
Asm
  mov eax, ebx
End;

Function JxGetSi : LongInt; Assembler;
Asm
  mov eax, esi
End;

Function JxGetDi : LongInt; Assembler;
Asm
  mov eax, edi
End;
{$ENDIF}

Procedure JxCopy(Src, Dst, N : LongInt);
Var I : LongInt;
Begin
  If N <= 0 Then Exit;
  If (Dst > Src) And (Dst < Src + N) Then
  Begin
    I := N;
    While (I And 3) <> 0 Do
    Begin
      Dec(I);
      PJxB(Dst + I)^ := PJxB(Src + I)^;
    End;
    While I >= 4 Do
    Begin
      I := I - 4;
      PJxL(Dst + I)^ := PJxL(Src + I)^;
    End;
    Exit;
  End;
  I := 0;
  While I + 4 <= N Do
  Begin
    PJxL(Dst + I)^ := PJxL(Src + I)^;
    I := I + 4;
  End;
  While I < N Do
  Begin
    PJxB(Dst + I)^ := PJxB(Src + I)^;
    Inc(I);
  End;
End;

Procedure JxZero(Dst, N : LongInt);
Var I : LongInt;
Begin
  I := 0;
  While I + 4 <= N Do
  Begin
    PJxL(Dst + I)^ := 0;
    I := I + 4;
  End;
  While I < N Do
  Begin
    PJxB(Dst + I)^ := 0;
    Inc(I);
  End;
End;

Function JxChAt(A : LongInt) : LongInt;
Begin
  JxChAt := PJxL(JxChTab + ((A Shr 16) And $FFFF) * 4)^;
End;

Procedure JxChSet(A, V : LongInt);
Begin
  PJxL(JxChTab + ((A Shr 16) And $FFFF) * 4)^ := V;
End;

{ --- regions et morceaux --- }
Function JxNewRegion(MinCh : LongInt) : Boolean;
Var N, B : LongInt;
Begin
  JxNewRegion := False;
  { un refus du systeme n'est pas redemande a chaque allocation (des
    milliers de refus tenaient le noyau occupe, ecran fige) }
  If JxSysFull Or (JxNReg >= JX_MAXREG) Then Exit;
  { croissance a la demande : 1 Mo, puis la moitie du tas, 8 Mo au plus }
  N := JxHeapTotal Div JX_CH Div 2;
  If N < JX_REGCH0 Then N := JX_REGCH0;
  If N > JX_REGCH Then N := JX_REGCH;
  If MinCh > N Then N := MinCh;
  B := JxMemAlloc(N * JX_CH);
  If (B = 0) And (N > JX_REGCH0) And (MinCh < N) Then
  Begin
    { moins gros }
    N := MinCh;
    If N < JX_REGCH0 Then N := JX_REGCH0;
    B := JxMemAlloc(N * JX_CH);
  End;
  If B = 0 Then
  Begin
    JxSysFull := True;
    Exit;
  End;
  JxRegB[JxNReg] := B; JxRegN[JxNReg] := N; JxRegO[JxNReg] := JxMemOrig;
  Inc(JxNReg);
  JxHeapTotal := JxHeapTotal + N * JX_CH;
  JxNewRegion := True;
End;

{ N morceaux libres consecutifs ; 0 si aucun }
Function JxFindRun(N : LongInt) : LongInt;
Var R, I, Run, B : LongInt;
Begin
  JxFindRun := 0;
  For R := 0 To JxNReg - 1 Do
  Begin
    Run := 0;
    For I := 0 To JxRegN[R] - 1 Do
    Begin
      B := JxRegB[R] + I * JX_CH;
      If JxChAt(B) = 0 Then
      Begin
        Inc(Run);
        If Run = N Then
        Begin
          JxFindRun := B - (N - 1) * JX_CH;
          Exit;
        End;
      End
      Else Run := 0;
    End;
  End;
End;

{ suite de N morceaux reservee au genre Kind (1 petit, 2 gros, 3 brut) }
Function JxTakeRun(N, Kind : LongInt) : LongInt;
Var B, I : LongInt;
Begin
  JxTakeRun := 0;
  B := JxFindRun(N);
  If B = 0 Then
    If JxNewRegion(N) Then B := JxFindRun(N);
  JxTakeRun := B;
  If B = 0 Then Exit;
  For I := 0 To N - 1 Do JxChSet(B + I * JX_CH, B);
  JxZero(B, JX_CHHDR);
  PJxL(B + 8)^ := Kind;
  PJxL(B + 12)^ := N;
End;

Procedure JxFreeRun(B : LongInt);
Var I, N : LongInt;
Begin
  If PJxL(B + 8)^ = 1 Then N := 1 Else N := PJxL(B + 12)^;
  For I := 0 To N - 1 Do JxChSet(B + I * JX_CH, 0);
End;

{ memoire brute hors ramasse-miettes (piles, tables) : a +64 de la suite }
Function JxRawAlloc(Size : LongInt) : LongInt;
Var B : LongInt;
Begin
  JxRawAlloc := 0;
  B := JxTakeRun((Size + JX_CHHDR + JX_CH - 1) Div JX_CH, 3);
  If B = 0 Then
  Begin
    { memoire refusee : le script s'arrete. Les appelants n'examinent pas
      tous le resultat ; une adresse nulle ferait ecrire le moteur dans la
      memoire basse du systeme (sous Pasdows, les polices du noyau) : la
      zone de secours sert de bloc jetable }
    JxOutOfMem := True;
    If (JxScratch <> 0) And (Size <= 1048576 - JX_CHHDR) Then
    Begin
      JxZero(JxScratch + JX_CHHDR, Size);
      JxRawAlloc := JxScratch + JX_CHHDR;
    End;
    Exit;
  End;
  PJxL(B)^ := Size;
  JxZero(B + JX_CHHDR, Size);
  JxRawAlloc := B + JX_CHHDR;
End;

Procedure JxRawFree(P : LongInt);
Begin
  If (P <> 0) And (P <> JxScratch + JX_CHHDR) Then JxFreeRun(P - JX_CHHDR);
End;

Procedure JxRoot(A, C, T : LongInt);
Begin
  If JxRootN > 255 Then Exit;
  JxRootA[JxRootN] := A; JxRootC[JxRootN] := C; JxRootT[JxRootN] := T;
  Inc(JxRootN);
End;

Procedure JxHeapInit;
Var K, S, C, Keep : LongInt;
Begin
  { deuxieme appel (nouvelle page du navigateur) : les regions, la table
    des morceaux et la zone de travail deja obtenues sont reprises et
    remises a zero, sans nouvelle demande au systeme }
  Keep := 0;
  If JxChTab <> 0 Then Keep := JxNReg;
  JxNReg := 0; JxRootN := 0; JxNoGc := 0; JxOutOfMem := False; JxHeapTotal := 0;
  JxAllocBytes := 0; JxGcLimit := 4194304; JxLiveBytes := 0; JxGcCount := 0;
  If JxChTab = 0 Then JxChTab := JxMemAlloc(65536 * 4)
  Else JxZero(JxChTab, 65536 * 4);
  { zone de secours (1 Mo) avant le tas : elle sert si le tas est plein }
  If JxScratch = 0 Then JxScratch := JxMemAlloc(1048576);
  { classes de tailles (multiples de 8) }
  S := 16; C := 0;
  While C < JX_NCLS Do
  Begin
    JxClsSz[C] := S;
    Inc(C);
    If S < 64 Then S := S + 8
    Else If S < 128 Then S := S + 16
    Else If S < 256 Then S := S + 32
    Else If S < 512 Then S := S + 64
    Else If S < 1024 Then S := S + 128
    Else If S < 2048 Then S := S + 256
    Else If S < 4096 Then S := S + 1024
    Else If S < 8192 Then S := S + 2048
    Else If S < 16384 Then S := S + 4096
    Else If S < 21824 Then S := 21824
    Else S := JX_MAXSMALL;
    If S > JX_MAXSMALL Then S := JX_MAXSMALL;
  End;
  C := 0;
  For K := 0 To 128 Do
  Begin
    While JxClsSz[C] < K * 8 Do Inc(C);
    JxClsOf[K] := C;
  End;
  For K := 0 To JX_NCLS - 1 Do
  Begin
    JxFreeHd[K] := 0; JxCurCh[K] := 0;
  End;
  JxSysFull := False;
  If Keep > 0 Then
  Begin
    { les premieres regions (8 Mo) sont gardees ; celles d'une page
      gourmande sont rendues au systeme }
    S := 0; C := 0;
    For K := 0 To Keep - 1 Do
      If (C = 0) Or (S + JxRegN[K] <= JX_KEEPCH) Then
      Begin
        JxZero(JxRegB[K], JxRegN[K] * JX_CH);
        JxRegB[C] := JxRegB[K]; JxRegN[C] := JxRegN[K]; JxRegO[C] := JxRegO[K];
        S := S + JxRegN[K];
        JxHeapTotal := JxHeapTotal + JxRegN[K] * JX_CH;
        Inc(C);
      End
      Else JxMemFree(JxRegO[K]);
    JxNReg := C;
  End
  Else JxNewRegion(JX_REGCH0);
  JxMkCap := 16384;
  JxMkStk := JxRawAlloc(JxMkCap * 4);
  JxMkN := 0;
End;

{ adresse quelconque -> debut de sa cellule vivante (0 : aucune) }
Function JxIsCell(A : LongInt) : LongInt;
Var B, Off, Sz, K, C : LongInt;
Begin
  JxIsCell := 0;
  If JxChTab = 0 Then Exit;
  B := JxChAt(A);
  If B = 0 Then Exit;
  K := PJxL(B + 8)^;
  If K = 1 Then
  Begin
    Off := A - B - JX_CHHDR;
    If Off < 0 Then Exit;
    Sz := PJxL(B)^;
    C := Off Div Sz;
    If C >= PJxL(B + 12 + 4)^ Then Exit;
    C := B + JX_CHHDR + C * Sz;
    If PJxL(C)^ <> 0 Then JxIsCell := C;
  End
  Else If K = 2 Then
  Begin
    If (A >= B + JX_CHHDR) And (A < B + JX_CHHDR + PJxL(B)^) Then JxIsCell := B + JX_CHHDR;
  End;
End;

{ --- marquage --- }
Procedure JxMarkPush(P : LongInt);
Var Nw : LongInt;
Begin
  If JxMkN >= JxMkCap Then
  Begin
    Nw := JxRawAlloc(JxMkCap * 8);
    { la cellule restera non parcourue : rare }
    If (Nw = 0) Or (Nw = JxScratch + JX_CHHDR) Then Exit;
    JxCopy(JxMkStk, Nw, JxMkCap * 4);
    JxRawFree(JxMkStk);
    JxMkStk := Nw; JxMkCap := JxMkCap * 2;
  End;
  PJxL(JxMkStk + JxMkN * 4)^ := P;
  Inc(JxMkN);
End;

Procedure JxMark(P : LongInt);
Var H : LongInt;
Begin
  If P = 0 Then Exit;
  H := PJxL(P)^;
  If (H And (JH_MARK Or JH_PIN)) <> 0 Then Exit;
  PJxL(P)^ := H Or JH_MARK;
  H := H And 255;
  If (H <> JT_STR) And (H <> JT_RAW) And (H <> JT_BIG) Then JxMarkPush(P);
End;

Procedure JxMarkV(A : LongInt);
Var K : LongInt;
Begin
  K := PJxL(A + 8)^;
  If (K >= JX_STR) And (K <> JX_EMPTY) And (K <= 9) Then JxMark(PJxL(A + 12)^);
End;

Procedure JxMarkGuess(W : LongInt);
Var C : LongInt;
Begin
  C := JxIsCell(W);
  If C <> 0 Then JxMark(C);
End;

Procedure JxMarkKids(P : LongInt);
Var T, N, I, E : LongInt;
Begin
  T := PJxL(P)^ And 255;
  Case T Of
    JT_SYM : JxMark(PJxL(P + 4)^);
    JT_OBJ :
      Begin
        JxMark(PJxL(P + 12)^); JxMark(PJxL(P + 16)^); JxMark(PJxL(P + 24)^);
        JxMark(PJxL(P + 28)^);
        { WeakMap (15), WeakSet (16) : entrees traitees par JxGcWeak }
        N := PJxL(P + 4)^;
        If (N <> 15) And (N <> 16) Then JxMarkV(P + 48);
        JxMarkV(P + 64); JxMarkV(P + 80);
      End;
    JT_VALS :
      Begin
        N := PJxL(P + 4)^;
        For I := 0 To N - 1 Do JxMarkV(P + 8 + I * 16);
      End;
    JT_PROPS :
      Begin
        N := PJxL(P + 4)^;
        For I := 0 To N - 1 Do
        Begin
          E := P + 8 + I * 24;
          JxMark(PJxL(E)^);
          JxMarkV(E + 8);
        End;
      End;
    JT_ENV :
      Begin
        JxMark(PJxL(P + 4)^); JxMark(PJxL(P + 8)^);
        N := PJxL(P + 12)^;
        For I := 0 To N - 1 Do JxMarkV(P + 16 + I * 16);
      End;
    JT_CODE :
      Begin
        I := 4;
        While I <= 60 Do
        Begin
          JxMark(PJxL(P + I)^);
          I := I + 4;
        End;
      End;
  End;
End;

Procedure JxMarkDrain;
Var P : LongInt;
Begin
  While JxMkN > 0 Do
  Begin
    Dec(JxMkN);
    P := PJxL(JxMkStk + JxMkN * 4)^;
    JxMarkKids(P);
  End;
End;

{ crochet : racines supplementaires (machine virtuelle, DOM) }
Procedure JxMarkExtra; Forward;
{ crochet : tables faibles, apres le marquage }
Procedure JxGcWeak; Forward;

Procedure JxSweep;
Var R, I, B, K, N, Sz, C, H, Live, Cls : LongInt;
Begin
  For K := 0 To JX_NCLS - 1 Do JxFreeHd[K] := 0;
  JxLiveBytes := 0;
  For R := 0 To JxNReg - 1 Do
  Begin
    I := 0;
    While I < JxRegN[R] Do
    Begin
      B := JxRegB[R] + I * JX_CH;
      If JxChAt(B) <> B Then
      Begin
        Inc(I);
        Continue;
      End;
      K := PJxL(B + 8)^;
      If K = 1 Then
      Begin
        Sz := PJxL(B)^; N := PJxL(B + 16)^; Cls := PJxL(B + 4)^;
        Live := 0;
        For C := 0 To N - 1 Do
        Begin
          H := PJxL(B + JX_CHHDR + C * Sz)^;
          If H = 0 Then Continue;
          If (H And JH_PIN) <> 0 Then Inc(Live)
          Else If (H And JH_MARK) <> 0 Then
          Begin
            PJxL(B + JX_CHHDR + C * Sz)^ := H And Not JH_MARK;
            Inc(Live);
          End
          Else PJxL(B + JX_CHHDR + C * Sz)^ := 0;
        End;
        If (Live = 0) And (JxCurCh[Cls] <> B) Then JxFreeRun(B)
        Else
        Begin
          JxLiveBytes := JxLiveBytes + Live * Sz;
          For C := N - 1 DownTo 0 Do
            If PJxL(B + JX_CHHDR + C * Sz)^ = 0 Then
            Begin
              PJxL(B + JX_CHHDR + C * Sz + 4)^ := JxFreeHd[Cls];
              JxFreeHd[Cls] := B + JX_CHHDR + C * Sz;
            End;
        End;
        Inc(I);
      End
      Else If K = 2 Then
      Begin
        N := PJxL(B + 12)^;
        H := PJxL(B + JX_CHHDR)^;
        If (H And (JH_MARK Or JH_PIN)) = 0 Then JxFreeRun(B)
        Else
        Begin
          PJxL(B + JX_CHHDR)^ := H And Not JH_MARK;
          JxLiveBytes := JxLiveBytes + PJxL(B)^;
        End;
        I := I + N;
      End
      Else I := I + PJxL(B + 12)^;
    End;
  End;
End;

Procedure JxCollect;
Var I, K, A, N, Sp, Rb, Rs, Rd : LongInt;
Begin
  If JxNoGc > 0 Then Exit;
  Rb := JxGetBx; Rs := JxGetSi; Rd := JxGetDi;
  Inc(JxNoGc);
  Inc(JxGcCount);
  JxMkN := 0;
  { racines declarees }
  For I := 0 To JxRootN - 1 Do
  Begin
    A := JxRootA[I]; N := JxRootC[I];
    If JxRootT[I] = 2 Then N := PJxL(N)^;
    If JxRootT[I] = 1 Then
    Begin
      For K := 0 To N - 1 Do JxMark(PJxL(A + K * 4)^);
    End
    Else
      For K := 0 To N - 1 Do JxMarkV(A + K * 16);
    JxMarkDrain;
  End;
  JxMarkExtra;
  JxMarkDrain;
  { pile du processeur et registres : examen conservatif }
  JxMarkGuess(Rb); JxMarkGuess(Rs); JxMarkGuess(Rd);
  Sp := JxGetSp;
  A := Sp And Not 3;
  While A < JxStackTop Do
  Begin
    JxMarkGuess(PJxL(A)^);
    A := A + 4;
  End;
  JxMarkDrain;
  JxGcWeak;
  JxSweep;
  JxAllocBytes := 0;
  JxGcLimit := JxLiveBytes;
  If JxGcLimit < 4194304 Then JxGcLimit := 4194304;
  Dec(JxNoGc);
End;

{ cellule du tas de Size octets, remise a zero, de type Tag }
Function JxGcAlloc(Size, Tag : LongInt) : LongInt;
Var C, P, Ch, Sz, N, Try_ : LongInt;
Begin
  JxGcAlloc := 0;
  If Size < 8 Then Size := 8;
  If (JxAllocBytes > JxGcLimit) And (JxNoGc = 0) Then JxCollect;
  P := 0;
  For Try_ := 0 To 1 Do
  Begin
    If Size <= JX_MAXSMALL Then
    Begin
      If Size <= 1024 Then C := JxClsOf[(Size + 7) Shr 3]
      Else
      Begin
        C := JxClsOf[128];
        While JxClsSz[C] < Size Do Inc(C);
      End;
      Sz := JxClsSz[C];
      P := JxFreeHd[C];
      If P <> 0 Then JxFreeHd[C] := PJxL(P + 4)^
      Else
      Begin
        Ch := JxCurCh[C];
        If (Ch = 0) Or (PJxL(Ch + 16)^ >= PJxL(Ch + 12 + 8)^) Then
        Begin
          Ch := JxTakeRun(1, 1);
          If Ch <> 0 Then
          Begin
            PJxL(Ch)^ := Sz; PJxL(Ch + 4)^ := C;
            PJxL(Ch + 12)^ := 1;
            PJxL(Ch + 16)^ := 0;
            PJxL(Ch + 20)^ := (JX_CH - JX_CHHDR) Div Sz;
            JxCurCh[C] := Ch;
          End;
        End;
        If Ch <> 0 Then
        Begin
          P := Ch + JX_CHHDR + PJxL(Ch + 16)^ * Sz;
          PJxL(Ch + 16)^ := PJxL(Ch + 16)^ + 1;
        End;
      End;
      If P <> 0 Then
      Begin
        JxZero(P, Sz);
        JxAllocBytes := JxAllocBytes + Sz;
      End;
    End
    Else
    Begin
      N := (Size + JX_CHHDR + JX_CH - 1) Div JX_CH;
      Ch := JxTakeRun(N, 2);
      If Ch <> 0 Then
      Begin
        PJxL(Ch)^ := Size;
        P := Ch + JX_CHHDR;
        JxZero(P, Size);
        JxAllocBytes := JxAllocBytes + N * JX_CH;
      End;
    End;
    If P <> 0 Then Break;
    { tas deja plein : pas de ramasse-miettes a chaque allocation, le
      script s'arrete a son prochain saut arriere }
    If (JxNoGc = 0) And Not JxOutOfMem Then JxCollect Else Break;
  End;
  If P = 0 Then
  Begin
    JxOutOfMem := True;
    If Size <= 1048576 Then
    Begin
      P := JxScratch;
      JxZero(P, Size);
    End;
  End;
  If P <> 0 Then PJxL(P)^ := Tag;
  JxGcAlloc := P;
End;
