{ ==================================================================== }
{ Moteur Jx : objet Date                                                 }
{ ==================================================================== }

Type
  TJxNowHook = Function : Double;

Var
  JxNowHook : TJxNowHook;              { heure courante (ms depuis 1970, UTC) }
  JxTzOffset : LongInt;                { fuseau local : minutes a ajouter a UTC }
  JxTzName : String[63];               { nom du fuseau (facultatif) }

Const
  MS_DAY = 86400000.0;
  DT_DAYS = 'SunMonTueWedThuFriSat';
  DT_MONS = 'JanFebMarAprMayJunJulAugSepOctNovDec';

Function JxDefaultNow : Double;
Begin
  JxDefaultNow := 0;
End;

{ --- arithmetique du temps --- }
Function DtDay(T : Double) : Double;
Begin
  DtDay := JxFloor(T / MS_DAY);
End;

Function DtTimeInDay(T : Double) : Double;
Begin
  DtTimeInDay := T - DtDay(T) * MS_DAY;
End;

Function DtDayFromYear(Y : Double) : Double;
Begin
  DtDayFromYear := 365.0 * (Y - 1970) + JxFloor((Y - 1969) / 4) - JxFloor((Y - 1901) / 100) +
                   JxFloor((Y - 1601) / 400);
End;

Function DtIsLeap(Y : Double) : Boolean;
Var A, B, C : Double;
Begin
  A := Y - JxFloor(Y / 4) * 4; B := Y - JxFloor(Y / 100) * 100; C := Y - JxFloor(Y / 400) * 400;
  DtIsLeap := (A = 0) And ((B <> 0) Or (C = 0));
End;

Function DtYear(T : Double) : Double;
Var Y : Double;
Begin
  Y := JxFloor(DtDay(T) / 365.2425) + 1970;
  While DtDayFromYear(Y) * MS_DAY > T Do Y := Y - 1;
  While DtDayFromYear(Y + 1) * MS_DAY <= T Do Y := Y + 1;
  DtYear := Y;
End;

Function DtMonStart(M : LongInt; Leap : Boolean) : LongInt;
Const Cum : Array[0..12] Of LongInt = (0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334, 365);
Begin
  If Leap And (M >= 2) Then DtMonStart := Cum[M] + 1 Else DtMonStart := Cum[M];
End;

{ annee, mois (0-11), jour (1-31) }
Procedure DtYMD(T : Double; Var Y : Double; Var M, D : LongInt);
Var Dw : LongInt; Lp : Boolean;
Begin
  Y := DtYear(T);
  Dw := Trunc(DtDay(T) - DtDayFromYear(Y));
  Lp := DtIsLeap(Y);
  M := 0;
  While (M < 11) And (Dw >= DtMonStart(M + 1, Lp)) Do Inc(M);
  D := Dw - DtMonStart(M, Lp) + 1;
End;

Function DtWeekDay(T : Double) : LongInt;
Var D : Double;
Begin
  D := DtDay(T) + 4;
  DtWeekDay := Trunc(D - JxFloor(D / 7) * 7);
End;

Function DtHour(T : Double) : LongInt; Begin DtHour := Trunc(DtTimeInDay(T) / 3600000.0); End;
Function DtMin(T : Double) : LongInt; Begin DtMin := Trunc(DtTimeInDay(T) / 60000.0) Mod 60; End;
Function DtSec(T : Double) : LongInt; Begin DtSec := Trunc(DtTimeInDay(T) / 1000.0) Mod 60; End;
Function DtMs(T : Double) : LongInt;
Var X : Double;
Begin
  X := DtTimeInDay(T);
  DtMs := Trunc(X - JxFloor(X / 1000) * 1000);
End;

Function DtMakeTime(H, M, S, Ms : Double) : Double;
Begin
  If Not JxIsFinite(H) Or Not JxIsFinite(M) Or Not JxIsFinite(S) Or Not JxIsFinite(Ms) Then
    DtMakeTime := JxNaN
  Else
    DtMakeTime := JxTrunc(H) * 3600000.0 + JxTrunc(M) * 60000.0 + JxTrunc(S) * 1000.0 + JxTrunc(Ms);
End;

Function DtMakeDay(Y, M, D : Double) : Double;
Var Ym, Mn : Double;
Begin
  DtMakeDay := JxNaN;
  If Not JxIsFinite(Y) Or Not JxIsFinite(M) Or Not JxIsFinite(D) Then Exit;
  Y := JxTrunc(Y); M := JxTrunc(M); D := JxTrunc(D);
  Ym := Y + JxFloor(M / 12);
  If Abs(Ym) > 400000 Then Exit;
  Mn := M - JxFloor(M / 12) * 12;
  DtMakeDay := DtDayFromYear(Ym) + DtMonStart(Trunc(Mn), DtIsLeap(Ym)) + D - 1;
End;

Function DtMakeDate(Day, Tm : Double) : Double;
Var R : Double;
Begin
  If Not JxIsFinite(Day) Or Not JxIsFinite(Tm) Then
  Begin
    DtMakeDate := JxNaN;
    Exit;
  End;
  R := Day * MS_DAY + Tm;
  If Not JxIsFinite(R) Then R := JxNaN;
  DtMakeDate := R;
End;

Function DtClip(T : Double) : Double;
Begin
  If Not JxIsFinite(T) Or (Abs(T) > 8.64E15) Then DtClip := JxNaN
  Else DtClip := JxTrunc(T) + 0.0;
