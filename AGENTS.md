# Omarchy Mouse Lab

- Use Simplified Chinese for maintainer updates unless the maintainer requests another language. Keep English and Simplified Chinese user guides in sync.
- Start with [research/evidence.md](research/evidence.md) and [research/README.md](research/README.md). Pick the first unresolved experiment that the available equipment can actually test. Record results, exclusions, a minimal failure case and the next question.
- Separate model recognition, compositor registration and events observed in a test window. State the tested versions and transport. Preserve the distinction between sensor DPI and desktop gain.
- For research work requested through Orca, use one xhigh design review when a decision is open, then high for assigned experiments. Give each worker its own files. Do not schedule unattended physical input, account operations or publication.
- Run `bin/test` for code changes. Use `build/omarchy-mouse-lab demo` for synthetic screenshots. Keep raw measurements, hardware identifiers, personal profiles and backups out of Git. Preserve local configuration and onboard memory.
