#!/usr/bin/env bash
# =============================================================================
# install.d/58-mobile.sh — Flutter, Android SDK + emulators, iOS simulator
# =============================================================================
# Needs the Brewfile first: fvx, openjdk@17, android-commandlinetools and mas.
# Xcode comes from the App Store when it is missing.
# Everything here is safe to re-run; finished parts are skipped.
#
# Gradle isn't installed: each project's Gradle wrapper downloads its own version.

# Default for folders that don't pin a version with .fvmrc.
FLUTTER_VERSION="3.47.2"

ANDROID_SDK="$HOME/Library/Android/sdk"
# The newest version whose `sdkmanager --licenses` still prints what `flutter doctor`
# reads. From 23.0 on, Flutter reports "Android license status unknown". Don't
# install "latest" next to it: Flutter would pick that one.
CMDLINE_TOOLS="cmdline-tools/22.0"
ANDROID_IMAGE="system-images/android-36/google_apis_playstore/arm64-v8a"
ANDROID_PACKAGES=(
  "$CMDLINE_TOOLS"
  "platform-tools"
  "emulator"
  "$ANDROID_IMAGE"
  "platforms/android-36"        # Flutter 3.47
  "build-tools/36.0.0"
  "ndk/28.2.13676358"
  "platforms/android-37.0"      # React Native 0.88
  "build-tools/37.0.0"
  "ndk/27.1.12297006"
  "cmake/3.22.1"
)
# Two, so bin/devlease can hand one out while the other is in use.
ANDROID_EMULATORS=("Pixel_9:pixel_9" "Pixel_9_Pro:pixel_9_pro") # name:device

module_mobile() {
  heading "Flutter"
  mobile_flutter
  heading "Android SDK and emulators"
  mobile_android
  heading "Xcode and iOS simulator"
  if mobile_xcode; then
    # Not in the Brewfile: Homebrew refuses to install it before Xcode.
    brew_install swiftlint
    mobile_ios
  fi
  return 0
}

# Installs Xcode if needed and makes it the active developer folder. Fails when
# there is no usable Xcode at the end.
mobile_xcode() {
  if has_xcode; then
    success "Already installed: Xcode"
    SKIPPED+=("Xcode")
    return 0
  fi
  if [[ "$DRY_RUN" == true ]]; then
    dry "install Xcode from the App Store, select it, accept the licence"
    return 0
  fi
  if [[ ! -d "$APPS_DIR/Xcode.app" ]]; then
    info "Installing Xcode from the App Store (3 GB or more)..."
    MAS_TIMEOUT=7200 install_mas "Xcode" 497799835
    [[ -d "$APPS_DIR/Xcode.app" ]] || return 1
  fi

  info "Setting up Xcode..."
  if sudo xcode-select -s "$APPS_DIR/Xcode.app" && sudo xcodebuild -license accept &&
    sudo xcodebuild -runFirstLaunch >/dev/null && has_xcode; then
    success "Xcode is ready"
  else
    error "Xcode is installed but could not be set up"
    ERRORS+=("mobile: open Xcode once, then run ./install.sh --only=mobile")
    return 1
  fi
}

mobile_flutter() {
  if [[ "$DRY_RUN" == true ]]; then
    dry "fvx setup, install and default $FLUTTER_VERSION"
    return 0
  fi
  if ! command -v fvx &>/dev/null; then
    error "fvx is missing, run the homebrew module first"
    ERRORS+=("mobile: Flutter not installed, fvx is missing")
    return 0
  fi

  fvx setup >/dev/null || warn "fvx setup failed, run it by hand"
  if [[ -x "$HOME/.flutter-sdk/$FLUTTER_VERSION/flutter/bin/flutter" && -e "$HOME/.flutter-sdk/current" ]]; then
    success "Already installed: Flutter $FLUTTER_VERSION"
    SKIPPED+=("Flutter $FLUTTER_VERSION")
  elif fvx install "$FLUTTER_VERSION" && fvx default "$FLUTTER_VERSION"; then
    success "Flutter $FLUTTER_VERSION"
    INSTALLED+=("Flutter $FLUTTER_VERSION")
  else
    error "Flutter $FLUTTER_VERSION did not install"
    ERRORS+=("mobile: fvx install $FLUTTER_VERSION failed")
  fi
}

mobile_android() {
  local package missing=() entry name device avdmanager
  for package in "${ANDROID_PACKAGES[@]}"; do
    # "ndk/28.2" is the folder, "ndk;28.2" the name every sdkmanager version reads.
    [[ -d "$ANDROID_SDK/$package" ]] || missing+=("${package//\//;}")
  done

  if [[ "$DRY_RUN" == true ]]; then
    dry "sdkmanager: ${#missing[@]} packages to install, then ${#ANDROID_EMULATORS[@]} emulators"
    return 0
  fi

  local JAVA_HOME
  JAVA_HOME="$(brew --prefix openjdk@17)/libexec/openjdk.jdk/Contents/Home"
  export JAVA_HOME ANDROID_HOME="$ANDROID_SDK"

  if ((${#missing[@]} == 0)); then
    success "Already installed: Android SDK packages"
    SKIPPED+=("Android SDK")
  else
    info "Accepting the Android SDK licences and downloading ${#missing[@]} packages (several GB)..."
    mkdir -p "$ANDROID_SDK"
    # `yes` is killed by the closed pipe when sdkmanager ends, hence the || true.
    # Older versions ask to accept each licence while installing. Homebrew's copy by
    # path, not another one on PATH.
    if { yes 2>/dev/null || true; } | "$(brew --prefix)/share/android-commandlinetools/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$ANDROID_SDK" "${missing[@]}" >/dev/null &&
      { yes 2>/dev/null || true; } | "$ANDROID_SDK/$CMDLINE_TOOLS/bin/sdkmanager" --sdk_root="$ANDROID_SDK" --licenses >/dev/null; then
      success "Android SDK: ${#missing[@]} packages"
      INSTALLED+=("Android SDK")
    else
      error "sdkmanager could not install everything"
      ERRORS+=("mobile: Android SDK incomplete, re-run ./install.sh --only=mobile")
      return 0
    fi
  fi

  # The copy inside the SDK, so it finds the packages above.
  avdmanager="$ANDROID_SDK/$CMDLINE_TOOLS/bin/avdmanager"
  for entry in "${ANDROID_EMULATORS[@]}"; do
    name="${entry%%:*}"
    device="${entry#*:}"
    if [[ -d "$HOME/.android/avd/$name.avd" ]]; then
      success "Already created: $name"
    elif "$avdmanager" create avd --name "$name" --device "$device" --package "${ANDROID_IMAGE//\//;}" </dev/null >/dev/null; then
      success "Emulator: $name"
      INSTALLED+=("Android emulator $name")
    else
      error "Could not create the $name emulator"
      ERRORS+=("mobile: emulator $name not created")
    fi
  done
}

mobile_ios() {
  if xcrun simctl list runtimes 2>/dev/null | grep '^iOS' >/dev/null; then
    success "Already installed: iOS simulator"
    SKIPPED+=("iOS simulator")
  elif [[ "$DRY_RUN" == true ]]; then
    dry "xcodebuild -downloadPlatform iOS"
  elif xcodebuild -downloadPlatform iOS; then
    success "iOS simulator"
    INSTALLED+=("iOS simulator")
  else
    error "Could not download the iOS simulator"
    ERRORS+=("mobile: iOS simulator not installed, run: xcodebuild -downloadPlatform iOS")
  fi
}
