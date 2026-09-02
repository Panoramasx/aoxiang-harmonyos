#!/bin/sh

set -eu

TARGETS="entry/src/main/ets/pages entry/src/main/ets/components entry/src/main/ets/widgets/pages"

if rg -n 'borderRadius\([0-9]' $TARGETS --glob '*.ets'; then
  echo 'UI token check failed: numeric borderRadius is not allowed.'
  exit 1
fi

if rg -n 'BOTTOM_TAB_BAR_HEIGHT[^=]*=[^5]*64|contentBottom\([^,)]*\)' \
  entry/src/main/ets --glob '*.ets'; then
  echo 'UI token check failed: obsolete navigation or safe-area implementation found.'
  exit 1
fi

if [ "$(rg -c 'tabsController\.bindScroller' entry/src/main/ets/pages/Index.ets || true)" -lt 4 ]; then
  echo 'UI token check failed: HDS tabs are not bound to all page scrollers.'
  exit 1
fi

if rg -n '\.fontSize\([0-9]|\.padding\([0-9]|\.margin\([0-9]' $TARGETS --glob '*.ets'; then
  echo 'UI token check failed: numeric typography or spacing bypasses HDS resources.'
  exit 1
fi

# A computed primitive passed into a custom @Builder can be retained with a
# cached HdsTabs TabContent. Dashboard builders must receive a stable identity
# and read @Link state from their own body instead.
if rg -n '@Builder private (Metric|OverviewMetric)\([^)]*value: string' \
  entry/src/main/ets/pages/HomePage.ets entry/src/main/ets/pages/GradesPage.ets; then
  echo 'UI token check failed: reactive metric values must not be passed as builder arguments.'
  exit 1
fi

echo 'UI token check passed.'
