# OnePlus Nord 2 (denniz)

Unofficial, AI-assisted port for the OnePlus Nord 2 DN2103. Not supported by Nura.

This branch carries the R20 device and mobile packages. The kernel package uses
[`denniz-r20`](https://github.com/nevasaris/linux-denniz/tree/denniz-r20) and
builds the Fastboot handoff module separately, as R20 did.

The Wi-Fi/BT recipe requires vendor firmware and per-handset data. Supply those
files and generate the per-handset source checksums only in a private build copy.
Do not commit the files or checksums, or publish the resulting firmware package.
