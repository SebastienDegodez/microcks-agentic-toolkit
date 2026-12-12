---
# Copy into .github/workflows/ of a contracts repository, then run `gh aw compile`.
on:
  # A person puts the label on the pull request of an API: the agent improves that pull request, then the label is
  # removed so that it can be put again. Started by hand without a pull request number, it improves every API.
  label_command:
    name: ai-examples
    events: [pull_request]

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
