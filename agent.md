# AIFileBar Agent Notes

## Latest App Launch Flow

Use this flow when validating the current codebase. Do not launch `dist/AIFileBar.app`, because it may be an old packaged build.

1. Stop all existing `AIFileBar` processes.
2. Rebuild the project with `swift build`.
3. Create a fresh app bundle from the latest SwiftPM build artifacts:
   - binary: `.build/arm64-apple-macosx/debug/AIFileBar`
   - resources: `.build/arm64-apple-macosx/debug/AIFileBar_AIFileBarApp.bundle`
4. Place the generated app bundle outside `dist`, for example:
   - `.build/debug-app/AIFileBar.app`
5. Launch that freshly generated app bundle with `open`.
6. Verify the running process path points to the fresh bundle, not `dist/AIFileBar.app`.

## Validation Commands

```bash
pkill -f '/Users/liuyidong/workspace/AIFileBar/.build/debug-app/AIFileBar.app/Contents/MacOS/AIFileBar' || true
pkill -f '/Users/liuyidong/workspace/AIFileBar/.build/arm64-apple-macosx/debug/AIFileBar' || true
pkill -x AIFileBar || true
cd /Users/liuyidong/workspace/AIFileBar
swift build
open '/Users/liuyidong/workspace/AIFileBar/.build/debug-app/AIFileBar.app'
```

## Debug Rule

If the archive/data page still looks old or broken, first confirm the running process path before diagnosing resources or SwiftUI wiring.
