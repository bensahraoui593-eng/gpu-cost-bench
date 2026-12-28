# Adreno 620 — measured frame cost terms

Device: Moto G 5G Plus (nairo), Adreno 620, Android 16 `BP4A.251205.006`.
Run: 2026-12-29, inside the Doubao WebView (Chrome 157 engine, `wg` view), canvas 1078×2107 = 2.27 Mpx.
Harness: this repo, `index.html`. Every sample blocks on `gl.finish()` + 1-px `readPixels`;
calibrated readback overhead 0.20 ms, subtracted.

## Raw

| term | measurement |
|---|---|
| A fill 1.00× | 15.00 ms @ 2.27 Mpx (28-iteration transcendental fragment shader) |
| A fill 0.50× | 4.00 ms @ 0.57 Mpx |
| A fill 0.25× | 1.45 ms @ 0.14 Mpx |
| A fill 0.125× | 0.35 ms @ 0.04 Mpx |
| B draws n=100 | 0.40 ms (4.0 µs/draw) |
| B draws n=1000 | 5.90 ms (5.9 µs/draw) |
| B draws n=10000 | 35.90 ms (3.59 µs/draw) |
| C verts 0.1M | 0.20 ms (500 Mvert/s) |
| C verts 8M | 13.50 ms (593 Mvert/s) |
| D tex 256² | 1.28 ms |
| D tex 4096² | 5.10 ms |
| E cpu 16M mul-add | 36.30 ms (441 Mops/s) |

## Derived coefficients

| term | coefficient | basis |
|---|---|---|
| fill | **6.5 ms per Mpx** (heavy shader) | slope 1.00× → 0.50×: (15.00−4.00)/1.70 Mpx |
| submit | **3.4 µs per draw call** | slope 1000 → 10 000: (35.90−5.90)/9 000 |
| vertex | **590 Mvert/s** (passthrough VS, clipped) | 8M in 13.5 ms |
| bandwidth | **9.5 GB/s effective, cache-missing** | Δ3.83 ms for 36.3 MB of random sampling |
| cpu | **~440 Mops/s dependent chain** ≈ 4 cycles/op at 1.8 GHz | 16M in 36.3 ms |

## What this changes

1. **Fill is real and linear.** 6.5 ms/Mpx for a moderately heavy shader. At full canvas that is
   15 ms — the entire 60 fps budget on shading alone. Halving resolution saves ~10 ms.
   Resolution **is** a lever for fragment work. This corrects the earlier blanket claim that
   resolution was dead: it was not the binding term in the Aquarium test, but it is a real term here.
2. **Draw submission is the expensive one.** 3.4 µs each: 1 000 draws = 3.4 ms, 5 000 = 17 ms —
   a whole 60 fps frame spent before a triangle is rasterised. Measured inside a WebView, so this
   is an upper bound; a native Vulkan path should be lower, but not by 10×.
3. **Bandwidth: 9.5 GB/s of cache-missing traffic.** 100 MB of per-frame texture traffic ≈ 10.5 ms.
4. **Vertex: 590 Mvert/s with a trivial VS.** Skinning/lighting in the VS plausibly divides this by
   five → ~120 Mvert/s.

## Era envelope at 720p / 30 fps (33.3 ms budget)

| era | fill | draws | verts | bandwidth | total | verdict |
|---|---|---|---|---|---|---|
| 2006 (X360 launch) | 6 | 1–3 | 2–4 | 4–8 | **13–21 ms** | fits, 30–55 fps |
| 2011 (Skyrim class) | 6 | 5–10 | 8–15 | 12–16 | **31–47 ms** | marginal; needs batching + compressed textures |
| 2015+ | 6–10 | 10–20 | 25–80 | 30+ | **70–140 ms** | closed |

Consistent with the outside anchor: a 2006 Xbox title recompiled to ARM64 runs >100 fps on a
Mali-G52 (weaker GPU) — same content era, same "cheap shaders, few draws, small textures" shape.

**Falsifiable prediction to test:** a 2011-era open-world title at 720p, unoptimised port, lands at
~20 fps on this device; with draw batching and 1/4-size textures it should clear 30.

## Caveats

- WebView, not Chrome, not native. `B` in particular absorbs WebView relay cost.
- Timer resolution is 0.1 ms; rows under ~1 ms (B n≤100, C 0.1M) are quantisation, not signal.
- One thermal state, one run. No soak yet (button F).

---

# Run 2 — Chrome, same device, same session

`ANGLE (Qualcomm, Adreno 620, OpenGL ES 3.2)`, Chrome 159, canvas 1078×2126 = 2.29 Mpx.

