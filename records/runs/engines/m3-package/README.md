# M3 package on two Macs · 22 December 2026

Wanderlust 63b06b8, Atum World c6f2bfe, Godot 4.7.2. It replaces the
WindowLight-e68e5ea package that vanished from the Mac mini. The app is named
Wanderlust · Malibu M3 with its own bundle ID and save folder, so it can
stand beside the M2 build. Malibu-M3.zip SHA-256:
1cf712271580e8139843e5e6ba90cad326e0deb4a5cc41094c946975b2431563

| | Mac mini, 8 GB | MacBook Air, 16 GB |
| --- | --- | --- |
| Signed app, 15 views, Cinematic twice, Economy twice | 60 images, 0 timeouts | 60 images, 0 timeouts |
| Six-view study, Cinematic once, Balanced twice | 54 images, 0 timeouts | 54 images, 0 timeouts |

Every image matched its recorded pixels. The two Macs differ by at most
0.14% in any of the 15 Cinematic views. Repeats on one Mac differ by at most
0.18%, at Carbon Beach. [Log](runs.log).

**What this says about the Metal fence timeouts.** They are not a property
of Balanced mode or of this package: the mini that logged 31 in the Balanced
study earlier today logged none in two repeats. They have appeared only
while other heavy work shared the 8 GB mini, though not every time: one clean
set ran at a load above 40. The 16 GB Mac has shown none. Its first set of
runs failed on a relative output path, which is not a rendering result.

Installed on the MacBook as ~/Applications/Wanderlust · Malibu M3.app. The M2
app still verifies and its save is untouched. Captures ran offscreen on a
locked screen. Frame rate and feel in the hand are not measured here.

This package predates the [hidden window fix](../hidden-window/README.md).
