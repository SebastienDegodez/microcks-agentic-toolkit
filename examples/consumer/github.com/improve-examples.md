---
# Copy into .github/workflows/ of a contracts repository, then run `gh aw compile`.
on:
  schedule: weekly on monday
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

# Improve the API examples

Follow the instructions of the shared agent.
