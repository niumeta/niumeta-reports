#!/usr/bin/env node
// 另一条代码路径：自写 BLAKE3（不用任何包）与独立编码，重算 vectors.py 的各值并与 vectors.out 比对。用法：node check_vectors.js
'use strict';
const IV = [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19];
const PERM = [2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8];
const CS = 1, CE = 2, PARENT = 4, ROOT = 8, DKC = 32, DKM = 64;
const rot = (x, n) => (x >>> n) | (x << (32 - n));
function compress(cv, m, ctr, len, fl) {
  const s = [...cv, ...IV.slice(0, 4), ctr >>> 0, Math.floor(ctr / 2 ** 32) >>> 0, len, fl]; m = m.slice();
  const g = (a, b, c, d, x, y) => { s[a] = (s[a] + s[b] + x) | 0; s[d] = rot(s[d] ^ s[a], 16); s[c] = (s[c] + s[d]) | 0; s[b] = rot(s[b] ^ s[c], 12);
    s[a] = (s[a] + s[b] + y) | 0; s[d] = rot(s[d] ^ s[a], 8); s[c] = (s[c] + s[d]) | 0; s[b] = rot(s[b] ^ s[c], 7); };
  for (let r = 0; r < 7; r++) { g(0, 4, 8, 12, m[0], m[1]); g(1, 5, 9, 13, m[2], m[3]); g(2, 6, 10, 14, m[4], m[5]); g(3, 7, 11, 15, m[6], m[7]);
    g(0, 5, 10, 15, m[8], m[9]); g(1, 6, 11, 12, m[10], m[11]); g(2, 7, 8, 13, m[12], m[13]); g(3, 4, 9, 14, m[14], m[15]); m = PERM.map(i => m[i]); }
  for (let i = 0; i < 8; i++) { s[i] ^= s[i + 8]; s[i + 8] ^= cv[i]; } return s; }
const words = b => { const p = Buffer.alloc(64); b.copy(p); return Array.from({ length: 16 }, (_, i) => p.readInt32LE(4 * i)); };
function blake(msg, key = IV, fl = 0, outLen = 32) {
  const chunk = (c, i) => { let cv = key, n = Math.max(1, Math.ceil(c.length / 64)), o; for (let j = 0; j < n; j++) { const b = c.subarray(64 * j, 64 * j + 64), f = fl | (j ? 0 : CS) | (j === n - 1 ? CE : 0);
      if (j === n - 1) o = [cv, words(b), i, b.length, f]; else cv = compress(cv, words(b), i, 64, f).slice(0, 8); } return o; };
  const cvOf = o => compress(...o).slice(0, 8);
  const tree = (lo, hi) => { const n = hi - lo; if (n <= 1024) return chunk(msg.subarray(lo, hi), lo / 1024); let k = 1024; while (2 * k < n) k *= 2; return [key, [...cvOf(tree(lo, lo + k)), ...cvOf(tree(lo + k, hi))], 0, 64, fl | PARENT]; };
  const o = tree(0, msg.length), out = Buffer.alloc(Math.ceil(outLen / 64) * 64);
  for (let i = 0; i * 64 < outLen; i++) compress(o[0], o[1], i, o[3], o[4] | ROOT).forEach((w, j) => out.writeInt32LE(w | 0, 64 * i + 4 * j)); return out.subarray(0, outLen); }
const b3 = m => blake(m);
const H = (ctx, m, n = 32) => { const k = blake(Buffer.from(ctx), IV, DKC); return blake(m, words(k).slice(0, 8), DKM, n); };
const must = (a, b) => { if (a !== b) { console.log('不符', a, b); process.exit(1); } };
must(b3(Buffer.alloc(0)).toString('hex'), 'af1349b9f5f9a1a6a0404dea36dcc9499bcb25c9adc112b7cc9a93cae41f3262');
class W { constructor() { this.p = []; } raw(b) { this.p.push(b); return this; } int(v, n) { const b = Buffer.alloc(8); b.writeBigUInt64LE(BigInt(v)); this.p.push(b.subarray(0, n)); return this; }
  compact(n) { return n < 64 ? this.int(n * 4, 1) : n < 16384 ? this.int(n * 4 + 1, 2) : this.int(n * 4 + 2, 4); } vec(b) { return this.compact(b.length).raw(b); } get b() { return Buffer.concat(this.p); } }
