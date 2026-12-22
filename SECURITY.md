# Security policy

## Reporting a vulnerability

Please do not open a public issue. Report it privately through
[GitHub's private vulnerability reporting](https://github.com/thiagohrcosta/Iron-Cars-Shop/security/advisories/new),
with the steps to reproduce it and the impact you expect. You will get an answer within a week.

## Supported versions

Only the latest commit on `main`, which is what runs in production, receives security fixes.

## What the pipeline checks

Every pull request runs Brakeman, bundler-audit, the importmap audit, Gitleaks over the whole
git history, GitHub dependency review, CodeQL and a Trivy scan of the production image.
See the "Continuous integration" section of the README.
