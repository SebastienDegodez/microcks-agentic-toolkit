---
# Copy into .github/workflows/ of a contracts repository, then run `gh aw compile`.
on:
  # Started by the deterministic examples once they succeed (their weekly run included), or by hand.
  workflow_dispatch:

permissions:
  contents: read
  pull-requests: read
  # Copilot inference with the job token, billed to the enterprise's Copilot plan: no COPILOT_GITHUB_TOKEN secret.
  copilot-requests: write

engine:
  id: copilot
  # The Copilot endpoint of the GHE.com tenant: the only line that differs from github.com.
  api-target: copilot-api.acme.ghe.com

# The toolkit is mirrored in the enterprise (here acme/microcks-agentic-toolkit), with the same shared agent.
imports:
  - uses: acme/microcks-agentic-toolkit/.github/workflows/shared/microcks-agent.md@9f820ff2f80c078d509eca5e6a80b9ae6c97739e
    with:
      toolkit-repository: https://acme.ghe.com/acme/microcks-agentic-toolkit
      toolkit-ref: 9f820ff2f80c078d509eca5e6a80b9ae6c97739e
---

# AI examples

Follow the instructions of the shared agent.