const w = () => new W(), fill = (l, n = 32) => H('NiuMeta_SpecFiller_v1', Buffer.from(l), n), zero = n => Buffer.alloc(n);
const rootOf = l => { if (!l.length) return zero(32); let lv = l.map(x => b3(Buffer.concat([Buffer.from([0]), x]))); while (lv.length > 1) { const n = []; for (let i = 0; i < lv.length; i += 2) n.push(i + 1 < lv.length ? b3(Buffer.concat([Buffer.from([1]), lv[i], lv[i + 1]])) : lv[i]); lv = n; } return lv[0]; };   // 逐层配对，与递归切分同值
const TREE = (ctx, l) => H(ctx, w().int(l.length, 4).raw(rootOf(l)).b);
const got = require('fs').readFileSync(__dirname + '/vectors.out', 'utf8'); let n = 0;
const ck = (name, b) => { const x = Buffer.isBuffer(b) ? b.toString('hex') : b; if (!got.includes(x)) { console.log('不符', name, x); process.exitCode = 1; } else { n++; console.log('相符', name, x); } };
const G = fill('genesis_hash'), P = [...Array(10).keys()].map(i => fill('expert-' + i)).sort(Buffer.compare), h = 1000, v = 2, att = fill('block-id');
const K = { 0x0101: i => H('NiuMeta_KeyDigest_v1', w().int(0x0101, 2).raw(fill('mldsa-pk-' + i, 1312)).b), 0x0201: i => H('NiuMeta_KeyDigest_v1', w().int(0x0201, 2).raw(fill('slh-pk-' + i, 32)).b) };
ck('members_root', TREE('NiuMeta_Cert_Members_v1', P.map((p, i) => w().raw(p).raw(fill('bls-pk-' + i, 48)).int(0, 4).raw(K[0x0101](i)).raw(K[0x0201](i)).b)));
const vote = d => b3(w().raw(Buffer.from(d)).raw(G).int(0, 1).int(h, 8).int(v, 8).raw(att).b), vm = vote('NiuMeta_ConsensusVote_v2'); ck('提交', vm); ck('预投', vote('NiuMeta_ConsensusPrevote_v1'));
let core, leaves, side;
for (const [sc, len, tag] of [[0x0201, 7856, 'slh-sig-'], [0x0101, 2420, 'pq-sig-']]) {
  leaves = [0, 1, 2, 3, 4, 5, 6].map(i => w().int(i, 1).int(0, 4).raw(K[sc](i)).raw(fill(tag + i, len)).b); const bm = Buffer.concat([Buffer.from([0x7f]), zero(16)]), lr = TREE('NiuMeta_Cert_PqList_v1', leaves);
  core = w().int(sc, 2).compact(145).raw(fill('bls-agg', 96)).raw(bm).raw(lr).b; side = w().int(1, 1).int(1, 1).int(sc, 2).int(0, 1).int(h, 8).raw(vm).raw(bm).raw(Buffer.concat(leaves.map(l => l.subarray(37)))).b;
  ck('M_c', b3(w().int(sc, 2).raw(P[0]).int(0, 4).raw(K[sc](0)).raw(vm).b)); ck('list_root', lr); ck('证书核', b3(core)); ck('侧车', b3(side)); ck('PrevCommit', b3(w().int(1, 1).int(h, 8).int(v, 8).raw(core).b)); }
