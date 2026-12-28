# gpu-cost-bench

A single-file WebGL2 bench that measures the **cost terms of a frame separately**, on a phone,
with no adb, no root, no PC. Built to answer one question honestly:

> On this device, which term of the frame budget is actually binding — and by how much?

## The model

\[ T_{\text{frame}} = t_{\text{cpu}} + t_{\text{submit}} + t_{\text{vertex}} + t_{\text{fill}} + t_{\text{bw}} + t_{\text{therm}} \]

Target: \(T \le 16.7\ \text{ms}\) for 60 fps, \(33.3\ \text{ms}\) for 30 fps.

A previous test (WebGL Aquarium, 10 000 fish) established only that
\(\partial T / \partial(\text{pixels}) \approx 0\) — 1024², 512² and 256² all measured 33/34/33 fps.
Fill is **not** the binding term. The rest was unmeasured. This bench measures them.

## Experiments

| id | button | what varies | what it isolates |
|---|---|---|---|
| A | fill | render scale 1.00 / 0.50 / 0.25 / 0.125, 28-iteration ALU fragment shader | \(t_{\text{fill}}\) — ms per megapixel |
| B | draws | 100 → 10 000 draw calls, each a 2% quad (constant total pixels, constant geometry) | \(t_{\text{submit}}\) — µs per draw call, the per-object tax |
| C | vertices | 0.1 M → 8 M vertices, all clipped offscreen, no fill at all | \(t_{\text{vertex}}\) — Mvertices/s |
| D | bandwidth | one full-screen textured quad, 256² texture vs 4096² texture, random UV each rep | \(t_{\text{bw}}\) — cost of touching 64 MB vs 0.25 MB |
| E | cpu | 1 M / 4 M / 16 M dependent mul-add in JS, no GL at all | \(t_{\text{cpu}}\) — Mops/s, the CPU term in isolation |
| F | soak | 10 min of fixed load, sampling every 60 s | \(t_{\text{therm}}\) — throttling curve |

Timing: each sample repeats the workload `reps` times, then blocks on `gl.finish()` **plus a
1-pixel `readPixels`** — `finish()` alone returns before the GPU is done on several drivers — and
subtracts the calibrated readback overhead (shown in the header). Synchronous loop, no `rAF`
dependency, so costs below the 90 Hz vsync interval are resolvable. Median of 25 samples per point.

Validated in a headless run (SwiftShader): fill scales linearly with pixel count (10.85 / 2.62 /
0.72 / 0.23 ms across 0.32 / 0.08 / 0.02 / 0.01 Mpx), draw cost is constant per call
(17.6 µs at every n from 100 to 10 000), vertex rate is constant per vertex. Each term responds to
its own variable and only to it — which is the property that makes the numbers on a real GPU
interpretable.

## Reading the result

If B dominates (µs/draw × typical draw count > frame budget), then no amount of resolution or shader
work saves a scene — the fix must be fewer draw calls, i.e. engine-level batching, which is only
possible when you own the source. That is the whole argument for static recompilation as an
optimization surface rather than just a porting trick: a recompiled title is editable C++.

If C dominates, geometry budget is the constraint and LOD/merging is the lever.
If D dominates, texture footprint and compression are the lever.
If A dominates, we were wrong and resolution *is* the lever — the Aquarium result would then need
explaining as JS overhead.

## Caveats, stated up front

- This measures the **browser's** GL stack (ANGLE/Chrome on Android), not a native Vulkan app.
  Absolute numbers will differ; the ratio between terms is the transferable result.
- Experiment B includes JS/driver call overhead, so µs/draw here is an upper bound on native submit cost.
- Phones throttle. Any number measured in the first 60 s is optimistic; run F.
