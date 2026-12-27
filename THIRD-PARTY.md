# Third-party material

The [MIT + No Claude licence](LICENSE) (MITNC-1.0) covers this fork's own code. What comes from others keeps its own licence. Nothing here changes those terms.

**In the program**

| What | Where | Terms |
|---|---|---|
| [Blood Browser](https://github.com/context-dot-dev/blood-browser), which this is a fork of | most of the program | MIT, copyright 2026 Context.dev and Blood Browser contributors ([text](LICENSE-MIT)) |
| Unicode character data, CLDR names and formats, ICU4X calendar data, the ICU word lists for Thai, Khmer and Burmese | `pkg/fonts/unidata.blood`, `pkg/unorm`, `pkg/engine/js/intl_data.blood`, `temporal_data.blood`, `date_names.blood`, `pkg/layout/thai_data.blood`, `sea_words_data.blood` | [Unicode License V3](UNICODE-LICENSE.txt); the word lists' own notices are in the same file |
| Built-in fallback font, a renamed subset of Liberation Sans | `pkg/fonts/fallback_data.blood` | [SIL Open Font License 1.1](pkg/fonts/OFL.txt) |
| Browser connection profiles, generated from [bogdanfinn/tls-client](https://github.com/bogdanfinn/tls-client) and the ClientHello specifications of [bogdanfinn/utls](https://github.com/bogdanfinn/utls) | `pkg/profile/table.blood` | BSD 3-Clause, copyright 2023 Bogdan Finn ([text](pkg/profile/LICENSE-tls-client)); BSD 3-Clause, copyright 2009 The Go Authors ([text](#utls)) |
| Public Suffix List | `pkg/netio/suffixes.blood` | [Mozilla Public License 2.0](https://mozilla.org/MPL/2.0/); that file stays under it |
| Blood's standard library and packages, and cryptography adapted from its TLS package | the compiled program, `pkg/webcrypto` | MIT, copyright 2026 Anomaly ([text](pkg/webcrypto/LICENSE)); [Blood's own third-party notices](packaging/blood-notices.md) |
| MinGW-w64 runtime | Windows executable | Public domain and ZPL-2.1 (notice below) |
| Elementary functions after Sun's fdlibm | `pkg/engine/js/num_math.blood`, `pkg/engine/js/num_cr.blood` | Free to use, with the notice kept in the file ([text](#fdlibm)) |
| `pow` after Arm's optimized-routines | `pkg/engine/js/num_pow.blood` | MIT, copyright 2018 Arm Limited ([text](#arm-optimized-routines)) |
| Numeric tables of the AV1 specification | `pkg/avif` | [Notice of the Alliance for Open Media](pkg/avif/NOTICE) |
| WebGL names and the `WebGLContextEvent` interface, from the Khronos WebGL specifications | `pkg/engine/web/webgl_names.blood`, `tools/idl/webgl.idl` | Khronos Group, notice in `webgl_names.blood` |
| Numeric tables of the ETC and EAC texture formats, from the Khronos specifications | `pkg/webgl/compressed.blood` | Khronos Group |
| Encoding tables and named characters of the WHATWG standards | `pkg/html/encoding_tables.blood`, `entities_table.blood` | BSD 3-Clause, copyright WHATWG (Apple, Google, Mozilla, Microsoft) |
| Head related impulse responses that Chris Rogers averaged for WebKit from IRCAM's LISTEN HRTF database, as Chromium's `Composite.flac` carries them | `pkg/webaudio/hrtf_data.blood` | Public domain ([source](#hrtf-impulse-responses)) |
| Audio processing after Chromium's source | `pkg/webaudio` | BSD 3-Clause and BSD 2-Clause, copyright The Chromium Authors, Google Inc. and Intel Inc. ([sources, notices and texts](pkg/webaudio/LICENSE-chromium)) |
| The FFT of rustfft's AVX planner, which Chrome runs | `pkg/webaudio/fft.blood` | MIT or Apache-2.0, taken under MIT, copyright 2015 The RustFFT Developers ([text](#rustfft)) |
| `log10f` after Newlib's `ef_log10.c` (Sun's fdlibm, converted to float by Ian Lance Taylor) and `logf` after Arm's optimized-routines (commit 6798b50) | `pkg/webaudio/math.blood` | [Sun's notice](#newlib-log10f); MIT, copyright 2017-2019 Arm Limited ([text](#arm-optimized-routines)) |
| The angles of `arc()` and `ellipse()` after Blink's `canvas_path.cc` | `pkg/engine/web/canvas_path.blood` | BSD 2-Clause, copyright Apple Inc. and others ([notices and text](#blink-canvas-paths)) |
| Gradient dither and angle, blend modes and the text contrast table after Skia | `pkg/raster/shade.blood`, `pkg/raster/blit.blood`, `pkg/paint/text.blood` | BSD 3-Clause, copyright Google Inc. ([text](#skia)) |
| Interface definitions of the web standards, from web-platform-tests | `tools/idl/*.idl` except `webaudio.idl` and `webgl.idl`, and the bindings generated from them | BSD 3-Clause, copyright web-platform-tests contributors; W3C and WHATWG specification terms |
| Web Audio interface definitions, from Chromium's IDL | `tools/idl/webaudio.idl` and the bindings generated from it | BSD 3-Clause and BSD 2-Clause, copyright Google Inc., Apple Inc. and The Chromium Authors ([files, notices and texts](pkg/webaudio/LICENSE-chromium)) |

The font code is ours. Its fitting and shaping rules follow the behaviour of FreeType and HarfBuzz.

The daylight saving rules in `pkg/engine/js/zone_rules.blood` are from [tzdata](https://www.iana.org/time-zones) 2026b, which is public domain.

**On the website and in the tests**

| What | Where | Terms |
|---|---|---|
| Doto, Rethink Sans, IBM Plex Mono | `apps/web/public/fonts` | SIL Open Font License 1.1, texts beside the fonts |
| A renamed subset of Lato | `tests/corpus/assets/web*` | [SIL Open Font License 1.1](tests/corpus/Lato-OFL.txt) |
| The globe in the banner, after Natural Earth | `docs/assets` | Public domain |

web-platform-tests, test262, html5lib-tests, the Playwright and Puppeteer suites, the framework sample apps and all npm packages are fetched when a test or build needs them. They aren't in this repository.

The Context.dev name, logo and pictures of its website (`apps/web/public/brand`, `docs/assets`) belong to Context.dev and aren't covered by either licence. Product names of others belong to their owners.

## W3C Software and Document Notice and License

`pkg/layout/counter_sets.blood` includes material derived from
[Ready-made Counter Styles](https://www.w3.org/TR/2025/NOTE-predefined-counter-styles-20250307/).
Copyright © 2014-2025 World Wide Web Consortium.
[W3C Software and Document License](https://www.w3.org/copyright/software-license-2023/).
Symbol lists and marker descriptors converted from CSS into Blood tables.

License

By obtaining and/or copying this work, you (the licensee) agree that you have read,
understood, and will comply with the following terms and conditions.

Permission to copy, modify, and distribute this work, with or without modification, for any
purpose and without fee or royalty is hereby granted, provided that you include the following
on ALL copies of the work or portions thereof, including modifications:

The full text of this NOTICE in a location viewable to users of the redistributed or
derivative work.

Any pre-existing intellectual property disclaimers, notices, or terms and conditions. If none
exist, the W3C software and document short notice should be included.

Notice of any changes or modifications, through a copyright statement on the new code or
document such as "This software or document includes material copied from or derived from
[title and URI of the W3C document]. Copyright © [$year-of-document] World Wide Web
Consortium. https://www.w3.org/copyright/software-license-2023/"

Disclaimers

THIS WORK IS PROVIDED "AS IS," AND COPYRIGHT HOLDERS MAKE NO REPRESENTATIONS OR WARRANTIES,
EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO, WARRANTIES OF MERCHANTABILITY OR FITNESS FOR
ANY PARTICULAR PURPOSE OR THAT THE USE OF THE SOFTWARE OR DOCUMENT WILL NOT INFRINGE ANY THIRD
PARTY PATENTS, COPYRIGHTS, TRADEMARKS OR OTHER RIGHTS.

COPYRIGHT HOLDERS WILL NOT BE LIABLE FOR ANY DIRECT, INDIRECT, SPECIAL OR CONSEQUENTIAL
DAMAGES ARISING OUT OF ANY USE OF THE SOFTWARE OR DOCUMENT.

The name and trademarks of copyright holders may NOT be used in advertising or publicity
pertaining to the work without specific, written prior permission. Title to copyright in this
work will at all times remain with copyright holders.

## MinGW-w64 runtime (Windows)

Copyright: 2009-2016 the mingw-w64 project

License: ZPL-2.1

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions
are met:

   1. Redistributions in source code must retain the accompanying
      copyright notice, this list of conditions, and the following
      disclaimer.
   2. Redistributions in binary form must reproduce the accompanying
      copyright notice, this list of conditions, and the following
      disclaimer in the documentation and/or other materials provided
      with the distribution.
   3. Names of the copyright holders must not be used to endorse or
      promote products derived from this software without prior
      written permission from the copyright holders.
   4. The right to distribute this software or to use it for any
      purpose does not give you the right to use Servicemarks (sm) or
      Trademarks (tm) of the copyright holders.  Use of them is
      covered by separate agreement with the copyright holders.
   5. If any files are modified, you must cause the modified files to
      carry prominent notices stating that you changed the files and
      the date of any change.

Disclaimer

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS ``AS IS'' AND ANY
EXPRESSED OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR
PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDERS BE
LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF
SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR
BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY,
WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE
OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE,
EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

## Arm optimized-routines

`pkg/engine/js/num_pow.blood` and the `logf` of `pkg/webaudio/math.blood` follow
[optimized-routines](https://github.com/ARM-software/optimized-routines), `math/` at commit
6798b507248ad22a289d40668848fc49b2ca5c29 (v21.02).

MIT License

Copyright (c) 1999-2019, Arm Limited.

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

## fdlibm

`pkg/engine/js/num_math.blood` follows Sun's fdlibm, as do the formulas of `acosh`, `asinh` and `atanh` in `num_cr.blood`.

Copyright (C) 1993 by Sun Microsystems, Inc. All rights reserved.

Developed at SunPro, a Sun Microsystems, Inc. business.
Permission to use, copy, modify, and distribute this
software is freely granted, provided that this notice
is preserved.

## Newlib log10f

The `log10f` of `pkg/webaudio/math.blood` follows `newlib/libm/math/ef_log10.c` of
[Newlib](https://sourceware.org/newlib/) at commit 81b36b7f0f3a2807a49a3401a318734cb1953a5e,
which glibc's `log10f` also comes from. The file says:

    ef_log10.c -- float version of e_log10.c.
    Conversion to float by Ian Lance Taylor, Cygnus Support, ian@cygnus.com.

    Copyright (C) 1993 by Sun Microsystems, Inc. All rights reserved.

    Developed at SunPro, a Sun Microsystems, Inc. business.
    Permission to use, copy, modify, and distribute this
    software is freely granted, provided that this notice
    is preserved.

## HRTF impulse responses

The samples in `pkg/webaudio/hrtf_data.blood` are decoded from
`third_party/blink/renderer/platform/audio/resources/Composite.flac` of Chromium 159.0.8154.112
(SHA-256 40bda2ad9170fa2bcdc2d5f20cdd98c70609ad33a94df49fe7d6007cacab2ada). All 187 distinct
responses in it equal the arrays of `dom/media/webaudio/blink/IRC_Composite_C_R0195-incl.cpp` in
Mozilla's [Firefox source](https://github.com/mozilla-firefox/firefox/blob/9eb1a31a98493915dc324021054e5817cbef2444/dom/media/webaudio/blink/IRC_Composite_C_R0195-incl.cpp)
at commit 9eb1a31a98493915dc324021054e5817cbef2444, whose header says:

    The sample data in the arrays here was derived for Webkit by Chris Rogers
    through averaging of impulse responses from the IRCAM Listen HRTF Database.
    The responses here are half the length of the Listen responses.  This
    sample data has been granted to the Public Domain.

The LISTEN database was measured by IRCAM (Institut de Recherche et Coordination
Acoustique/Musique) with AKG: http://recherche.ircam.fr/equipes/salles/listen/.

## Blink canvas paths

`cv_sweep` in `pkg/engine/web/canvas_path.blood` follows `CanonicalizeAngle` and `AdjustEndAngle` of
`third_party/blink/renderer/modules/canvas/canvas2d/canvas_path.cc` in Chromium.

Copyright (C) 2004-2012 Apple Inc. All rights reserved.
Copyright (C) 2008, 2010 Nokia Corporation and/or its subsidiary(-ies)
Copyright (C) 2007 Alp Toker <alp@atoker.com>
Copyright (C) 2008 Eric Seidel <eric@webkit.org>
Copyright (C) 2008 Dirk Schulze <krit@webkit.org>
Copyright (C) 2010 Torch Mobile (Beijing) Co. Ltd. All rights reserved.
Copyright (C) 2012, 2013 Intel Corporation. All rights reserved.
Copyright (C) 2012, 2013 Adobe Systems Incorporated. All rights reserved.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions
are met:

1. Redistributions of source code must retain the above copyright
   notice, this list of conditions and the following disclaimer.
2. Redistributions in binary form must reproduce the above copyright
   notice, this list of conditions and the following disclaimer in the
   documentation and/or other materials provided with the distribution.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDER "AS IS" AND ANY
EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR
PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER BE
LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF
SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR
BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY,
WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR
OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF
ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

## Skia

These follow [Skia](https://skia.org) at revision 9512aca3e71f1f5b9d8148e3936b43e7213d3c91, the one
Chromium 159.0.8154.112 uses:

- `dither8` and `unit_angle` in `pkg/raster/shade.blood`: the `dither` stage and the `atan2`
  polynomial of `src/opts/SkRasterPipeline_opts.h` (copyright 2018 Google LLC).
- `chan` and `blend_hsl` with its helpers in `pkg/raster/blit.blood`: the blend mode stages of the
  same file.
- `contrast_curve` in `pkg/paint/text.blood`: the contrast table of `src/core/SkMaskGamma.cpp`
  (copyright 2012 Google Inc.).

Skia's licence:

Copyright (c) 2011 Google Inc. All rights reserved.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are
met:

  * Redistributions of source code must retain the above copyright
    notice, this list of conditions and the following disclaimer.

  * Redistributions in binary form must reproduce the above copyright
    notice, this list of conditions and the following disclaimer in
    the documentation and/or other materials provided with the
    distribution.

  * Neither the name of the copyright holder nor the names of its
    contributors may be used to endorse or promote products derived
    from this software without specific prior written permission.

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

## rustfft

`pkg/webaudio/fft.blood` follows the AVX planner of [rustfft](https://github.com/ejmahler/RustFFT), which is
licensed under MIT or Apache-2.0. We take it under MIT.

Copyright (c) 2015 The RustFFT Developers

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

## utls

The TLS hellos in `pkg/profile/table.blood` are read from the specifications of
[bogdanfinn/utls](https://github.com/bogdanfinn/utls) v1.8.3-barnius, a fork of refraction-networking/utls
and of Go's crypto/tls.

Copyright (c) 2009 The Go Authors. All rights reserved.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are
met:

   * Redistributions of source code must retain the above copyright
notice, this list of conditions and the following disclaimer.
   * Redistributions in binary form must reproduce the above
copyright notice, this list of conditions and the following disclaimer
in the documentation and/or other materials provided with the
distribution.
   * Neither the name of Google Inc. nor the names of its
contributors may be used to endorse or promote products derived from
this software without specific prior written permission.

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
