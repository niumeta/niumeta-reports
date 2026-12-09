// BLAKE3：单块 XOF-64（哈希模式）与 derive_key（≤2 块，上下文钥为常数）
global IV: [u32; 8] = [0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A, 0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19];
global PERM: [u32; 16] = [2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8];

unconstrained fn split(x: Field, s: Field) -> (Field, Field) {
    let v = x as u64; let m = s as u64;
    ((v / m) as Field, (v % m) as Field)
}
fn add32(x: Field) -> u32 {
    // x < 2^34
    // Safety: 下两行范围检查后由等式唯一确定
    let (h, l) = unsafe { split(x, 0x100000000) };
    h.assert_max_bit_size::<2>();
    l.assert_max_bit_size::<32>();
    assert(h * 0x100000000 + l == x);
    l as u32
}
fn rotr<let N: u32>(x: u32) -> u32 {
    let p = 2.pow_32(N as Field);
    // Safety: 同上
    let (h, l) = unsafe { split(x as Field, p) };
    h.assert_max_bit_size::<32 - N>();
    l.assert_max_bit_size::<N>();
    assert(h * p + l == x as Field);
    (h + l * 2.pow_32((32 - N) as Field)) as u32
}
fn g(v: &mut [u32; 16], a: u32, b: u32, c: u32, d: u32, x: u32, y: u32) {
    v[a] = add32(v[a] as Field + v[b] as Field + x as Field);
    v[d] = rotr::<16>(v[d] ^ v[a]);
    v[c] = add32(v[c] as Field + v[d] as Field);
    v[b] = rotr::<12>(v[b] ^ v[c]);
    v[a] = add32(v[a] as Field + v[b] as Field + y as Field);
    v[d] = rotr::<8>(v[d] ^ v[a]);
    v[c] = add32(v[c] as Field + v[d] as Field);
    v[b] = rotr::<7>(v[b] ^ v[c]);
}
pub fn compress(cv: [u32; 8], blk: [u32; 16], len: u32, flags: u32) -> [u32; 16] {
    let mut m = blk;
    let mut v = [cv[0], cv[1], cv[2], cv[3], cv[4], cv[5], cv[6], cv[7], IV[0], IV[1], IV[2], IV[3], 0, 0, len, flags];
    for r in 0..7 {
        g(&mut v, 0, 4, 8, 12, m[0], m[1]);
        g(&mut v, 1, 5, 9, 13, m[2], m[3]);
        g(&mut v, 2, 6, 10, 14, m[4], m[5]);
        g(&mut v, 3, 7, 11, 15, m[6], m[7]);
        g(&mut v, 0, 5, 10, 15, m[8], m[9]);
        g(&mut v, 1, 6, 11, 12, m[10], m[11]);
        g(&mut v, 2, 7, 8, 13, m[12], m[13]);
        g(&mut v, 3, 4, 9, 14, m[14], m[15]);
        if r != 6 {
            let mut n = [0; 16];
            for i in 0..16 { n[i] = m[PERM[i]]; }
            m = n;
        }
    }
    let mut o = [0; 16];
    for i in 0..8 { o[i] = v[i] ^ v[i + 8]; o[i + 8] = v[i + 8] ^ cv[i]; }
    o
}
fn words<let N: u32>(b: [u8; N], off: u32) -> [u32; 16] {
    let mut o = [0; 16];
    for i in 0..16 {
        let mut f = 0 as Field; let mut k = 1 as Field;
        for j in 0..4 { let p = off + 4 * i + j; if p < N { f += b[p] as Field * k; } k *= 256; }
        o[i] = f as u32;
    }
    o
}
fn bytes<let W: u32>(o: [u32; 16]) -> [u8; 4 * W] {
    let mut r = [0; 4 * W];
    for i in 0..W { let b: [u8; 4] = (o[i] as Field).to_le_bytes(); for j in 0..4 { r[4 * i + j] = b[j]; } }
    r
}
// CHUNK_START|CHUNK_END|ROOT = 11
pub fn xof64<let N: u32>(inp: [u8; N]) -> [u8; 64] {
    std::static_assert(N <= 64, "single block");
    bytes::<16>(compress(IV, words(inp, 0), N, 11))
}
// 输入 65..128 字节；key = derive_key 上下文钥（公开常数）；DERIVE_KEY_MATERIAL = 64
pub fn derive2<let N: u32>(key: [u32; 8], inp: [u8; N]) -> [u8; 32] {
    std::static_assert((N > 64) & (N <= 128), "two blocks");
    let c = compress(key, words(inp, 0), 64, 64 + 1);
    let cv = [c[0], c[1], c[2], c[3], c[4], c[5], c[6], c[7]];
    bytes::<8>(compress(cv, words(inp, 64), N - 64, 64 + 2 + 8))
}
// derive_key("blind-proto output v1") 的上下文钥
pub global CTXKEY: [u32; 8] = [0x675b002, 0x54e90a39, 0x56fcb502, 0x9776dcd5, 0xd49374c1, 0x285dd5b3, 0xd41b200e, 0xadaf1393];
