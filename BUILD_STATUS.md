# Build status

This repository was reconstructed from BigTime 5.2.0-81 binaries. Static metadata and source reconstruction are not a substitute for a successful Apple toolchain build or device validation.

A manual-only GitHub Actions workflow builds the Theos project on macOS and uploads generated deb packages. It does not install the package or restart SpringBoard. Build output is not considered device-validated until tested on a compatible device.

A CI attempt on commit `56b85dce` reached the arm64 compile and exposed invalid reconstructed declarations in generated headers, including hand-written `.cxx_destruct` methods. The source tree now removes those pseudo-methods (ARC synthesizes destruction) and corrects class forward declarations and ivar types against the reverse-data metadata. These source corrections have not yet been rebuilt.

Known pre-build concerns from the source archive:
- `Tools/check.py` currently reports five selector-check false positives in `AxsRootListController.m`.
- `Tools/coverage.py` expects `Analysis/BigTime/classes.json`, which is not present in the source archive.
- Package layout, PreferenceLoader registration, and backboardd injection behavior still require validation against the produced deb and target system.
