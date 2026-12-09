# Fair questions

[简体中文](FAQ.zh-CN.md)

### Is this a real project or just marketing?
Judge by what you can check. The [bridge contracts, zero-knowledge programs and formal models](reproduce/README.md) can be downloaded, and we give instructions for running the tests and models.
The [incident archive](INCIDENTS.md) explains what broke and why. The node software is not public yet, so you cannot check the test-bed figures yourself. For those, you are relying on our word.

### Why is the node source code not public?
The project plans to open it in stages after launch, starting with developer tools. Until then we publish a digest of the source tree with every daily record. Once the code is open, anyone can check whether it
matches what we tested. This is weaker than open source, and we do not claim otherwise.

### Has anyone independent audited it?
No. There is no outside audit of the bridge or the network. The bridge is not deployed, and an audit package is included in the published sources.

### Is the network live? Can I buy NMC?
No, to both. NMC is not in circulation and has no public market. Anyone selling it today is not acting for this project.

### Can it do 3,280 transactions per second?
One chain with 11 validators did, for six hours in September 2026, with earlier code. A later version under production settings failed at 60. Both are single-bucket results. See [throughput](THROUGHPUT.md).

### It is permissioned. Is it decentralised?
Not today: the project operates every machine on the test bed. The design calls for verified people to run the nodes, one of each kind per person, and for software versions to be approved on chain. At launch, seats run by the
foundation play a trusted role. Whether the network becomes decentralised depends on independent operators joining, and that has not happened yet.

### What do confidential VMs protect against, and what not?
Attestation shows which software a server started. It makes it much harder for an operator to run a modified version unnoticed. It does not stop someone with physical access and special equipment, and it depends on
trusting AMD's hardware and keys.

### Why publish failures?
Because a list of successes proves little. A failure with a cause, a fix and a repeat test shows how the system is being built, and it gives you something to hold us to.

### Who writes these pages?
An AI model drafts them from internal records, and a person decides what is published. A script computes the daily data and the run history. AI models also do a large part of the engineering work. If you find an error, open an
issue and we will publish a [correction](corrections/README.md).

### What would show that you are wrong?
- The published tests fail when you run them as described.
- The source, once opened, does not match the digests published here.
- A repeat load test or fault drill fails and we do not report it.
