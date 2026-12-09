#!/usr/bin/env python3
"""把 l3_verify_registry_allowlist.toml 逐行归类，保证无遗漏。用法：classify.py <toml>"""
import sys, tomllib, collections
k=[v for v in tomllib.load(open(sys.argv[1],'rb')).values() if isinstance(v,list)][0]
C={'治理联署':'7 46','基金会与企业董事':'17 57 71','委员会与席位（08）':'10 26 28 37 38 47 49 52 55 56 64 69 70 76 86 87 88','盖章、法定数、冷重启（08 / §2.6）':'19 68 73','TEE 工作钥与日钥（12）':'3 4 5 12 18 24 30 32 34 35 36 51 60 65 74 75','票据（09）':'20 21 54','用户、商户、发行方、守护人本人签名':'9 15 16 23 41 43 44 58 67','手机与厂商外证（10 X）':'45 62','桥（桥规格）':'59'}
E={'例外 '+n:c for c,v in C.items() for n in v.split()}; E|={'LAYER-TSI':'票据（09）','G-TKT':'票据（09）','NOT_SIG':'不是签名'}
N={'ai-economy':'用户、商户、发行方、守护人本人签名','custody_por':'外部数据源（§2.3 第 19 行）','cold_start':'盖章、法定数、冷重启（08 / §2.6）','manual_restore':'盖章、法定数、冷重启（08 / §2.6）','neighbor_sponsor':'盖章、法定数、冷重启（08 / §2.6）','write_block_exemption':'盖章、法定数、冷重启（08 / §2.6）','paymaster':'用户、商户、发行方、守护人本人签名','mc-merchant':'用户、商户、发行方、守护人本人签名','mc-system-inject':'委员会与席位（08）','expert_ingest_gate':'治理联署','/war.rs':'治理联署','governance_verify':'委员会与席位（08）','shard_governance':'委员会与席位（08）','mc-depin':'用户、商户、发行方、守护人本人签名','guardian_claim_receipt':'委员会与席位（08）','guardian_claim_v2':'用户、商户、发行方、守护人本人签名','ssss_verify':'用户、商户、发行方、守护人本人签名','safety_envelope':'用户、商户、发行方、守护人本人签名','referral':'用户、商户、发行方、守护人本人签名','social_bind':'用户、商户、发行方、守护人本人签名','cold_vault':'用户、商户、发行方、守护人本人签名','hcr/retire':'TEE 工作钥与日钥（12）','fx_oracle':'TEE 工作钥与日钥（12）','mc-oracle/src/validator':'委员会与席位（08）','mc-tpm':'手机与厂商外证（10 X）','ticket_issuance':'票据（09）','kyc_capability':'元节点授 KYC 能力（删除）','kyc_vc_verify':'委员会与席位（08）'}
B=[('误命中或测试',('误命中','#[cfg(test)]')),('无生产调用方',('无生产调用方','无调用方','无块内调用方','仅测试'))]
X={'passport-verifier/src/verify_crypto':'证件与厂商外证','tls_revocation':'证件与厂商外证','mc-tpm':'证件与厂商外证','confidential/src/ra':'证件与厂商外证','key-management':'证件与厂商外证','snp_vcek':'证件与厂商外证','key_delivery':'席位密钥下发方（删除）','ops_action_cosign':'退池协签（本人所设）','ops_cosigner':'退池协签（本人所设）','multisig_engine':'企业董事（RPC 工单）','poison_shield':'企业董事（RPC 工单）','release-gate':'发布闸门观测'}
c=collections.Counter(); b=collections.Counter(); miss=[]
for e in k:
    x,f,r=e['exception'],e['file'],e.get('reason','')
    if x=='NOT_IN_BLOCK':
        c['不在块内']+=1; g=next((n for n,w in B if any(q in r for q in w)),None) or next((v for q,v in X.items() if q in f),None) or '节点之间、入站与本机复验（08 / 09 / 12）'; b[g]+=1
    elif x=='NEEDS_EXCEPTION':
        g=next((v for q,v in N.items() if q in f),None); c[g or '?']+=1; g or miss.append(f)
    else: c[E.get(x,'?')]+=1; x in E or miss.append(x)
print(len(k),'未归类',miss)
for n,v in c.most_common(): print(v,n)
print('-- 不在块内的细分'); [print(v,n) for n,v in b.most_common()]
