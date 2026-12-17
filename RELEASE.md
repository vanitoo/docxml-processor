# Releases

From an up-to-date clean master, with Git and .NET 8 SDK installed:

Windows: `./release.ps1` (PowerShell).
Linux: `bash release.sh`.

Optionally pass a version, e.g. `8.22`. The scripts suggest the next version, confirm publication, run all test projects, update VERSION, commit, create an annotated tag and atomically push master and tag. GitHub builds and publishes the four Docker images on v* tags only; pull requests build without publishing. Ordinary master pushes no longer publish images.

If a push fails, inspect git status, git log -1 and git tag before retrying; the local commit/tag may already exist. Do not delete remote tags to retry. Check Actions before deploying with docker compose pull and docker compose up -d. Direct manual tag pushes bypass local tests.
