#!/bin/sh
# Сборка Stockfish 19 для Android (страницы 16 КБ) и загрузка его NNUE-сети.
# Сеть (~98 МБ) в git не хранится: перед сборкой APK на чистом клоне запустите этот скрипт.
# Только сеть:     tool/build_engine.sh net
# Движок и сеть:   ANDROID_NDK=/path/to/ndk tool/build_engine.sh   (нужен qemu-user)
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
# build ARCH CXX доп.флаги_компиляции доп.флаги_линковки
build() {
  make -C b/src -j"$(nproc)" build ARCH="$1" COMP=ndk CXX="$2" \
    EXTRACXXFLAGS="-DNNUE_EMBEDDING_OFF -fPIE $3" \
    EXTRALDFLAGS="-static-libstdc++ -fPIE -pie -Wl,-z,max-page-size=16384 $4"
}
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
  # PGO: сначала сборка с замерами, прогон bench под эмулятором (qemu-user),
  # затем чистовая сборка по этому профилю. Поиск не меняется — только скорость.
  # x86_64 собирается без PGO (это эмуляторы, не телефоны).
  PGO=
  case "$1" in
    arm64-v8a) QEMU="qemu-aarch64 -cpu max" ;;
    armeabi-v7a) QEMU="qemu-arm -cpu max" ;;
    *) QEMU= ;;
  esac
  if [ -n "$QEMU" ]; then
    # Статический Bionic на arm требует выравнивания TLS 64: добавляем пустышку
    # только во временную сборку с замерами.
    echo '__attribute__((used, aligned(64))) thread_local char tls_pad[64];' > "$W/tls.cpp"
    "$CXX" -fno-emulated-tls -c "$W/tls.cpp" -o "$W/tls.o"
    build "$2" "$CXX" "-fprofile-generate=$W/prof" "-static -fprofile-generate=$W/prof $W/tls.o"
    rm -rf "$W/prof"
    (cd b/src && $QEMU ./stockfish bench > "$W/$3-$1.instr" 2>&1)
    llvm-profdata merge -output="$W/pgo.profdata" "$W/prof"
    make -C b/src objclean >/dev/null
    PGO="-fprofile-use=$W/pgo.profdata"
  fi
  build "$2" "$CXX" "$PGO" "$PGO"
  llvm-strip b/src/stockfish
  mkdir -p "$ROOT/android/app/src/main/jniLibs/$1"
  cp b/src/stockfish "$ROOT/android/app/src/main/jniLibs/$1/$3.so"
done
