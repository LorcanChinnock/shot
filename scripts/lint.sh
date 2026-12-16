#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

hits=$(grep -rnE 'NSHostingView\(rootView:|NSHostingController\(' Sources | grep -v 'Sources/Shot/Design/GlassWindow.swift' || true)
if [ -n "$hits" ]; then
    echo "Use NSView(hosting:) instead; a plain hosting view crashes when content changes under a visible window:"
    echo "$hits"
    exit 1
fi

hits=$(grep -rnE 'strokeBorder\(.*Theme\.' Sources | grep -v 'Sources/Shot/Design/ThemeStyle.swift' || true)
if [ -n "$hits" ]; then
    echo "Use inkBorder(_:width:) instead; content under a plain ink stroke bleeds through its anti-aliased outer edge:"
    echo "$hits"
    exit 1
fi

hits=$(grep -rnE 'style: \.continuous' Sources || true)
if [ -n "$hits" ]; then
    echo "Use style: .circular instead; continuous corners leave steps under ink borders (#92):"
    echo "$hits"
    exit 1
fi

hits=$(grep -rnE '@AppStorage[( ]|AppStorage\(' Sources || true)
if [ -n "$hits" ]; then
    echo "Use @Setting instead; @AppStorage catches up an update late, so views mixing it with other state show combinations that never existed:"
    echo "$hits"
    exit 1
fi

hits=$(grep -rnE 'monospacedSystemFont' Sources | grep -v 'Sources/Shot/Design/MonospacedFont.swift' || true)
if [ -n "$hits" ]; then
    echo "Use MonospacedFont.system(ofSize:weight:) instead; macOS throws while drawing with this font once it has been released and is made again (#1639):"
    echo "$hits"
    exit 1
fi

hits=$(grep -rnE '^(@_exported |@testable )?import (AppKit|SwiftUI|Cocoa)$' Sources/ShotCore || true)
if [ -n "$hits" ]; then
    echo "ShotCore has no UI, so its logic can be tested without a window: AppKit and SwiftUI code goes in Sources/Shot:"
    echo "$hits"
    exit 1
fi

hits=$(awk '/runs-on:.*macos/ && prev !~ /# macOS: / { print FILENAME ":" FNR ": " $0 } { prev = $0 }' .github/workflows/*.yml)
if [ -n "$hits" ]; then
    echo "Put a '# macOS: <reason>' comment above each macOS runs-on, saying why the job can't run on Linux:"
    echo "$hits"
    exit 1
fi

hits=$(grep -rnE 'onTapGesture\(count: *[2-9]' Sources || true)
if [ -n "$hits" ]; then
    echo "Don't pair onTapGesture(count: 2) with a single-tap gesture; every single click waits out the double-click interval (#452). Use one onTapGesture and read NSApp.currentEvent?.clickCount:"
    echo "$hits"
    exit 1
fi

hits=$(grep -rnE 'border-(top|right|bottom|left|inline|block)(-start|-end)?-(width|color)|border-(top|right|bottom|left|inline|block)(-start|-end)?: *[^;]*(var\(--|#[0-9a-fA-F]{3,8}[^0-9a-fA-F])' site/src --include='*.astro' --include='*.css' | grep -v 'site/src/components/HeroStage.astro' | grep -vE 'border-(top|right|bottom|left|inline|block)(-start|-end)?: *[^;]*var\(--(hairline|edge|line|border)\)' || true)
if [ -n "$hits" ]; then
    echo "No cards with one coloured edge; it reads as generated. Colour a card with a fill, chip or button and keep the ink border on every side (site/DESIGN.md):"
    echo "$hits"
    exit 1
fi

hits=$(grep -rnE 'class="arrow|class=\{?.arrow|class="[^"]* arrow( |")|class="(shaft|head)"' site/src --include='*.astro' --include='*.md' | grep -v 'site/src/components/Arrow.astro' || true)
if [ -n "$hits" ]; then
    echo "Draw arrows on the site with <Arrow from={[x, y]} to={[x, y]} bend={…} /> (site/src/components/Arrow.astro), not a hand-written SVG:"
    echo "$hits"
    exit 1
fi

python3 scripts/comments.py --check

if command -v shellcheck > /dev/null; then
    shellcheck site/public/install.sh site/public/uninstall.sh scripts/test-install.sh scripts/test-uninstall.sh
fi
