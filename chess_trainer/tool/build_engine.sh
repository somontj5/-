#!/bin/sh
# Сборка Stockfish 19 для Android (страницы 16 КБ) и загрузка его NNUE-сети.
# Сеть (~98 МБ) в git не хранится: перед сборкой APK на чистом клоне запустите этот скрипт.
# Только сеть:     tool/build_engine.sh net
# Движок и сеть:   ANDROID_NDK=/path/to/ndk tool/build_engine.sh
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
NET=nn-1a298aa575a0.nnue
[ -f "$ROOT/assets/$NET" ] || curl -fL -o "$ROOT/assets/$NET" "https://tests.stockfishchess.org/api/nn/$NET"
sha256sum "$ROOT/assets/$NET" | grep -q '^1a298aa575a0'
[ "$1" = net ] && exit 0
export PATH="$ANDROID_NDK/toolchains/llvm/prebuilt/linux-x86_64/bin:$PATH"
W=$(mktemp -d)
cd "$W"
curl -sL https://github.com/official-stockfish/Stockfish/archive/refs/tags/sf_19.tar.gz | tar xz
# ABI, ARCH для Makefile, имя файла. _dp — для процессоров arm64 с dotprod (заметно быстрее).
for p in "arm64-v8a armv8 libstockfish" "arm64-v8a armv8-dotprod libstockfish_dp" \
         "armeabi-v7a armv7-neon libstockfish" "x86_64 x86-64-sse41-popcnt libstockfish"; do
  set -- $p
  rm -rf b; cp -r Stockfish-sf_19 b; cp "$ROOT/assets/$NET" b/src/
  # Makefile по умолчанию берёт API 29; нам нужен Android 7+ (API 24).
  case "$1" in
    arm64-v8a) CXX=aarch64-linux-android24-clang++ ;;
    armeabi-v7a) CXX=armv7a-linux-androideabi24-clang++ ;;
    *) CXX=x86_64-linux-android24-clang++ ;;
  esac
  make -C b/src -j"$(nproc)" build ARCH="$2" COMP=ndk CXX="$CXX" \
    EXTRACXXFLAGS="-DNNUE_EMBEDDING_OFF -fPIE" \
    EXTRALDFLAGS="-static-libstdc++ -fPIE -pie -Wl,-z,max-page-size=16384"
  llvm-strip b/src/stockfish
  mkdir -p "$ROOT/android/app/src/main/jniLibs/$1"
  cp b/src/stockfish "$ROOT/android/app/src/main/jniLibs/$1/$3.so"
done
