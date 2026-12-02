# Build status

This repository was reconstructed from BigTime 5.2.0-81 binaries. Static metadata and source reconstruction are not a substitute for a successful Apple toolchain build or device validation.

A manual-only GitHub Actions workflow builds the Theos project on macOS and uploads generated deb packages. It does not install the package or restart SpringBoard. Build output is not considered device-validated until tested on a compatible device.

CI run `46812000044`, based on `c46ee627`, failed in `AxsLiveBackdropView.m`. Rather than using additional CI attempts to discover one file at a time, the production sources were checked together with Clang 19.1.4, the iPhoneOS 16.5 SDK, real Theos Preferences/Substrate headers, and actual Logos-generated entry points. All 18 production translation units passed for both arm64 and arm64e: **36/36 checks with `-Werror`**, without suppressing ARC, nullability, or incompatible-type diagnostics. Reproduce using `Tools/syntax_check.py`; this is syntax validation, not linking or device testing.

Fixes cover typed runtime message calls, matching weak ivars, CoreGraphics parameter types, nullable clearable outline caches, reconstructed preference accessor signatures, removal of compiler-generated `.cxx_destruct` artifacts, and a modern equivalent font-document picker. The Preferences framework cache is accessed via KVC to avoid a private-ivar link dependency.

Known validation boundaries:
- `Tools/check.py` now recognizes the actual inherited UIKit/Preferences selectors and reports zero problems.
- `Tools/coverage.py` expects `Analysis/BigTime/classes.json`, which is not present in the source archive.
- Package layout, PreferenceLoader registration, and backboardd injection behavior still require validation against the produced deb and target system.
