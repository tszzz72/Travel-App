---
description: Mandatory Git version control, CHANGELOG recording, and GitHub sync rules for WanderCraft
---

# WanderCraft Project Rules

1. **Keep a Record of Every Change**:
   - After completing any feature, bug fix, or UI update in this repository, append or update a clear entry in `CHANGELOG.md` summarizing what changed and why.
   - Stage and commit every verified change to Git (`git add -A && git commit -m "<concise summary>"`) so the full history of edits is preserved.

2. **Sync with GitHub**:
   - Whenever a GitHub `origin` remote is configured (`git remote -v`), push new commits to GitHub (`git push` / `git push -u origin main`) after committing.

3. **Verify Xcode Builds Before Committing**:
   - Ensure the SwiftUI target compiles cleanly with `xcodebuild` before committing changes.
