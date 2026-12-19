---
description: Mandatory Semantic Versioning, Xcode Build Number, CHANGELOG, Git Tagging, and GitHub sync rules for WanderCraft
---

# WanderCraft Version Management & GitHub Rules

Every change to **WanderCraft** must follow strict version control and release management:

## 1. Semantic Versioning (`MAJOR.MINOR.PATCH`) + Xcode Build Numbers
- **`PATCH` (`0.5.x`)**: Bug fixes, UI polish, copy tweaks, or small refinements.
- **`MINOR` (`0.x.0`)**: New user-facing features, new destinations, or new screens/workflows.
- **`MAJOR` (`x.0.0`)**: Major architectural or milestone releases.
- Always keep Xcode's `MARKETING_VERSION` (SemVer) and `CURRENT_PROJECT_VERSION` (incrementing integer build number `#1, #2, ...`) in `WanderCraft.xcodeproj/project.pbxproj` synchronized with the latest entry in `CHANGELOG.md`.
- Helper script available: `./scripts/bump_version.sh [patch|minor|major] "Summary of change"`.

## 2. Changelog & Conventional Commits
- Record every change under the new version heading in `CHANGELOG.md` with the current date (`YYYY-MM-DD`).
- Use clear **Conventional Commit** prefixes for every Git commit:
  - `feat:` — new feature or capability
  - `fix:` — bug fix or crash/assertion resolution
  - `ui:` — visual styling, layout, or UX polish
  - `refactor:` — internal code restructuring
  - `chore(release):` — version bumps, build numbers, or tooling

## 3. Git Tags & GitHub Remote Sync (`tszzz72/Travel-App`)
- Verify the Xcode project compiles cleanly (`xcodebuild`) before committing.
- Create an annotated Git tag for each version bump:
  `git tag -a vX.Y.Z -m "Release vX.Y.Z: <summary>"`
- Push **both commits and tags** to GitHub (`https://github.com/tszzz72/Travel-App.git`):
  `git push origin main --tags`
