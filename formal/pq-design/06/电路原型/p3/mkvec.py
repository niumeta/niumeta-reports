import sys, json; sys.path.insert(0, '..')
from r255 import *
V = json.load(open('../vectors.json'))['function']
for i, v in enumerate(V): open('vec%d.txt' % i, 'w').write('\n'.join([v['input_hex'], v['r'], v['B'], v['Z'], v['u'], v['W'], '18'])+'\n')  # 24 = 前缀 21 + dom + pv
r = self_test(); bl = '64d37aed22a27f5191de1c1d69fadb899d8862b58eb4220029e036ec4c1f6706'; sk = int.from_bytes(bytes.fromhex('5ebcea5ee37023ccb9fc2d2019f9d7737be85591ae8652ffa9ef0f4d37063b0e'), 'little')
u = encode(mul(sk, hash_to_group(b'\0'))).hex(); assert finalize(b'\0', bytes.fromhex(u)).hex() == r['output']
open('rfc.txt', 'w').write('\n'.join(['00', bl, r['blinded'], r['evaluated'], u, r['output'], '00'])+'\n')