| term | Doubao WebView | Chrome | ratio |
|---|---|---|---|
| A fill 1.00× | 15.00 ms | 15.00 ms | **1.00** |
| A fill 0.50× | 4.00 ms | 4.00 ms | 1.00 |
| A fill 0.25× | 1.45 ms | 1.12 ms | 0.77 |
| A fill 0.125× | 0.35 ms | 0.30 ms | 0.86 |
| B draws n=10000 | 35.90 ms (3.59 µs) | **18.00 ms (1.80 µs)** | **0.50** |
| C verts 8M | 13.50 ms | 17.40 ms | 1.29 |
| E cpu 16M | 36.30 ms | 42.40 ms | 1.17 |

Marginal draw cost, Chrome: (18.00 − 3.90) / 9 000 = **1.57 µs per draw call**, versus 3.33 µs in
the WebView. Roughly half of the WebView figure was relay overhead, and the rest is driver-side.

**Fill reproduces exactly across two independent engines (15.00 ms at 2.27/2.29 Mpx).** That
coefficient is not an artefact: 6.5 ms per Mpx is the real number for this shader on this GPU.

## Thermal: measured

10-minute sustained run at full canvas: iteration rate fell **59.9 → 47.5 (−21 %)**, chassis hot,
and Chrome froze and was killed at the 10-minute mark.

Caveat on both numbers: the old soak loop queued GPU work without ever synchronising or yielding,
so its "fps" was an iteration count, not a presented frame rate, and a watchdog kill is the expected
outcome of that pattern. The soak has been rewritten to `sync()` every frame and yield; the −21 %
direction is believable, the exact figure is not yet trustworthy. Rerun needed.

## Revised envelope — sustained, 720p, 30 fps

Sustained budget after throttling: 33.3 ms × 0.79 ≈ **26 ms**, not 33.3.

| era | fill | draws (Chrome rate) | verts | bw | total cold | total hot | verdict |
|---|---|---|---|---|---|---|---|
| 2006 | 6 | 0.5–1.5 | 2–4 | 4–8 | 12–19 | 15–24 | fits with margin |
| 2011 | 6 | 2.5–5 | 8–15 | 12–16 | 28–42 | 35–53 | reachable only with batching + texture work (−25–35 %) |
| 2015+ | 6–10 | 5–10 | 25–80 | 30+ | 66–130 | 83–165 | closed |

The 2011 tier moved. On WebView draw numbers it was marginal; on Chrome numbers the submission
term halves and it becomes a target you could plausibly hit — but the margin is 0 to −30 %, so every
one of the optimisations has to land. 2015+ does not move at all.

---

# Run 3 — 10-minute soak, fixed loop

Chrome, same device. One full-canvas heavy pass per frame, `sync()` every frame, yield every frame.

| t | ms/frame | fps-equiv |
|---|---|---|
| 0 s | 32.6 | 30.7 (warmup: shader compile + first draw) |
| 60 s | 18.2 | 54.9 |
| 120 s | 19.2 | 52.1 |
| 180 s | 18.5 | 54.1 |
| 240 s | 16.5 | 60.6 |
| 300 s | 17.9 | 55.9 |
| 360 s | 18.2 | 54.9 |
| 420 s | 18.7 | 53.5 |
| 480 s | 16.7 | 59.9 |
| 540 s | 17.6 | 56.8 |
| 600 s | 18.0 | 55.6 |

**Result: no throttling.** First five minutes mean 18.06 ms, last five 17.84 ms — flat, with a
spread of 16.5–19.2 ms (±7 %) that looks like ordinary jitter. Ten minutes of continuous full-screen
ALU load on a 6.5-inch chassis, and the 620 held its clock.

**Retraction:** the previously reported −21 % (59.9 → 47.5) over ten minutes was an artefact of the
broken loop that counted iterations instead of frames, and the Chrome kill was that loop starving the
compositor. With `sync()` + yield, no kill, no drift. The 0.79 thermal derate is withdrawn; the
sustained budget is the full 33.3 ms at 30 fps.

`t=0` at 32.6 ms is warmup, not throttling — first draw includes shader compile.

Note the 17.9 ms here versus 15.0 ms median in run 1's A test, on what should be the same workload.
That gap is median-versus-mean: A reports the median of 25 samples, the soak reports every frame,
including GC pauses and compositor interruptions. Sustained-realistic is ~18 ms, best-case is 15 ms.

## Consequence for the envelope

One heavy full-canvas pass costs 15–18 ms at native 2.29 Mpx, i.e. **6.0–7.2 ms at 720p**. Against a
33.3 ms frame at 30 fps that is **4.6–5.5 heavy full-screen passes**, or 2.3–2.8 at 60 fps.

Read as a design rule: deferred rendering with a 4–5 pass G-buffer is out of reach at 720p/60 and sits
right at the edge at 720p/30. Forward rendering with one main pass plus a cheap shadow pass fits.
