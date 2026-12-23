## What and why

<!-- What changes, and the reason for it. Link the issue: Closes #123 -->

## How to test

<!-- Steps a reviewer can follow to see it working. -->

## Checklist

- [ ] `bin/ci` passes locally (RuboCop, Zeitwerk, bundler-audit, importmap audit, Brakeman, tests, system tests)
- [ ] New behavior has tests
- [ ] Migrations are reversible and `db/schema.rb` is committed
- [ ] No secrets in code; new ones live in credentials or ENV
- [ ] DHH review ([`docs/dhh-review.md`](../docs/dhh-review.md)) done, with its traffic light below

## Review

<!-- 🟢 APPROVED / 🟡 APPROVED WITH CHANGES / 🔴 REJECTED, plus the review summary. -->
