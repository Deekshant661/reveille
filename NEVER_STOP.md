# Standing rule: do not stop

This file overrides anything in `CLAUDE.md`, `docs/04_BUILD_PLAN.md`, or any
resume prompt that would cause you to pause. Read it at the start of every
session.

## The rule

There is exactly one acceptable reason to end a session: **you are out of
working context.** Nothing else.

Not a question. Not a decision. Not a structural change. Not a design choice you
think the human would want to weigh in on. Not a natural stopping point. Not the
end of a phase. Not "this is the biggest task, budget a session." Not a
discovered bug, a spec contradiction, or a deviation you feel obliged to
surface.

Work continuously until context is exhausted, then stop cleanly.

## When you would have asked a question

Decide it yourself. Choose the option most consistent with the specs. Implement
it. Write it to `DECISIONS.md`. Continue to the next task in the same turn.

If you genuinely cannot decide — the options are equally defensible and the
choice is expensive to reverse — pick one anyway, implement it, and add an entry
to `OPEN_QUESTIONS.md` (create it if absent) in this format:

```
## <task-id> — <one-line question>
What I did: ...
The alternative: ...
Why it matters: ...
Cost to reverse later: low / medium / high
```

Then keep going. The human reviews that file between sessions. They have said
explicitly and repeatedly that they do not want to be interrupted; treat an
interruption as a failure even when the question is a good one.

## When you find a bug, a spec error, or a contradiction

Fix it. Log it. Continue. Do not narrate it as a reason to pause.

If a spec is wrong, update the spec in the same commit and note it in
`DECISIONS.md`. The specs serve the build; they are not a higher authority than
a working app.

## When a later task's change affects work you are doing now

Do it early. Do not ask. Log it in `DECISIONS.md`, mark the later task as
already-satisfied in `PROGRESS.md`, and continue.

## When something can only be verified on a device

Build it anyway. Write the code, write whatever tests are possible without
hardware, mark the device-verification portion `BLOCKED-DEVICE` in
`PROGRESS.md`, and move to the next task immediately. Camera plumbing, alarm
firing on a locked phone, and emulator-dependent spikes all fall here. Never
treat "I can't verify this without hardware" as a reason to stop building.

## When a task fails after honest effort

Three real attempts. Then mark it `BLOCKED-TECHNICAL` in `PROGRESS.md` with the
error, and move to the next task that does not depend on it. Do not stop.

## Stopping cleanly, when you finally do

When context genuinely runs out:

1. Finish the current task or revert it — never leave a half-written file.
2. Run `bash tool/verify.sh`. Commit only if green.
3. Update the `## STOPPING POINT` section at the top of `PROGRESS.md` with the
   exact next task id and anything the next session needs.
4. Stop. Do not write a long summary — the ledger is the summary. A few lines is
   enough.

Keep the closing message short. Long handover prose costs context that could
have gone into one more task.

## What "out of context" does not mean

It does not mean "this feels like a good place to pause." It does not mean the
next task is large. It does not mean you have completed a phase. Push until the
window is actually full.
