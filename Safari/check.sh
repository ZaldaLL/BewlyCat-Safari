#!/bin/sh
set -eu
work="$(dirname "$0")"
xcrun clang -fobjc-arc -Werror -Wall -framework WebKit -framework AppKit -framework Network -mmacosx-version-min=15.4 "$work/verify.m" -o "$work/verify"
exec "$work/verify" "$@"
