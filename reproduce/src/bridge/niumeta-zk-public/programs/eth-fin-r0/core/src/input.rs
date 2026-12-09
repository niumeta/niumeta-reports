//! Witness byte stream. The witness is untrusted (P3-B §5.2): every field read here is checked by the rules.
//! Integers in the witness encoding are little-endian (internal format of this implementation, not normative).

use crate::{Reject, R};

/// Byte source: the zkVM stdin in the guest, a slice natively.
pub trait Source {
    /// Fill `buf` completely or fail.
    fn read_exact(&mut self, buf: &mut [u8]) -> R<()>;
    /// `true` iff no byte remains.
    fn at_end(&mut self) -> bool;
}

/// Slice source (native runs and tests).
pub struct SliceSource<'a> {
    b: &'a [u8],
    at: usize,
}

impl<'a> SliceSource<'a> {
    /// Wrap a byte slice.
    pub fn new(b: &'a [u8]) -> Self {
        Self { b, at: 0 }
    }
}

impl Source for SliceSource<'_> {
    fn read_exact(&mut self, buf: &mut [u8]) -> R<()> {
        let end = self.at.checked_add(buf.len()).ok_or(Reject::Input)?;
        if end > self.b.len() {
            return Err(Reject::Input);
        }
        buf.copy_from_slice(&self.b[self.at..end]);
        self.at = end;
        Ok(())
    }
    fn at_end(&mut self) -> bool {
        self.at == self.b.len()
    }
}

/// Typed reader over a [`Source`].
pub struct Reader<S: Source> {
    /// Underlying source
    pub src: S,
}

impl<S: Source> Reader<S> {
    /// Wrap.
    pub fn new(src: S) -> Self {
        Self { src }
    }
    /// Fixed-size array.
    pub fn arr<const N: usize>(&mut self) -> R<[u8; N]> {
        let mut a = [0u8; N];
        self.src.read_exact(&mut a)?;
        Ok(a)
    }
    /// Fill a buffer.
    pub fn fill(&mut self, buf: &mut [u8]) -> R<()> {
        self.src.read_exact(buf)
    }
    /// u8
    pub fn u8(&mut self) -> R<u8> {
        Ok(self.arr::<1>()?[0])
    }
    /// u16 LE
    pub fn u16(&mut self) -> R<u16> {
        Ok(u16::from_le_bytes(self.arr()?))
    }
    /// u32 LE
    pub fn u32(&mut self) -> R<u32> {
        Ok(u32::from_le_bytes(self.arr()?))
    }
    /// u64 LE
    pub fn u64(&mut self) -> R<u64> {
        Ok(u64::from_le_bytes(self.arr()?))
    }
    /// 32-byte root
    pub fn root(&mut self) -> R<[u8; 32]> {
        self.arr()
    }
    /// Expect a tag byte.
    pub fn tag(&mut self, t: u8) -> R<()> {
        if self.u8()? != t {
            return Err(Reject::Input);
        }
        Ok(())
    }
    /// Expect end of stream.
    pub fn end(&mut self) -> R<()> {
        if self.src.at_end() {
            Ok(())
        } else {
            Err(Reject::Input)
        }
    }
}
