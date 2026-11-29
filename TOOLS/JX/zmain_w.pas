{ lecture d'un fichier UTF-8 -> chaine du moteur }
Function ReadSrc(Fn : String) : LongInt;
Var F : File; N, I, C, C2, C3, C4, K, P, Cp : LongInt; Buf : PByteP; B : LongInt;
Begin
  ReadSrc := 0;
  Assign(F, Fn); Reset(F, 1);
  If IOResult <> 0 Then Exit;
  N := FileSize(F);
  Buf := Pointer(JxMemAlloc(N + 4));
  BlockRead(F, Buf^, N);
  Close(F);
  B := LongInt(Buf);
  P := JxStrNew(N);
  K := 0; I := 0;
  If (N >= 3) And (PJxB(B)^ = $EF) And (PJxB(B + 1)^ = $BB) And (PJxB(B + 2)^ = $BF) Then I := 3;
  While I < N Do
  Begin
    C := PJxB(B + I)^;
    If C < $80 Then
    Begin
      Cp := C; Inc(I);
    End
    Else If (C >= $C0) And (C < $E0) And (I + 1 < N) Then
    Begin
      Cp := ((C And $1F) Shl 6) Or (PJxB(B + I + 1)^ And $3F); I := I + 2;
    End
    Else If (C >= $E0) And (C < $F0) And (I + 2 < N) Then
    Begin
      Cp := ((C And $0F) Shl 12) Or ((PJxB(B + I + 1)^ And $3F) Shl 6) Or (PJxB(B + I + 2)^ And $3F); I := I + 3;
    End
    Else If (C >= $F0) And (I + 3 < N) Then
    Begin
      Cp := ((C And $07) Shl 18) Or ((PJxB(B + I + 1)^ And $3F) Shl 12) Or ((PJxB(B + I + 2)^ And $3F) Shl 6) Or (PJxB(B + I + 3)^ And $3F); I := I + 4;
    End
    Else
    Begin
      Cp := $FFFD; Inc(I);
    End;
    If Cp > $FFFF Then
    Begin
      Cp := Cp - $10000;
      JxSSet(P, K, $D800 + (Cp Shr 10)); Inc(K);
      JxSSet(P, K, $DC00 + (Cp And $3FF)); Inc(K);
    End
    Else
    Begin
      JxSSet(P, K, Cp); Inc(K);
    End;
  End;
  PJxL(P + 4)^ := K;
  ReadSrc := P;
End;


Procedure GetSystemTimeAsFileTime(P : LongInt); stdcall;
  external 'kernel32.dll' name 'GetSystemTimeAsFileTime';

Function HostNow : Double;
Var Ft : Array[0..1] Of LongInt; Lo : Double;
Begin
  GetSystemTimeAsFileTime(LongInt(@Ft[0]));
  Lo := Ft[0];
  If Lo < 0 Then Lo := Lo + 4294967296.0;
  HostNow := JxFloor((Ft[1] * 4294967296.0 + Lo) / 10000.0) - 11644473600000.0;
End;


{ --- modules de l'hote de test : fichiers --- }
Var HostMainUrl, HostMainSrc : LongInt;

Function HostDirOf(S : String) : String;
Var I : LongInt;
Begin
  I := Length(S);
  While (I > 0) And (S[I] <> '/') Do Dec(I);
  HostDirOf := Copy(S, 1, I);
End;

{ normalise a/./b et a/x/../b }
Function HostNormPath(S : String) : String;
Var Parts : Array[0..63] Of String; N, I, J : LongInt; P, R : String; Abs_ : Boolean;
Begin
  Abs_ := (Length(S) > 0) And (S[1] = '/');
  N := 0; P := '';
  For I := 1 To Length(S) + 1 Do
    If (I > Length(S)) Or (S[I] = '/') Then
    Begin
      If (P = '..') And (N > 0) And (Parts[N - 1] <> '..') Then Dec(N)
      Else If (P <> '.') And (P <> '') And (N < 64) Then
      Begin
        Parts[N] := P;
        Inc(N);
      End;
      P := '';
    End
    Else P := P + S[I];
  R := '';
  If Abs_ Then R := '/';
  For J := 0 To N - 1 Do
  Begin
    R := R + Parts[J];
    If J < N - 1 Then R := R + '/';
  End;
  HostNormPath := R;
End;

Function HostResolve(Base, Spec : LongInt) : LongInt;
Var S, B : String;
Begin
  S := JxPStr(Spec); B := JxPStr(Base);
  If (Copy(S, 1, 2) = './') Or (Copy(S, 1, 3) = '../') Then S := HostNormPath(HostDirOf(B) + S)
  Else If Copy(S, 1, 1) = '/' Then S := HostNormPath(S);
  HostResolve := JxStrP(S);
End;

Function HostFetch(Url : LongInt) : LongInt;
Var Src : LongInt;
Begin
  If (HostMainUrl <> 0) And JxStrEq(Url, HostMainUrl) Then
  Begin
    HostFetch := HostMainSrc;
    Exit;
  End;
  If JxSLen(Url) = 0 Then Src := 0 Else Src := ReadSrc(JxPStr(Url));
  If Src = 0 Then JxThrowType('Cannot find module ''' + JxPStr(Url) + '''');
  HostFetch := Src;
End;

{ $262 de test262 }
Procedure Nat262Detach(Argc, Argv : LongInt; Var This_, R : TJx);
Var V : TJx;
Begin
  V := JxArg(Argc, Argv, 0)^;
  If AbIsBuf(V) Then AbDetach(V.P) Else JxThrowType('not an ArrayBuffer');
End;

Procedure Nat262Gc(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxCollect;
End;

Procedure Nat262Eval(Argc, Argv : LongInt; Var This_, R : TJx);
Var S : LongInt;
Begin
  If JxToStr(JxArg(Argc, Argv, 0)^, S) Then JxRunScript(S, R);
End;

Procedure Host262;
Var O : LongInt; V : TJx;
Begin
  O := JxObjNew(JC_OBJECT, JxIntr[JI_OBJPROTO]);
  JxDefMethod(O, 'detachArrayBuffer', Nat262Detach, 1);
  JxDefMethod(O, 'gc', Nat262Gc, 0);
  JxDefMethod(O, 'evalScript', Nat262Eval, 1);
  JxObjV(V, JxGlobal);
  JxDefData(O, JxAtomP('global'), V, JP_WC);
  JxDefGlobal('$262', O);
End;

Var HostOutF : Text; HostToFile : Boolean;

Procedure HostOut(Const B : String; Nl : Boolean);
Begin
  If HostToFile Then
  Begin
    If Nl Then WriteLn(HostOutF, B) Else Write(HostOutF, B);
    Flush(HostOutF);
  End
  Else If Nl Then WriteLn(B) Else Write(B);
End;

Var HostTicks, HostMaxTicks : LongInt;

{ -ticks N : arret du script apres N appels du crochet (essais) }
Procedure HostTick;
Begin
  Inc(HostTicks);
  If (HostMaxTicks > 0) And (HostTicks >= HostMaxTicks) Then JxStopReq := True;
End;

Procedure HostPrint(S : LongInt);
Var I, C : LongInt; B : String;
Begin
  B := '';
  For I := 0 To JxSLen(S) - 1 Do
  Begin
    C := JxSCh(S, I);
    If C < 128 Then B := B + Chr(C)
    Else If C < $800 Then B := B + Chr($C0 Or (C Shr 6)) + Chr($80 Or (C And $3F))
    Else B := B + Chr($E0 Or (C Shr 12)) + Chr($80 Or ((C Shr 6) And $3F)) + Chr($80 Or (C And $3F));
    If Length(B) > 200 Then
    Begin
      HostOut(B, False);
      B := '';
    End;
  End;
  HostOut(B, True);
End;

Procedure HostDbg;
Var A, O, C, F : LongInt; V : TJx; Ok : Boolean;
Begin
  A := JxMemAlloc(65536);
  HostOut('memalloc ' + IStr(A), True);
  If A <> 0 Then
  Begin
    PJxL(A + 100)^ := 12345;
    HostOut('relu ' + IStr(PJxL(A + 100)^), True);
  End;
  HostOut('chtab ' + IStr(JxChTab) + ' reg0 ' + IStr(JxRegB[0]) + ' n ' + IStr(JxRegN[0]) + ' vs ' + IStr(JxVs), True);
  O := JxObjNew(JC_OBJECT, 0);
  HostOut('obj ' + IStr(O) + ' hdr ' + IStr(PJxL(O)^) + ' cls ' + IStr(PJxL(O + 4)^), True);
  Ok := JxCompile(JxStrP('1+2'), SC_SCRIPT, False, C);
  HostOut('compile ' + IStr(Ord(Ok)) + ' code ' + IStr(C), True);
  If Ok Then
  Begin
    HostOut(' bc ' + IStr(PJxL(C + JK_BC)^) + ' len ' + IStr(PJxL(C + JK_BCLEN)^) + ' hdr ' + IStr(PJxL(C)^), True);
    F := JxMakeFunction(C, 0, -1);
    HostOut('fn ' + IStr(F) + ' cls ' + IStr(PJxL(F + 4)^) + ' slot0 ' + IStr(JxSlot(F, 0)^.P) + ' k ' + IStr(JxSlot(F, 0)^.K), True);
    Ok := JxRunCode(C, V);
    HostOut('run ' + IStr(Ord(Ok)) + ' k ' + IStr(V.K), True);
  End;
End;


Var I, K, Src, Prog, S : LongInt; R, V : TJx; Mode, Fn, BasePath : String; IsMod, Dbg : Boolean;
BEGIN
  JxStackTop := JxGetSp + 128;
  asm push 639; fldcw word ptr [esp]; pop eax; end;
  JxEngineInit;
  JxPrintHook := HostPrint;
  JxNowHook := HostNow;
  Host262;
  Mode := ParamStr(1);
  If Mode = '-parse' Then
  Begin
    For I := 2 To ParamCount Do
    Begin
      Src := ReadSrc(ParamStr(I));
      Inc(JxNoGc);
      Prog := ParseProgram(Src, False, False, False, False, False, False, False);
      If Not LxErr Then ScAnalyze(Prog, SC_SCRIPT, (PJn(Prog)^.Op And FN_STRICT) <> 0);
      If LxErr Then WriteLn(ParamStr(I), ' ERR ', LxErrLine, ':', LxErrCol, ' ', LxErrMsg)
      Else WriteLn(ParamStr(I), ' OK');
      JnFreeAll;
      Dec(JxNoGc);
    End;
    Halt(0);
  End;
  { execution : jx [-module] fichier.js [-base chemin] }
  IsMod := False; Dbg := False; Fn := ''; BasePath := '';
  I := 1;
  While I <= ParamCount Do
  Begin
    If ParamStr(I) = '-module' Then IsMod := True
    Else If ParamStr(I) = '-base' Then
    Begin
      Inc(I);
      BasePath := ParamStr(I);
    End
    Else If ParamStr(I) = '-dbg' Then Dbg := True
    Else If ParamStr(I) = '-ticks' Then
    Begin
      Inc(I);
      Val(ParamStr(I), HostMaxTicks, K);
      JxTickHook := HostTick;
    End
    Else If ParamStr(I) = '-o' Then
    Begin
      Inc(I);
      Assign(HostOutF, ParamStr(I)); Rewrite(HostOutF);
      HostToFile := True;
    End
    Else Fn := ParamStr(I);
    Inc(I);
  End;
  Src := ReadSrc(Fn);
  If Src = 0 Then
  Begin
    HostOut('#ERR fichier introuvable', True);
    If HostToFile Then Close(HostOutF);
    Halt(1);
  End;
  If BasePath = '' Then BasePath := Fn;
  JxModResolveHook := HostResolve;
  JxModFetchHook := HostFetch;
  JxModBaseUrl := JxStrP(BasePath);
  JxScriptRef := JxModBaseUrl;
  JxRoot(LongInt(@HostMainSrc), 1, 1); JxRoot(LongInt(@HostMainUrl), 1, 1);
  JxRoot(LongInt(@JxScriptRef), 1, 1);
  If Dbg Then HostDbg;
  If IsMod Then
  Begin
    HostMainUrl := JxStrP(HostNormPath(BasePath)); HostMainSrc := Src;
    JxRunModule(HostMainUrl);
  End
  Else If JxRunScript(Src, R) Then JxRunJobs;
  If JxExc Then
  Begin
    V := JxExcV;
    JxExc := False;
    If (V.K = JX_OBJ) And JxToStr(V, S) Then HostPrint(JxConcat(JxStrP('#ERR '), S))
    Else If JxToStr(V, S) Then HostPrint(JxConcat(JxStrP('#ERR '), S))
    Else HostOut('#ERR ?', True);
    If HostToFile Then Close(HostOutF);
    Halt(1);
  End;
  HostOut('#OK', True);
  If HostToFile Then Close(HostOutF);
END.
