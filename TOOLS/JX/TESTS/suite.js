// ---- rx1.js ----
try {
(function () {
var r = /a(b+)c/g;
print(r.exec("xxabbbc abc"));
print(r.lastIndex);
print("2024-11-28".replace(/(\d+)-(\d+)-(\d+)/, "$3/$2/$1"));
print("a,b;;c".split(/[,;]/));
print(/^\w+@\w+\.com$/i.test("Foo@Bar.COM"));
var m = "key=val; k2=v2".match(/(?<k>\w+)=(?<v>\w+)/);
print(m.groups.k, m.groups.v, m.index);
print([..."a1b22c333".matchAll(/\d+/g)].map(x=>x[0]).join("|"));
print(/(a|ab)(c|bcd)(d*)/.exec("abcd"));
print("aaa".replace(/a*?/g, "-"));
print(/(?=(a+))a*b\1/.exec("baaabac"));
print(/(.*?)a(?!(a+)b\2c)\2(.*)/.exec("baaabaac"));
print(String(/[/]\n/), new RegExp("a/b").source);
print(/\u{1F600}/u.test("\u{1F600}"), /^.$/u.test("\u{1F600}"), /^.$/.test("\u{1F600}"));
print("ABC".replace(/b/i, function(m, p){ return "["+m+p+"]"; }));
print(/(\d{2,4})x/.exec("12345x")[1]);
print(/\bfoo\b/.test("a foo b"), /[^a-z]/.exec("abcD")[0]);

})();
} catch (e) { print("EXCEPTION rx1.js", e); }

// ---- b1.js ----
try {
(function () {
print(2n**64n, (2n**64n).toString(16), -(2n**100n) / 3n, (2n**100n) % 7n, -7n % 3n, -7n / 2n);
print(123456789012345678901234567890n * 987654321098765432109876543210n);
print(BigInt("0x1fffffffffffff"), BigInt(Number.MAX_SAFE_INTEGER) + 2n, Number(2n**64n), Number(2n**53n+1n), Number(2n**53n+3n));
print(-5n >> 1n, 5n << 70n, -1n & 0xffn, 5n | -8n, ~5n, 6n ^ -3n, BigInt.asIntN(8, 255n), BigInt.asUintN(8, -1n), BigInt.asIntN(64, 2n**63n));
print(1n < 2, 2n > 1.5, 10n == 10, 10n === 10n, typeof 1n, 0n ? 1 : 2, 1n + "", [3n, 1n, 2n].sort().join());
var x = 10n; x++; print(x, -x, (2n**200n).toString(36));
try { 1n + 1 } catch (e) { print(e.name) }
try { BigInt(1.5) } catch (e) { print(e.name) }
print(BigInt(" 12 "), BigInt(true), 1000000000000000000000n / 1000000000n);

})();
} catch (e) { print("EXCEPTION b1.js", e); }

// ---- ta1.js ----
try {
(function () {
var a = new Uint8Array([1, 2, 300, -1]); print(a, a.length, a.byteLength, Object.prototype.toString.call(a));
var f = new Float32Array([1.1, 0.1]); print(f[0], f[1], Math.fround(1.1), Math.f16round(1.1));
var b = new ArrayBuffer(8); var dv = new DataView(b); dv.setFloat64(0, Math.PI); print(dv.getUint8(0), dv.getFloat64(0), dv.getInt16(0, true));
var i = new Int32Array(b); print(i[0], i[1], i.map(x => x * 2), Array.from(i.subarray(1)));
var c = new Uint8ClampedArray([1.5, 2.5, 300, -5]); print(c);
var g = new BigInt64Array(2); g[0] = -5n; g[1] = 2n ** 63n; print(g[0], g[1], new BigUint64Array(g.buffer)[0]);
print([...new Uint16Array([3,1,2]).sort()], new Float64Array([3, NaN, -0, 0, -1]).sort().join(), new Int8Array(4).fill(7, 1, 3));
var h = new Float16Array([1.1, 65504, 70000, 1e-8]); print(h[0], h[1], h[2], h[3]);
var r = new ArrayBuffer(4, {maxByteLength: 16}); var t = new Uint8Array(r); r.resize(12); print(t.length, r.resizable, r.byteLength);
var x = b.transfer(); print(b.detached, b.byteLength, x.byteLength, i.length);
print(JSON.stringify(new Uint8Array([1,2])), Object.keys(new Int16Array(3)), 1 in new Int8Array(2), "-0" in new Int8Array(2));

})();
} catch (e) { print("EXCEPTION ta1.js", e); }