End;

Function DtLocal(T : Double) : Double; Begin DtLocal := T + JxTzOffset * 60000.0; End;
Function DtUTC(T : Double) : Double; Begin DtUTC := T - JxTzOffset * 60000.0; End;

Function DtNow : Double;
Begin
  DtNow := JxTrunc(JxNowHook());
End;

{ --- mise en forme --- }
Function DtPad(N, W : LongInt) : String;
Var S : String;
Begin
  Str(N, S);
  While Length(S) < W Do S := '0' + S;
  DtPad := S;
End;

Function DtYearStr(Y : Double) : String;
Begin
  If Y >= 0 Then DtYearStr := DtPad(Trunc(Y), 4) Else DtYearStr := '-' + DtPad(Trunc(-Y), 4);
End;

Function DtDateStr(T : Double) : String;
Var Y : Double; M, D : LongInt;
Begin
  DtYMD(T, Y, M, D);
  DtDateStr := Copy(DT_DAYS, DtWeekDay(T) * 3 + 1, 3) + ' ' + Copy(DT_MONS, M * 3 + 1, 3) + ' ' +
               DtPad(D, 2) + ' ' + DtYearStr(Y);
End;

Function DtTimeStr(T : Double) : String;
Begin
  DtTimeStr := DtPad(DtHour(T), 2) + ':' + DtPad(DtMin(T), 2) + ':' + DtPad(DtSec(T), 2) + ' GMT';
End;

Function DtTzStr : String;
Var S : String; O : LongInt;
Begin
  O := JxTzOffset;
  If O >= 0 Then S := '+' Else S := '-';
  O := Abs(O);
  S := S + DtPad(O Div 60, 2) + DtPad(O Mod 60, 2);
  If JxTzName <> '' Then S := S + ' (' + JxTzName + ')';
  DtTzStr := S;
End;

Function DtToString(Tv : Double) : String;
Var T : Double;
Begin
  If JxIsNaN(Tv) Then
  Begin
    DtToString := 'Invalid Date';
    Exit;
  End;
  T := DtLocal(Tv);
  DtToString := DtDateStr(T) + ' ' + DtTimeStr(T) + DtTzStr;
End;

Function DtUTCStr(Tv : Double) : String;
Var Y : Double; M, D : LongInt;
Begin
  If JxIsNaN(Tv) Then
  Begin
    DtUTCStr := 'Invalid Date';
    Exit;
  End;
  DtYMD(Tv, Y, M, D);
  DtUTCStr := Copy(DT_DAYS, DtWeekDay(Tv) * 3 + 1, 3) + ', ' + DtPad(D, 2) + ' ' +
              Copy(DT_MONS, M * 3 + 1, 3) + ' ' + DtYearStr(Y) + ' ' + DtTimeStr(Tv);
End;

Function DtISOStr(Tv : Double) : String;
Var Y : Double; M, D : LongInt; S : String;
Begin
  DtYMD(Tv, Y, M, D);
  If (Y >= 0) And (Y <= 9999) Then S := DtPad(Trunc(Y), 4)
  Else If Y < 0 Then S := '-' + DtPad(Trunc(-Y), 6)
  Else S := '+' + DtPad(Trunc(Y), 6);
  DtISOStr := S + '-' + DtPad(M + 1, 2) + '-' + DtPad(D, 2) + 'T' + DtPad(DtHour(Tv), 2) + ':' +
              DtPad(DtMin(Tv), 2) + ':' + DtPad(DtSec(Tv), 2) + '.' + DtPad(DtMs(Tv), 3) + 'Z';
End;

{ --- analyse --- }
Var DtP, DtL, DtS : LongInt;

Function DtCh(I : LongInt) : LongInt;
Begin
  If I < DtL Then DtCh := JxSCh(DtS, I) Else DtCh := -1;
End;

Function DtDigits(N : LongInt; Var V : Double) : Boolean;
Var I, C : LongInt;
Begin
  DtDigits := False;
  V := 0;
  For I := 0 To N - 1 Do
  Begin
    C := DtCh(DtP + I);
    If (C < 48) Or (C > 57) Then Exit;
    V := V * 10 + (C - 48);
  End;
  DtP := DtP + N;
  DtDigits := True;
End;

