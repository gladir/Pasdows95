{ ==================================================================== }
{ Moteur Jx : ArrayBuffer, tableaux types, DataView                      }
{ ArrayBuffer : [0] donnees (cellule RAW, octets a +8)  [1] longueur     }
{               [2] longueur maximale (-1 : fixe)  [36] 1 = detache      }
{ tableau type : [0] tampon  [1] decalage  [2] longueur (-1 : suit le    }
{               tampon)  [36] type                                       }
{ DataView : [0] tampon  [1] decalage  [2] longueur (-1 : suit)          }
{ ==================================================================== }

Const
  TA_I8 = 0; TA_U8 = 1; TA_U8C = 2; TA_I16 = 3; TA_U16 = 4; TA_I32 = 5; TA_U32 = 6;
  TA_F32 = 7; TA_F64 = 8; TA_BI64 = 9; TA_BU64 = 10; TA_F16 = 11; TA_N = 12;
  JX_ABMAX = 268435456.0;              { 256 Mo au plus par tampon }

Function TaSize(T : LongInt) : LongInt;
Begin
  Case T Of
    TA_I8, TA_U8, TA_U8C : TaSize := 1;
    TA_I16, TA_U16, TA_F16 : TaSize := 2;
    TA_I32, TA_U32, TA_F32 : TaSize := 4;
  Else
    TaSize := 8;
  End;
End;

Function TaIsBig(T : LongInt) : Boolean;
Begin
  TaIsBig := (T = TA_BI64) Or (T = TA_BU64);
End;

Function TaName(T : LongInt) : String;
Begin
  Case T Of
    TA_I8 : TaName := 'Int8Array';
    TA_U8 : TaName := 'Uint8Array';
    TA_U8C : TaName := 'Uint8ClampedArray';
    TA_I16 : TaName := 'Int16Array';
    TA_U16 : TaName := 'Uint16Array';
    TA_I32 : TaName := 'Int32Array';
    TA_U32 : TaName := 'Uint32Array';
    TA_F32 : TaName := 'Float32Array';
    TA_F64 : TaName := 'Float64Array';
    TA_BI64 : TaName := 'BigInt64Array';
    TA_BU64 : TaName := 'BigUint64Array';
  Else
    TaName := 'Float16Array';
  End;
End;

{ --- flottants courts --- }
Function TaPow2(K : LongInt) : Double;
Begin
  If K > 1023 Then TaPow2 := JxInf(False)
  Else If K >= -1022 Then TaPow2 := JxMkD((K + 1023) Shl 20, 0)
  Else TaPow2 := JxMkD((K + 1023 + 60) Shl 20, 0) / JxMkD((60 + 1023) Shl 20, 0);
End;

