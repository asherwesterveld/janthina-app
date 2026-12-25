set shell := ["bash", "-euo", "pipefail", "-c"]

check:
    flutter gen-l10n
    dart format --output=none --set-exit-if-changed .
    flutter analyze
    flutter test

test:
    flutter test

analyze:
    flutter analyze

codegen:
    dart run build_runner build --delete-conflicting-outputs

apk:
    flutter build apk --debug --flavor standard

apk-foss:
    flutter build apk --debug --flavor foss
