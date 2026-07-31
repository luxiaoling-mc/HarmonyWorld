#!/bin/bash
# ============================================================
# CRuby 交叉编译脚本 - 使用 linux-gnu 绕过 config.sub 检查
# ============================================================

export RUBY_BASE_PATH="/c/D/ruby-1.8.7-p374-i386-mingw32/bin/ruby"
export RUBY_SOURCE_DIR="$(pwd)"
export RUBY_BUILD_DIR="$RUBY_SOURCE_DIR/build/$OHOS_ARCH/build_ohos"
export RUBY_INSTALL_DIR="$RUBY_SOURCE_DIR/build/$OHOS_ARCH/install_ohos"
export OHOS_NDK="/c/D/command-line-tools/sdk/default/openharmony/native"

# 🔧 （记得修补config.sub 让其能识别ohos）
sed -i 's/linux-gnu\* | linux-musl\*/linux-gnu* | linux-musl* | linux-ohos*/' tool/config.sub
export BUILD_TRIPLE="x86_64-pc-linux-gnu"
if [ -z "$OHOS_ARCH" ]; then
    export OHOS_ARCH="arm64-v8a"
fi
case "$OHOS_ARCH" in
    "arm64-v8a")
        export HOST_TRIPLE="aarch64-linux-ohos"
        export TARGET_TRIPLE="aarch64-linux-ohos"
        ;;
    "armeabi-v7a")
        export HOST_TRIPLE="arm-linux-ohos"
        export TARGET_TRIPLE="arm-linux-ohos"
        ;;
    "x86_64")
        export HOST_TRIPLE="x86_64-linux-ohos"
        export TARGET_TRIPLE="x86_64-linux-ohos"
        ;;
    *)
        echo "❌ Unsupported architecture: $OHOS_ARCH"
        exit 1
        ;;
esac

export CC="$OHOS_NDK/llvm/bin/clang -fuse-ld=lld -DIOCPARM_MASK=0x1fff  -Wno-deprecated-non-prototype -Wno-int-conversion"
export CXX="$OHOS_NDK/llvm/bin/clang++ -fuse-ld=lld -DIOCPARM_MASK=0x1fff  -Wno-deprecated-non-prototype -Wno-int-conversion"
export CPP="$OHOS_NDK/llvm/bin/clang-cpp"
export LD="$OHOS_NDK/llvm/bin/ld.lld"
export AR="$OHOS_NDK/llvm/bin/llvm-ar"
export AS="$OHOS_NDK/llvm/bin/llvm-as"
export RANLIB="$OHOS_NDK/llvm/bin/llvm-ranlib"
export NM="$OHOS_NDK/llvm/bin/llvm-nm"
export OBJCOPY="$OHOS_NDK/llvm/bin/llvm-objcopy"
export OBJDUMP="$OHOS_NDK/llvm/bin/llvm-objdump"
export STRIP="$OHOS_NDK/llvm/bin/llvm-strip"
export READELF="$OHOS_NDK/llvm/bin/llvm-readelf"

export SYSROOT="$OHOS_NDK/sysroot"

# 库在 aarch64-linux-ohos 目录下，但 host 用 linux-gnu
export CFLAGS="--target=$TARGET_TRIPLE --sysroot=$SYSROOT -fPIC -D__OHOS__ -D_GNU_SOURCE -D_IOC_SIZE=8 -integrated-as"
export CXXFLAGS="--target=$TARGET_TRIPLE --sysroot=$SYSROOT -fPIC -D__OHOS__ -D_GNU_SOURCE -D_IOC_SIZE=8"
export ASFLAGS="--target=$HOST_TRIPLE --sysroot=$SYSROOT -integrated-as -fPIC"
export LDFLAGS="--target=$TARGET_TRIPLE --sysroot=$SYSROOT -fuse-ld=lld -L$SYSROOT/usr/lib/$TARGET_TRIPLE"

cd "$RUBY_SOURCE_DIR" || exit 1

echo "=========================================="
echo "  CRuby Cross Build for OpenHarmony"
echo "  Host (for configure): $HOST_TRIPLE"
echo "  Target (for clang):   $TARGET_TRIPLE"
echo "=========================================="

mkdir -p "$RUBY_BUILD_DIR"
cd "$RUBY_BUILD_DIR" || exit 1

$RUBY_SOURCE_DIR/configure \
    --host=$HOST_TRIPLE \
    --build=$BUILD_TRIPLE \
    --prefix=$RUBY_INSTALL_DIR \
    --disable-install-doc \
	--enable-shared \
	--with-baseruby=$RUBY_BASE_PATH \
	LIBRUBY_LDSHARED="$LD -shared" \
    LIBRUBY_DLDFLAGS="" \
	ac_cv_func_setpgrp_void=yes \
    CC="$CC" \
    CXX="$CXX" \
    AR="$AR" \
    RANLIB="$RANLIB" \
    NM="$NM" \
    LD="$LD" \
    AS="$AS" \
    OBJCOPY="$OBJCOPY" \
    OBJDUMP="$OBJDUMP" \
    STRIP="$STRIP" \
    CFLAGS="$CFLAGS" \
    CXXFLAGS="$CXXFLAGS" \
	ASFLAGS="$ASFLAGS" \
    LDFLAGS="$LDFLAGS" || {
    echo "❌ configure failed!"
    cat config.log | tail -100
    exit 1
}

# 强制修补，以兼容llvm体系
# 使用LD链接器
sed -i 's/-Wl,-soname,/-soname /g' Makefile
sed -i 's/-lpthread -lrt -ldl -lcrypt -lm/-lpthread -lm/g' Makefile
sed -i "s|^LDSHARED = .*|LDSHARED = $LD -shared|" Makefile
sed -i "/^EXTLDFLAGS /c\EXTLDFLAGS = -L$SYSROOT/usr/lib/$TARGET_TRIPLE" Makefile
# 改用cp以防ruby可能没实现
awk '
/@-\$\(MINIRUBY\)/ { 
    print "\t\t@-for link in $(LIBRUBY_ALIASES); do cp -f \"$(LIBRUBY_SO)\" \"$$link\"; done"
    skip=1
    next
}
skip && /\|\| true/ { skip=0; next }
!skip { print }
' Makefile > Makefile.tmp && mv Makefile.tmp Makefile

touch .rbconfig.time

make -j8 V=1 2>&1 | tee build.log || exit 1
make install 2>&1 | tee install.log || exit 1
# 自己动手，丰衣足食
mkdir -p "$RUBY_INSTALL_DIR/bin"
mkdir -p "$RUBY_INSTALL_DIR/lib"
mkdir -p "$RUBY_INSTALL_DIR/include"
cp "$RUBY_BUILD_DIR/ruby" "$RUBY_INSTALL_DIR/bin/"
cp "$RUBY_BUILD_DIR/libruby.so"* "$RUBY_INSTALL_DIR/lib/"
cp -r "$RUBY_SOURCE_DIR/include/ruby" "$RUBY_INSTALL_DIR/include/"
cp "$RUBY_BUILD_DIR/.ext/include/$TARGET_TRIPLE/ruby/config.h" "$RUBY_INSTALL_DIR/include/ruby"

echo "✅ Build complete!"