{ double vers format binaire (Eb bits d'exposant, Mb de mantisse) }
Function TaEncF(D : Double; Eb, Mb : LongInt) : LongInt;
Var S, Bias, E, Ex : LongInt; A, M, F, R : Double;
Begin
  Bias := (1 Shl (Eb - 1)) - 1;
  If JxIsNaN(D) Then
  Begin
    TaEncF := (((1 Shl Eb) - 1) Shl Mb) Or (1 Shl (Mb - 1));
    Exit;
  End;
  If (D < 0) Or JxIsNegZero(D) Then S := 1 Else S := 0;
  A := Abs(D);
  If JxIsInf(A) Then
  Begin
    TaEncF := (S Shl (Eb + Mb)) Or (((1 Shl Eb) - 1) Shl Mb);
    Exit;
  End;
  If A = 0 Then
  Begin
    TaEncF := S Shl (Eb + Mb);
    Exit;
  End;
  Ex := (JxHi(A) Shr 20) And $7FF;
  If Ex = 0 Then E := -1023 Else E := Ex - 1023;
  If E < 1 - Bias Then
  Begin
    { sous-normal }
    M := A / TaPow2(1 - Bias - Mb);
    E := 0;
  End
  Else
  Begin
    M := A / TaPow2(E - Mb);
    E := E + Bias;
  End;
  F := JxFloor(M); R := M - F;
  If (R > 0.5) Or ((R = 0.5) And (F - JxFloor(F / 2) * 2 = 1)) Then F := F + 1;
  If E = 0 Then
  Begin
    If F >= TaPow2(Mb) Then
    Begin
      E := 1;
      F := F - TaPow2(Mb);
    End;
  End
  Else
  Begin
    If F >= TaPow2(Mb + 1) Then
    Begin
      F := F / 2;
      Inc(E);
    End;
    F := F - TaPow2(Mb);
  End;
  If E >= (1 Shl Eb) - 1 Then
  Begin
    TaEncF := (S Shl (Eb + Mb)) Or (((1 Shl Eb) - 1) Shl Mb);
    Exit;
  End;
  TaEncF := (S Shl (Eb + Mb)) Or (E Shl Mb) Or Trunc(F);
End;

Function TaDecF(B : LongInt; Eb, Mb : LongInt) : Double;
Var S, E, M, Bias : LongInt; D : Double;
Begin
  Bias := (1 Shl (Eb - 1)) - 1;
  S := (B Shr (Eb + Mb)) And 1;
  E := (B Shr Mb) And ((1 Shl Eb) - 1);
  M := B And ((1 Shl Mb) - 1);
  If E = (1 Shl Eb) - 1 Then
  Begin
    If M <> 0 Then D := JxNaN Else D := JxInf(False);
  End
  Else If E = 0 Then D := M * TaPow2(1 - Bias - Mb)
  Else D := (M + TaPow2(Mb)) * TaPow2(E - Bias - Mb);
  If S = 1 Then D := -D;
  TaDecF := D;
End;

{ float32 : les 32 bits ne tiennent pas dans un decalage signe ; mantisse 23 }
Function TaEncF32(D : Double) : LongInt;
Var Hi, Lo, S, Ex, E, R : LongInt; A, M, F, Rf : Double;
Begin
  If JxIsNaN(D) Then
  Begin
    TaEncF32 := $7FC00000;
    Exit;
  End;
  If (D < 0) Or JxIsNegZero(D) Then S := 1 Else S := 0;
  A := Abs(D);
  If JxIsInf(A) Then R := $7F800000
  Else If A = 0 Then R := 0
  Else
  Begin
    Ex := (JxHi(A) Shr 20) And $7FF;
    If Ex = 0 Then E := -1023 Else E := Ex - 1023;
    If E < -126 Then
    Begin
      M := A / TaPow2(-149);
      E := 0;
    End
    Else
    Begin
      M := A / TaPow2(E - 23);
      E := E + 127;
    End;
    F := JxFloor(M); Rf := M - F;
    If (Rf > 0.5) Or ((Rf = 0.5) And (F - JxFloor(F / 2) * 2 = 1)) Then F := F + 1;
    If E = 0 Then
    Begin
      If F >= 8388608.0 Then
      Begin
        E := 1;
        F := F - 8388608.0;
      End;
    End
    Else
    Begin
      If F >= 16777216.0 Then
      Begin
        F := F / 2;
        Inc(E);
      End;
      F := F - 8388608.0;
    End;
    If E >= 255 Then R := $7F800000 Else R := (E Shl 23) Or Trunc(F);
  End;
  If S = 1 Then R := R Or LongInt($80000000);
  TaEncF32 := R;
End;

Function TaDecF32(B : LongInt) : Double;
Var E, M : LongInt; D : Double;
Begin
  E := (B Shr 23) And 255;
  M := B And $7FFFFF;
  If E = 255 Then
  Begin
    If M <> 0 Then D := JxNaN Else D := JxInf(False);
  End
  Else If E = 0 Then D := M * TaPow2(-149)
  Else D := (M + 8388608.0) * TaPow2(E - 150);
  If B < 0 Then D := -D;
  TaDecF32 := D;
End;

{ --- tampons --- }
Function AbDetached(B : LongInt) : Boolean;
Begin
  AbDetached := (PJxL(B + 36)^ And 1) <> 0;
End;

Function AbLen(B : LongInt) : Double;
Begin
  If AbDetached(B) Then AbLen := 0 Else AbLen := JxSlot(B, 1)^.N;
End;

Function AbData(B : LongInt) : LongInt;
Begin
  AbData := JxSlot(B, 0)^.P + 8;
End;

Function AbIsBuf(Var V : TJx) : Boolean;
Begin
  AbIsBuf := (V.K = JX_OBJ) And (JxCls(V.P) = JC_ARRAYBUFFER);
End;

{ bloc de donnees (zero) : 0 et RangeError si impossible }
Function AbBlock(Cap : Double) : LongInt;
Var P : LongInt;
Begin
  AbBlock := 0;
  If Cap > JX_ABMAX Then
  Begin
    JxThrowRange('Array buffer allocation failed');
    Exit;
  End;
  P := JxGcAlloc(8 + Trunc(Cap), JT_RAW);
  JxZero(P + 8, Trunc(Cap));
  AbBlock := P;
End;

{ AllocateArrayBuffer ; Max < 0 : longueur fixe }
Function AbAlloc(Var NT : TJx; Len, Max : Double) : LongInt;
Var O, D : LongInt; Cap : Double;
Begin
  AbAlloc := 0;
  If (Max >= 0) And (Len > Max) Then
  Begin
    JxThrowRange('byteLength exceeds maxByteLength');
    Exit;
  End;
  O := JxCreateFromCtor(NT, JC_ARRAYBUFFER, JI_ABPROTO);
  If JxExc Then Exit;
  If Max >= 0 Then Cap := Max Else Cap := Len;
  D := AbBlock(Cap);
  If D = 0 Then Exit;
  JxSlot(O, 0)^.K := JX_INTERNAL; JxSlot(O, 0)^.P := D;
  JxNum(JxSlot(O, 1)^, Len);
  JxNum(JxSlot(O, 2)^, Max);
  AbAlloc := O;
End;

Function AbNew(Len : Double) : LongInt;
Var NT : TJx;
Begin
  JxObjV(NT, JxIntr[JI_ABCTOR]);
  AbNew := AbAlloc(NT, Len, -1);
End;

Procedure AbDetach(B : LongInt);
Begin
  PJxL(B + 36)^ := PJxL(B + 36)^ Or 1;
  JxUndef(JxSlot(B, 0)^);
  JxNum(JxSlot(B, 1)^, 0);
End;

{ --- tableaux types : etat --- }
Function TaType(O : LongInt) : LongInt; Begin TaType := PJxL(O + 36)^ And 255; End;
Function TaBuf(O : LongInt) : LongInt; Begin TaBuf := JxSlot(O, 0)^.P; End;
Function TaOff(O : LongInt) : Double; Begin TaOff := JxSlot(O, 1)^.N; End;

Function TaIsTA(Var V : TJx) : Boolean;
Begin
  TaIsTA := (V.K = JX_OBJ) And (JxCls(V.P) = JC_TYPEDARRAY);
End;

{ IsTypedArrayOutOfBounds (detache compris) }
Function TaOOB(O : LongInt) : Boolean;
Var B : LongInt; Bl, L : Double;
Begin
  B := TaBuf(O);
  TaOOB := True;
  If AbDetached(B) Then Exit;
  Bl := AbLen(B);
  If TaOff(O) > Bl Then Exit;
  L := JxSlot(O, 2)^.N;
  If (L >= 0) And (TaOff(O) + L * TaSize(TaType(O)) > Bl) Then Exit;
  TaOOB := False;
End;

{ TypedArrayLength (0 si hors limites) }
Function TaLen(O : LongInt) : Double;
Var L : Double;
Begin
  If TaOOB(O) Then
  Begin
    TaLen := 0;
    Exit;
  End;
  L := JxSlot(O, 2)^.N;
  If L < 0 Then L := JxFloor((AbLen(TaBuf(O)) - TaOff(O)) / TaSize(TaType(O)));
  TaLen := L;
End;

Function JxTypedLen(O : LongInt; Var Len : Double) : Boolean;
Begin
  JxTypedLen := False;
  If TaOOB(O) Then
  Begin
    JxThrowType('Cannot perform %TypedArray%.prototype method on a detached or out-of-bounds TypedArray');
    Exit;
  End;
  Len := TaLen(O);
  JxTypedLen := True;
End;

{ ValidateTypedArray }
Function TaValidate(Var V : TJx; Var Len : Double) : Boolean;
Begin
  TaValidate := False;
  If Not TaIsTA(V) Then
  Begin
    JxThrowType('this is not a typed array.');
    Exit;
  End;
  TaValidate := JxTypedLen(V.P, Len);
End;

{ adresse de l'element I }
Function TaAddr(O : LongInt; I : Double) : LongInt;
Begin
  TaAddr := AbData(TaBuf(O)) + Trunc(TaOff(O)) + Trunc(I) * TaSize(TaType(O));
End;

{ lecture brute a l'adresse A }
Procedure TaRawGet(T, A : LongInt; Var R : TJx);
Var Lo, Hi : LongInt;
Begin
  Case T Of
    TA_I8 :
      Begin
        Lo := PByteP(A)^;
        If Lo > 127 Then Lo := Lo - 256;
        JxNum(R, Lo);
      End;
    TA_U8, TA_U8C : JxNum(R, PByteP(A)^);
    TA_I16 :
      Begin
        Lo := PByteP(A)^ Or (PByteP(A + 1)^ Shl 8);
        If Lo > 32767 Then Lo := Lo - 65536;
        JxNum(R, Lo);
      End;
    TA_U16 : JxNum(R, PByteP(A)^ Or (PByteP(A + 1)^ Shl 8));
    TA_I32 : JxNum(R, PJxL(A)^);
    TA_U32 : JxNum(R, JxU32ToD(PJxL(A)^));
    TA_F32 : JxNum(R, TaDecF32(PJxL(A)^));
    TA_F64 : JxNum(R, JxMkD(PJxL(A + 4)^, PJxL(A)^));
    TA_F16 : JxNum(R, TaDecF(PByteP(A)^ Or (PByteP(A + 1)^ Shl 8), 5, 10));
    TA_BI64, TA_BU64 :
      Begin
        Lo := PJxL(A)^; Hi := PJxL(A + 4)^;
        JxBigV(R, JxBigFrom64(Lo, Hi, T = TA_BI64));
      End;
  End;
End;

Function TaClamp(D : Double) : LongInt;
Var F : Double;
Begin
  If JxIsNaN(D) Or (D <= 0) Then TaClamp := 0
  Else If D >= 255 Then TaClamp := 255
  Else
  Begin
    F := JxFloor(D);
    If F + 0.5 < D Then TaClamp := Trunc(F) + 1
    Else If D < F + 0.5 Then TaClamp := Trunc(F)
    Else If Trunc(F) Mod 2 = 0 Then TaClamp := Trunc(F)
    Else TaClamp := Trunc(F) + 1;
  End;
End;

{ ecriture brute d'une valeur deja convertie (nombre ou BigInt) }
Procedure TaRawSet(T, A : LongInt; Var V : TJx);
Var I, Lo, Hi : LongInt; D : Double;
Begin
  If TaIsBig(T) Then
  Begin
    JxBigTo64(V.P, Lo, Hi);
    PJxL(A)^ := Lo; PJxL(A + 4)^ := Hi;
    Exit;
  End;
  D := V.N;
  Case T Of
    TA_I8, TA_U8 : PByteP(A)^ := JxD2I32(D) And 255;
    TA_U8C : PByteP(A)^ := TaClamp(D);
    TA_I16, TA_U16 :
      Begin
        I := JxD2I32(D);
        PByteP(A)^ := I And 255; PByteP(A + 1)^ := (I Shr 8) And 255;
      End;
    TA_I32, TA_U32 : PJxL(A)^ := JxD2I32(D);
    TA_F32 : PJxL(A)^ := TaEncF32(D);
    TA_F64 :
      Begin
        PJxL(A)^ := JxLo(D); PJxL(A + 4)^ := JxHi(D);
      End;
    TA_F16 :
      Begin
        I := TaEncF(D, 5, 10);
        PByteP(A)^ := I And 255; PByteP(A + 1)^ := (I Shr 8) And 255;
      End;
  End;
End;

{ conversion selon le type de contenu }
Function TaConv(T : LongInt; Var V, R : TJx) : Boolean;
Var D : Double;
Begin
  If TaIsBig(T) Then TaConv := JxToBigInt(V, R)
  Else
  Begin
    TaConv := JxToNum(V, D);
    JxNum(R, D);
  End;
End;

{ IsValidIntegerIndex }
Function TaValidIdx(O : LongInt; D : Double) : Boolean;
Begin
  TaValidIdx := False;
  If AbDetached(TaBuf(O)) Then Exit;
  If (D <> JxTrunc(D)) Or JxIsNegZero(D) Then Exit;
  If (D < 0) Or (D >= TaLen(O)) Then Exit;
  TaValidIdx := True;
End;

Procedure TaGetEl(O : LongInt; D : Double; Var R : TJx);
Begin
  If TaValidIdx(O, D) Then TaRawGet(TaType(O), TaAddr(O, D), R) Else JxUndef(R);
End;

{ TypedArraySetElement : conversion puis ecriture si l'indice est valide }
Function TaSetEl(O : LongInt; D : Double; Var V : TJx) : Boolean;
Var N : TJx;
Begin
  TaSetEl := False;
  If Not TaConv(TaType(O), V, N) Then Exit;
  If TaValidIdx(O, D) Then TaRawSet(TaType(O), TaAddr(O, D), N);
  TaSetEl := True;
End;

{ CanonicalNumericIndexString : True si la cle est numerique (D) }
Function TaNumKey(K : LongInt; Var D : Double) : Boolean;
Var C : LongInt; S : LongInt;
Begin
  TaNumKey := False;
  If JxIsSymKey(K) Then Exit;
  D := JxKeyIdxD(K);
  If D >= 0 Then
  Begin
    TaNumKey := True;
    Exit;
  End;
  If JxSLen(K) = 0 Then Exit;
  C := JxSCh(K, 0);
  If Not (((C >= 48) And (C <= 57)) Or (C = 45) Or (C = 73) Or (C = 78) Or (C = 46)) Then Exit;
  If (JxSLen(K) = 2) And (C = 45) And (JxSCh(K, 1) = 48) Then
  Begin
    D := JxMkD(LongInt($80000000), 0);
    TaNumKey := True;
    Exit;
  End;
  D := JxStrToNum(K);
  S := JxNumToStr(D);
  TaNumKey := JxStrEq(S, K);
End;

{ --- crochets exotiques --- }
Function JxTaGetOwn(O, K : LongInt; Var D : TJxDesc; Var Handled : Boolean) : Boolean;
Var I : Double;
Begin
  JxTaGetOwn := False;
  If Not TaNumKey(K, I) Then Exit;
  Handled := True;
  If Not TaValidIdx(O, I) Then Exit;
  D.Fl := JD_VALUE Or JD_W Or JD_E Or JD_C; D.A := JP_WEC;
  TaGetEl(O, I, D.V);
  JxTaGetOwn := True;
End;

Function JxTaDefine(O, K : LongInt; Var D : TJxDesc; Var Handled : Boolean) : Boolean;
Var I : Double;
Begin
  JxTaDefine := False;
  If Not TaNumKey(K, I) Then Exit;
  Handled := True;
  If Not TaValidIdx(O, I) Then Exit;
  If ((D.Fl And JD_C) <> 0) And ((D.A And JP_C) = 0) Then Exit;
  If ((D.Fl And JD_E) <> 0) And ((D.A And JP_E) = 0) Then Exit;
  If (D.Fl And (JD_GET Or JD_SET)) <> 0 Then Exit;
  If ((D.Fl And JD_W) <> 0) And ((D.A And JP_W) = 0) Then Exit;
  If (D.Fl And JD_VALUE) <> 0 Then
    If Not TaSetEl(O, I, D.V) Then Exit;
  JxTaDefine := True;
End;

Function JxTaHas(O, K : LongInt; Var Handled : Boolean) : Boolean;
Var I : Double;
Begin
  JxTaHas := False;
  If Not TaNumKey(K, I) Then Exit;
  Handled := True;
  JxTaHas := TaValidIdx(O, I);
End;

Function JxTaGet(O, K : LongInt; Var R : TJx; Var Handled : Boolean) : Boolean;
Var I : Double;
Begin
  JxTaGet := True;
  If Not TaNumKey(K, I) Then Exit;
  Handled := True;
  TaGetEl(O, I, R);
End;

Function JxTaSet(O, K : LongInt; Var V, Recv : TJx; Var Handled : Boolean) : Boolean;
Var I : Double;
Begin
  JxTaSet := True;
  If Not TaNumKey(K, I) Then Exit;
  If (Recv.K = JX_OBJ) And (Recv.P = O) Then
  Begin
    Handled := True;
    JxTaSet := TaSetEl(O, I, V);
    Exit;
  End;
  If Not TaValidIdx(O, I) Then Handled := True;
End;

Function JxTaDelete(O, K : LongInt; Var Handled : Boolean) : Boolean;
Var I : Double;
Begin
  JxTaDelete := True;
  If Not TaNumKey(K, I) Then Exit;
  Handled := True;
  JxTaDelete := Not TaValidIdx(O, I);
End;

Function JxTaKeys(O : LongInt) : LongInt;
Var L, Ok, I, N, C, M : LongInt; Len : Double;
Begin
  Len := TaLen(O);
  Ok := JxOrdKeys(O);
  M := PJxL(Ok + 4)^;
  N := Trunc(Len);
  L := JxValsNew(N + M);
  For I := 0 To N - 1 Do JxStrV(JxValAt(L, I)^, JxIdxKey(I));
  For I := 0 To M - 1 Do JxValAt(L, N + I)^ := JxValAt(Ok, I)^;
  PJxL(L + 4)^ := N + M;
  JxTaKeys := L;
End;

{ --- creation --- }
Function TaRaw(T : LongInt; Proto : LongInt; Buf : LongInt; Off, Len : Double) : LongInt;
Var O : LongInt;
Begin
  O := JxObjNew(JC_TYPEDARRAY, Proto);
  PJxL(O + JO_FL)^ := PJxL(O + JO_FL)^ Or JF_EXOTIC;
  PJxL(O + 36)^ := T;
  JxObjV(JxSlot(O, 0)^, Buf);
  JxNum(JxSlot(O, 1)^, Off);
  JxNum(JxSlot(O, 2)^, Len);
  TaRaw := O;
End;

{ nouveau tableau du type T et de longueur Len (prototype intrinseque) }
Function TaNewOf(T : LongInt; Len : Double) : LongInt;
Var B : LongInt;
Begin
  TaNewOf := 0;
  B := AbNew(Len * TaSize(T));
  If B = 0 Then Exit;
  TaNewOf := TaRaw(T, JxIntr[JI_TA0 + T], B, 0, Len);
End;

{ TypedArrayCreateFromConstructor }
Function TaCreateFrom(Var C : TJx; Argc, Argv : LongInt; Var R : TJx) : Boolean;
Var Len : Double;
Begin
  TaCreateFrom := False;
  If Not JxConstruct(C, Argc, Argv, C, R) Then Exit;
  If Not TaValidate(R, Len) Then Exit;
  If (Argc = 1) And (PJx(Argv)^.K = JX_NUM) Then
    If Len < PJx(Argv)^.N Then
    Begin
      JxThrowType('Derived TypedArray constructor created an array which was too small');
      Exit;
    End;
  TaCreateFrom := True;
End;

{ TypedArraySpeciesCreate }
Function TaSpeciesCreate(O, Argc, Argv : LongInt; Var R : TJx) : Boolean;
Var C : TJx;
Begin
  TaSpeciesCreate := False;
  If Not JxSpeciesCtor(O, JI_TACTOR0 + TaType(O), C) Then Exit;
  If Not TaCreateFrom(C, Argc, Argv, R) Then Exit;
  If TaIsBig(TaType(R.P)) <> TaIsBig(TaType(O)) Then
  Begin
    JxThrowType('Content type mismatch');
    Exit;
  End;
  TaSpeciesCreate := True;
End;

Function TaSpeciesLen(O : LongInt; Len : Double; Var R : TJx) : Boolean;
Var A : TJx;
Begin
  JxNum(A, Len);
  TaSpeciesLen := TaSpeciesCreate(O, 1, LongInt(@A), R);
End;

{ constructeur commun ; T type du constructeur appele }
Procedure JxTaConstruct(T, Argc, Argv : LongInt; Var R : TJx);
Var A, B, Bo, L, It, Nx, V : TJx; Len, Off, Bl, NewLen, K : Double; Proto, O, Src, Buf, St, I, N, Lst : LongInt;
    Done : Boolean; M : TJx;
Begin
  If JxNewTgt.K = JX_UNDEF Then
  Begin
    JxThrowType('Constructor ' + TaName(T) + ' requires ''new''');
    Exit;
  End;
  A := JxArg(Argc, Argv, 0)^;
  If A.K <> JX_OBJ Then
  Begin
    If Not JxToIndex(A, Len) Then Exit;
    Proto := JxProtoFromCtor(JxNewTgt, JI_TA0 + T);
    If JxExc Then Exit;
    Buf := AbNew(Len * TaSize(T));
    If Buf = 0 Then Exit;
    JxObjV(R, TaRaw(T, Proto, Buf, 0, Len));
    Exit;
  End;
  Proto := JxProtoFromCtor(JxNewTgt, JI_TA0 + T);
  If JxExc Then Exit;
  If TaIsTA(A) Then
  Begin
    Src := A.P;
    If Not JxTypedLen(Src, Len) Then Exit;
    If TaIsBig(TaType(Src)) <> TaIsBig(T) Then
    Begin
      JxThrowType('Content type mismatch');
      Exit;
    End;
    Buf := AbNew(Len * TaSize(T));
    If Buf = 0 Then Exit;
    O := TaRaw(T, Proto, Buf, 0, Len);
    If TaType(Src) = T Then JxCopy(TaAddr(Src, 0), TaAddr(O, 0), Trunc(Len) * TaSize(T))
    Else
      For I := 0 To Trunc(Len) - 1 Do
      Begin
        TaRawGet(TaType(Src), TaAddr(Src, I), V);
        TaRawSet(T, TaAddr(O, I), V);
      End;
    JxObjV(R, O);
    Exit;
  End;
  If AbIsBuf(A) Then
  Begin
    Buf := A.P;
    If Not JxToIndex(JxArg(Argc, Argv, 1)^, Off) Then Exit;
    If Off - JxFloor(Off / TaSize(T)) * TaSize(T) <> 0 Then
    Begin
      JxThrowRange('start offset of ' + TaName(T) + ' should be a multiple of ' + IStr(TaSize(T)));
      Exit;
    End;
    L := JxArg(Argc, Argv, 2)^;
    NewLen := 0;
    If L.K <> JX_UNDEF Then
      If Not JxToIndex(L, NewLen) Then Exit;
    If AbDetached(Buf) Then
    Begin
      JxThrowType('Cannot perform Construct on a detached ArrayBuffer');
      Exit;
    End;
    Bl := AbLen(Buf);
    If (L.K = JX_UNDEF) And (JxSlot(Buf, 2)^.N >= 0) Then
    Begin
      If Off > Bl Then
      Begin
        JxThrowRange('Start offset is outside the bounds of the buffer');
        Exit;
      End;
      JxObjV(R, TaRaw(T, Proto, Buf, Off, -1));
      Exit;
    End;
    If L.K = JX_UNDEF Then
    Begin
      If Bl - JxFloor(Bl / TaSize(T)) * TaSize(T) <> 0 Then
      Begin
        JxThrowRange('byte length of ' + TaName(T) + ' should be a multiple of ' + IStr(TaSize(T)));
        Exit;
      End;
      If Bl - Off < 0 Then
      Begin
        JxThrowRange('Start offset is outside the bounds of the buffer');
        Exit;
      End;
      NewLen := (Bl - Off) / TaSize(T);
    End
    Else If Off + NewLen * TaSize(T) > Bl Then
    Begin
      JxThrowRange('Invalid typed array length: ' + JxPStr(JxNumToStr(NewLen)));
      Exit;
    End;
    JxObjV(R, TaRaw(T, Proto, Buf, Off, NewLen));
    Exit;
  End;
  { objet iterable ou semblable a un tableau }
  If Not JxGetMethod(A, JxWks[JW_ITERATOR], M) Then Exit;
  If M.K <> JX_UNDEF Then
  Begin
    If Not JxCallFn(M, A, 0, 0, It) Then Exit;
    If It.K <> JX_OBJ Then
    Begin
      JxThrowType('Result of the Symbol.iterator method is not an object');
      Exit;
    End;
    If Not JxGet(It.P, JxAt[A_NEXT], Nx) Then Exit;
    Lst := JxNewArray(0);
    Repeat
      If Not JxIterStep(It, Nx, Done, V) Then Exit;
      If Done Then Break;
      JxArrPush(Lst, V);
    Until False;
    Len := JxElNum(Lst);
    Buf := AbNew(Len * TaSize(T));
    If Buf = 0 Then Exit;
    O := TaRaw(T, Proto, Buf, 0, Len);
    JxObjV(R, O);
    For I := 0 To Trunc(Len) - 1 Do
      If Not TaSetEl(O, I, JxEl(Lst, I)^) Then Exit;
    Exit;
  End;
  If Not JxLenOf(A.P, Len) Then Exit;
  Buf := AbNew(Len * TaSize(T));
  If Buf = 0 Then Exit;
  O := TaRaw(T, Proto, Buf, 0, Len);
  JxObjV(R, O);
  K := 0;
  While K < Len Do
  Begin
    If Not JxGetIdx(A.P, K, V) Then Exit;
    If Not TaSetEl(O, K, V) Then Exit;
    K := K + 1;
  End;
End;

Procedure NatTaI8(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxTaConstruct(TA_I8, Argc, Argv, R); End;
Procedure NatTaU8(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxTaConstruct(TA_U8, Argc, Argv, R); End;
Procedure NatTaU8C(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxTaConstruct(TA_U8C, Argc, Argv, R); End;
Procedure NatTaI16(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxTaConstruct(TA_I16, Argc, Argv, R); End;
Procedure NatTaU16(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxTaConstruct(TA_U16, Argc, Argv, R); End;
Procedure NatTaI32(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxTaConstruct(TA_I32, Argc, Argv, R); End;
Procedure NatTaU32(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxTaConstruct(TA_U32, Argc, Argv, R); End;
Procedure NatTaF32(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxTaConstruct(TA_F32, Argc, Argv, R); End;
Procedure NatTaF64(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxTaConstruct(TA_F64, Argc, Argv, R); End;
Procedure NatTaBI64(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxTaConstruct(TA_BI64, Argc, Argv, R); End;
Procedure NatTaBU64(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxTaConstruct(TA_BU64, Argc, Argv, R); End;
Procedure NatTaF16(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxTaConstruct(TA_F16, Argc, Argv, R); End;

Procedure NatTaAbstract(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxThrowType('Abstract class TypedArray not directly constructable');
End;

{ %TypedArray%.from / of }
Procedure NatTaFrom(Argc, Argv : LongInt; Var This_, R : TJx);
Var C, Src, Fn, Th, M, It, Nx, V, Mv, A : TJx; Lst, I, N : LongInt; Len, K : Double; Done, Mapping : Boolean;
    Args : Array[0..1] Of TJx;
Begin
  C := This_;
  If Not JxIsCtor(C) Then
  Begin
    JxThrowType('this is not a constructor');
    Exit;
  End;
  Src := JxArg(Argc, Argv, 0)^; Fn := JxArg(Argc, Argv, 1)^; Th := JxArg(Argc, Argv, 2)^;
  Mapping := Fn.K <> JX_UNDEF;
  If Mapping And Not JxIsCallable(Fn) Then
  Begin
    JxThrowType('mapFn is not a function');
    Exit;
  End;
  If Not JxGetMethod(Src, JxWks[JW_ITERATOR], M) Then Exit;
  If M.K <> JX_UNDEF Then
  Begin
    If Not JxCallFn(M, Src, 0, 0, It) Then Exit;
    If It.K <> JX_OBJ Then
    Begin
      JxThrowType('Result of the Symbol.iterator method is not an object');
      Exit;
    End;
    If Not JxGet(It.P, JxAt[A_NEXT], Nx) Then Exit;
    Lst := JxNewArray(0);
    Repeat
      If Not JxIterStep(It, Nx, Done, V) Then Exit;
      If Done Then Break;
      JxArrPush(Lst, V);
    Until False;
    JxNum(A, JxElNum(Lst));
    If Not TaCreateFrom(C, 1, LongInt(@A), R) Then Exit;
    For I := 0 To JxElNum(Lst) - 1 Do
    Begin
      V := JxEl(Lst, I)^;
      If Mapping Then
      Begin
        Args[0] := V; JxNum(Args[1], I);
        If Not JxCallFn(Fn, Th, 2, LongInt(@Args[0]), Mv) Then Exit;
      End
      Else Mv := V;
      If Not JxSetOrThrow(R.P, JxIdxKey(I), Mv) Then Exit;
    End;
    Exit;
  End;
  If Not JxToObj(Src, N) Then Exit;
  If Not JxLenOf(N, Len) Then Exit;
  JxNum(A, Len);
  If Not TaCreateFrom(C, 1, LongInt(@A), R) Then Exit;
  K := 0;
  While K < Len Do
  Begin
    If Not JxGetIdx(N, K, V) Then Exit;
    If Mapping Then
    Begin
      Args[0] := V; JxNum(Args[1], K);
      If Not JxCallFn(Fn, Th, 2, LongInt(@Args[0]), Mv) Then Exit;
    End
    Else Mv := V;
    If Not JxSetOrThrow(R.P, JxNumKey(K), Mv) Then Exit;
    K := K + 1;
  End;
End;

Procedure NatTaOf(Argc, Argv : LongInt; Var This_, R : TJx);
Var C, A : TJx; I : LongInt;
Begin
  C := This_;
  If Not JxIsCtor(C) Then
  Begin
    JxThrowType('this is not a constructor');
    Exit;
  End;
  JxNum(A, Argc);
  If Not TaCreateFrom(C, 1, LongInt(@A), R) Then Exit;
  For I := 0 To Argc - 1 Do
    If Not JxSetOrThrow(R.P, JxIdxKey(I), PJx(Argv + I * 16)^) Then Exit;
End;

{ --- accesseurs du prototype --- }
Procedure NatTaBuffer(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  If Not TaIsTA(This_) Then
  Begin
    JxThrowType('this is not a typed array.');
    Exit;
  End;
  JxObjV(R, TaBuf(This_.P));
End;

Procedure NatTaByteLength(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  If Not TaIsTA(This_) Then
  Begin
    JxThrowType('this is not a typed array.');
    Exit;
  End;
  JxNum(R, TaLen(This_.P) * TaSize(TaType(This_.P)));
End;

Procedure NatTaByteOffset(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  If Not TaIsTA(This_) Then
  Begin
    JxThrowType('this is not a typed array.');
    Exit;
  End;
  If TaOOB(This_.P) Then JxNum(R, 0) Else JxNum(R, TaOff(This_.P));
End;

Procedure NatTaLength(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  If Not TaIsTA(This_) Then
  Begin
    JxThrowType('this is not a typed array.');
    Exit;
  End;
  JxNum(R, TaLen(This_.P));
End;

Procedure NatTaTag(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  If TaIsTA(This_) Then JxStrV(R, JxAtomP(TaName(TaType(This_.P))));
End;

{ --- methodes --- }
Function TaRel(Var V : TJx; Len : Double; Dflt : Double; Var R : Double) : Boolean;
Var D : Double;
Begin
  TaRel := False;
  If V.K = JX_UNDEF Then D := Dflt
  Else If Not JxToIntOrInf(V, D) Then Exit;
  If D < 0 Then
  Begin
    D := Len + D;
    If D < 0 Then D := 0;
  End
  Else If D > Len Then D := Len;
  R := D;
  TaRel := True;
End;

Procedure NatTaAt(Argc, Argv : LongInt; Var This_, R : TJx);
Var Len, K : Double;
Begin
  If Not TaValidate(This_, Len) Then Exit;
  If Not JxToIntOrInf(JxArg(Argc, Argv, 0)^, K) Then Exit;
  If K < 0 Then K := Len + K;
  If (K < 0) Or (K >= Len) Then JxUndef(R) Else TaGetEl(This_.P, K, R);
End;

{ parcours avec rappel : Kind 0 every, 1 some, 2 forEach, 3 find, 4 findIndex,
  5 findLast, 6 findLastIndex }
Procedure JxTaWalk(Argc, Argv : LongInt; Var This_, R : TJx; Kind : LongInt);
Var Len, K : Double; Fn, Th, V, X : TJx; Args : Array[0..2] Of TJx; I, N : LongInt; Back : Boolean;
Begin
  If Not TaValidate(This_, Len) Then Exit;
  Fn := JxArg(Argc, Argv, 0)^; Th := JxArg(Argc, Argv, 1)^;
  If Not JxIsCallable(Fn) Then
  Begin
    JxThrowType('callback is not a function');
    Exit;
  End;
  Back := (Kind = 5) Or (Kind = 6);
  N := Trunc(Len);
  For I := 0 To N - 1 Do
  Begin
    If Back Then K := N - 1 - I Else K := I;
    TaGetEl(This_.P, K, V);
    Args[0] := V; JxNum(Args[1], K); Args[2] := This_;
    If Not JxCallFn(Fn, Th, 3, LongInt(@Args[0]), X) Then Exit;
    Case Kind Of
      0 : If Not JxToBool(X) Then
          Begin
            JxBool(R, False);
            Exit;
          End;
      1 : If JxToBool(X) Then
          Begin
            JxBool(R, True);
            Exit;
          End;
      3, 5 : If JxToBool(X) Then
             Begin
               R := V;
               Exit;
             End;
      4, 6 : If JxToBool(X) Then
             Begin
               JxNum(R, K);
               Exit;
             End;
    End;
  End;
  Case Kind Of
    0 : JxBool(R, True);
    1 : JxBool(R, False);
    4, 6 : JxNum(R, -1);
  Else
    JxUndef(R);
  End;
End;

Procedure NatTaEvery(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxTaWalk(Argc, Argv, This_, R, 0); End;
Procedure NatTaSome(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxTaWalk(Argc, Argv, This_, R, 1); End;
Procedure NatTaForEach(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxTaWalk(Argc, Argv, This_, R, 2); End;
Procedure NatTaFind(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxTaWalk(Argc, Argv, This_, R, 3); End;
Procedure NatTaFindIndex(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxTaWalk(Argc, Argv, This_, R, 4); End;
Procedure NatTaFindLast(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxTaWalk(Argc, Argv, This_, R, 5); End;
Procedure NatTaFindLastIndex(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxTaWalk(Argc, Argv, This_, R, 6); End;

Procedure NatTaReduce(Argc, Argv : LongInt; Var This_, R : TJx);
Var Len, K : Double; Fn, Acc, V : TJx; Args : Array[0..3] Of TJx;
Begin
  If Not TaValidate(This_, Len) Then Exit;
  Fn := JxArg(Argc, Argv, 0)^;
  If Not JxIsCallable(Fn) Then
  Begin
    JxThrowType('reduce: callback is not a function');
    Exit;
  End;
  K := 0;
  If Argc >= 2 Then Acc := PJx(Argv + 16)^
  Else
  Begin
    If Len = 0 Then
    Begin
      JxThrowType('Reduce of empty array with no initial value');
      Exit;
    End;
    TaGetEl(This_.P, 0, Acc);
    K := 1;
  End;
  While K < Len Do
  Begin
    TaGetEl(This_.P, K, V);
    Args[0] := Acc; Args[1] := V; JxNum(Args[2], K); Args[3] := This_;
    If Not JxCallFn(Fn, JxUndefV, 4, LongInt(@Args[0]), Acc) Then Exit;
    K := K + 1;
  End;
  R := Acc;
End;

Procedure NatTaReduceRight(Argc, Argv : LongInt; Var This_, R : TJx);
Var Len, K : Double; Fn, Acc, V : TJx; Args : Array[0..3] Of TJx;
Begin
  If Not TaValidate(This_, Len) Then Exit;
  Fn := JxArg(Argc, Argv, 0)^;
  If Not JxIsCallable(Fn) Then
  Begin
    JxThrowType('reduceRight: callback is not a function');
    Exit;
  End;
  K := Len - 1;
  If Argc >= 2 Then Acc := PJx(Argv + 16)^
  Else
  Begin
    If Len = 0 Then
    Begin
      JxThrowType('Reduce of empty array with no initial value');
      Exit;
    End;
    TaGetEl(This_.P, K, Acc);
    K := K - 1;
  End;
  While K >= 0 Do
  Begin
    TaGetEl(This_.P, K, V);
    Args[0] := Acc; Args[1] := V; JxNum(Args[2], K); Args[3] := This_;
    If Not JxCallFn(Fn, JxUndefV, 4, LongInt(@Args[0]), Acc) Then Exit;
    K := K - 1;
  End;
  R := Acc;
End;

Procedure NatTaFill(Argc, Argv : LongInt; Var This_, R : TJx);
Var Len, K, F : Double; V : TJx;
Begin
  If Not TaValidate(This_, Len) Then Exit;
  If Not TaConv(TaType(This_.P), JxArg(Argc, Argv, 0)^, V) Then Exit;
  If Not TaRel(JxArg(Argc, Argv, 1)^, Len, 0, K) Then Exit;
  If Not TaRel(JxArg(Argc, Argv, 2)^, Len, Len, F) Then Exit;
  If Not TaValidate(This_, Len) Then Exit;
  If F > Len Then F := Len;
  While K < F Do
  Begin
    TaRawSet(TaType(This_.P), TaAddr(This_.P, K), V);
    K := K + 1;
  End;
  R := This_;
End;

{ Kind 0 includes, 1 indexOf, 2 lastIndexOf }
Procedure JxTaSearch(Argc, Argv : LongInt; Var This_, R : TJx; Kind : LongInt);
Var Len, K, N : Double; S, V : TJx;
Begin
  If Not TaValidate(This_, Len) Then Exit;
  If Kind = 0 Then JxBool(R, False) Else JxNum(R, -1);
  If Len = 0 Then Exit;
  S := JxArg(Argc, Argv, 0)^;
  If Kind = 2 Then
  Begin
    If Argc > 1 Then
    Begin
      If Not JxToIntOrInf(PJx(Argv + 16)^, N) Then Exit;
    End
    Else N := Len - 1;
    If N = JxInf(True) Then Exit;
    If N >= 0 Then
    Begin
      If N > Len - 1 Then N := Len - 1;
      K := N;
    End
    Else K := Len + N;
    While K >= 0 Do
    Begin
      If TaValidIdx(This_.P, K) Then
      Begin
        TaGetEl(This_.P, K, V);
        If JxStrictEq(V, S) Then
        Begin
          JxNum(R, K);
          Exit;
        End;
      End;
      K := K - 1;
    End;
    Exit;
  End;
  If Not JxToIntOrInf(JxArg(Argc, Argv, 1)^, N) Then Exit;
  If N = JxInf(False) Then Exit;
  If N >= 0 Then K := N
  Else
  Begin
    K := Len + N;
    If K < 0 Then K := 0;
  End;
  While K < Len Do
  Begin
    TaGetEl(This_.P, K, V);
    If Kind = 0 Then
    Begin
      If JxSameValueZero(V, S) Then
      Begin
        JxBool(R, True);
        Exit;
      End;
    End
    Else If TaValidIdx(This_.P, K) And JxStrictEq(V, S) Then
    Begin
      JxNum(R, K);
      Exit;
    End;
    K := K + 1;
  End;
End;

Procedure NatTaIncludes(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxTaSearch(Argc, Argv, This_, R, 0); End;
Procedure NatTaIndexOf(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxTaSearch(Argc, Argv, This_, R, 1); End;
Procedure NatTaLastIndexOf(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxTaSearch(Argc, Argv, This_, R, 2); End;

Procedure NatTaJoin(Argc, Argv : LongInt; Var This_, R : TJx);
Var Len, K : Double; Sep, Acc, S : LongInt; V : TJx;
Begin
  If Not TaValidate(This_, Len) Then Exit;
  If JxArg(Argc, Argv, 0)^.K = JX_UNDEF Then Sep := JxCharStr(44)
  Else If Not JxToStr(JxArg(Argc, Argv, 0)^, Sep) Then Exit;
  Acc := JxAt[A_EMPTY];
  K := 0;
  While K < Len Do
  Begin
    If K > 0 Then Acc := JxConcat(Acc, Sep);
    TaGetEl(This_.P, K, V);
    If V.K <> JX_UNDEF Then
    Begin
      If Not JxToStr(V, S) Then Exit;
      Acc := JxConcat(Acc, S);
    End;
    K := K + 1;
  End;
  JxStrV(R, Acc);
End;

Procedure NatTaToLocale(Argc, Argv : LongInt; Var This_, R : TJx);
Var Len, K : Double; Acc, S : LongInt; V, X : TJx;
Begin
  If Not TaValidate(This_, Len) Then Exit;
  Acc := JxAt[A_EMPTY];
  K := 0;
  While K < Len Do
  Begin
    If K > 0 Then Acc := JxConcat(Acc, JxCharStr(44));
    TaGetEl(This_.P, K, V);
    If (V.K <> JX_UNDEF) And (V.K <> JX_NULL) Then
    Begin
      If Not JxInvoke(V, JxAtomP('toLocaleString'), 0, 0, X) Then Exit;
      If Not JxToStr(X, S) Then Exit;
      Acc := JxConcat(Acc, S);
    End;
    K := K + 1;
  End;
  JxStrV(R, Acc);
End;

Procedure NatTaReverse(Argc, Argv : LongInt; Var This_, R : TJx);
Var Len : Double; I, J, T : LongInt; A, B : TJx;
Begin
  If Not TaValidate(This_, Len) Then Exit;
  T := TaType(This_.P);
  I := 0; J := Trunc(Len) - 1;
  While I < J Do
  Begin
    TaRawGet(T, TaAddr(This_.P, I), A);
    TaRawGet(T, TaAddr(This_.P, J), B);
    TaRawSet(T, TaAddr(This_.P, I), B);
    TaRawSet(T, TaAddr(This_.P, J), A);
    Inc(I); Dec(J);
  End;
  R := This_;
End;

Procedure NatTaCopyWithin(Argc, Argv : LongInt; Var This_, R : TJx);
Var Len, To_, Fr, Fin, Cnt : Double; Sz, I, N, Src, Dst : LongInt;
Begin
  If Not TaValidate(This_, Len) Then Exit;
  If Not TaRel(JxArg(Argc, Argv, 0)^, Len, 0, To_) Then Exit;
  If Not TaRel(JxArg(Argc, Argv, 1)^, Len, 0, Fr) Then Exit;
  If Not TaRel(JxArg(Argc, Argv, 2)^, Len, Len, Fin) Then Exit;
  Cnt := Fin - Fr;
  If Len - To_ < Cnt Then Cnt := Len - To_;
  R := This_;
  If Cnt <= 0 Then Exit;
  If Not TaValidate(This_, Len) Then Exit;
  Sz := TaSize(TaType(This_.P));
  { la longueur peut avoir diminue }
  If Fr + Cnt > Len Then Cnt := Len - Fr;
  If To_ + Cnt > Len Then Cnt := Len - To_;
  If Cnt <= 0 Then Exit;
  N := Trunc(Cnt) * Sz;
  Src := TaAddr(This_.P, Fr); Dst := TaAddr(This_.P, To_);
  If Dst < Src Then
    For I := 0 To N - 1 Do PByteP(Dst + I)^ := PByteP(Src + I)^
  Else
    For I := N - 1 DownTo 0 Do PByteP(Dst + I)^ := PByteP(Src + I)^;
End;

{ comparaison pour sort : Fn indefini => ordre numerique }
Function TaCmp(Var Fn, A, B : TJx; Var C : Double) : Boolean;
Var Args : Array[0..1] Of TJx; X : TJx; D : Double;
Begin
  TaCmp := False;
  If Fn.K <> JX_UNDEF Then
  Begin
    Args[0] := A; Args[1] := B;
    If Not JxCallFn(Fn, JxUndefV, 2, LongInt(@Args[0]), X) Then Exit;
    If Not JxToNum(X, D) Then Exit;
    If JxIsNaN(D) Then D := 0;
    C := D;
    TaCmp := True;
    Exit;
  End;
  If A.K = JX_BIGINT Then C := JxBigCmp(A.P, B.P)
  Else If JxIsNaN(A.N) And JxIsNaN(B.N) Then C := 0
  Else If JxIsNaN(A.N) Then C := 1
  Else If JxIsNaN(B.N) Then C := -1
  Else If A.N < B.N Then C := -1
  Else If A.N > B.N Then C := 1
  Else If JxIsNegZero(A.N) And Not JxIsNegZero(B.N) Then C := -1
  Else If Not JxIsNegZero(A.N) And JxIsNegZero(B.N) Then C := 1
  Else C := 0;
  TaCmp := True;
End;

{ tri fusion stable de la liste L (VALS) de N elements }
Function TaSortList(L, N : LongInt; Var Fn : TJx) : Boolean;
Var T, W, I, J, K, Lo, Mid, Hi : LongInt; C : Double;
Begin
  TaSortList := False;
  T := JxValsNew(N);
  W := 1;
  While W < N Do
  Begin
    Lo := 0;
    While Lo < N Do
    Begin
      Mid := Lo + W; Hi := Lo + 2 * W;
      If Mid > N Then Mid := N;
      If Hi > N Then Hi := N;
      I := Lo; J := Mid; K := Lo;
      While (I < Mid) And (J < Hi) Do
      Begin
        If Not TaCmp(Fn, JxValAt(L, J)^, JxValAt(L, I)^, C) Then Exit;
        If C < 0 Then
        Begin
          JxValAt(T, K)^ := JxValAt(L, J)^;
          Inc(J);
        End
        Else
        Begin
          JxValAt(T, K)^ := JxValAt(L, I)^;
          Inc(I);
        End;
        Inc(K);
      End;
      While I < Mid Do
      Begin
        JxValAt(T, K)^ := JxValAt(L, I)^;
        Inc(I); Inc(K);
      End;
      While J < Hi Do
      Begin
        JxValAt(T, K)^ := JxValAt(L, J)^;
        Inc(J); Inc(K);
      End;
      Lo := Hi;
    End;
    For I := 0 To N - 1 Do JxValAt(L, I)^ := JxValAt(T, I)^;
    W := W * 2;
  End;
  TaSortList := True;
End;

Function TaSortedList(O : LongInt; Len : Double; Var Fn : TJx; Var L : LongInt) : Boolean;
Var I, N : LongInt;
Begin
  TaSortedList := False;
  N := Trunc(Len);
  L := JxValsNew(N);
  For I := 0 To N - 1 Do TaGetEl(O, I, JxValAt(L, I)^);
  TaSortedList := TaSortList(L, N, Fn);
End;

Procedure NatTaSort(Argc, Argv : LongInt; Var This_, R : TJx);
Var Fn : TJx; Len : Double; L, I : LongInt;
Begin
  Fn := JxArg(Argc, Argv, 0)^;
  If (Fn.K <> JX_UNDEF) And Not JxIsCallable(Fn) Then
  Begin
    JxThrowType('The comparison function must be either a function or undefined');
    Exit;
  End;
  If Not TaValidate(This_, Len) Then Exit;
  If Not TaSortedList(This_.P, Len, Fn, L) Then Exit;
  For I := 0 To Trunc(Len) - 1 Do
    If TaValidIdx(This_.P, I) Then TaRawSet(TaType(This_.P), TaAddr(This_.P, I), JxValAt(L, I)^);
  R := This_;
End;

Procedure NatTaToSorted(Argc, Argv : LongInt; Var This_, R : TJx);
Var Fn : TJx; Len : Double; L, I, A : LongInt;
Begin
  Fn := JxArg(Argc, Argv, 0)^;
  If (Fn.K <> JX_UNDEF) And Not JxIsCallable(Fn) Then
  Begin
    JxThrowType('The comparison function must be either a function or undefined');
    Exit;
  End;
  If Not TaValidate(This_, Len) Then Exit;
  A := TaNewOf(TaType(This_.P), Len);
  If A = 0 Then Exit;
  If Not TaSortedList(This_.P, Len, Fn, L) Then Exit;
  For I := 0 To Trunc(Len) - 1 Do TaRawSet(TaType(A), TaAddr(A, I), JxValAt(L, I)^);
  JxObjV(R, A);
End;

Procedure NatTaToReversed(Argc, Argv : LongInt; Var This_, R : TJx);
Var Len : Double; A, I, N : LongInt; V : TJx;
Begin
  If Not TaValidate(This_, Len) Then Exit;
  A := TaNewOf(TaType(This_.P), Len);
  If A = 0 Then Exit;
  N := Trunc(Len);
  For I := 0 To N - 1 Do
  Begin
    TaGetEl(This_.P, N - 1 - I, V);
    TaRawSet(TaType(A), TaAddr(A, I), V);
  End;
  JxObjV(R, A);
End;

Procedure NatTaWith(Argc, Argv : LongInt; Var This_, R : TJx);
Var Len, Rel, Idx : Double; A, I : LongInt; V, X : TJx;
Begin
  If Not TaValidate(This_, Len) Then Exit;
  If Not JxToIntOrInf(JxArg(Argc, Argv, 0)^, Rel) Then Exit;
  If Rel >= 0 Then Idx := Rel Else Idx := Len + Rel;
  If Not TaConv(TaType(This_.P), JxArg(Argc, Argv, 1)^, V) Then Exit;
  If Not TaValidIdx(This_.P, Idx) Then
  Begin
    JxThrowRange('Invalid typed array index');
    Exit;
  End;
  A := TaNewOf(TaType(This_.P), Len);
  If A = 0 Then Exit;
  For I := 0 To Trunc(Len) - 1 Do
  Begin
    If I = Idx Then X := V
    Else
    Begin
      TaGetEl(This_.P, I, X);
      If X.K = JX_UNDEF Then
        If Not TaConv(TaType(A), X, X) Then Exit;
    End;
    TaRawSet(TaType(A), TaAddr(A, I), X);
  End;
  JxObjV(R, A);
End;

Procedure NatTaMap(Argc, Argv : LongInt; Var This_, R : TJx);
Var Len, K : Double; Fn, Th, V, X : TJx; Args : Array[0..2] Of TJx;
Begin
  If Not TaValidate(This_, Len) Then Exit;
  Fn := JxArg(Argc, Argv, 0)^; Th := JxArg(Argc, Argv, 1)^;
  If Not JxIsCallable(Fn) Then
  Begin
    JxThrowType('map: callback is not a function');
    Exit;
  End;
  If Not TaSpeciesLen(This_.P, Len, R) Then Exit;
  K := 0;
  While K < Len Do
  Begin
    TaGetEl(This_.P, K, V);
    Args[0] := V; JxNum(Args[1], K); Args[2] := This_;
    If Not JxCallFn(Fn, Th, 3, LongInt(@Args[0]), X) Then Exit;
    If Not JxSetOrThrow(R.P, JxNumKey(K), X) Then Exit;
    K := K + 1;
  End;
End;

Procedure NatTaFilter(Argc, Argv : LongInt; Var This_, R : TJx);
Var Len, K : Double; Fn, Th, V, X : TJx; Args : Array[0..2] Of TJx; L, I : LongInt;
Begin
  If Not TaValidate(This_, Len) Then Exit;
  Fn := JxArg(Argc, Argv, 0)^; Th := JxArg(Argc, Argv, 1)^;
  If Not JxIsCallable(Fn) Then
  Begin
    JxThrowType('filter: callback is not a function');
    Exit;
  End;
  L := JxNewArray(0);
  K := 0;
  While K < Len Do
  Begin
    TaGetEl(This_.P, K, V);
    Args[0] := V; JxNum(Args[1], K); Args[2] := This_;
    If Not JxCallFn(Fn, Th, 3, LongInt(@Args[0]), X) Then Exit;
    If JxToBool(X) Then JxArrPush(L, V);
    K := K + 1;
  End;
  If Not TaSpeciesLen(This_.P, JxElNum(L), R) Then Exit;
  For I := 0 To JxElNum(L) - 1 Do
    If Not JxSetOrThrow(R.P, JxIdxKey(I), JxEl(L, I)^) Then Exit;
End;

Procedure NatTaSlice(Argc, Argv : LongInt; Var This_, R : TJx);
Var Len, K, F, Cnt : Double; T, I, N : LongInt; V : TJx;
Begin
  If Not TaValidate(This_, Len) Then Exit;
  If Not TaRel(JxArg(Argc, Argv, 0)^, Len, 0, K) Then Exit;
  If Not TaRel(JxArg(Argc, Argv, 1)^, Len, Len, F) Then Exit;
  Cnt := F - K;
  If Cnt < 0 Then Cnt := 0;
  If Not TaSpeciesLen(This_.P, Cnt, R) Then Exit;
  If Cnt <= 0 Then Exit;
  If Not TaValidate(This_, Len) Then Exit;
  If F > Len Then F := Len;
  Cnt := F - K;
  If Cnt <= 0 Then Exit;
  T := TaType(This_.P);
  If TaType(R.P) = T Then
  Begin
    N := Trunc(Cnt) * TaSize(T);
    If TaLen(R.P) * TaSize(T) < N Then N := Trunc(TaLen(R.P)) * TaSize(T);
    For I := 0 To N - 1 Do PByteP(TaAddr(R.P, 0) + I)^ := PByteP(TaAddr(This_.P, K) + I)^;
  End
  Else
  Begin
    I := 0;
    While K < F Do
    Begin
      TaGetEl(This_.P, K, V);
      If Not JxSetOrThrow(R.P, JxIdxKey(I), V) Then Exit;
      K := K + 1; Inc(I);
    End;
  End;
End;

Procedure NatTaSubarray(Argc, Argv : LongInt; Var This_, R : TJx);
Var Len, B, E, Off : Double; O, T : LongInt; Args : Array[0..2] Of TJx; N : LongInt;
Begin
  If Not TaIsTA(This_) Then
  Begin
    JxThrowType('this is not a typed array.');
    Exit;
  End;
  O := This_.P; T := TaType(O);
  Len := TaLen(O);
  If Not TaRel(JxArg(Argc, Argv, 0)^, Len, 0, B) Then Exit;
  If (JxSlot(O, 2)^.N < 0) And (JxArg(Argc, Argv, 1)^.K = JX_UNDEF) Then N := 2
  Else
  Begin
    If Not TaRel(JxArg(Argc, Argv, 1)^, Len, Len, E) Then Exit;
    N := 3;
    E := E - B;
    If E < 0 Then E := 0;
    JxNum(Args[2], E);
  End;
  Off := TaOff(O) + B * TaSize(T);
  JxObjV(Args[0], TaBuf(O));
  JxNum(Args[1], Off);
  TaSpeciesCreate(O, N, LongInt(@Args[0]), R);
End;

Procedure NatTaSet(Argc, Argv : LongInt; Var This_, R : TJx);
Var Off, TLen, SLen, K : Double; Src : TJx; O, S, Tmp, I, N, Sz, Ob : LongInt; V : TJx; Same : Boolean;
Begin
  If Not TaIsTA(This_) Then
  Begin
    JxThrowType('this is not a typed array.');
    Exit;
  End;
  O := This_.P;
  If Not JxToIntOrInf(JxArg(Argc, Argv, 1)^, Off) Then Exit;
  If Off < 0 Then
  Begin
    JxThrowRange('offset is out of bounds');
    Exit;
  End;
  Src := JxArg(Argc, Argv, 0)^;
  If TaIsTA(Src) Then
  Begin
    S := Src.P;
    If Not JxTypedLen(O, TLen) Then Exit;
    If Not JxTypedLen(S, SLen) Then Exit;
    If TaIsBig(TaType(O)) <> TaIsBig(TaType(S)) Then
    Begin
      JxThrowType('Content type mismatch');
      Exit;
    End;
    If JxIsInf(Off) Or (SLen + Off > TLen) Then
    Begin
      JxThrowRange('offset is out of bounds');
      Exit;
    End;
    N := Trunc(SLen);
    Same := TaBuf(S) = TaBuf(O);
    If TaType(S) = TaType(O) Then
    Begin
      Sz := N * TaSize(TaType(O));
      JxCopy(TaAddr(S, 0), TaAddr(O, Off), Sz);
    End
    Else
    Begin
      Ob := 0;
      If Same Then
      Begin
        { copie prealable des octets de la source }
        Sz := N * TaSize(TaType(S));
        Tmp := TaNewOf(TaType(S), N);
        If Tmp = 0 Then Exit;
        JxCopy(TaAddr(S, 0), TaAddr(Tmp, 0), Sz);
        S := Tmp;
      End;
      For I := 0 To N - 1 Do
      Begin
        TaRawGet(TaType(S), TaAddr(S, I), V);
        TaRawSet(TaType(O), TaAddr(O, Off + I), V);
      End;
    End;
    JxUndef(R);
    Exit;
  End;
  If Not JxTypedLen(O, TLen) Then Exit;
  If Not JxToObj(Src, S) Then Exit;
  If Not JxLenOf(S, SLen) Then Exit;
  If JxIsInf(Off) Or (SLen + Off > TLen) Then
  Begin
    JxThrowRange('offset is out of bounds');
    Exit;
  End;
  K := 0;
  While K < SLen Do
  Begin
    If Not JxGetIdx(S, K, V) Then Exit;
    If Not TaSetEl(O, Off + K, V) Then Exit;
    K := K + 1;
  End;
  JxUndef(R);
End;

Procedure NatTaValues(Argc, Argv : LongInt; Var This_, R : TJx);
Var Len : Double;
Begin
  If TaValidate(This_, Len) Then JxArrMakeIter(This_, R, IK_VALUES);
End;

Procedure NatTaKeys(Argc, Argv : LongInt; Var This_, R : TJx);
Var Len : Double;
Begin
  If TaValidate(This_, Len) Then JxArrMakeIter(This_, R, IK_KEYS);
End;

Procedure NatTaEntries(Argc, Argv : LongInt; Var This_, R : TJx);
Var Len : Double;
Begin
  If TaValidate(This_, Len) Then JxArrMakeIter(This_, R, IK_ENTRIES);
End;

{ --- ArrayBuffer --- }
Procedure NatAbCtor(Argc, Argv : LongInt; Var This_, R : TJx);
Var Len, Max : Double; Op, M : TJx; O : LongInt;
Begin
  If JxNewTgt.K = JX_UNDEF Then
  Begin
    JxThrowType('Constructor ArrayBuffer requires ''new''');
    Exit;
  End;
  If Not JxToIndex(JxArg(Argc, Argv, 0)^, Len) Then Exit;
  Max := -1;
  Op := JxArg(Argc, Argv, 1)^;
  If Op.K = JX_OBJ Then
  Begin
    If Not JxGet(Op.P, JxAtomP('maxByteLength'), M) Then Exit;
    If M.K <> JX_UNDEF Then
      If Not JxToIndex(M, Max) Then Exit;
  End;
  O := AbAlloc(JxNewTgt, Len, Max);
  If O <> 0 Then JxObjV(R, O);
End;

Procedure NatAbIsView(Argc, Argv : LongInt; Var This_, R : TJx);
Var V : TJx;
Begin
  V := JxArg(Argc, Argv, 0)^;
  JxBool(R, (V.K = JX_OBJ) And ((JxCls(V.P) = JC_TYPEDARRAY) Or (JxCls(V.P) = JC_DATAVIEW)));
End;

Function AbThis(Var T : TJx) : Boolean;
Begin
  AbThis := AbIsBuf(T);
  If Not AbIsBuf(T) Then JxThrowType('Method ArrayBuffer.prototype method called on incompatible receiver');
End;

Procedure NatAbByteLength(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  If AbThis(This_) Then JxNum(R, AbLen(This_.P));
End;

Procedure NatAbMaxByteLength(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  If Not AbThis(This_) Then Exit;
  If AbDetached(This_.P) Then JxNum(R, 0)
  Else If JxSlot(This_.P, 2)^.N >= 0 Then JxNum(R, JxSlot(This_.P, 2)^.N)
  Else JxNum(R, AbLen(This_.P));
End;

Procedure NatAbResizable(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  If AbThis(This_) Then JxBool(R, JxSlot(This_.P, 2)^.N >= 0);
End;

Procedure NatAbDetached(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  If AbThis(This_) Then JxBool(R, AbDetached(This_.P));
End;

Procedure NatAbResize(Argc, Argv : LongInt; Var This_, R : TJx);
Var N, Old : Double; B : LongInt;
Begin
  If Not AbThis(This_) Then Exit;
  B := This_.P;
  If JxSlot(B, 2)^.N < 0 Then
  Begin
    JxThrowType('Method ArrayBuffer.prototype.resize called on incompatible receiver');
    Exit;
  End;
  If Not JxToIndex(JxArg(Argc, Argv, 0)^, N) Then Exit;
  If AbDetached(B) Then
  Begin
    JxThrowType('Cannot perform ArrayBuffer.prototype.resize on a detached ArrayBuffer');
    Exit;
  End;
  If N > JxSlot(B, 2)^.N Then
  Begin
    JxThrowRange('ArrayBuffer.prototype.resize: Invalid length parameter');
    Exit;
  End;
  Old := AbLen(B);
  If N > Old Then JxZero(AbData(B) + Trunc(Old), Trunc(N - Old));
  JxNum(JxSlot(B, 1)^, N);
  JxUndef(R);
End;

Procedure NatAbSlice(Argc, Argv : LongInt; Var This_, R : TJx);
Var Len, F, L, NewLen : Double; B : LongInt; C, A : TJx; I : LongInt;
Begin
  If Not AbThis(This_) Then Exit;
  B := This_.P;
  If AbDetached(B) Then
  Begin
    JxThrowType('Cannot perform ArrayBuffer.prototype.slice on a detached ArrayBuffer');
    Exit;
  End;
  Len := AbLen(B);
  If Not TaRel(JxArg(Argc, Argv, 0)^, Len, 0, F) Then Exit;
  If Not TaRel(JxArg(Argc, Argv, 1)^, Len, Len, L) Then Exit;
  NewLen := L - F;
  If NewLen < 0 Then NewLen := 0;
  If Not JxSpeciesCtor(B, JI_ABCTOR, C) Then Exit;
  JxNum(A, NewLen);
  If Not JxConstruct(C, 1, LongInt(@A), C, R) Then Exit;
  If Not AbIsBuf(R) Then
  Begin
    JxThrowType('ArrayBuffer subclass returned this from species constructor');
    Exit;
  End;
  If AbDetached(R.P) Then
  Begin
    JxThrowType('Cannot perform ArrayBuffer.prototype.slice on a detached ArrayBuffer');
    Exit;
  End;
  If R.P = B Then
  Begin
    JxThrowType('ArrayBuffer subclass returned this from species constructor');
    Exit;
  End;
  If AbLen(R.P) < NewLen Then
  Begin
    JxThrowType('Species constructor returned a too small buffer');
    Exit;
  End;
  If AbDetached(B) Then
  Begin
    JxThrowType('Cannot perform ArrayBuffer.prototype.slice on a detached ArrayBuffer');
    Exit;
  End;
  Len := AbLen(B);
  If F > Len Then Exit;
  If F + NewLen > Len Then NewLen := Len - F;
  For I := 0 To Trunc(NewLen) - 1 Do PByteP(AbData(R.P) + I)^ := PByteP(AbData(B) + Trunc(F) + I)^;
End;

{ transfer / transferToFixedLength }
Procedure JxAbTransfer(Argc, Argv : LongInt; Var This_, R : TJx; Fixed : Boolean);
Var N, Max, Old : Double; B, O, D : LongInt; NT : TJx;
Begin
  If Not AbThis(This_) Then Exit;
  B := This_.P;
  If JxArg(Argc, Argv, 0)^.K = JX_UNDEF Then N := AbLen(B)
  Else If Not JxToIndex(JxArg(Argc, Argv, 0)^, N) Then Exit;
  If AbDetached(B) Then
  Begin
    JxThrowType('Cannot perform ArrayBuffer.prototype.transfer on a detached ArrayBuffer');
    Exit;
  End;
  If Fixed Or (JxSlot(B, 2)^.N < 0) Then Max := -1 Else Max := JxSlot(B, 2)^.N;
  If (Max >= 0) And (N > Max) Then
  Begin
    JxThrowRange('ArrayBuffer.prototype.transfer: Invalid length parameter');
    Exit;
  End;
  JxObjV(NT, JxIntr[JI_ABCTOR]);
  O := AbAlloc(NT, N, Max);
  If O = 0 Then Exit;
  Old := AbLen(B);
  If Old > N Then Old := N;
  JxCopy(AbData(B), AbData(O), Trunc(Old));
  AbDetach(B);
  JxObjV(R, O);
End;

Procedure NatAbTransfer(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxAbTransfer(Argc, Argv, This_, R, False); End;
Procedure NatAbTransferFixed(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxAbTransfer(Argc, Argv, This_, R, True); End;

{ --- DataView --- }
Function DvLen(O : LongInt; Var Len : Double) : Boolean;
Var B : LongInt; Bl, Off, L : Double;
Begin
  DvLen := False;
  B := JxSlot(O, 0)^.P;
  If AbDetached(B) Then Exit;
  Bl := AbLen(B); Off := JxSlot(O, 1)^.N; L := JxSlot(O, 2)^.N;
  If Off > Bl Then Exit;
  If L < 0 Then L := Bl - Off
  Else If Off + L > Bl Then Exit;
  Len := L;
  DvLen := True;
End;

Procedure NatDvCtor(Argc, Argv : LongInt; Var This_, R : TJx);
Var B, L : TJx; Off, Bl, VL : Double; O : LongInt; Track : Boolean;
Begin
  If JxNewTgt.K = JX_UNDEF Then
  Begin
    JxThrowType('Constructor DataView requires ''new''');
    Exit;
  End;
  B := JxArg(Argc, Argv, 0)^;
  If Not AbIsBuf(B) Then
  Begin
    JxThrowType('First argument to DataView constructor must be an ArrayBuffer');
    Exit;
  End;
  If Not JxToIndex(JxArg(Argc, Argv, 1)^, Off) Then Exit;
  If AbDetached(B.P) Then
  Begin
    JxThrowType('Cannot perform DataView constructor on a detached ArrayBuffer');
    Exit;
  End;
  Bl := AbLen(B.P);
  If Off > Bl Then
  Begin
    JxThrowRange('Start offset is outside the bounds of the buffer');
    Exit;
  End;
  L := JxArg(Argc, Argv, 2)^;
  Track := False; VL := 0;
  If L.K = JX_UNDEF Then
  Begin
    If JxSlot(B.P, 2)^.N >= 0 Then Track := True Else VL := Bl - Off;
  End
  Else
  Begin
    If Not JxToIndex(L, VL) Then Exit;
    If Off + VL > Bl Then
    Begin
      JxThrowRange('Invalid DataView length');
      Exit;
    End;
  End;
  O := JxCreateFromCtor(JxNewTgt, JC_DATAVIEW, JI_DVPROTO);
  If JxExc Then Exit;
  If AbDetached(B.P) Then
  Begin
    JxThrowType('Cannot perform DataView constructor on a detached ArrayBuffer');
    Exit;
  End;
  Bl := AbLen(B.P);
  If Off > Bl Then
  Begin
    JxThrowRange('Start offset is outside the bounds of the buffer');
    Exit;
  End;
  If (L.K <> JX_UNDEF) And (Off + VL > Bl) Then
  Begin
    JxThrowRange('Invalid DataView length');
    Exit;
  End;
  JxSlot(O, 0)^ := B;
  JxNum(JxSlot(O, 1)^, Off);
  If Track Then JxNum(JxSlot(O, 2)^, -1) Else JxNum(JxSlot(O, 2)^, VL);
  JxObjV(R, O);
End;

Function DvThis(Var T : TJx) : Boolean;
Begin
  DvThis := (T.K = JX_OBJ) And (JxCls(T.P) = JC_DATAVIEW);
  If Not ((T.K = JX_OBJ) And (JxCls(T.P) = JC_DATAVIEW)) Then
    JxThrowType('Receiver is not a DataView');
End;

Procedure NatDvBuffer(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  If DvThis(This_) Then R := JxSlot(This_.P, 0)^;
End;

Procedure NatDvByteLength(Argc, Argv : LongInt; Var This_, R : TJx);
Var L : Double;
Begin
  If Not DvThis(This_) Then Exit;
  If Not DvLen(This_.P, L) Then L := 0;
  JxNum(R, L);
End;

Procedure NatDvByteOffset(Argc, Argv : LongInt; Var This_, R : TJx);
Var L : Double;
Begin
  If Not DvThis(This_) Then Exit;
  If Not DvLen(This_.P, L) Then JxNum(R, 0) Else JxNum(R, JxSlot(This_.P, 1)^.N);
End;

{ GetViewValue / SetViewValue }
Procedure JxDvAccess(Argc, Argv : LongInt; Var This_, R : TJx; T : LongInt; IsSet : Boolean);
Var Idx, L : Double; V : TJx; Little : Boolean; A, Sz, I : LongInt; Buf : Array[0..7] Of Byte;
Begin
  If Not DvThis(This_) Then Exit;
  If Not JxToIndex(JxArg(Argc, Argv, 0)^, Idx) Then Exit;
  If IsSet Then
  Begin
    If Not TaConv(T, JxArg(Argc, Argv, 1)^, V) Then Exit;
    Little := JxToBool(JxArg(Argc, Argv, 2)^);
  End
  Else Little := JxToBool(JxArg(Argc, Argv, 1)^);
  If Not DvLen(This_.P, L) Then
  Begin
    JxThrowType('DataView is detached or out of bounds');
    Exit;
  End;
  Sz := TaSize(T);
  If Idx + Sz > L Then
  Begin
    JxThrowRange('Offset is outside the bounds of the DataView');
    Exit;
  End;
  A := AbData(JxSlot(This_.P, 0)^.P) + Trunc(JxSlot(This_.P, 1)^.N) + Trunc(Idx);
  If IsSet Then
  Begin
    TaRawSet(T, LongInt(@Buf[0]), V);
    For I := 0 To Sz - 1 Do
      If Little Then PByteP(A + I)^ := Buf[I] Else PByteP(A + I)^ := Buf[Sz - 1 - I];
    JxUndef(R);
  End
  Else
  Begin
    For I := 0 To Sz - 1 Do
      If Little Then Buf[I] := PByteP(A + I)^ Else Buf[Sz - 1 - I] := PByteP(A + I)^;
    TaRawGet(T, LongInt(@Buf[0]), R);
  End;
End;

Procedure NatDvGetI8(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDvAccess(Argc, Argv, This_, R, TA_I8, False); End;
Procedure NatDvGetU8(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDvAccess(Argc, Argv, This_, R, TA_U8, False); End;
Procedure NatDvGetI16(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDvAccess(Argc, Argv, This_, R, TA_I16, False); End;
Procedure NatDvGetU16(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDvAccess(Argc, Argv, This_, R, TA_U16, False); End;
Procedure NatDvGetI32(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDvAccess(Argc, Argv, This_, R, TA_I32, False); End;
Procedure NatDvGetU32(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDvAccess(Argc, Argv, This_, R, TA_U32, False); End;
Procedure NatDvGetF16(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDvAccess(Argc, Argv, This_, R, TA_F16, False); End;
Procedure NatDvGetF32(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDvAccess(Argc, Argv, This_, R, TA_F32, False); End;
Procedure NatDvGetF64(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDvAccess(Argc, Argv, This_, R, TA_F64, False); End;
Procedure NatDvGetBI64(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDvAccess(Argc, Argv, This_, R, TA_BI64, False); End;
Procedure NatDvGetBU64(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDvAccess(Argc, Argv, This_, R, TA_BU64, False); End;
Procedure NatDvSetI8(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDvAccess(Argc, Argv, This_, R, TA_I8, True); End;
Procedure NatDvSetU8(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDvAccess(Argc, Argv, This_, R, TA_U8, True); End;
Procedure NatDvSetI16(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDvAccess(Argc, Argv, This_, R, TA_I16, True); End;
Procedure NatDvSetU16(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDvAccess(Argc, Argv, This_, R, TA_U16, True); End;
Procedure NatDvSetI32(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDvAccess(Argc, Argv, This_, R, TA_I32, True); End;
Procedure NatDvSetU32(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDvAccess(Argc, Argv, This_, R, TA_U32, True); End;
Procedure NatDvSetF16(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDvAccess(Argc, Argv, This_, R, TA_F16, True); End;
Procedure NatDvSetF32(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDvAccess(Argc, Argv, This_, R, TA_F32, True); End;
Procedure NatDvSetF64(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDvAccess(Argc, Argv, This_, R, TA_F64, True); End;
Procedure NatDvSetBI64(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDvAccess(Argc, Argv, This_, R, TA_BI64, True); End;
Procedure NatDvSetBU64(Argc, Argv : LongInt; Var This_, R : TJx); Begin JxDvAccess(Argc, Argv, This_, R, TA_BU64, True); End;

{ Math.f16round }
Procedure NatMathF16Round(Argc, Argv : LongInt; Var This_, R : TJx);
Var D : Double;
Begin
  If JxToNum(JxArg(Argc, Argv, 0)^, D) Then JxNum(R, TaDecF(TaEncF(D, 5, 10), 5, 10));
End;

Procedure JxInitTyped;
Var Ab, Abp, Ta, Tap, Dv, Dvp, T, C, P, F : LongInt; V : TJx;
Begin
  { ArrayBuffer }
  Abp := JxObjNew(JC_OBJECT, JxIntr[JI_OBJPROTO]);
  JxIntr[JI_ABPROTO] := Abp;
  Ab := JxMakeCtor('ArrayBuffer', NatAbCtor, 1, Abp);
  JxIntr[JI_ABCTOR] := Ab;
  JxDefGlobal('ArrayBuffer', Ab);
  JxDefMethod(Ab, 'isView', NatAbIsView, 1);
  JxDefGetterK(Ab, JxWks[JW_SPECIES], NatGetSpecies);
  JxDefGetter(Abp, 'byteLength', NatAbByteLength);
  JxDefGetter(Abp, 'detached', NatAbDetached);
  JxDefGetter(Abp, 'maxByteLength', NatAbMaxByteLength);
  JxDefGetter(Abp, 'resizable', NatAbResizable);
  JxDefMethod(Abp, 'resize', NatAbResize, 1);
  JxDefMethod(Abp, 'slice', NatAbSlice, 2);
  JxDefMethod(Abp, 'transfer', NatAbTransfer, 0);
  JxDefMethod(Abp, 'transferToFixedLength', NatAbTransferFixed, 0);
  JxDefStr(Abp, JxWks[JW_TOSTRINGTAG], JxAtomP('ArrayBuffer'), JP_C);
  { %TypedArray% }
  Tap := JxObjNew(JC_OBJECT, JxIntr[JI_OBJPROTO]);
  JxIntr[JI_TAPROTO] := Tap;
  Ta := JxMakeCtor('TypedArray', NatTaAbstract, 0, Tap);
  JxIntr[JI_TACTOR] := Ta;
  JxDefMethod(Ta, 'from', NatTaFrom, 1);
  JxDefMethod(Ta, 'of', NatTaOf, 0);
  JxDefGetterK(Ta, JxWks[JW_SPECIES], NatGetSpecies);
  JxDefMethod(Tap, 'at', NatTaAt, 1);
  JxDefGetter(Tap, 'buffer', NatTaBuffer);
  JxDefGetter(Tap, 'byteLength', NatTaByteLength);
  JxDefGetter(Tap, 'byteOffset', NatTaByteOffset);
  JxDefMethod(Tap, 'copyWithin', NatTaCopyWithin, 2);
  JxDefMethod(Tap, 'entries', NatTaEntries, 0);
  JxDefMethod(Tap, 'every', NatTaEvery, 1);
  JxDefMethod(Tap, 'fill', NatTaFill, 1);
  JxDefMethod(Tap, 'filter', NatTaFilter, 1);
  JxDefMethod(Tap, 'find', NatTaFind, 1);
  JxDefMethod(Tap, 'findIndex', NatTaFindIndex, 1);
  JxDefMethod(Tap, 'findLast', NatTaFindLast, 1);
  JxDefMethod(Tap, 'findLastIndex', NatTaFindLastIndex, 1);
  JxDefMethod(Tap, 'forEach', NatTaForEach, 1);
  JxDefMethod(Tap, 'includes', NatTaIncludes, 1);
  JxDefMethod(Tap, 'indexOf', NatTaIndexOf, 1);
  JxDefMethod(Tap, 'join', NatTaJoin, 1);
  JxDefMethod(Tap, 'keys', NatTaKeys, 0);
  JxDefMethod(Tap, 'lastIndexOf', NatTaLastIndexOf, 1);
  JxDefGetter(Tap, 'length', NatTaLength);
  JxDefMethod(Tap, 'map', NatTaMap, 1);
  JxDefMethod(Tap, 'reduce', NatTaReduce, 1);
  JxDefMethod(Tap, 'reduceRight', NatTaReduceRight, 1);
  JxDefMethod(Tap, 'reverse', NatTaReverse, 0);
  JxDefMethod(Tap, 'set', NatTaSet, 1);
  JxDefMethod(Tap, 'slice', NatTaSlice, 2);
  JxDefMethod(Tap, 'some', NatTaSome, 1);
  JxDefMethod(Tap, 'sort', NatTaSort, 1);
  JxDefMethod(Tap, 'subarray', NatTaSubarray, 2);
  JxDefMethod(Tap, 'toLocaleString', NatTaToLocale, 0);
  JxDefMethod(Tap, 'toReversed', NatTaToReversed, 0);
  JxDefMethod(Tap, 'toSorted', NatTaToSorted, 1);
  JxDefMethod(Tap, 'with', NatTaWith, 2);
  { toString : la meme fonction que Array.prototype.toString }
  If JxGet(JxIntr[JI_ARRPROTO], JxAt[A_TOSTRING], V) Then JxDefData(Tap, JxAt[A_TOSTRING], V, JP_WC);
  F := JxDefMethod(Tap, 'values', NatTaValues, 0);
  JxObjV(V, F);
  JxDefData(Tap, JxWks[JW_ITERATOR], V, JP_WC);
  JxDefAcc(Tap, JxWks[JW_TOSTRINGTAG], JxNewGetter(JxWks[JW_TOSTRINGTAG], NatTaTag), 0, JP_C);
  { constructeurs concrets }
  For T := 0 To TA_N - 1 Do
  Begin
    P := JxObjNew(JC_OBJECT, Tap);
    JxIntr[JI_TA0 + T] := P;
    Case T Of
      TA_I8 : C := JxMakeCtor(TaName(T), NatTaI8, 3, P);
      TA_U8 : C := JxMakeCtor(TaName(T), NatTaU8, 3, P);
      TA_U8C : C := JxMakeCtor(TaName(T), NatTaU8C, 3, P);
      TA_I16 : C := JxMakeCtor(TaName(T), NatTaI16, 3, P);
      TA_U16 : C := JxMakeCtor(TaName(T), NatTaU16, 3, P);
      TA_I32 : C := JxMakeCtor(TaName(T), NatTaI32, 3, P);
      TA_U32 : C := JxMakeCtor(TaName(T), NatTaU32, 3, P);
      TA_F32 : C := JxMakeCtor(TaName(T), NatTaF32, 3, P);
      TA_F64 : C := JxMakeCtor(TaName(T), NatTaF64, 3, P);
      TA_BI64 : C := JxMakeCtor(TaName(T), NatTaBI64, 3, P);
      TA_BU64 : C := JxMakeCtor(TaName(T), NatTaBU64, 3, P);
    Else
      C := JxMakeCtor(TaName(T), NatTaF16, 3, P);
    End;
    PJxL(C + JO_PROTO)^ := Ta;
    JxIntr[JI_TACTOR0 + T] := C;
    JxDefNum(C, JxAtomP('BYTES_PER_ELEMENT'), TaSize(T), 0);
    JxDefNum(P, JxAtomP('BYTES_PER_ELEMENT'), TaSize(T), 0);
    JxDefGlobal(TaName(T), C);
  End;
  { DataView }
  Dvp := JxObjNew(JC_OBJECT, JxIntr[JI_OBJPROTO]);
  JxIntr[JI_DVPROTO] := Dvp;
  Dv := JxMakeCtor('DataView', NatDvCtor, 1, Dvp);
  JxDefGlobal('DataView', Dv);
  JxDefGetter(Dvp, 'buffer', NatDvBuffer);
  JxDefGetter(Dvp, 'byteLength', NatDvByteLength);
  JxDefGetter(Dvp, 'byteOffset', NatDvByteOffset);
  JxDefMethod(Dvp, 'getBigInt64', NatDvGetBI64, 1);
  JxDefMethod(Dvp, 'getBigUint64', NatDvGetBU64, 1);
  JxDefMethod(Dvp, 'getFloat16', NatDvGetF16, 1);
  JxDefMethod(Dvp, 'getFloat32', NatDvGetF32, 1);
  JxDefMethod(Dvp, 'getFloat64', NatDvGetF64, 1);
  JxDefMethod(Dvp, 'getInt16', NatDvGetI16, 1);
  JxDefMethod(Dvp, 'getInt32', NatDvGetI32, 1);
  JxDefMethod(Dvp, 'getInt8', NatDvGetI8, 1);
  JxDefMethod(Dvp, 'getUint16', NatDvGetU16, 1);
  JxDefMethod(Dvp, 'getUint32', NatDvGetU32, 1);
  JxDefMethod(Dvp, 'getUint8', NatDvGetU8, 1);
  JxDefMethod(Dvp, 'setBigInt64', NatDvSetBI64, 2);
  JxDefMethod(Dvp, 'setBigUint64', NatDvSetBU64, 2);
  JxDefMethod(Dvp, 'setFloat16', NatDvSetF16, 2);
  JxDefMethod(Dvp, 'setFloat32', NatDvSetF32, 2);
  JxDefMethod(Dvp, 'setFloat64', NatDvSetF64, 2);
  JxDefMethod(Dvp, 'setInt16', NatDvSetI16, 2);
  JxDefMethod(Dvp, 'setInt32', NatDvSetI32, 2);
  JxDefMethod(Dvp, 'setInt8', NatDvSetI8, 2);
  JxDefMethod(Dvp, 'setUint16', NatDvSetU16, 2);
  JxDefMethod(Dvp, 'setUint32', NatDvSetU32, 2);
  JxDefMethod(Dvp, 'setUint8', NatDvSetU8, 2);
  JxDefStr(Dvp, JxWks[JW_TOSTRINGTAG], JxAtomP('DataView'), JP_C);
  { Math.f16round, Math.fround exact }
  If JxGet(JxGlobal, JxAtomP('Math'), V) Then
  Begin
    JxDefMethod(V.P, 'f16round', NatMathF16Round, 1);
  End;
End;
