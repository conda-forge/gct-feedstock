#!/usr/bin/env bash
# Get an updated config.sub and config.guess
find . -name config.sub -print -exec cp "$BUILD_PREFIX"/share/gnuconfig/config.sub {} \;
find . -name config.guess -print -exec cp "$BUILD_PREFIX"/share/gnuconfig/config.guess {} \;
set -euo pipefail
IFS=$'\n\t'

cd gsi_openssh/source
autoreconf
cd -

# Remove pam
sed -i 's@--with-pam @@g' gsi_openssh/source/configure.gnu

# Fix up the shebangs to use conda's perl
grep -rlE '/usr/bin/perl' . | xargs -I _ sed -i.bak '1s@/usr/bin/perl@/usr/bin/env perl@' _

# This GCT release predates GCC 15 and clang 16: build as C17 (GCC 15
# defaults to C23, where "f()" declares a function without arguments) and
# keep incompatible pointer types a warning (fixed in newer GCT releases).
export CFLAGS="${CFLAGS} -std=gnu17 -Wno-error=incompatible-pointer-types"

# The grid-* scripts embed the path configure finds for the openssl CLI; make
# sure that is the host one (the build environment can contain another).
export OPENSSL="${PREFIX}/bin/openssl"

configure_args=""
if [[ "${build_platform}" != "${target_platform}" ]]; then
  echo Appplying cross-compilation hacks
  export ac_cv_func_regcomp=yes
  if [[ "${target_platform}" = osx-* ]]; then
    sed -i 's@ host-key @ @g' gsi_openssh/source/Makefile.in
  else
    configure_args="INSTALL=$(which install) -c --strip-program=$STRIP"
  fi
fi

./configure \
    --prefix="${PREFIX}" \
    --includedir="${PREFIX}/include/globus" \
    --libexecdir="${PREFIX}/share/globus" \
    "${configure_args}"

make -j${CPU_COUNT}
make install
