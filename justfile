set shell := ["bash", "-euo", "pipefail", "-c"]

check:
    flutter analyze --no-fatal-infos
    flutter test

test:
    flutter test

analyze:
    flutter analyze

codegen:
    dart run build_runner build --delete-conflicting-outputs

apk:
    flutter build apk --debug
