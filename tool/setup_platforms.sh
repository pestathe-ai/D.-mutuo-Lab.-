#!/usr/bin/env bash
# Genera android/ (non versionata) e applica le modifiche.
set -euo pipefail
cd "$(dirname "$0")/.."
cp pubspec.yaml /tmp/pubspec.orig
cp analysis_options.yaml /tmp/analysis.orig
flutter create --project-name d_mutuo_lab --org dev.dmutuolab --platforms=android . >/dev/null
cp /tmp/pubspec.orig pubspec.yaml; cp /tmp/analysis.orig analysis_options.yaml
rm -f test/widget_test.dart
python3 tool/patch_android.py
flutter pub get
dart run flutter_launcher_icons
