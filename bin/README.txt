Two binaries, same program, both native ARM64 (static, no interpreter, no Box64, no Wine).

raster_native_arm : raster.c compiled straight to aarch64  (reference speed)
raster_recomp_arm : the same raster.c compiled to x86-64, then statically
                    recompiled to aarch64 by x86toarm.py  (the thing under test)

Both print one line: lit=<hex> <fnv-hash>
The two strings MUST be identical. If they are not, the translator is wrong.

Built 2026-12-28. 20000 triangles, 128x128 z-buffered framebuffer, integer only.
