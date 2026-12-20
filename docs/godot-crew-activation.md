# Crew activation on Metal · 20 December 2026

**Keep the current controller.** The first visible update can still stall. Moving Godot's animation track binding into setup saved tens of microseconds in isolation but left a 203 ms entry frame in the wet drive. The experiment was removed. No changes to runtime, assets, actor visibility, interactions, saves or packaging.

## Isolating first entry

The [night drive](../records/runs/engines/visual-parity/night/wet-drive.log) on the previous build recorded 144 ms at Nico and 452 ms at Lou. The [earlier wiper runs](godot-wipers.md#wet-update-timing) varied even at the same station. The frame probe sums crew and animation calls across a frame. A visibility event alone cannot assign all of that time to one person.

[people.gd](../godot/malibu/people.gd) imports the full Rocketbox cast in setup. Hidden walkers keep moving, but animation waits until the camera is within 110 m. Godot 4.7 [builds mixer track caches](https://github.com/godotengine/godot/blob/4.7/scene/animation/animation_mixer.cpp#L937-L948) before [checking for active playback](https://github.com/godotengine/godot/blob/4.7/scene/animation/animation_player.cpp#L283-L287). The temporary variant added only `actor.anim.advance(0.0)` immediately before `crew.append(actor)`. It used the existing manual mixer without selecting an action or loading another resource.

Copy [crew_activation.gd](../godot/tests/crew_activation.gd) beside people.gd in a disposable generated project with its own custom user directory. From the repository root, set PROJECT to that copy and run

```sh
"$GODOT" --path "$PROJECT" --headless --audio-driver Dummy --script crew_activation.gd -- --capture-trial
```

The test starts at preset 3 away from both sites and calls the real crew update independently for each actor. It samples 25 cm inside the radius twice, outside once and inside again, with 1/60 s steps. It checks hidden playback, first action, visibility and resumption. The digest includes root transforms, clip names and positions, all bone poses and cup state on visible samples. Compare only on the same engine and data. Cold here means first activation of a freshly imported actor, without a long drive or a forced cache flush.

[Five alternating pairs](../records/runs/engines/visual-parity/crew/activation.log) used fresh processes for each test. All ten pose digests matched. Pooled first-entry medians fell from 88.5 to 56 µs, with next and re-entry medians of 13 µs both ways. Median setup was 528.54 vs 529.97 ms. The two distributions overlap. No timing threshold is asserted.

| Actor | Original first µs | Trial first µs | Original return µs | Trial return µs |
| --- | ---: | ---: | ---: | ---: |
| Nico · walk | 78 | 50 | 13 | 13 |
| Lou · walk | 79 | 52 | 13 | 13 |
| Rae · idle | 210 | 192 | 13 | 14 |
| Moonbucks · idle | 232 | 190 | 14 | 14 |
| Terrace guest · sip | 121 | 83 | 13 | 13 |
| Moonbucks guest · sip | 121 | 79 | 12 | 13 |

## Wet drives

Three serial runs on Apple M2, Godot 4.7.2 Metal Forward+, 1280 × 720, Dummy audio. Used isolated copy-on-write clones of the 8fe2a3a generated fixture with the a6f47ff scripts, fresh custom user folders and `--capture-trial --rain-test`. The staged [frame probe](../godot/tests/frame_probe.mjs) used `--people` and extra clocks for setup and first draw. All trips reached the pier after 72 wiper cycles. Elapsed times include preemption and waits.

[Drive evidence](../records/runs/engines/visual-parity/crew/drives.log) retains every visibility event and frame above 50 ms. Times in the table are milliseconds. Crew times include all actors in the entry frame.

| Run | Setup, people only | First draw from engine start | p95 gap | Nico crew | Lou crew | Gaps over 100 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Original | 554.6 | 8101 | 14.84 | 39.089 | 7.007 | 3 |
| Zero advance | 540.1 | 8241 | 14.87 | 191.574 | 0.501 | 3 |
| Original with sampling | 555.5 | 8143 | 14.97 | 257.948 | 0.467 | 2 |

The trial spent 0.594 ms in the twelve extra setup calls together. Nico and Val entered together at 17,593.37 m in the first two runs. The trial frame still spent 64.866 ms in play and 31.046 ms in advance. Other work inside crew includes selecting the clip and seeking the idle offset. The long frames at other stations were mostly outside measured game callbacks.

### Nico entered while waiting

The last run timed each actual `_update_crew` call separately, recorded the selected clip and paired entry end times with the system clock. Nico entered Idle in 257.878 ms of a 270.404 ms frame. Val entered Idle on the following frame in 0.437 ms. Sunny and Lou entered Walk in 0.228 and 0.240 ms.

Append `--waiting` to the headless command to assign walkers their normal turnaround wait before entry. Five more pairs matched poses within that scenario. Nico's median first Idle cost was 143 µs originally and 166 µs with early binding. His next and returning samples took 13 µs either way. This isolated test does not recreate the long wall-clock wait.

A separate local observer polled the Godot child roughly every 3 ms using macOS `proc_pidinfo` and `proc_pid_rusage`. It treated the first thread returned by `PROC_PIDLISTTHREADS` as the main thread, an inference without a stack trace. The system timestamp followed the monotonic end marker and clip lookup, so alignment is approximate. Samples bracketing Nico covered 259.049 ms. That thread accrued 2.917 ms of user plus system CPU time. Of 89 samples inside the interval, 72 were waiting, 16 uninterruptible and one running. Godot recorded 19 page-ins and 491,520 bytes read over the bracket. Host swap-ins held steady. The process counters include other threads and the shorter entries fall below sampling resolution.

The long update appears dominated by waiting. These counters cannot identify a file, prove the wait was for paging or explain the earlier Lou event. Next, correlate an actual slow entry with file-backed faults and thread stacks before changing asset loading or animation scheduling.

[People and counter checks](../records/runs/engines/visual-parity/crew/activation.log) passed on the original controller. The disposable counter test cleared capture after setup, as play.gd does, to exercise its private save and restore path. Peak palm gap was 0.501 mm. No browser, full suite, release or deployment work in this investigation.

## Integrated checks

Both scenarios now run in [the native runner](../godot/check.mjs). The [assembly suite](../records/runs/engines/visual-parity/crew/suite.log) passed on the 8fe2a3a data. Both 12-person digests matched the original controller in the five-pair runs. Tests check visibility and clip progression without asserting machine-dependent timing. No runtime code changed.

A local File Activity recording of Godot --version succeeded with xctrace in launch mode. It exposed file call and disk latency tables. It was a capability check only and contains no evidence about the game pause.

## One traced wet drive

**Paging dominated all four measured entries in this recording.** On the thread running the crew update, Instruments recorded 1,600 ms of `Decompress Memory from Swap` during Nico's 1,612 ms call and 116 ms during Lou's 118 ms call. [Timing and stack samples](../records/runs/engines/visual-parity/crew/paging.log) show the same thread in `buf_biowait` and `apfs_pagein` during those faults. These are elapsed fault durations. The trace did not break them into CPU and wait time.

| Entry | Update ms | Swap faults · ms | File-backed page-ins · ms |
| --- | ---: | ---: | ---: |
| Nico · Idle | 1,611.874 | 37 · 1,600.272 | 18 · 8.394 |
| Val · Idle | 159.419 | 17 · 158.391 | 0 · 0 |
| Sunny · Walk | 152.181 | 9 · 65.409 | 2 · 86.153 |
| Lou · Walk | 117.579 | 7 · 116.069 | 2 · 1.083 |

Subtracting each start timestamp from its end reproduces the four logged durations. Swap faults accounted for 99.3% of Nico’s update, 99.4% of Val’s, 43.0% of Sunny’s and 98.7% of Lou’s. Including file-backed page-ins, all four exceed 99% in this sample. These percentages apply to the individual update intervals, not the whole frames.

All 22 file-backed faults fell within the arm64 Godot image's `__TEXT` segment. Sunny's longest took 85.714 ms and a sample there showed `throttle_lowpri_io`. No file syscall on the measured thread overlapped these updates. The trace cannot identify the contents of swapped pages or name the stripped Godot functions. There is no evidence here of a synchronous character asset read.

The disposable 8fe2a3a clone matched the 55b31b4 scripts. The staged `--people` probe bracketed each actual `_update_crew` with monotonic microsecond timestamps. After 55 s it also timed a read-only open of the probe script every three seconds and once at the finish. All 16 marker groups appeared in order on one native thread. Requiring each group's first stat through final fcntl to fit inside its Godot open interval gave an 11 µs range for the clock offset, assuming constant rate. The counts and durations in the table hold across that range. Fault intervals on this thread were disjoint.

This run was unusually disruptive. It had two Metal fence timeouts and 54 frame gaps over 100 ms, compared with two in the earlier sampled drive. Even the first marker open took 92 ms. Tracing may itself have increased memory pressure. This result cannot establish the cause of the earlier pauses or typical performance. Keep the controller unchanged. A lower-overhead comparison of memory residency near the pier would help test whether this behavior persists under ordinary load.
