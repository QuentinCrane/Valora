# Third-Party Notices

This project uses third-party Flutter packages and open-source components.

When redistributing Valora source code or APK builds, keep this file together
with the project files. The notices below are included to preserve the
copyright and license notices required by the upstream packages.

## OkHttp and Okio

- Packages: `com.squareup.okhttp3:okhttp` 5.5.1 and its Okio dependency.
- Purpose in Valora: creating missing WebDAV collections during background backup.
- License: Apache License, Version 2.0; the license text is in the project
  [LICENSE](LICENSE) file.
- Copyright: Square, Inc. and the respective project contributors.
- Sources: https://github.com/square/okhttp and https://github.com/square/okio

## liquid_glass_easy

- Package: `liquid_glass_easy`
- Version used by Valora: `5.2.0`
- Package page: https://pub.dev/packages/liquid_glass_easy
- Purpose in Valora: real-time liquid glass visual effects, including background capture, shape-based refraction, blur, dynamic lens rendering, and specular and glow rim lighting.
- License: MIT
- Copyright notice from the package license: Copyright (c) 2025 Ahmed Gamil
- License source checked: https://pub.dev/packages/liquid_glass_easy/license

Valora uses this package as a dependency and adjusts visual parameters for its own interface design. The third-party component itself is not claimed as original Valora code.

### MIT License Text

MIT License

Copyright (c) 2025 Ahmed Gamil

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

## crypto

- Package: `crypto`
- Version used by Valora: `3.0.8`
- Package page: https://pub.dev/packages/crypto
- Purpose in Valora: SHA-256 hashing for archive integrity, release manifests,
  and provenance metadata.
- License: BSD 3-Clause
- Copyright notice from the package license: Copyright 2015, the Dart project
  authors.

## intl

- Package: `intl`
- Version used by Valora: `0.20.3`
- Package page: https://pub.dev/packages/intl
- Purpose in Valora: locale-aware date, number, and currency formatting.
- License: BSD 3-Clause
- Copyright notice from the package license: Copyright 2013, the Dart project
  authors.

## flutter_lints

- Package: `flutter_lints`
- Version used by Valora: `6.0.0`
- Package page: https://pub.dev/packages/flutter_lints
- Purpose in Valora: Flutter's recommended static-analysis rules for
  development and CI.
- License: BSD 3-Clause
- Copyright notice from the package license: Copyright 2013 The Flutter
  Authors. All rights reserved.

### BSD 3-Clause License Text for `crypto`, `intl`, and `flutter_lints`

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are
met:

1. Redistributions of source code must retain the above copyright
   notice, this list of conditions and the following disclaimer.
2. Redistributions in binary form must reproduce the above copyright
   notice, this list of conditions and the following disclaimer in the
   documentation and/or other materials provided with the distribution.
3. Neither the name of Google LLC, Google Inc., nor the names of its
   contributors may be used to endorse or promote products derived from this
   software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
"AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR
A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT
OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT
LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY
THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
