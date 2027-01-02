# KoF22 Postr

Level: Runs for people

Read [the project guide](AGENTS.project.md) for app constraints and design decisions.
Use the KofTwentyTwo standards in `~/.local/share/standards` for delivery. Read
`CORE.md`, `practice/agents.md`, `practice/changes.md` and `practice/releases.md`.
Use the assigned identity on a topic branch. Obtain independent review before every
commit and clearance before every push. Squash-merge into `main` through Gitea
only when current, cleared and green with all required approvals.

## Commands

Run Apple checks only on Grogu. Keep simulator tests on mock data.
Check the separate Actions CodeQL job and dependency review before merging.

```bash
make format-check && make lint && make coverage
make build-ci
```

The CI daemon cannot boot the simulator. Before merging, verify separately
in a Grogu worker session with a desktop and attach the result.

```bash
make sim-boot && make test-ui
```

## Map

`App/` contains the iPhone app and `Packages/KoF22Kit/` the API and core logic.

## Traps

Use protected workflows for authorized settings changes, tags and publication.
Verify releases separately from builds. Never publish content during testing.

## Differences

The [project guide](AGENTS.project.md) retains the existing Swift conventions.
