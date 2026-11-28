{ ==================================================================== }
{ Moteur Jx : prelude en JavaScript (Array.fromAsync)                   }
{ les fonctions du prelude s'affichent comme natives (pas de source)    }
{ ==================================================================== }

Procedure NatHToObject(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : LongInt;
Begin
  If JxToObj(JxArg(Argc, Argv, 0)^, O) Then JxObjV(R, O);
End;

Procedure NatHIsCtor(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxBool(R, JxIsCtor(JxArg(Argc, Argv, 0)^));
End;

Procedure NatHIsCallable(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxBool(R, JxIsCallable(JxArg(Argc, Argv, 0)^));
End;

Procedure NatHIsObject(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxBool(R, JxArg(Argc, Argv, 0)^.K = JX_OBJ);
End;

Procedure NatHCdp(Argc, Argv : LongInt; Var This_, R : TJx);
Var K : LongInt;
Begin
  If Not JxToKey(JxArg(Argc, Argv, 1)^, K) Then Exit;
  JxCreateDataOrThrow(JxArg(Argc, Argv, 0)^.P, K, JxArg(Argc, Argv, 2)^);
End;

Procedure NatHGetMethod(Argc, Argv : LongInt; Var This_, R : TJx);
Var K : LongInt;
Begin
  If Not JxToKey(JxArg(Argc, Argv, 1)^, K) Then Exit;
  JxGetMethod(JxArg(Argc, Argv, 0)^, K, R);
End;

Procedure NatHLengthOf(Argc, Argv : LongInt; Var This_, R : TJx);
Var D : Double;
Begin
  If JxLenOf(JxArg(Argc, Argv, 0)^.P, D) Then JxNum(R, D);
End;

Procedure NatHSetLen(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxSetOrThrow(JxArg(Argc, Argv, 0)^.P, JxAt[A_LENGTH], JxArg(Argc, Argv, 1)^);
End;

{ [iterateur, next] depuis une methode }
Procedure NatHIterFromMethod(Argc, Argv : LongInt; Var This_, R : TJx);
Var It, Nx : TJx; A : LongInt;
Begin
  If Not JxIterFromMethod(JxArg(Argc, Argv, 0)^, JxArg(Argc, Argv, 1)^, It, Nx) Then Exit;
  A := JxNewArray(0);
  JxArrPush(A, It); JxArrPush(A, Nx);
  JxObjV(R, A);
End;

Procedure NatHAsyncFromSync(Argc, Argv : LongInt; Var This_, R : TJx);
Var O : LongInt;
Begin
  O := JxObjNew(JC_OBJECT, JxIntr[JI_ASYNCFROMSYNCPROTO]);
  JxSlot(O, 0)^ := JxArg(Argc, Argv, 0)^;
  JxSlot(O, 1)^ := JxArg(Argc, Argv, 1)^;
  JxObjV(R, O);
End;

Procedure NatHCall(Argc, Argv : LongInt; Var This_, R : TJx);
Var L : LongInt; F, T : TJx; N : Double;
Begin
  F := JxArg(Argc, Argv, 0)^; T := JxArg(Argc, Argv, 1)^;
  L := JxArg(Argc, Argv, 2)^.P;
  JxCallFn(F, T, JxElNum(L), LongInt(JxEl(L, 0)), R);
End;

Procedure NatHConstruct(Argc, Argv : LongInt; Var This_, R : TJx);
Var L : LongInt; F : TJx;
Begin
  F := JxArg(Argc, Argv, 0)^;
  L := JxArg(Argc, Argv, 1)^.P;
  JxConstruct(F, JxElNum(L), LongInt(JxEl(L, 0)), F, R);
End;

Procedure NatHArrayCreate(Argc, Argv : LongInt; Var This_, R : TJx);
Var A : LongInt; D : Double; V : TJx;
Begin
  D := JxArg(Argc, Argv, 0)^.N;
  If D > 4294967295.0 Then
  Begin
    JxThrowRange('Invalid array length');
    Exit;
  End;
  A := JxNewArray(0);
  JxNum(V, D);
  JxSetOrThrow(A, JxAt[A_LENGTH], V);
  JxObjV(R, A);
End;

Procedure NatHTypeError(Argc, Argv : LongInt; Var This_, R : TJx);
Begin
  JxObjV(R, JxMakeErr(JI_TYPEERR, JxArg(Argc, Argv, 0)^.P));
End;

Procedure JxPreLine(Var Acc : LongInt; S : String);
Begin
  Acc := JxConcat(Acc, JxStrP(S + #10));
End;

Function JxPreludeSrc : LongInt;
Var A : LongInt;
Begin
  A := JxAt[A_EMPTY];
  JxPreLine(A, '(function (H) {');
  JxPreLine(A, '"use strict";');
  JxPreLine(A, 'const ToObject = H.toObject, IsCtor = H.isCtor, IsCallable = H.isCallable, IsObject = H.isObject;');
  JxPreLine(A, 'const Cdp = H.cdp, GetMethod = H.getMethod, LengthOf = H.lengthOf, SetLen = H.setLen;');
  JxPreLine(A, 'const IterFromMethod = H.iterFromMethod, AsyncFromSync = H.asyncFromSync, Call = H.call;');
  JxPreLine(A, 'const Construct = H.construct, ArrayCreate = H.arrayCreate, TypeErr = H.typeError;');
  JxPreLine(A, 'const SymAI = H.symAsyncIterator, SymI = H.symIterator;');
  JxPreLine(A, 'async function closeThrow(it, e) {');
  JxPreLine(A, '  try { const ret = GetMethod(it, "return"); if (ret !== undefined) await Call(ret, it, []); } catch (x) {}');
  JxPreLine(A, '  throw e;');
  JxPreLine(A, '}');
  JxPreLine(A, 'async function fromAsync(asyncItems, ...rest) {');
  JxPreLine(A, '  const mapfn = rest.length > 0 ? rest[0] : undefined;');
  JxPreLine(A, '  const thisArg = rest.length > 1 ? rest[1] : undefined;');
  JxPreLine(A, '  const C = this;');
  JxPreLine(A, '  let mapping = false;');
  JxPreLine(A, '  if (mapfn !== undefined) {');
  JxPreLine(A, '    if (!IsCallable(mapfn)) throw TypeErr("Array.fromAsync: mapper is not a function");');
  JxPreLine(A, '    mapping = true;');
  JxPreLine(A, '  }');
  JxPreLine(A, '  const usingAsync = GetMethod(asyncItems, SymAI);');
  JxPreLine(A, '  let it, next;');
  JxPreLine(A, '  if (usingAsync !== undefined) {');
  JxPreLine(A, '    const r = IterFromMethod(asyncItems, usingAsync); it = r[0]; next = r[1];');
  JxPreLine(A, '  } else {');
  JxPreLine(A, '    const usingSync = GetMethod(asyncItems, SymI);');
  JxPreLine(A, '    if (usingSync !== undefined) {');
  JxPreLine(A, '      const r = IterFromMethod(asyncItems, usingSync);');
  JxPreLine(A, '      it = AsyncFromSync(r[0], r[1]); next = H.afsNext;');
  JxPreLine(A, '    }');
  JxPreLine(A, '  }');
  JxPreLine(A, '  if (it !== undefined) {');
  JxPreLine(A, '    const A = IsCtor(C) ? Construct(C, []) : ArrayCreate(0);');
  JxPreLine(A, '    let k = 0;');
  JxPreLine(A, '    while (true) {');
  JxPreLine(A, '      if (k >= 9007199254740991) await closeThrow(it, TypeErr("Array.fromAsync: too many elements"));');
  JxPreLine(A, '      const res = await Call(next, it, []);');
  JxPreLine(A, '      if (!IsObject(res)) throw TypeErr("Iterator result is not an object");');
  JxPreLine(A, '      if (res.done) { SetLen(A, k); return A; }');
  JxPreLine(A, '      const v = res.value;');
  JxPreLine(A, '      let mv = v;');
  JxPreLine(A, '      if (mapping) {');
  JxPreLine(A, '        try { mv = await Call(mapfn, thisArg, [v, k]); } catch (e) { await closeThrow(it, e); }');
  JxPreLine(A, '      }');
  JxPreLine(A, '      try { Cdp(A, k, mv); } catch (e) { await closeThrow(it, e); }');
  JxPreLine(A, '      k++;');
  JxPreLine(A, '    }');
  JxPreLine(A, '  }');
  JxPreLine(A, '  const arrayLike = ToObject(asyncItems);');
  JxPreLine(A, '  const len = LengthOf(arrayLike);');
  JxPreLine(A, '  const A = IsCtor(C) ? Construct(C, [len]) : ArrayCreate(len);');
  JxPreLine(A, '  let k = 0;');
  JxPreLine(A, '  while (k < len) {');
  JxPreLine(A, '    let kv = await arrayLike[k];');
  JxPreLine(A, '    if (mapping) kv = await Call(mapfn, thisArg, [kv, k]);');
  JxPreLine(A, '    Cdp(A, k, kv);');
  JxPreLine(A, '    k++;');
  JxPreLine(A, '  }');
  JxPreLine(A, '  SetLen(A, len);');
  JxPreLine(A, '  return A;');
  JxPreLine(A, '}');
  JxPreLine(A, 'return { fromAsync };');
  JxPreLine(A, '})');
  JxPreludeSrc := A;
End;

Procedure JxInitPrelude;
Var H, Code, Prog, Sc, SaveSrc : LongInt; F, R, Hv, U, X : TJx;
Begin
  H := JxObjNew(JC_OBJECT, 0);
  JxDefMethod(H, 'toObject', NatHToObject, 1);
  JxDefMethod(H, 'isCtor', NatHIsCtor, 1);
  JxDefMethod(H, 'isCallable', NatHIsCallable, 1);
  JxDefMethod(H, 'isObject', NatHIsObject, 1);
  JxDefMethod(H, 'cdp', NatHCdp, 3);
  JxDefMethod(H, 'getMethod', NatHGetMethod, 2);
  JxDefMethod(H, 'lengthOf', NatHLengthOf, 1);
  JxDefMethod(H, 'setLen', NatHSetLen, 2);
  JxDefMethod(H, 'iterFromMethod', NatHIterFromMethod, 2);
  JxDefMethod(H, 'asyncFromSync', NatHAsyncFromSync, 2);
  JxDefMethod(H, 'call', NatHCall, 3);
  JxDefMethod(H, 'construct', NatHConstruct, 2);
  JxDefMethod(H, 'arrayCreate', NatHArrayCreate, 1);
  JxDefMethod(H, 'typeError', NatHTypeError, 1);
  X.K := JX_SYM; X.N := 0;
  X.P := JxWks[JW_ASYNCITERATOR]; JxDefData(H, JxAtomP('symAsyncIterator'), X, JP_WEC);
  X.P := JxWks[JW_ITERATOR]; JxDefData(H, JxAtomP('symIterator'), X, JP_WEC);
  If JxGet(JxIntr[JI_ASYNCFROMSYNCPROTO], JxAt[A_NEXT], X) Then JxDefData(H, JxAtomP('afsNext'), X, JP_WEC);
  { compilation sans source (affichage natif) }
  Inc(JxNoGc);
  SaveSrc := CgSrcStr;
  CgSrcStr := 0;
  Code := 0;
  Prog := ParseProgram(JxPreludeSrc, False, False, False, False, False, False, False);
  If Not LxErr Then
  Begin
    Sc := ScAnalyze(Prog, SC_SCRIPT, False);
    If Not LxErr Then Code := CompileProgram(Prog, Sc);
  End;
  CgSrcStr := SaveSrc;
  JnFreeAll;
  Dec(JxNoGc);
  If LxErr Or (Code = 0) Then
  Begin
    LxErr := False;
    Exit;
  End;
  If Not JxRunCode(Code, F) Then
  Begin
    JxExc := False;
    Exit;
  End;
  JxObjV(Hv, H);
  JxUndef(U);
  If Not JxCallFn(F, U, 1, LongInt(@Hv), R) Then
  Begin
    JxExc := False;
    Exit;
  End;
  If JxGet(R.P, JxAtomP('fromAsync'), X) Then
  Begin
    PJxL(X.P + JO_PROTO)^ := JxIntr[JI_FUNCPROTO];
    JxDefData(JxIntr[JI_ARRAYCTOR], JxAtomP('fromAsync'), X, JP_WC);
  End;
End;
