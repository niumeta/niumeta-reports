//! Reclaim child processes (the SP1 `sp1-gpu-server`) before `prove-raw` exits (status doc §9.6, "no leftover children").
//!
//! `sp1-cuda` 6.10.0 has no shutdown API: the GPU server is a tokio `kill_on_drop` child, and dropping the client / proving key
//! panics outside a tokio reactor (`CudaClientInner::drop`, `pk.rs:63` → rc 134, server left holding ~20 GB VRAM). `prove-raw`
//! therefore never drops them (`ManuallyDrop`), and calls [`reap_descendants`] on every exit path instead.

use std::collections::HashMap;

/// One `/proc/<pid>/stat` row: (pid, state letter, ppid).
pub type StatRow = (i32, char, i32);

/// Parse a `/proc/<pid>/stat` line. The comm field may contain spaces / parentheses: split at the LAST `)`.
pub fn parse_stat(s: &str) -> Option<StatRow> {
    let pid: i32 = s.split_whitespace().next()?.parse().ok()?;
    let rest = &s[s.rfind(')')? + 1..];
    let mut it = rest.split_whitespace();
    let state = it.next()?.chars().next()?;
    let ppid: i32 = it.next()?.parse().ok()?;
    Some((pid, state, ppid))
}

/// All transitive descendants of `root` in the table (excluding `root`), deepest-first-agnostic order.
pub fn descendants(rows: &[StatRow], root: i32) -> Vec<i32> {
    let mut kids: HashMap<i32, Vec<i32>> = HashMap::new();
    for &(pid, _, ppid) in rows {
        kids.entry(ppid).or_default().push(pid);
    }
    let mut out = Vec::new();
    let mut stack = vec![root];
    while let Some(p) = stack.pop() {
        for &c in kids.get(&p).into_iter().flatten() {
            if c != root && !out.contains(&c) {
                out.push(c);
                stack.push(c);
            }
        }
    }
    out
}

#[cfg(target_os = "linux")]
fn snapshot() -> Vec<StatRow> {
    let mut v = Vec::new();
    if let Ok(rd) = std::fs::read_dir("/proc") {
        for e in rd.flatten() {
            if e.file_name().to_string_lossy().bytes().all(|b| b.is_ascii_digit()) {
                if let Ok(s) = std::fs::read_to_string(e.path().join("stat")) {
                    if let Some(r) = parse_stat(&s) {
                        v.push(r);
                    }
                }
            }
        }
    }
    v
}

#[cfg(target_os = "linux")]
extern "C" {
    fn kill(pid: i32, sig: i32) -> i32;
}

/// SIGKILL every descendant of this process and wait (≤ `wait`) until none is alive (zombies hold no GPU memory and count as gone).
/// Returns the number of descendants that were still alive when signalled. Idempotent; no-op off Linux.
#[cfg(target_os = "linux")]
pub fn reap_descendants(wait: std::time::Duration) -> usize {
    reap_tree(std::process::id() as i32, wait)
}

/// Same for the descendants of an arbitrary `root` pid (tests use a throwaway parent).
#[cfg(target_os = "linux")]
pub fn reap_tree(me: i32, wait: std::time::Duration) -> usize {
    let alive = |rows: &[StatRow]| -> Vec<i32> {
        let live: Vec<i32> = rows.iter().filter(|r| r.1 != 'Z' && r.1 != 'X').map(|r| r.0).collect();
        descendants(rows, me).into_iter().filter(|p| live.contains(p)).collect()
    };
    let first = alive(&snapshot());
    let n = first.len();
    let deadline = std::time::Instant::now() + wait;
    let mut cur = first;
    while !cur.is_empty() {
        for &p in &cur {
            // SAFETY: plain libc kill(2) on a pid we just observed as our own descendant.
            unsafe {
                kill(p, 9);
            }
        }
        if std::time::Instant::now() >= deadline {
            eprintln!("[reap] WARNING: descendants still alive after {wait:?}: {cur:?}");
            break;
        }
        std::thread::sleep(std::time::Duration::from_millis(50));
        cur = alive(&snapshot());
    }
    n
}

#[cfg(not(target_os = "linux"))]
pub fn reap_descendants(_: std::time::Duration) -> usize {
    0
}

/// Runs [`reap_descendants`] when dropped (also on unwind), so every return path of `prove_impl` is covered.
pub struct ReapGuard;
impl Drop for ReapGuard {
    fn drop(&mut self) {
        let n = reap_descendants(std::time::Duration::from_secs(10));
        if n > 0 {
            eprintln!("[reap] killed {n} leftover child process(es)");
        }
    }
}
