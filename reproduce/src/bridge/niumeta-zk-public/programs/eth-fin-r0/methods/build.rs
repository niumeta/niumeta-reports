//! Embeds the inbound finality guest (`eth-fin-r0`).
//!
//! Reproducible build (same method as the outbound guests, P3-C §3.2): set `RISC0_USE_DOCKER=1`. The guest is then
//! compiled with `--locked` inside `risczero/risc0-guest-builder:r0.1.97.0` (rustc 1.97.0-dev e638c6cfe, the same
//! compiler as rzup `rust = 1.97.0`; the image also carries the RISC Zero C toolchain 2024.1.5 / gcc 13.2.0 that the
//! blst fork needs; risc0-build 3.0.6's default r0.1.88.0 is too old). The docker context is this workspace root
//! (`eth-fin-r0/`, which contains `core/`), copied to `/src` in the container, so the ELF and image id depend
//! neither on the host checkout path nor on the host toolchain. Without it the local rzup toolchain is used (fast,
//! NOT reproducible; never use those image ids as deployment / genesis values).
use std::collections::HashMap;
use std::path::Path;

use risc0_build::{DockerOptionsBuilder, GuestOptionsBuilder};

/// risczero/risc0-guest-builder tag (digest sha256:7ae0a27fa72b10fb5c1066005bd949ae43dc4ead8a284f2d6572b99c82ab4468).
const GUEST_BUILDER_TAG: &str = "r0.1.97.0";

fn main() {
    println!("cargo:rerun-if-env-changed=RISC0_USE_DOCKER");
    let docker = std::env::var("RISC0_USE_DOCKER").map(|v| !v.is_empty() && v != "0").unwrap_or(false);
    if !docker {
        risc0_build::embed_methods();
        return;
    }
    let root = Path::new(env!("CARGO_MANIFEST_DIR")).join("..").canonicalize().expect("eth-fin-r0 root");
    let docker_opts = DockerOptionsBuilder::default()
        .root_dir(root)
        .docker_container_tag(GUEST_BUILDER_TAG)
        .build()
        .expect("docker options");
    let opts = GuestOptionsBuilder::default().use_docker(docker_opts).build().expect("guest options");
    risc0_build::embed_methods_with_options(HashMap::from([("niumeta-eth-fin-r0-guest", opts)]));
}
