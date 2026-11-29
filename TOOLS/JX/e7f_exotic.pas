{ ==================================================================== }
{ Moteur Jx : objets exotiques (String, arguments lies ; Proxy et       }
{ tableaux types par renvoi)                                            }
{ ==================================================================== }

Function JxPxGetOwn(O, K : LongInt; Var D : TJxDesc) : Boolean; Forward;
Function JxPxDefine(O, K : LongInt; Var D : TJxDesc) : Boolean; Forward;
Function JxPxHas(O, K : LongInt) : Boolean; Forward;
Function JxPxGet(O, K : LongInt; Var Recv, R : TJx) : Boolean; Forward;
Function JxPxSet(O, K : LongInt; Var V, Recv : TJx) : Boolean; Forward;
Function JxPxDelete(O, K : LongInt) : Boolean; Forward;
Function JxPxKeys(O : LongInt) : LongInt; Forward;
Function JxTaGetOwn(O, K : LongInt; Var D : TJxDesc; Var Handled : Boolean) : Boolean; Forward;
Function JxTaDefine(O, K : LongInt; Var D : TJxDesc; Var Handled : Boolean) : Boolean; Forward;
Function JxTaHas(O, K : LongInt; Var Handled : Boolean) : Boolean; Forward;
Function JxTaGet(O, K : LongInt; Var R : TJx; Var Handled : Boolean) : Boolean; Forward;
Function JxTaSet(O, K : LongInt; Var V, Recv : TJx; Var Handled : Boolean) : Boolean; Forward;
Function JxTaDelete(O, K : LongInt; Var Handled : Boolean) : Boolean; Forward;
Function JxTaKeys(O : LongInt) : LongInt; Forward;
Function JxNsGetOwn(O, K : LongInt; Var D : TJxDesc; Var Handled : Boolean) : Boolean; Forward;
Function JxNsDefine(O, K : LongInt; Var D : TJxDesc; Var Handled : Boolean) : Boolean; Forward;
Function JxNsHas(O, K : LongInt; Var Handled : Boolean) : Boolean; Forward;
Function JxNsGet(O, K : LongInt; Var R : TJx; Var Handled : Boolean) : Boolean; Forward;
Function JxNsSet(O, K : LongInt; Var V, Recv : TJx; Var Handled : Boolean) : Boolean; Forward;
Function JxNsDelete(O, K : LongInt; Var Handled : Boolean) : Boolean; Forward;
Function JxNsKeys(O : LongInt) : LongInt; Forward;
Function JxHostGet(O, K : LongInt; Var R : TJx; Var Handled : Boolean) : Boolean; Forward;
Function JxHostSet(O, K : LongInt; Var V : TJx; Var Handled : Boolean) : Boolean; Forward;

{ --- String --- }
Function JxStrObjIdx(O, K : LongInt) : LongInt;
Var I : LongInt;
Begin
  JxStrObjIdx := -1;
  If JxIsSymKey(K) Then Exit;
  I := JxKeyIdx(K);
  If (I >= 0) And (I < JxSLen(JxSlot(O, 0)^.P)) Then JxStrObjIdx := I;
End;

