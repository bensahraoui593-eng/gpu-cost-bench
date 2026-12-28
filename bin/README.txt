Two binaries, same program, both native ARM64 (static, no interpreter, no Box64, no Wine).

raster_native_arm : raster.c compiled straight to aarch64  (reference speed)
raster_recomp_arm : the same raster.c compiled to x86-64, then statically
                    recompiled to aarch64 by x86toarm.py  (the thing under test)

Both print one line: lit=<hex> <fnv-hash>
The two strings MUST be identical. If they are not, the translator is wrong.

Built 2026-12-28. 20000 triangles, 128x128 z-buffered framebuffer, integer only.

---

v2 (2026-12-28): raster_recomp_v2 is the SAME x86-64 binary translated by the
rewritten translator (x86toarm2.py): direct gotos instead of a dispatch loop,
registers in locals, inlined loads/stores, PROT_NONE guard pages instead of a
bounds check per access. v1 was 983x slower than native on device; v2 should be
close to 2x. Same expected output line as the others.
