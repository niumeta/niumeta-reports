import sys; sys.path.insert(0,'..')
from r255 import *
def l(v): v%=p; return '[0x%x, 0x%x, 0x%x]'%(v&(2**120-1),(v>>120)&(2**120-1),v>>240)
C=dict(D=D,SQRT_M1=SQRT_M1,ONE_MINUS_D_SQ=ONE_MINUS_D_SQ,D_MINUS_ONE_SQ=D_MINUS_ONE_SQ,SQRT_AD_M1=SQRT_AD_MINUS_ONE)
print('use bignum::{BigNum, ED25519_Fq as Fq};')
for k,v in C.items(): print('pub fn %s() -> Fq { Fq::from_limbs(%s) }'%(k.lower(),l(v)))