{ --- arguments lies : case d'environnement du parametre I (ou nil) --- }
Function JxArgsSlot(O, K : LongInt) : PJx;
Var I, Map, S : LongInt;
Begin
  JxArgsSlot := Nil;
  If (PJxL(O + JO_FL)^ And JF_MAPPED) = 0 Then Exit;
  If JxIsSymKey(K) Then Exit;
  I := JxKeyIdx(K);
  Map := JxSlot(O, 1)^.P;
  If (I < 0) Or (I >= JxValsCap(Map)) Then Exit;
  S := Trunc(JxValAt(Map, I)^.N);
  If S < 0 Then Exit;
  JxArgsSlot := PJx(JxSlot(O, 0)^.P + 16 + S * 16);
End;

Procedure JxArgsUnmap(O, K : LongInt);
Var I, Map : LongInt;
Begin
  I := JxKeyIdx(K);
  Map := JxSlot(O, 1)^.P;
  If (I >= 0) And (I < JxValsCap(Map)) Then JxNum(JxValAt(Map, I)^, -1);
End;

Function JxExoGetOwn(O, K : LongInt; Var D : TJxDesc) : Boolean;
Var I : LongInt; H : Boolean; P : PJx; R : Boolean;
Begin
  Case JxCls(O) Of
    JC_STRING :
      Begin
        I := JxStrObjIdx(O, K);
        If I >= 0 Then
        Begin
          JxDescClear(D);
          JxStrV(D.V, JxCharStr(JxSCh(JxSlot(O, 0)^.P, I)));
          D.Fl := JD_VALUE Or JD_W Or JD_E Or JD_C; D.A := JP_E;
          JxExoGetOwn := True;
          Exit;
        End;
      End;
    JC_ARGUMENTS :
      Begin
        R := JxOrdGetOwn(O, K, D);
        If R Then
        Begin
          P := JxArgsSlot(O, K);
          If P <> Nil Then D.V := P^;
        End;
        JxExoGetOwn := R;
        Exit;
      End;
    JC_PROXY :
      Begin
        JxExoGetOwn := JxPxGetOwn(O, K, D);
        Exit;
      End;
    JC_TYPEDARRAY :
      Begin
        H := False;
        R := JxTaGetOwn(O, K, D, H);
        If H Then
        Begin
          JxExoGetOwn := R;
          Exit;
        End;
      End;
    JC_MODNS :
      Begin
        H := False;
        R := JxNsGetOwn(O, K, D, H);
        If H Then
        Begin
          JxExoGetOwn := R;
          Exit;
        End;
      End;
  End;
  JxExoGetOwn := JxOrdGetOwn(O, K, D);
End;

Function JxExoDefine(O, K : LongInt; Var D : TJxDesc; Var Handled : Boolean) : Boolean;
Var I : LongInt; Cur : TJxDesc; P : PJx; Ok : Boolean; V : TJx;
Begin
  JxExoDefine := False;
  Case JxCls(O) Of
    JC_STRING :
      Begin
        I := JxStrObjIdx(O, K);
        If I >= 0 Then
        Begin
          Handled := True;
          JxExoGetOwn(O, K, Cur);
          JxExoDefine := JxValidate(False, True, D, Cur);
        End;
      End;
    JC_ARGUMENTS :
      Begin
        P := JxArgsSlot(O, K);
        If P = Nil Then Exit;
        Handled := True;
        { descripteur avec la valeur liee }
        If ((D.Fl And JD_VALUE) = 0) And ((D.Fl And JD_W) <> 0) And ((D.A And JP_W) = 0) Then
        Begin
          D.Fl := D.Fl Or JD_VALUE;
          D.V := P^;
        End;
        Ok := JxOrdDefine(O, K, D);
        If Not Ok Then Exit;
        If (D.Fl And (JD_GET Or JD_SET)) <> 0 Then JxArgsUnmap(O, K)
        Else
        Begin
          If (D.Fl And JD_VALUE) <> 0 Then P^ := D.V;
          If ((D.Fl And JD_W) <> 0) And ((D.A And JP_W) = 0) Then JxArgsUnmap(O, K);
        End;
        JxExoDefine := True;
      End;
    JC_PROXY :
      Begin
        Handled := True;
        JxExoDefine := JxPxDefine(O, K, D);
      End;
    JC_TYPEDARRAY : JxExoDefine := JxTaDefine(O, K, D, Handled);
    JC_MODNS : JxExoDefine := JxNsDefine(O, K, D, Handled);
  End;
End;

Function JxExoHas(O, K : LongInt; Var Handled : Boolean) : Boolean;
Begin
  JxExoHas := False;
  Case JxCls(O) Of
    JC_PROXY :
      Begin
        Handled := True;
        JxExoHas := JxPxHas(O, K);
      End;
    JC_TYPEDARRAY : JxExoHas := JxTaHas(O, K, Handled);
    JC_MODNS : JxExoHas := JxNsHas(O, K, Handled);
    JC_STRING :
      If JxStrObjIdx(O, K) >= 0 Then
      Begin
        Handled := True;
        JxExoHas := True;
      End;
  End;
End;

Function JxExoGet(O, K : LongInt; Var Recv, R : TJx; Var Handled : Boolean) : Boolean;
Var I : LongInt; P : PJx;
Begin
  JxExoGet := True;
  Case JxCls(O) Of
    JC_STRING :
      Begin
        I := JxStrObjIdx(O, K);
        If I >= 0 Then
        Begin
          Handled := True;
          JxStrV(R, JxCharStr(JxSCh(JxSlot(O, 0)^.P, I)));
        End;
      End;
    JC_ARGUMENTS :
      Begin
        P := JxArgsSlot(O, K);
        If (P <> Nil) And (JxOwnEnt(O, K) <> 0) Then
        Begin
          Handled := True;
          R := P^;
        End;
      End;
    JC_PROXY :
      Begin
        Handled := True;
        JxExoGet := JxPxGet(O, K, Recv, R);
      End;
    JC_TYPEDARRAY : JxExoGet := JxTaGet(O, K, R, Handled);
    JC_MODNS : JxExoGet := JxNsGet(O, K, R, Handled);
    JC_HOST, JC_GLOBAL : JxExoGet := JxHostGet(O, K, R, Handled);
  End;
End;

Function JxExoSet(O, K : LongInt; Var V, Recv : TJx; Var Handled : Boolean) : Boolean;
Var P : PJx; E : LongInt;
Begin
  JxExoSet := False;
  Case JxCls(O) Of
    JC_ARGUMENTS :
      Begin
        P := JxArgsSlot(O, K);
        If (P <> Nil) And (Recv.K = JX_OBJ) And (Recv.P = O) Then
        Begin
          E := JxOwnEnt(O, K);
          If (E <> 0) And ((PJxL(E + 4)^ And (JP_W Or JP_ACC)) = JP_W) Then
          Begin
            Handled := True;
            P^ := V;
            PJx(E + 8)^ := V;
            JxExoSet := True;
          End;
        End;
      End;
    JC_PROXY :
      Begin
        Handled := True;
        JxExoSet := JxPxSet(O, K, V, Recv);
      End;
    JC_TYPEDARRAY : JxExoSet := JxTaSet(O, K, V, Recv, Handled);
    JC_MODNS : JxExoSet := JxNsSet(O, K, V, Recv, Handled);
    JC_HOST, JC_GLOBAL : JxExoSet := JxHostSet(O, K, V, Handled);
  End;
End;

Function JxExoDelete(O, K : LongInt; Var Handled : Boolean) : Boolean;
Var I : LongInt;
Begin
  JxExoDelete := False;
  Case JxCls(O) Of
    JC_STRING :
      If JxStrObjIdx(O, K) >= 0 Then Handled := True;
    JC_ARGUMENTS :
      If JxArgsSlot(O, K) <> Nil Then
      Begin
        Handled := True;
        I := JxOwnEnt(O, K);
        JxExoDelete := True;
        If I = 0 Then Exit;
        If (PJxL(I + 4)^ And JP_C) = 0 Then
        Begin
          JxExoDelete := False;
          Exit;
        End;
        JxPropDelEnt(O, I);
        JxArgsUnmap(O, K);
      End;
    JC_PROXY :
      Begin
        Handled := True;
        JxExoDelete := JxPxDelete(O, K);
      End;
    JC_TYPEDARRAY : JxExoDelete := JxTaDelete(O, K, Handled);
    JC_MODNS : JxExoDelete := JxNsDelete(O, K, Handled);
  End;
End;

Function JxExoKeys(O : LongInt; Var Handled : Boolean) : LongInt;
Var S, N, I, L, Ord_, Res : LongInt;
Begin
  JxExoKeys := 0;
  Case JxCls(O) Of
    JC_STRING :
      Begin
        Handled := True;
        S := JxSlot(O, 0)^.P;
        N := JxSLen(S);
        Ord_ := JxOrdKeys(O);
        Res := JxValsNew(N + JxValsCap(Ord_));
        For I := 0 To N - 1 Do JxStrV(JxValAt(Res, I)^, JxIdxKey(I));
        L := N;
        For I := 0 To JxValsCap(Ord_) - 1 Do
        Begin
          JxValAt(Res, L)^ := JxValAt(Ord_, I)^;
          Inc(L);
        End;
        PJxL(Res + 4)^ := L;
        JxExoKeys := Res;
      End;
    JC_PROXY :
      Begin
        Handled := True;
        JxExoKeys := JxPxKeys(O);
      End;
    JC_TYPEDARRAY :
      Begin
        Handled := True;
        JxExoKeys := JxTaKeys(O);
      End;
    JC_MODNS :
      Begin
        Handled := True;
        JxExoKeys := JxNsKeys(O);
      End;
  End;
End;
