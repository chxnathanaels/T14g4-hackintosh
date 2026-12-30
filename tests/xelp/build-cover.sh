#!/bin/bash
# build-cover.sh <output>: the shader coverage tool, from the objects native/metal/build.sh left
set -euo pipefail
R=$(cd "$(dirname "$0")/../.." && pwd); O=${NX_OUT:-/tmp/real}/metal/obj
MB=${MESA_BUILD:-$HOME/nx-deps/mesa-build}
LIBS=$(cd "$MB" && ls src/intel/compiler/brw/libintel_compiler.a src/intel/compiler/gen/libintel_compiler_gen.a \
  src/intel/compiler/libintel_compiler_nir.a src/compiler/nir/libnir.a src/compiler/libcompiler.a \
  src/intel/dev/libintel_dev.a src/intel/common/libintel_common.a src/intel/isl/libisl*.a \
  src/util/libmesa_util.a src/util/blake3/libblake3.a src/util/libmesa_util_simd.a \
  src/c11/impl/libmesa_util_c11.a src/intel/mda/libmda.a | sed "s#^#$MB/#")
xcrun clang++ -arch x86_64 -std=c++20 -O2 -mmacosx-version-min=26.0 -w -DNM_AIR_HAS_MESA=1 \
  -I"$R/native/air-to-nir/include" -I"$R/native/nir-to-xe/include" -o "$1" "$R/tests/xelp/nx_cover.cpp" \
  "$O"/{nx_compile,nx_devinfo,mtlb_parser,bitcode_reader,air_metadata,air_reader,air_to_nir}.o $LIBS -lz
