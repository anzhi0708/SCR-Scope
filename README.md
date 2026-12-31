# SCR Scope

A cross-platform, read-only viewer for NovaLCT `.scr` LED screen connection files. SCR Scope displays screen topology, receiving-card wiring, decoded protocol fields and the corresponding hexadecimal bytes in a synchronized workspace.

![SCR Scope on Windows in English dark mode, with synchronized topology, protocol fields and HEX view](docs/screenshots/desktop-dark-en.png)

The application runs on Windows and Android and supports English, Simplified Chinese and Korean, with light and dark themes.

## Features

- Interactive topology and cable routes grouped by sending card and Ethernet port, ordered by connection index.
- Selection synchronized between the screen diagram, protocol tree and virtualized HEX/ASCII viewer.
- Field descriptions, raw bytes, offset navigation, a minimap and a step-by-step parsing walkthrough.
- DSCI v1006 standard and complex screens, DVI v1001, adjustment v1002 and optional SSPE modulation data.
- Read-only file access with bounds and checksum validation. Unrecognized data remains available as raw bytes.

## Build and test

Use Flutter with Dart 3.14.3 or later within the supported SDK range in `pubspec.yaml`. The application was tested with Flutter 3.50.3. On Windows, install the Visual Studio desktop development with C++ workload. For Android, configure the Android SDK and Java toolchain with `flutter doctor`.

```sh
flutter pub get
flutter test
flutter build windows --release
flutter build apk --release
```

On Windows, `build-platforms.ps1` builds both targets and saves build logs. `packaging/package-release.ps1` creates a Windows portable ZIP, a Windows installer and a copy of the Android APK in `release/`. The Android release build uses a development signing configuration by default; the Windows installer is unsigned.

## Protocol investigation

The format can be explored by treating the file as a binary container and checking each proposed field against independently verifiable offsets and known topology. Two SCR files are included as regression fixtures.

| Fixture | Size | Screen type | DVI resolution | Receiving cards | Screen extent |
| --- | ---: | --- | --- | --- | ---: | --- |
| [`assets/sample.scr`](assets/sample.scr) | 706 B | Standard, type 1 | 1475 × 922 | 8 | 512 × 256 |
| [`test/fixtures/complex.scr`](test/fixtures/complex.scr) | 786 B | Complex, type 2 | 3840 × 2160 | 18 | 768 × 768 |

### From bytes to structure

1. Inspect the first bytes for a fixed identifier. Both samples begin with ASCII `DSCI` (`44 53 43 49`). Interpret the following length fields as little-endian integers and check that the proposed sections end at the actual file boundary.
2. Compare the binary values with known dimensions, card counts, positions and wiring. Repeated record sizes and the arrangement of known coordinates provide a way to test the proposed card layout. Verify ordering using sender, port and connection indices.
3. Check the claimed integrity mechanism against measured data. Although the vendor implementation calls it CRC, the four verified integrity fields use the sum of the covered bytes, truncated to 16 bits. Recompute the sum independently for both samples.
4. Compare the proposed layout with existing community research and the read/write implementation in the locally installed NovaLCT assemblies. This identifies field names, exact sizes, section boundaries and which bytes are reserved. A zero-filled region alone is insufficient evidence of its purpose.
5. Encode confirmed fields in the parser, retain uncertain bytes and test both actual files and controlled synthetic variations. Exercises include altered checksums, truncation, multiple ports, duplicate routes, nonzero reserved bytes, UTF-16LE names and a large generated screen.

### Container layout

All integer fields described here are little-endian. Offsets for the outer header are absolute; lengths determine the following section positions dynamically.

| Offset | Size | Field |
| --- | ---: | --- |
| `0x00` | 4 | DSCI identifier |
| `0x04` | 2 | Outer checksum |
| `0x06` | 4 | DVI section length |
| `0x0A` | 4 | Screen section length |
| `0x0E` | 2 | Adjustment section length |
| `0x10` | 38 | Reserved header bytes |
| `0x36` | variable | DVI section (128 bytes for v1001) |
| after DVI | variable | Screen data section |
| after screen | variable | Adjustment section, if present |
| after adjustment | variable | Optional SSPE extension |

The DVI v1001 section starts with a version and checksum, followed by the one-byte DVI port column and row counts and two little-endian 16-bit image dimensions. The remaining 118 bytes are reserved in the verified 128-byte representation.

Screen v1006 contains a version, checksum, legacy DVI coordinate table, extension pointer, screen count and per-screen length table. A standard screen block begins with a 10-byte header and contains 17-byte receiving-card records. A complex screen uses a 6-byte header and 16-byte receiving-card records. A length-prefixed JSON DVI extension may follow the screen records.

Adjustment v1002 stores 40-byte records per screen, including zoom type and scale, `VirtualMap`, a 20-byte UTF-16LE name and a 3D parameter. The optional SSPE v1002 extension describes sender and port modulation modes in 128-byte blocks. Its layout is verified from the local implementation and exercised with synthetic data; a real SSPE-containing sample has yet to be tested.

### Validation and limitations

The tests cover both real fixture files, every byte's mapping to a leaf field, checksums, malformed files, topology, extended fields and localized UI interactions. The parser limits input to 32 MiB and 10,000 cards. Unsupported screen versions and types are left as raw data. The application does not send commands to hardware or modify SCR files.

The field definitions apply to the versions examined. Some enumerations and the historical purpose of reserved areas remain unverified. This is a standalone analysis utility; the format description is based on observed files and implementation evidence.

## References

- [NovaLCT V5.9.2 user manual (Chinese)](https://oss.novastar-led.cn/down/datasheet/tongbu/NovaLCT%20LED%E9%85%8D%E7%BD%AE%E5%B7%A5%E5%85%B7%20%E5%90%8C%E6%AD%A5%E6%8E%A7%E5%88%B6%E7%B3%BB%E7%BB%9F%E7%94%A8%E6%88%B7%E6%89%8B%E5%86%8C-V5.9.2.pdf), section 5.2.3.
- [NovaLCT V5.4.7.1 user manual (English)](https://oss.novastar.tech/uploads/2023/06/NovaLCT-LED-Configuration-Tool-for-Synchronous-Control-System-User-Manual-V5.4.7.1.pdf), section 5.3.3.
- [sarakusha/novastar](https://github.com/sarakusha/novastar) and its [screen package](https://github.com/sarakusha/novastar/tree/main/packages/screen) — community implementation of NovaStar screen configuration formats.
- [NovaStar Control Protocols](https://stoatworks-labs.com/reference/novastar-protocols/) — related protocol research.
- Locally installed NovaLCT assemblies: `Nova.LCT.GigabitSystem.CommonInfoAccessor.dll`, `Nova.LCT.GigabitSystem.DataClass.dll` and `Nova.LCT.GigabitSystem.ProtocolEnum.dll`. Relevant methods include `SoftWareSpaceAnalyser.DviInfoToArray`, `SoftWareSpaceAnalyser1600New.ScreenInfoToArray1600`, `ScreenAdjustParamsToArray` and `SenderModulationInfoToArray`. Vendor assemblies are not distributed with this project.

The original standard-screen parser grew out of the SCR import work in GangnamFlow. SCR Scope is a standalone Flutter viewer with its own binary parser and visualization code.