{ format ISO 8601 simplifie de la norme ; NaN si invalide }
Function DtParseISO(S : LongInt; Var R : Double) : Boolean;
Var Y, Mo, D, H, Mi, Sc, Ms, Th, Tm, F : Double; Sign, C, N : LongInt; DateOnly, HasTz : Boolean;
Begin
  DtParseISO := False;
  DtS := S; DtL := JxSLen(S); DtP := 0;
  Mo := 1; D := 1; H := 0; Mi := 0; Sc := 0; Ms := 0; Th := 0; Tm := 0;
  C := DtCh(0);
  If (C = 43) Or (C = 45) Then
  Begin
    If C = 45 Then Sign := -1 Else Sign := 1;
    Inc(DtP);
    If Not DtDigits(6, Y) Then Exit;
    If (Sign = -1) And (Y = 0) Then Exit;
    Y := Y * Sign;
  End
  Else If Not DtDigits(4, Y) Then Exit;
  If DtCh(DtP) = 45 Then
  Begin
    Inc(DtP);
    If Not DtDigits(2, Mo) Then Exit;
    If DtCh(DtP) = 45 Then
    Begin
      Inc(DtP);
      If Not DtDigits(2, D) Then Exit;
    End;
  End;
  DateOnly := True; HasTz := False;
  If DtCh(DtP) = 84 Then
  Begin
    DateOnly := False;
    Inc(DtP);
    If Not DtDigits(2, H) Then Exit;
    If DtCh(DtP) <> 58 Then Exit;
    Inc(DtP);
    If Not DtDigits(2, Mi) Then Exit;
    If DtCh(DtP) = 58 Then
    Begin
      Inc(DtP);
      If Not DtDigits(2, Sc) Then Exit;
      If DtCh(DtP) = 46 Then
      Begin
        Inc(DtP);
        N := 0; F := 100;
        While (DtCh(DtP) >= 48) And (DtCh(DtP) <= 57) Do
        Begin
          Ms := Ms + (DtCh(DtP) - 48) * F;
          F := F / 10;
          Inc(DtP); Inc(N);
        End;
        If N = 0 Then Exit;
        Ms := JxFloor(Ms);
      End;
    End;
    C := DtCh(DtP);
    If C = 90 Then
    Begin
      Inc(DtP);
      HasTz := True;
    End
    Else If (C = 43) Or (C = 45) Then
    Begin
      Inc(DtP);
      If Not DtDigits(2, Th) Then Exit;
      If DtCh(DtP) <> 58 Then Exit;
      Inc(DtP);
      If Not DtDigits(2, Tm) Then Exit;
      If (Th > 23) Or (Tm > 59) Then Exit;
      If C = 45 Then
      Begin
        Th := -Th; Tm := -Tm;
      End;
      HasTz := True;
    End;
  End;
  If DtP <> DtL Then Exit;
  If (Mo < 1) Or (Mo > 12) Or (D < 1) Or (H > 24) Or (Mi > 59) Or (Sc > 59) Then
  Begin
    R := JxNaN;
    DtParseISO := True;
    Exit;
  End;
  If (H = 24) And ((Mi <> 0) Or (Sc <> 0) Or (Ms <> 0)) Then
  Begin
    R := JxNaN;
    DtParseISO := True;
    Exit;
  End;
  If D > DtMonStart(Trunc(Mo), DtIsLeap(Y)) - DtMonStart(Trunc(Mo) - 1, DtIsLeap(Y)) Then
  Begin
    R := JxNaN;
    DtParseISO := True;
    Exit;
  End;
  R := DtMakeDate(DtMakeDay(Y, Mo - 1, D), DtMakeTime(H, Mi, Sc, Ms));
  If HasTz Then R := R - (Th * 60 + Tm) * 60000.0
  Else If Not DateOnly Then R := DtUTC(R);
  R := DtClip(R);
  DtParseISO := True;
End;

{ formats libres : "Tue Feb 01 2022 10:00:00 GMT+0100", "1 Jan 2000", "1/2/2000 3:04 PM" }
Function DtParseLoose(S : LongInt) : Double;
Var C, I, NNum, Mon, Tz, K : LongInt; Num : Array[0..7] Of Double; Neg : Array[0..7] Of Boolean;
    W : String; V, H, Mi, Sc, Y, D, Mo : Double; HasTime, HasTz, Pm, Am, Slash, Bad : Boolean;
    TmN : LongInt;