for (const s of [0x1101, 0x1201]) ck('stamp_msg', H('NiuMeta_Stamp_Msg_v3', w().raw(G).int(0xd3, 1).int(s, 2).int(0, 1).int(h, 8).raw(att).int(3, 4).raw(fill('ring-root')).b));
const lh = leaves.map(l => b3(Buffer.concat([zero(1), l])));
ck('证书公告', b3(w().int(1, 1).int(1, 1).int(0, 1).int(h, 8).int(v, 8).raw(att).raw(core).compact(7).raw(Buffer.concat(lh)).b));
const secs = [[[fill('patch', 40)], fill('state-root')], [[fill('body-0', 196), fill('body-1', 196)], fill('tx-root')], [[fill('wit-0', 2496), fill('wit-1', 2496)], fill('wit-root')], [[], fill('att-root')], [[fill('res-0', 33), fill('res-1', 33)], fill('res-root')], [leaves, core.subarray(117)], [[], zero(32)]];
const hd = w().raw(Buffer.from('NMAU')).int(1, 1).int(0, 1).int(h, 8).raw(att).int(7, 1), bd = w(); let pos = 418;
secs.forEach(([it, r], i) => { const len = it.reduce((a, x) => a + 4 + x.length, 0); hd.int(i + 1, 1).int(it.length, 4).int(pos, 8).int(len, 8).raw(r); let o = 0; it.forEach(x => { bd.int(o, 4); o += x.length; }); it.forEach(x => bd.raw(x)); pos += len; });
const unit = Buffer.concat([hd.b, bd.b]); must(unit.length, pos); ck('归档单元', b3(unit)); ck('件帧', b3(w().int(1, 1).int(0, 1).int(h, 8).raw(att).int(unit.length, 4).int(0, 4).vec(unit).b));
ck('在席先后', b3(w().int(1, 1).compact(10).raw(Buffer.concat(P)).b)); ck('脉冲', b3(w().int(2, 1).int(992, 8).raw(att).raw(fill('boot', 16)).b));
const x = []; x[64] = fill('beacon-tail'); for (let i = 64; i; i--) x[i - 1] = H('NiuMeta_Beacon2_Step_v1', w().raw(P[0]).int(0, 4).raw(x[i]).b); ck('x_0', x[0]); ck('x_1', x[1]);
const sd = [H('NiuMeta_Beacon2_Genesis_v1', w().raw(G).int(0, 1).b)]; for (let k = 1; k <= 5; k++) sd[k] = H('NiuMeta_Beacon2_Seed_v1', w().raw(sd[k - 1]).int(0, 1).int(k, 8).int(k === 4 ? 1 : 0, 1).raw(k === 4 ? x[1] : zero(32)).b); [0, 3, 4, 5].forEach(k => ck('seed_' + k, sd[k]));
const rank = (ctx, s, hh, l) => l.map((p, i) => [H(ctx, w().raw(s).int(0, 1).int(hh, 8).raw(p).b), i]).sort((a, b) => Buffer.compare(a[0], b[0]));
const od = rank('NiuMeta_Beacon2_Proposer_v1', sd[4], 5, P); ck('出块次序', '[' + od.map(e => e[1]).join(', ') + ']'); ck('首位得分', od[0][0]);
const ps = rank('NiuMeta_Beacon2_Push_v1', sd[5], 5, [10, 11, 12, 13, 14].map(i => fill('expert-' + i)).sort(Buffer.compare)); ck('换入次序', '[' + ps.map(e => e[1]).join(', ') + ']'); ck('换入首名', ps[0][0]);
ck('抽查 q', H('NiuMeta_Beacon2_HdcChallenge_v1', w().raw(sd[5]).int(0, 1).int(1, 8).raw(fill('guardian-0')).int(0, 1).b)); ck('自抽 y', H('NiuMeta_Beacon2_SelfDraw_v1', w().raw(sd[5]).int(0, 1).int(5, 8).int(7, 2).raw(P[0]).raw(x[5]).b)); ck('盖章组键', H('NiuMeta_Beacon2_RingKey_v1', w().raw(sd[5]).int(0, 1).int(5, 8).b));
console.log(n, '项相符');
