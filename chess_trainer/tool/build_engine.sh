#!/bin/sh
# Сборка Stockfish 16 для Android (страницы 16 КБ) и загрузка его NNUE-сети.
# Запуск: ANDROID_NDK=/path/to/ndk tool/build_engine.sh
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
export PATH="$ANDROID_NDK/toolchains/llvm/prebuilt/linux-x86_64/bin:$PATH"
NET=nn-5af11540bbfe.nnue
W=$(mktemp -d)
cd "$W"
curl -sL https://github.com/official-stockfish/Stockfish/archive/refs/tags/sf_16.tar.gz | tar xz
curl -sL -o "$ROOT/assets/$NET" "https://tests.stockfishchess.org/api/nn/$NET"
for p in "arm64-v8a armv8" "armeabi-v7a armv7-neon" "x86_64 x86-64-sse41-popcnt"; do
  set -- $p
  rm -rf "b_$1"; cp -r Stockfish-sf_16/src "b_$1"
  # NDK 27 не поддерживает API 16.
  sed -i 's/androideabi16/androideabi21/' "b_$1/Makefile"
  CXXARG=""
  [ "$1" = x86_64 ] && CXXARG="CXX=x86_64-linux-android21-clang++"
  make -C "b_$1" -j4 build ARCH="$2" COMP=ndk $CXXARG \
    EXTRACXXFLAGS="-DNNUE_EMBEDDING_OFF -fPIE" \
    EXTRALDFLAGS="-static-libstdc++ -fPIE -pie -Wl,-z,max-page-size=16384"
  llvm-strip "b_$1/stockfish"
  cp "b_$1/stockfish" "$ROOT/android/app/src/main/jniLibs/$1/libstockfish.so"
done