// ---- it.js ----
try {
(function () {
function* g() { yield 1; yield 2; yield 3; yield 4; }
print(g().map(x => x * 2).filter(x => x > 2).toArray(), g().take(2).toArray(), g().drop(3).toArray());
print(g().flatMap(x => [x, x]).take(5).toArray().join(), g().reduce((a, b) => a + b), g().some(x => x > 3), g().find(x => x == 2));
print(Iterator.from({ next() { return { done: true } } }).toArray().length, typeof Iterator, [].values().map(x=>x)[Symbol.toStringTag]);
print([...new Set([1,2,3]).union(new Set([3,4]))], [...new Set([1,2,3]).intersection(new Set([2,3,9]))], new Set([1]).isSubsetOf(new Set([1,2])));

})();
} catch (e) { print("EXCEPTION it.js", e); }

// ---- fa.js ----
try {
(function () {
async function* ag() { yield 1; yield 2; }
Array.fromAsync(ag(), x => x * 10).then(a => print(a));
Array.fromAsync([Promise.resolve(3), 4]).then(a => print(a));
Array.fromAsync({length: 2, 0: 'a', 1: Promise.resolve('b')}).then(a => print(a));
print(Array.fromAsync.length, Array.fromAsync.name, String(Array.fromAsync));

})();
} catch (e) { print("EXCEPTION fa.js", e); }

// ---- extra ----
try {
(function () {

class A { #p = 1; static s = 2; get v() { return this.#p; } m(...a) { return a.length; } }
class B extends A { constructor() { super(); this.q = 3; } m() { return super.m(1, 2) + 10; } }
const b = new B(); print(b.v, B.s, b.m(), b instanceof A, Object.getOwnPropertyNames(b));
function* fib() { let [a, c] = [0, 1]; for (;;) { yield a; [a, c] = [c, a + c]; } }
print([...fib().take(15)].join(" "));
const { x = 5, ...rest } = { y: 1, z: 2 }; print(x, JSON.stringify(rest));
const p = new Proxy({}, { get: (t, k) => typeof k === "string" ? k.toUpperCase() : undefined }); print(p.hello);
print(JSON.stringify({ a: [1, { b: 2 }], c: "é\n", d: undefined, e: () => 1 }), JSON.parse('{"x":[1,2,{"y":null}]}').x[2].y);
print("abc".padStart(6, "-"), "a-b-c".split("-"), " x ".trim() + "|", "Ça va".normalize ? "ok" : "no", "x".repeat(3), "abcdef".at(-2));
print([3, 1, 2].toSorted(), [1, [2, [3, [4]]]].flat(Infinity), Object.groupBy([1, 2, 3, 4], v => v % 2 ? "odd" : "even").odd);
print(Number("0x1f"), (255).toString(2), (0.1 + 0.2).toFixed(10), 1e21, 123.456e-10, Math.max(...[4, 9, 2]), Math.hypot(3, 4));
let m = new Map([[1, "a"], [2, "b"]]); m.set(NaN, "n"); print(m.get(NaN), m.size, [...m.keys()]);
let ws = new WeakMap(); let k1 = {}; ws.set(k1, 1); print(ws.has(k1));
label: for (let i = 0; i < 3; i++) { for (let j = 0; j < 3; j++) { if (j == 1) continue label; if (i == 2) break label; print(i, j); } }
try { null.x } catch (e) { print(e instanceof TypeError, e.constructor.name) }
print(typeof Symbol.iterator, Symbol("d").description, Object(Symbol.for("q")) instanceof Symbol);
print([..."😀ab"].length, "😀".codePointAt(0), String.fromCodePoint(128512) === "😀");
var o = { toString() { return "O!" } }; print(`${o} ${1 + 1}`, String.raw`a\nb`);
(async () => { await null; print("async ok"); for await (const v of [Promise.resolve(1), 2]) print("fa", v); })();
Promise.all([1, Promise.resolve(2)]).then(v => print("all", v));
let arr = []; for (let i = 0; i < 200000; i++) arr.push({ i, s: "x" + i }); print(arr.length, arr[199999].s);
let s = ""; for (let i = 0; i < 20000; i++) s += i % 10; print(s.length);
let big = Array.from({ length: 1000 }, (_, i) => i * i).reduce((a, b) => a + b); print(big);
print(eval("1 + 2 * 3"), new Function("a", "b", "return a * b")(6, 7), (function () { return typeof this })());
print(new Date(Date.UTC(2020, 1, 29, 12)).toISOString(), new Date(2020, 0, 1).getDay());
print(Array.prototype.concat.call(1, 2).length, Reflect.ownKeys({ b: 1, a: 2, 1: 0 }));

})();
} catch (e) { print("EXCEPTION extra", e); }
