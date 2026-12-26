# Roc builds

Builds of the [Roc](https://www.roc-lang.org) compiler with support for microcontrollers, from the
[`add-rp-mcu-targets`](https://github.com/cosmoroc/roc/tree/add-rp-mcu-targets) branch of our fork.

| File | System |
| --- | --- |
| `roc-linux-amd64.tar.zst` | Linux on x86-64 |
| `roc-linux-arm64.tar.zst` | Linux on 64-bit Arm |
| `roc-macos-arm64.tar.zst` | macOS 15 or newer on Apple silicon |

Each has a folder `roc` with the compiler, its licences, and the commit it was built from in
`VERSION`. A release is named after that commit. To check that a file comes from this repository:

```sh
gh attestation verify roc-linux-amd64.tar.zst --repo cosmoroc/roc-builds
```
