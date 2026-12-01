# Fixtures

`versions.json` is an excerpt of <https://services.gradle.org/versions/all>, taken
on 2026-12-01, when the list had 540 entries, 180 of them final releases. 18
entries are copied as they are, in the order the service lists them, from the
newest to the oldest: 13 final releases, and a nightly, a release nightly, a
release candidate and two milestones, one of which, `1.0-milestone-4`, has neither
`rcFor` nor `milestoneFor` set. The order is not the version order: `8.14.8` comes
before `9.9.1`. `Available` keeps the entries with `"final": true`, and
`tests/available_test.lua` checks what it makes of them.

If the service changes the shape of the list and `vfox search gradle` stops
working, put entries of the new shape here and change the hook and the test
together. The E2E suite, which reads the live list, is what shows such a change,
see [docs/e2e.md](../../docs/e2e.md).
