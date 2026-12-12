---
# Copy into .github/workflows/ of a contracts repository, then run `gh aw compile`.
on:
  # Started by the deterministic examples once they succeed (their weekly run included), or by hand.
  workflow_dispatch:

permissions:
  contents: read
  pull-requests: read

engine: copilot

imports:
  - uses: SebastienDegodez/microcks-agentic-toolkit/.github/workflows/shared/microcks-agent.md@9f820ff2f80c078d509eca5e6a80b9ae6c97739e
    with:
      toolkit-ref: 9f820ff2f80c078d509eca5e6a80b9ae6c97739e
---

# AI examples

Follow the instructions of the shared agent.
