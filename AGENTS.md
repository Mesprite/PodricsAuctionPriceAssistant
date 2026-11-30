# Repository instructions

- Never publish the owner's personal email in source, Git author/committer/tagger metadata, release notes, generated packages, logs or comments.
- Use the verified GitHub users.noreply.github.com identity for owner commits; GitHub Actions uses its official noreply identity.
- Verify outgoing metadata and content before pushing. Fail closed; do not print offending email addresses. Verify remote metadata after pushing.
- Preserve the manual changelog and privacy gates in the release workflow. Never generate CurseForge changelogs from Git commit history.
- Update CHANGELOG.md on every TOC version bump; do not release on documentation-only changes. Do not rewrite history without owner approval.
