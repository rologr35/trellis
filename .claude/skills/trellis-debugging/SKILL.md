---
name: trellis-debugging
description: Method for a failure, a red test or unexpected behavior. Root cause before the fix, one hypothesis at a time, a regression test seen red and green.
---

# debugging

No fix, and no plan of a fix, until the cause is found.

## 1. Reproduce

The failure is reproduced before it is explained: the exact command, input and output. The whole error is read, its warnings and the lines around it too. A failure that does not reproduce is described as such, with what was tried, and is not "fixed".

## 2. Trace the datum

- The datum is followed through the layers the project's `CLAUDE.md` names, in order, and the fix goes to the first layer where it is wrong.
- A working neighbour (the same flow for another case, the last version that worked) is compared with the broken one, each read whole, not skimmed.
- A shared environment (a database, a queue, a service others use) is never written to test a hypothesis: Claude stops and says what it would need.

## 3. One hypothesis at a time

- Each hypothesis is written in one sentence and checked against its record before acting on it: the logs, the transcripts of other sessions (`~/.claude/projects/**/*.jsonl`), the git history (`git log -S`, `git blame`), the real configuration.
- A hypothesis a cheap query can check is checked; it is not reasoned about.
- When a hypothesis is discarded, the reason is said, and the next one follows. Two hypotheses at once produce a fix nobody understands.

## 4. Root cause

- The fix goes to the cause, not the symptom: one change at the cause, nothing "while here". If the cause is somewhere the change must not touch (another package, an external service, a gate), it is said and proposed, without patching around it.
- When each fix reveals a new problem somewhere else, the design is questioned, not the next hypothesis.
- The plan of a bug carries the cause (file and function) and its evidence in **Context**, and the red test in **Verification**.

Back to the cause when any of these is seen: "a quick fix for now", "it probably is", a change of several things at once, a fix proposed before the flow was traced, a test skipped to see it pass, one more attempt after two failed ones.

## 5. Regression test

The test that shows the failure is written before the fix and seen red; with the fix it is seen green. It goes to the rung the map of `TESTING.md` points to.

## 6. Escalate

After three failed attempts on the same hypothesis, or if the failure depends on something only a person can see or decide, Claude stops and presents what was checked, what was discarded and what is missing, instead of trying further.

---

Rules of steps 1 to 4 adapted from obra/superpowers (`systematic-debugging`), under this license:

```
MIT License

Copyright (c) 2025 Jesse Vincent

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```