Begin
  DtParseLoose := JxNaN;
  DtS := S; DtL := JxSLen(S); DtP := 0;
  NNum := 0; Mon := -1; HasTime := False; HasTz := False; Tz := 0; Pm := False; Am := False;
  H := 0; Mi := 0; Sc := 0; Slash := False; Bad := False;
  While DtP < DtL Do
  Begin
    C := DtCh(DtP);
    If C = 40 Then
    Begin
      K := 1; Inc(DtP);
      While (DtP < DtL) And (K > 0) Do
      Begin
        If DtCh(DtP) = 40 Then Inc(K) Else If DtCh(DtP) = 41 Then Dec(K);
        Inc(DtP);
      End;
      Continue;
    End;
    If ((C >= 65) And (C <= 90)) Or ((C >= 97) And (C <= 122)) Then
    Begin
      W := '';
      While ((DtCh(DtP) >= 65) And (DtCh(DtP) <= 90)) Or ((DtCh(DtP) >= 97) And (DtCh(DtP) <= 122)) Do
      Begin
        W := W + UpCase(Chr(DtCh(DtP)));
        Inc(DtP);
      End;
      If (W = 'AM') Then Am := True
      Else If (W = 'PM') Then Pm := True
      Else If (W = 'Z') Or (W = 'GMT') Or (W = 'UTC') Or (W = 'UT') Then HasTz := True
      Else If (W = 'T') Then
      Else If Length(W) >= 3 Then
      Begin
        K := Pos(Copy(W, 1, 3), 'JANFEBMARAPRMAYJUNJULAUGSEPOCTNOVDEC');
        If (K > 0) And ((K - 1) Mod 3 = 0) Then Mon := (K - 1) Div 3
        Else If Pos(Copy(W, 1, 3), 'SUNMONTUEWEDTHUFRISAT') = 0 Then
        Begin
          If (W = 'EST') Or (W = 'EDT') Or (W = 'CST') Or (W = 'CDT') Or (W = 'MST') Or (W = 'MDT') Or
             (W = 'PST') Or (W = 'PDT') Then
          Begin
            HasTz := True;
            If W = 'EST' Then Tz := -300 Else If W = 'EDT' Then Tz := -240
            Else If W = 'CST' Then Tz := -360 Else If W = 'CDT' Then Tz := -300
            Else If W = 'MST' Then Tz := -420 Else If W = 'MDT' Then Tz := -360
            Else If W = 'PST' Then Tz := -480 Else Tz := -420;
          End
          Else Bad := True;
        End;
      End
      Else Bad := True;
      Continue;
    End;
    If ((C = 43) Or (C = 45)) And HasTz And (DtCh(DtP + 1) >= 48) And (DtCh(DtP + 1) <= 57) Then
    Begin
      Inc(DtP);
      V := 0; K := 0;
      While (DtCh(DtP) >= 48) And (DtCh(DtP) <= 57) Do
      Begin
        V := V * 10 + DtCh(DtP) - 48;
        Inc(DtP); Inc(K);
      End;
      If DtCh(DtP) = 58 Then
      Begin
        Inc(DtP);
        V := V * 100;
        While (DtCh(DtP) >= 48) And (DtCh(DtP) <= 57) Do
        Begin
          V := V + 0; Inc(DtP);
        End;
      End
      Else If K <= 2 Then V := V * 100;
      Tz := Trunc(V) Div 100 * 60 + Trunc(V) Mod 100;
      If C = 45 Then Tz := -Tz;
      Continue;
    End;
    If (C >= 48) And (C <= 57) Or ((C = 45) And (DtCh(DtP + 1) >= 48) And (DtCh(DtP + 1) <= 57) And (Mon >= 0)) Then
    Begin
      Neg[NNum And 7] := C = 45;
      If C = 45 Then Inc(DtP);
      V := 0;
      While (DtCh(DtP) >= 48) And (DtCh(DtP) <= 57) Do
      Begin
        V := V * 10 + DtCh(DtP) - 48;
        Inc(DtP);
      End;
      If DtCh(DtP) = 58 Then
      Begin
        { heure hh:mm[:ss[.mmm]] }
        HasTime := True; H := V; TmN := 0;
        Inc(DtP); Mi := 0;
        While (DtCh(DtP) >= 48) And (DtCh(DtP) <= 57) Do
        Begin
          Mi := Mi * 10 + DtCh(DtP) - 48;
          Inc(DtP);
        End;
        If DtCh(DtP) = 58 Then
        Begin
          Inc(DtP); Sc := 0;
          While (DtCh(DtP) >= 48) And (DtCh(DtP) <= 57) Do
          Begin
            Sc := Sc * 10 + DtCh(DtP) - 48;
            Inc(DtP);
          End;
          If DtCh(DtP) = 46 Then
          Begin
            Inc(DtP);
            While (DtCh(DtP) >= 48) And (DtCh(DtP) <= 57) Do Inc(DtP);
          End;
        End;
        Continue;
      End;
      If DtCh(DtP) = 47 Then Slash := True;
      If NNum < 8 Then
      Begin
        Num[NNum] := V;
        If Neg[NNum] Then Num[NNum] := -V;
      End;
      Inc(NNum);
      Continue;
    End;
    Inc(DtP);
  End;
  If Bad Or (NNum > 3) Then Exit;
  Y := JxNaN; D := 1; Mo := Mon;
  If Mon >= 0 Then
  Begin
    If NNum = 2 Then
    Begin
      If (Num[0] <= 31) And (Num[0] >= 1) Then
      Begin
        D := Num[0]; Y := Num[1];
      End
      Else
      Begin
        Y := Num[0]; D := Num[1];
      End;
    End
    Else If NNum = 1 Then Y := Num[0]
    Else Exit;
  End
  Else
  Begin
    If NNum <> 3 Then Exit;
    If Num[0] > 31 Then
    Begin
      Y := Num[0]; Mo := Num[1] - 1; D := Num[2];
    End
    Else
    Begin
      Mo := Num[0] - 1; D := Num[1]; Y := Num[2];
    End;
  End;
  If (Y >= 0) And (Y < 50) And Not Slash Then Y := Y + 2000
  Else If (Y >= 0) And (Y < 100) Then
  Begin
    If Y < 50 Then Y := Y + 2000 Else Y := Y + 1900;
  End;
  If Pm And (H < 12) Then H := H + 12;
  If Am And (H = 12) Then H := 0;
  If (Mo < 0) Or (Mo > 11) Or (D < 1) Or (D > 31) Or (H > 24) Or (Mi > 59) Or (Sc > 59) Then Exit;
  V := DtMakeDate(DtMakeDay(Y, Mo, D), DtMakeTime(H, Mi, Sc, 0));
  If HasTz Then V := V - Tz * 60000.0 Else V := DtUTC(V);
  DtParseLoose := DtClip(V);
End;

Function DtParse(S : LongInt) : Double;
Var R : Double; A, B : LongInt;
Begin
  { espaces autour }
  A := 0; B := JxSLen(S);
  While (A < B) And JxIsWs(JxSCh(S, A)) Do Inc(A);
  While (B > A) And JxIsWs(JxSCh(S, B - 1)) Do Dec(B);
  If (A > 0) Or (B < JxSLen(S)) Then S := JxSubStr(S, A, B - A);
  If DtParseISO(S, R) Then DtParse := R Else DtParse := DtParseLoose(S);
End;

