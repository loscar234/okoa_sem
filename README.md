# OKOA SEM

An active enforcement scheduling system for students.

## Branching Strategy

This project follows a strict branching workflow to maintain code quality:

*   **\main\**: Stable, releasable code. Direct commits are strictly prohibited. Code only enters via Pull Requests that pass CI/CD checks.
*   **\development\**: The active integration branch for completed features. 
*   **\eature/*\**: (e.g., \eature/auth-ui\) Created from \development\ for individual tasks.
*   **\ugfix/*\**: (e.g., \ugfix/login-crash\) Created from \development\ to fix non-critical bugs.
*   **\hotfix/*\**: (e.g., \hotfix/db-lockout\) Created from \main\ to fix critical production issues immediately.

## Development Workflow
**Test → Commit → Push**
All features must be developed on a \eature/*\ branch and pushed to GitHub for review before merging into \development\.
