# Working conventions

- Split commits by functionality. After each verifiable logical change, run the relevant checks and commit promptly.
- Keep commits independently reviewable; do not accumulate multiple completed changes in the working tree.
- Use English for everything checked into the repository, including documentation, code comments, measurement descriptions, and commit messages. Conversation may follow the user's language.
- Kairos is unreleased: keep the public development version at 0.1 until an explicit release/versioning decision. Do not bump it for routine changes; identify development builds with Git commits and artifact checksums. Preserve Android versionCode compatibility with existing installations.
