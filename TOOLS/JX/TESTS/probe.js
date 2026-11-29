var T = [
"1+2", "'a'+'b'", "var x = 5; x * 2", "[1,2,3].length", "({a:1}).a", "(function(){ return 7 })()",
"function f(n){ return n < 2 ? n : f(n-1) + f(n-2) } f(15)", "let s = 0; for (let i = 0; i < 10; i++) s += i; s",
"'abc'.toUpperCase()", "[3,1,2].sort().join()", "JSON.stringify({a:[1,2]})", "Math.sqrt(2)", "(0.1+0.2)",
"1e21 + ''", "(123.456).toFixed(2)", "parseInt('ff', 16)", "typeof null", '[..."abc"].length',
"class A { m(){ return 3 } }; new A().m()", "(() => 4)()", "var o = {x:1, y:2}; Object.keys(o).join()",
"function* g(){ yield 1; yield 2 } [...g()].join()", "new Map([[1,2]]).get(1)", "/a(b+)/.exec('xabb')[1]",
"'x-y'.replace(/-/, '+')", "2n ** 10n + ''", "new Date(0).toISOString()", "Symbol('q').toString()",
"try { null.x } catch (e) { e.name }", "new Proxy({}, {get: () => 9}).zz", "Array.from({length: 3}, (_, i) => i).join()",
"new Uint8Array([1, 2, 300]).join()", "String.fromCharCode(233)", "'é'.charCodeAt(0)", "encodeURIComponent('a b')",
"[1,[2,[3]]].flat(2).join()", "Object.entries({a:1}).join()", "Number.MAX_SAFE_INTEGER", "(-7) % 3", "(-7 >> 1)", "(-7 >>> 28)",
"var a = []; for (var i = 0; i < 1000; i++) a.push(i); a.length", "var a = []; for (var i = 0; i < 100000; i++) a.push({i}); a.length",
"(async function(){ return 1 })() instanceof Promise", "eval('1+1')", "new Function('return 5')()"
];
for (var __k = 0; __k < T.length; __k++) {
  try { print(__k, JSON.stringify(eval(T[__k]))); } catch (e) { print(__k, "ERR", e && e.message); }
}
