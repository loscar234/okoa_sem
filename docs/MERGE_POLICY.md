# OKOA SEM — Branch Protection & Merge Policy

## 1. Branch Hierarchy
- **\main\**: Production-ready, releasable baseline. No direct commits allowed.
- **\development\**: Integration branch for completed feature tasks. No direct commits allowed.
- **\eature/*\**, **\ugfix/*\**: Ephemeral working branches.

## 2. Protected Branch Requirements (main & development)
- **Require Pull Request**: All changes must arrive via a Pull Request.
- **Passing Status Checks**: Required CI workflows (Mobile, Backend, Android, Security) must pass before a PR can be merged.
- **Strict History Protection**: Force pushes (\git push --force\) and branch deletion are permanently blocked.
- **Branch Update Policy**: Branches must be up-to-date with the target branch before merging.

## 3. Merge Strategy
- Standard merge commit or squash-and-merge depending on task granularity.
