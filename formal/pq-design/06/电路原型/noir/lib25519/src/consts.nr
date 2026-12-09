use bignum::{BigNum, ED25519_Fq as Fq};
pub fn d() -> Fq { Fq::from_limbs([0x700a4d4141d8ab75eb4dca135978a3, 0x6cee2b6ffe738cc740797779e89800, 0x5203]) }
pub fn sqrt_m1() -> Fq { Fq::from_limbs([0x431806ad2fe478c4ee1b274a0ea0b0, 0x24804fc1df0b2b4d00993dfbd7a72f, 0x2b83]) }
pub fn one_minus_d_sq() -> Fq { Fq::from_limbs([0x81a138cd5e350fe27c09c1945fc176, 0x72a8b2b3e0d79994abddbe70dfe42c, 0x290]) }
pub fn d_minus_one_sq() -> Fq { Fq::from_limbs([0x9e4a2cb01e199931ad5aaa44ed4d20, 0xb37af66c22414cdcd32f529b4eebd2, 0x5968]) }
pub fn sqrt_ad_m1() -> Fq { Fq::from_limbs([0x9d8e0c1b7854bd7e97f6a0497b2e1b, 0x31bf2b8348ac0f3cfcc931f5d1fdaf, 0x3769]) }
