cmake_prepare_args := "-DCMAKE_BUILD_TYPE=Release"
artifacts_files_pattern := if os() == "windows" { "*/build/Release/tracy*.exe" } else { "*/build/tracy-*" }

# List all available commands
list:
    just --list

# Prepare project for compilation
[group('general')]
_prepare project build_args:
    cmake -B {{project}}/build -S {{project}} {{build_args}}


# Build project
[group('general')]
build project: (_prepare project cmake_prepare_args)
    cmake --build {{project}}/build --parallel --config Release

# Build all projects
[group('general')]
build_all: (build 'profiler') (build 'update') (build 'capture') (build 'csvexport') (build 'import')

# Copy artifacts to bin directory
[group('general')]
copy_artifacts:
    mkdir -p bin
    cp {{artifacts_files_pattern}} bin

# Strip binaries artifacts
[group('general'), unix]
strip_binary:
    strip bin/tracy-*

# Build Tracy as library with meson
[group('general')]
library:
    meson setup -Dprefix={{justfile_directory()}}/bin/lib build
    meson compile -C build
    meson install -C build

# Compile test. Tries to build Tracy with given flags and then cleans the build directory.
[group('general')]
_compile_test arguments: (_prepare "test" arguments)
    cmake --build test/build --parallel
    rm -rf test/build

# Test compilation with different flags.
# It clean the build folder to reset cached variables between runs.
[group('tests')]
compile_tests:
    just _compile_test "-DCMAKE_BUILD_TYPE=Release"
    just _compile_test "-DCMAKE_BUILD_TYPE=Release -DTRACY_ON_DEMAND=ON ."
    just _compile_test "-DCMAKE_BUILD_TYPE=Release -DTRACY_DELAYED_INIT=ON -DTRACY_MANUAL_LIFETIME=ON ."
    just _compile_test "-DCMAKE_BUILD_TYPE=Release -DTRACY_DEMANGLE=ON ."

# Perform a build for web
[group('web')]
web_build sha:
    cmake -G Ninja -B profiler/build -S profiler -DCMAKE_BUILD_TYPE=MinSizeRel -DGIT_REV={{sha}} -DCMAKE_TOOLCHAIN_FILE=${EMSDK}/upstream/emscripten/cmake/Modules/Platform/Emscripten.cmake
    cmake --build profiler/build --parallel

# compress web build artifacts
[group('web')]
web_compress_artifacts:
    zstd -18 profiler/build/tracy-profiler.js profiler/build/tracy-profiler.wasm
    gzip -9 profiler/build/tracy-profiler.js profiler/build/tracy-profiler.wasm

# Copy web build artifacts
[group('web')]
web_copy_artifacts:
    mkdir -p bin
    cp profiler/build/index.html bin
    cp profiler/build/favicon.svg bin
    cp profiler/build/tracy-profiler.data bin
    cp profiler/build/tracy-profiler.js.gz bin
    cp profiler/build/tracy-profiler.js.zst bin
    cp profiler/build/tracy-profiler.wasm.gz bin
    cp profiler/build/tracy-profiler.wasm.zst bin

_gen_icon size postfix:
    sips -z {{size}} {{size}} icon/icon.png --out icon/icon.iconset/icon_{{postfix}}.png
    cp icon/icon.iconset/icon_{{postfix}}.png bin/Tracy.app/Contents/Resources/{{postfix}}.png

# Build the icon for macOS app
make_mac_icon:
    rm -rf icon/icon.iconset
    mkdir -p icon/icon.iconset
    rm -rf bin/Tracy.app/Contents/Resources
    mkdir -p bin/Tracy.app/Contents/Resources

    just _gen_icon 16 "16x16"
    just _gen_icon 32 "32x32"
    just _gen_icon 64 "64x64"
    just _gen_icon 128 "128x128"
    just _gen_icon 256 "256x256"
    just _gen_icon 512 "512x512"
    just _gen_icon 1024 "1024x1024"
    just _gen_icon 32 "16x16@2x"
    just _gen_icon 64 "32x32@2x"
    just _gen_icon 128 "64x64@2x"
    just _gen_icon 256 "128x128@2x"
    just _gen_icon 512 "256x256@2x"
    just _gen_icon 1024 "512x512@2x"

    iconutil -c icns icon/icon.iconset
    mv icon/icon.icns bin/Tracy.app/Contents/Resources/icon.icns

build_mac_pack:
    rm -rf bin/Tracy.app
    mkdir bin/Tracy.app
    mkdir bin/Tracy.app/Contents
    mkdir bin/Tracy.app/Contents/Resources
    mkdir bin/Tracy.app/Contents/MacOS
    cp extra/macos/Info.plist bin/Tracy.app/Contents/
    just make_mac_icon
    cp bin/trac* bin/Tracy.app/Contents/MacOS/

create_mac_installer:
    pkgbuild --install-location /Applications --component bin/Tracy.app TracyInstaller.pkg
