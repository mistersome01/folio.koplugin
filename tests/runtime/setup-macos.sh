#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only
# Build an isolated test runtime on Apple silicon with Xcode Command Line Tools.
# Usage: sh setup-macos.sh /path/to/koreader-master /path/to/new/runtime
# Set FOLIO_ARCHIVES to a directory of previously downloaded tarballs for offline use.
set -eu

if [ "$(uname -sm)" != "Darwin arm64" ] || [ "$#" != 2 ]; then
    echo "On an Apple silicon Mac, run sh $0 /path/to/koreader /path/to/new/runtime" >&2
    exit 1
fi
source_dir=$(cd "$1" && pwd -P)
test -d "$source_dir/frontend" && test -d "$source_dir/resources" || {
    echo "Missing KOReader frontend or resources in $source_dir" >&2
    exit 1
}
if [ -n "${FOLIO_ARCHIVES:-}" ]; then
    FOLIO_ARCHIVES=$(cd "$FOLIO_ARCHIVES" && pwd -P)
fi
mkdir "$2"
cd "$2"
runtime=$PWD
mkdir libs build
ln -s "$source_dir/frontend" frontend
ln -s "$source_dir/resources" resources
cd build
fetch() {
    name=$1
    if [ -n "${FOLIO_ARCHIVES:-}" ]; then
        cp "$FOLIO_ARCHIVES/$name.tar.gz" "$name.tar.gz"
    else
        curl -fsSL --retry 3 "https://codeload.github.com/$2/tar.gz/$3" -o "$name.tar.gz"
    fi
    printf '%s  %s.tar.gz\n' "$4" "$name" | shasum -a 256 -c -
    mkdir "$name"
    tar xzf "$name.tar.gz" --strip-components 1 -C "$name"
}
fetch luajit LuaJIT/LuaJIT b82d612fe6d4d9901e63cb9fb9d7ddd201b03180 f3d3ac2702e8fac5e7db30d8ac8092e5180113f769d6f5ae0ac88d1f79c2ae9e
fetch base koreader/koreader-base b194fd71ca28d227989c69ed1366d48114c5fe66 ce34d7342a65e0bfff6e940dcb9790e993c58822034da38a655ddbb6f75d3fc9
fetch fonts koreader/koreader-fonts 046976988aa33639d60d6ffd25c7a0ff50b72ac0 33d5b394e92f87c123ce5c697fbd80d64619db4def7a718e8e0d185e1c0178b5
fetch lfs lunarmodules/luafilesystem refs/tags/v1_9_0 1142c1876e999b3e28d1c236bf21ffd9b023018e336ac25120fb5373aade1450
fetch nanosvg memononen/nanosvg ea6a6aca009422bba0dbad4c80df6e6ba0c82183 a6965458ab26a05bb396be2bdc409c71ab19efb493502d961f28d7845954ecc3
fetch lodepng lvandeve/lodepng 0b1d9ccfc2093e5d6620cd9a11d03ee6ff6705f5 d3efafbd2c938f834aa9ff764e93425fdf7f78e9f74e92285ff991b45708c72a
fetch utf8proc JuliaStrings/utf8proc refs/tags/v2.12.0 f564011d38b2888d583d510b08e69ffa15aa117155db1b9b49ef1dfe1fa25111
fetch freetype freetype/freetype refs/tags/VER-2-15-0 87c7f1f8699b91e89f773f7dcfa505b044e1dae67f62a55d4e29c3afdcac4fb8

ln -s build/base/ffi ../ffi
ln -s build/fonts ../fonts
MACOSX_DEPLOYMENT_TARGET=14.0 make -C luajit -j4 XCFLAGS=-DLUAJIT_ENABLE_LUA52COMPAT
cp luajit/src/luajit ../luajit
(
    cd lfs
    patch -p1 < ../base/thirdparty/koreader-lfs/lfs-visibility.patch
    patch -p1 < ../base/thirdparty/koreader-lfs/lfs-pushnumber-for-wide-types.patch
)
clang -O2 -bundle -undefined dynamic_lookup -Iluajit/src lfs/src/lfs.c -o ../libs/libkoreader-lfs.so
clang -O2 -bundle -undefined dynamic_lookup -Iluajit/src -Inanosvg/src base/nnsvg.c -o ../libs/libkoreader-nnsvg.so
clang -O2 -dynamiclib base/blitbuffer.c -o ../libs/libblitbuffer.dylib
clang -O2 -dynamiclib -DLODEPNG_NO_COMPILE_ANCILLARY_CHUNKS -x c lodepng/lodepng.cpp -o ../libs/liblodepng.dylib
clang -O2 -dynamiclib utf8proc/utf8proc.c -o ../libs/libutf8proc.3.dylib
(
    cd freetype
    grep -oE 'src/[[:alnum:]_/]+\.c\b' CMakeLists.txt | sort -u |
        xargs -n1 -P4 clang -DFT2_BUILD_LIBRARY -Iinclude -O2 -c
    clang -dynamiclib ./*.o -o ../../libs/libfreetype.6.dylib
)
../luajit -v
echo "Runtime ready at $runtime"