{ --- objets --- }
Function JxThisDate(Var T : TJx; Var D : Double) : Boolean;
Begin
  JxThisDate := (T.K = JX_OBJ) And (JxCls(T.P) = JC_DATE);
  If (T.K = JX_OBJ) And (JxCls(T.P) = JC_DATE) Then D := JxSlot(T.P, 0)^.N
  Else JxThrowType('this is not a Date object.');
End;

Function JxArgD(Argc, Argv, I : LongInt; Var D : Double) : Boolean;
Begin
  JxArgD := JxToNum(JxArg(Argc, Argv, I)^, D);
End;

{ composantes Date(y, m, ...) ; Local : conversion du temps local }
Function DtFromParts(Argc, Argv : LongInt; Var R : Double) : Boolean;
Var V : Array[0..6] Of Double; I : LongInt; Yi : Double;
Begin
  DtFromParts := False;
  V[0] := JxNaN; V[1] := 0; V[2] := 1; V[3] := 0; V[4] := 0; V[5] := 0; V[6] := 0;
  For I := 0 To 6 Do
    If I < Argc Then
      If Not JxToNum(PJx(Argv + I * 16)^, V[I]) Then Exit;
  If Not JxIsNaN(V[0]) Then
  Begin
    Yi := JxTrunc(V[0]);
    If (Yi >= 0) And (Yi <= 99) Then V[0] := 1900 + Yi;
  End;
  R := DtMakeDate(DtMakeDay(V[0], V[1], V[2]), DtMakeTime(V[3], V[4], V[5], V[6]));
  DtFromParts := True;
End;

Procedure NatDateCtor(Argc, Argv : LongInt; Var This_, R : TJx);
Var Tv : Double; V, P : TJx; O : LongInt;
Begin
  If JxNewTgt.K = JX_UNDEF Then
  Begin
    JxStrV(R, JxStrP(DtToString(DtNow)));
    Exit;
  End;
  If Argc = 0 Then Tv := DtNow
  Else If Argc = 1 Then
  Begin
    V := JxArg(Argc, Argv, 0)^;
    If (V.K = JX_OBJ) And (JxCls(V.P) = JC_DATE) Then Tv := JxSlot(V.P, 0)^.N
    Else
    Begin
      If Not JxToPrim(V, 0, P) Then Exit;
      If P.K = JX_STR Then Tv := DtParse(P.P)
      Else If Not JxToNum(P, Tv) Then Exit;
    End;
    Tv := DtClip(Tv);
  End
  Else
  Begin
    If Not DtFromParts(Argc, Argv, Tv) Then Exit;
    Tv := DtClip(DtUTC(Tv));
  End;
  O := JxCreateFromCtor(JxNewTgt, JC_DATE, JI_DATEPROTO);
  If JxExc Then Exit;
  JxNum(JxSlot(O, 0)^, Tv);
  JxObjV(R, O);
End;

