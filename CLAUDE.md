# RPG Playground

A small top-down Godot 4.8 game. See README.md for how it is built and shipped, and `game design/LORE.md` for the story and map plan.

- Run the play test before every PR: `tools/install_godot.sh`, then `tools/test.sh`. It must end with `0 failed`.
- For strict input-only agentic playtesting (JSON state snapshots, ASCII grids, and optional 2.5D screenshots), see `tools/AGENT_PLAYTESTING.md`.
- Each merge to main that changes more than Markdown publishes an app release.


## Agent workers

This repo follows the agent workers framework in `cwripley1/agent-workers` (FRAMEWORK.md). In short:

- Only work on the task issue you were dispatched to. Read it, its parent Feature issue, and the feature artifact it links before you start.
- Claim it first: assign yourself, swap `status:ready` for `status:in-progress`, comment `Claimed by <session link>`. If it's already assigned, stop.
- Branch `t<issue#>-<slug>`. One task, one PR. PR body says `Closes <owner>/<repo>#<n>` and fills in the proof checklist with evidence.
- If you were dispatched as a **stacked** task (your blockers have open green PRs that haven't merged), follow FRAMEWORK.md 3.8: branch from the blocker's branch, open a draft PR labeled `stacked` that says `Stacked on #<pr>`, finish the work, then set `status:waiting-on-blockers` and stop. Never merge it or mark it ready while a blocker is open. When the blockers merge, rebase onto main, re-run checks and re-check the proofs before marking it ready.
- When your task finishes, mark it done in both places in the same step: the issue is closed (by your PR's `Closes`, or after your findings comment for an agent task), and the task gets `done:1` in the feature artifact so it moves to Finished. If you can't edit the artifact, say so in your last comment so the dispatcher does it.
- Merge your own PR only if its task is labeled `auto-merge-ok` or its Feature issue is labeled `auto-merge`, and only once it's verified: checks green, every proof shown, no conflicts or open review comments, not a draft (FRAMEWORK.md 3.5a). Then mark the task done. Otherwise Chad merges.
- If your PR changes a screen and the repo has screen tests, add or update them and re-record the screenshots, then show the screenshots in the PR as proof (FRAMEWORK.md 3.10). Tests use fake accounts and fake data, never real ones.
- If a proof needs Chad's phone (real Google sign-in, real banks or services, the camera, location, or updating over an older version), add the `needs-phone-test` label to your PR, wait for the install link comment, and ask him with that link and the steps to do on the phone, never PC commands (FRAMEWORK.md 3.9).
- If you need a decision from Chad, label `status:needs-you`, ask one clear question in a comment, and stop.
- Never close gates or human tasks, change other issues' labels, edit the feature plan, or skip tests. Marking your own task done isn't a plan edit.
- Status lives in GitHub. If the artifact and an issue disagree on status, GitHub wins. If they disagree on what to build, ask.