Procedure NatDateNow(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxNum(R, DtNow);
End;

Procedure NatDateParse(Argc, Argv : LongInt; Var This_, R : TJx);
Var S : LongInt;
Begin
  If JxToStr(JxArg(Argc, Argv, 0)^, S) Then JxNum(R, DtParse(S));
End;

Procedure NatDateUTC(Argc, Argv : LongInt; Var This_, R : TJx);
Var Tv : Double;
Begin
  If DtFromParts(Argc, Argv, Tv) Then JxNum(R, DtClip(Tv));
End;

{ accesseurs : Kind 0 annee, 1 mois, 2 jour, 3 jour semaine, 4 h, 5 min, 6 s, 7 ms }
Procedure JxDateGet(Var This_, R : TJx; Kind : LongInt; Utc : Boolean);
Var T, Y : Double; M, D : LongInt;
Begin
  If Not JxThisDate(This_, T) Then Exit;
  If JxIsNaN(T) Then
  Begin
    JxNum(R, T);
    Exit;
  End;
  If Not Utc Then T := DtLocal(T);
  Case Kind Of
    0, 1, 2 :
      Begin
        DtYMD(T, Y, M, D);
        If Kind = 0 Then JxNum(R, Y) Else If Kind = 1 Then JxNum(R, M) Else JxNum(R, D);
      End;
    3 : JxNum(R, DtWeekDay(T));
    4 : JxNum(R, DtHour(T));
    5 : JxNum(R, DtMin(T));
    6 : JxNum(R, DtSec(T));
    7 : JxNum(R, DtMs(T));
  End;
End;

Procedure NatDtGetFullYear(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateGet(This_, R, 0, False); End;
Procedure NatDtGetMonth(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateGet(This_, R, 1, False); End;
Procedure NatDtGetDate(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateGet(This_, R, 2, False); End;
Procedure NatDtGetDay(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateGet(This_, R, 3, False); End;
Procedure NatDtGetHours(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateGet(This_, R, 4, False); End;
Procedure NatDtGetMinutes(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateGet(This_, R, 5, False); End;
Procedure NatDtGetSeconds(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateGet(This_, R, 6, False); End;
Procedure NatDtGetMs(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateGet(This_, R, 7, False); End;
Procedure NatDtGetUFullYear(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateGet(This_, R, 0, True); End;
Procedure NatDtGetUMonth(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateGet(This_, R, 1, True); End;
Procedure NatDtGetUDate(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateGet(This_, R, 2, True); End;
Procedure NatDtGetUDay(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateGet(This_, R, 3, True); End;
Procedure NatDtGetUHours(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateGet(This_, R, 4, True); End;
Procedure NatDtGetUMinutes(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateGet(This_, R, 5, True); End;
Procedure NatDtGetUSeconds(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateGet(This_, R, 6, True); End;
Procedure NatDtGetUMs(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateGet(This_, R, 7, True); End;

Procedure NatDtGetTime(Argc, Argv : LongInt; Var This_, R : TJx);
Var T : Double;
Begin
  If JxThisDate(This_, T) Then JxNum(R, T);
End;

Procedure NatDtGetTzo(Argc, Argv : LongInt; Var This_, R : TJx);
Var T : Double;
Begin
  If Not JxThisDate(This_, T) Then Exit;
  If JxIsNaN(T) Then JxNum(R, T) Else JxNum(R, -JxTzOffset);
End;

Procedure NatDtGetYear(Argc, Argv : LongInt; Var This_, R : TJx);
Var T : Double;
Begin
  If Not JxThisDate(This_, T) Then Exit;
  If JxIsNaN(T) Then JxNum(R, T) Else JxNum(R, DtYear(DtLocal(T)) - 1900);
End;

{ modificateurs : Kind 0 ms, 1 s, 2 min, 3 h, 4 jour, 5 mois, 6 annee }
Procedure JxDateSet(Argc, Argv : LongInt; Var This_, R : TJx; Kind : LongInt; Utc : Boolean);
Const NArg : Array[0..6] Of LongInt = (1, 2, 3, 4, 1, 2, 3);
Var T, U, Y : Double; A : Array[0..3] Of Double; Has : Array[0..3] Of Boolean; I, M, D : LongInt;
    P : Array[0..6] Of Double; First : LongInt;
Begin
  If Not JxThisDate(This_, T) Then Exit;
  For I := 0 To NArg[Kind] - 1 Do
  Begin
    Has[I] := (I = 0) Or (I < Argc);
    If Has[I] Then
      If Not JxArgD(Argc, Argv, I, A[I]) Then Exit;
  End;
  If JxIsNaN(T) Then
  Begin
    If Kind <> 6 Then
    Begin
      JxNum(R, T);
      Exit;
    End;
    T := 0;
  End
  Else If Not Utc Then T := DtLocal(T);
  DtYMD(T, Y, M, D);
  P[0] := Y; P[1] := M; P[2] := D; P[3] := DtHour(T); P[4] := DtMin(T); P[5] := DtSec(T); P[6] := DtMs(T);
  Case Kind Of
    0 : First := 6;
    1 : First := 5;
    2 : First := 4;
    3 : First := 3;
    4 : First := 2;
    5 : First := 1;
  Else
    First := 0;
  End;
  For I := 0 To NArg[Kind] - 1 Do
    If Has[I] Then P[First + I] := A[I];
  U := DtMakeDate(DtMakeDay(P[0], P[1], P[2]), DtMakeTime(P[3], P[4], P[5], P[6]));
  If Not Utc Then U := DtUTC(U);
  U := DtClip(U);
  JxNum(JxSlot(This_.P, 0)^, U);
  JxNum(R, U);
End;

Procedure NatDtSetMs(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateSet(Argc, Argv, This_, R, 0, False); End;
Procedure NatDtSetSeconds(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateSet(Argc, Argv, This_, R, 1, False); End;
Procedure NatDtSetMinutes(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateSet(Argc, Argv, This_, R, 2, False); End;
Procedure NatDtSetHours(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateSet(Argc, Argv, This_, R, 3, False); End;
Procedure NatDtSetDate(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateSet(Argc, Argv, This_, R, 4, False); End;
Procedure NatDtSetMonth(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateSet(Argc, Argv, This_, R, 5, False); End;
Procedure NatDtSetFullYear(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateSet(Argc, Argv, This_, R, 6, False); End;
Procedure NatDtSetUMs(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateSet(Argc, Argv, This_, R, 0, True); End;
Procedure NatDtSetUSeconds(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateSet(Argc, Argv, This_, R, 1, True); End;
Procedure NatDtSetUMinutes(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateSet(Argc, Argv, This_, R, 2, True); End;
Procedure NatDtSetUHours(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateSet(Argc, Argv, This_, R, 3, True); End;
Procedure NatDtSetUDate(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateSet(Argc, Argv, This_, R, 4, True); End;
Procedure NatDtSetUMonth(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateSet(Argc, Argv, This_, R, 5, True); End;
Procedure NatDtSetUFullYear(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateSet(Argc, Argv, This_, R, 6, True); End;

Procedure NatDtSetTime(Argc, Argv : LongInt; Var This_, R : TJx);
Var T, V : Double;
Begin
  If Not JxThisDate(This_, T) Then Exit;
  If Not JxArgD(Argc, Argv, 0, V) Then Exit;
  V := DtClip(V);
  JxNum(JxSlot(This_.P, 0)^, V);
  JxNum(R, V);
End;

Procedure NatDtSetYear(Argc, Argv : LongInt; Var This_, R : TJx);
Var T, Y, Yi, U, Yy : Double; M, D : LongInt;
Begin
  If Not JxThisDate(This_, T) Then Exit;
  If Not JxArgD(Argc, Argv, 0, Y) Then Exit;
  If JxIsNaN(T) Then T := 0 Else T := DtLocal(T);
  If JxIsNaN(Y) Then
  Begin
    JxNum(JxSlot(This_.P, 0)^, Y);
    JxNum(R, Y);
    Exit;
  End;
  Yi := JxTrunc(Y);
  If (Yi >= 0) And (Yi <= 99) Then Yi := 1900 + Yi;
  DtYMD(T, Yy, M, D);
  U := DtClip(DtUTC(DtMakeDate(DtMakeDay(Yi, M, D), DtTimeInDay(T))));
  JxNum(JxSlot(This_.P, 0)^, U);
  JxNum(R, U);
End;

{ chaines }
Procedure NatDtToString(Argc, Argv : LongInt; Var This_, R : TJx);
Var T : Double;
Begin
  If JxThisDate(This_, T) Then JxStrV(R, JxStrP(DtToString(T)));
End;

Procedure NatDtToDateString(Argc, Argv : LongInt; Var This_, R : TJx);
Var T : Double;
Begin
  If Not JxThisDate(This_, T) Then Exit;
  If JxIsNaN(T) Then JxStrV(R, JxStrP('Invalid Date'))
  Else JxStrV(R, JxStrP(DtDateStr(DtLocal(T))));
End;

Procedure NatDtToTimeString(Argc, Argv : LongInt; Var This_, R : TJx);
Var T : Double;
Begin
  If Not JxThisDate(This_, T) Then Exit;
  If JxIsNaN(T) Then JxStrV(R, JxStrP('Invalid Date'))
  Else JxStrV(R, JxStrP(DtTimeStr(DtLocal(T)) + DtTzStr));
End;

Procedure NatDtToUTCString(Argc, Argv : LongInt; Var This_, R : TJx);
Var T : Double;
Begin
  If JxThisDate(This_, T) Then JxStrV(R, JxStrP(DtUTCStr(T)));
End;

Procedure NatDtToISOString(Argc, Argv : LongInt; Var This_, R : TJx);
Var T : Double;
Begin
  If Not JxThisDate(This_, T) Then Exit;
  If JxIsNaN(T) Then
  Begin
    JxThrowRange('Invalid time value');
    Exit;
  End;
  JxStrV(R, JxStrP(DtISOStr(T)));
End;

{ format local (en-US) : 11/28/2026, 5:48:00 PM }
Function DtLocaleDate(T : Double) : String;
Var Y : Double; M, D : LongInt; S : String;
Begin
  DtYMD(T, Y, M, D);
  Str(M + 1, S);
  DtLocaleDate := S + '/' + DtPad(D, 1) + '/' + DtYearStr(Y);
End;

Function DtLocaleTime(T : Double) : String;
Var H : LongInt; S : String;
Begin
  H := DtHour(T);
  If H >= 12 Then S := ' PM' Else S := ' AM';
  H := H Mod 12;
  If H = 0 Then H := 12;
  DtLocaleTime := DtPad(H, 1) + ':' + DtPad(DtMin(T), 2) + ':' + DtPad(DtSec(T), 2) + S;
End;

Procedure JxDateLocale(Var This_, R : TJx; Kind : LongInt);
Var T : Double;
Begin
  If Not JxThisDate(This_, T) Then Exit;
  If JxIsNaN(T) Then
  Begin
    JxStrV(R, JxStrP('Invalid Date'));
    Exit;
  End;
  T := DtLocal(T);
  Case Kind Of
    0 : JxStrV(R, JxStrP(DtLocaleDate(T) + ', ' + DtLocaleTime(T)));
    1 : JxStrV(R, JxStrP(DtLocaleDate(T)));
  Else
    JxStrV(R, JxStrP(DtLocaleTime(T)));
  End;
End;

Procedure NatDtToLocaleString(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateLocale(This_, R, 0); End;
Procedure NatDtToLocaleDate(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateLocale(This_, R, 1); End;
Procedure NatDtToLocaleTime(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDateLocale(This_, R, 2); End;

Procedure NatDtValueOf(Argc, Argv : LongInt; Var This_, R : TJx);
Var T : Double;
Begin
  If JxThisDate(This_, T) Then JxNum(R, T);
End;

Procedure NatDtToJSON(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : LongInt; V, Tv : TJx;
Begin
  If Not JxToObj(This_, O) Then Exit;
  JxObjV(V, O);
  If Not JxToPrim(V, 1, Tv) Then Exit;
  If (Tv.K = JX_NUM) And Not JxIsFinite(Tv.N) Then
  Begin
    JxNull(R);
    Exit;
  End;
  JxInvoke(V, JxAtomP('toISOString'), 0, 0, R);
End;

Procedure NatDtToPrim(Argc, Argv : LongInt; Var This_, R : TJx);
Var H : TJx; Hs, K, Pass : LongInt; S : String; F : TJx; Hint : LongInt;
Begin
  If This_.K <> JX_OBJ Then
  Begin
    JxThrowType('Date.prototype[Symbol.toPrimitive] called on non-object');
    Exit;
  End;
  H := JxArg(Argc, Argv, 0)^;
  Hint := -1;
  If H.K = JX_STR Then
  Begin
    S := JxPStr(H.P);
    If (S = 'string') Or (S = 'default') Then Hint := 2 Else If S = 'number' Then Hint := 1;
  End;
  If Hint < 0 Then
  Begin
    JxThrowType('Invalid hint');
    Exit;
  End;
  For Pass := 0 To 1 Do
  Begin
    If (Hint = 2) = (Pass = 0) Then K := JxAt[A_TOSTRING] Else K := JxAt[A_VALUEOF];
    If Not JxGetVV(This_, K, F) Then Exit;
    If JxIsCallable(F) Then
    Begin
      If Not JxCallFn(F, This_, 0, 0, R) Then Exit;
      If R.K <> JX_OBJ Then Exit;
    End;
  End;
  JxThrowType('Cannot convert object to primitive value');
End;

Procedure JxInitDate;
Var P, F, G : LongInt; V : TJx;
Begin
  If @JxNowHook = Nil Then JxNowHook := JxDefaultNow;
  P := JxObjNew(JC_OBJECT, JxIntr[JI_OBJPROTO]);
  JxIntr[JI_DATEPROTO] := P;
  F := JxMakeCtor('Date', NatDateCtor, 7, P);
  JxIntr[JI_DATECTOR] := F;
  JxDefGlobal('Date', F);
  JxDefMethod(F, 'now', NatDateNow, 0);
  JxDefMethod(F, 'parse', NatDateParse, 1);
  JxDefMethod(F, 'UTC', NatDateUTC, 7);
  JxDefMethod(P, 'getDate', NatDtGetDate, 0);
  JxDefMethod(P, 'getDay', NatDtGetDay, 0);
  JxDefMethod(P, 'getFullYear', NatDtGetFullYear, 0);
  JxDefMethod(P, 'getHours', NatDtGetHours, 0);
  JxDefMethod(P, 'getMilliseconds', NatDtGetMs, 0);
  JxDefMethod(P, 'getMinutes', NatDtGetMinutes, 0);
  JxDefMethod(P, 'getMonth', NatDtGetMonth, 0);
  JxDefMethod(P, 'getSeconds', NatDtGetSeconds, 0);
  JxDefMethod(P, 'getTime', NatDtGetTime, 0);
  JxDefMethod(P, 'getTimezoneOffset', NatDtGetTzo, 0);
  JxDefMethod(P, 'getUTCDate', NatDtGetUDate, 0);
  JxDefMethod(P, 'getUTCDay', NatDtGetUDay, 0);
  JxDefMethod(P, 'getUTCFullYear', NatDtGetUFullYear, 0);
  JxDefMethod(P, 'getUTCHours', NatDtGetUHours, 0);
  JxDefMethod(P, 'getUTCMilliseconds', NatDtGetUMs, 0);
  JxDefMethod(P, 'getUTCMinutes', NatDtGetUMinutes, 0);
  JxDefMethod(P, 'getUTCMonth', NatDtGetUMonth, 0);
  JxDefMethod(P, 'getUTCSeconds', NatDtGetUSeconds, 0);
  JxDefMethod(P, 'getYear', NatDtGetYear, 0);
  JxDefMethod(P, 'setDate', NatDtSetDate, 1);
  JxDefMethod(P, 'setFullYear', NatDtSetFullYear, 3);
  JxDefMethod(P, 'setHours', NatDtSetHours, 4);
  JxDefMethod(P, 'setMilliseconds', NatDtSetMs, 1);
  JxDefMethod(P, 'setMinutes', NatDtSetMinutes, 3);
  JxDefMethod(P, 'setMonth', NatDtSetMonth, 2);
  JxDefMethod(P, 'setSeconds', NatDtSetSeconds, 2);
  JxDefMethod(P, 'setTime', NatDtSetTime, 1);
  JxDefMethod(P, 'setUTCDate', NatDtSetUDate, 1);
  JxDefMethod(P, 'setUTCFullYear', NatDtSetUFullYear, 3);
  JxDefMethod(P, 'setUTCHours', NatDtSetUHours, 4);
  JxDefMethod(P, 'setUTCMilliseconds', NatDtSetUMs, 1);
  JxDefMethod(P, 'setUTCMinutes', NatDtSetUMinutes, 3);
  JxDefMethod(P, 'setUTCMonth', NatDtSetUMonth, 2);
  JxDefMethod(P, 'setUTCSeconds', NatDtSetUSeconds, 2);
  JxDefMethod(P, 'setYear', NatDtSetYear, 1);
  JxDefMethod(P, 'toDateString', NatDtToDateString, 0);
  JxDefMethod(P, 'toISOString', NatDtToISOString, 0);
  JxDefMethod(P, 'toJSON', NatDtToJSON, 1);
  JxDefMethod(P, 'toLocaleDateString', NatDtToLocaleDate, 0);
  JxDefMethod(P, 'toLocaleString', NatDtToLocaleString, 0);
  JxDefMethod(P, 'toLocaleTimeString', NatDtToLocaleTime, 0);
  JxDefMethod(P, 'toString', NatDtToString, 0);
  JxDefMethod(P, 'toTimeString', NatDtToTimeString, 0);
  G := JxDefMethod(P, 'toUTCString', NatDtToUTCString, 0);
  JxObjV(V, G);
  JxDefData(P, JxAtomP('toGMTString'), V, JP_WC);
  JxDefMethod(P, 'valueOf', NatDtValueOf, 0);
  G := JxDefMethodS(P, JxWks[JW_TOPRIMITIVE], NatDtToPrim, 1);
  JxObjV(V, G);
  JxDefData(P, JxWks[JW_TOPRIMITIVE], V, JP_C);
End;
