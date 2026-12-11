# How to improve the examples

The rules every level 2 agent follows, in the GitHub Agentic Workflow (`.github/workflows/shared/microcks-agent.md`)
and in the local skill (`.agents/skills/improve-api-examples`). Platform-neutral: no path of a CI, no tool name.

Per API, improve the single examples file `apis/<api>/<api>.examples.yaml` (named after the API's folder) in place.
When a dispatcher serves the examples better (rule 6), write it in `apis/<api>/<api>.metadata.yaml`, named like the
examples file so that one finds both, the only APIMetadata file you may write; it may already hold a dispatcher a
person set, which you may change. Never touch `openapi.yaml`, another APIMetadata file, or any other examples file of
the API (a person's `examples.yaml`, an older `foundry.examples.yaml` or `ai.examples.yaml`): they stay as they are,
and a change to them is refused.

`<api>.examples.yaml` is an APIExamples document (`apiVersion: mocks.microcks.io/v1alpha1`, `kind: APIExamples`,
`metadata.name` and `metadata.version` equal to the contract's `info.title` and `info.version`). It is shared: level 1
adds its proposals to it, people write and correct examples in it, and you improve it. Keep its comments and the order
of its examples; no special first line is needed, the pull request says that the AI wrote the change. Every example
has a `request` and a `response`; an example without a request is ignored by Microcks.

Start from what the file holds, completed with level 1, never from scratch. First add the examples level 1 proposes
(`examples.yaml` of its output) that no examples file of the API holds yet, under their own names and unchanged; then
improve the examples of the file. You may change any example in it, a person's included, but only as the table below
says: a value neither level 1's report nor the checks flag stays. The examples of the other files are read for their
values (rule 4), never copied nor changed: a second example with the same request would compete with them for the
mock. Level 1's report sorts the values into three kinds; treat each kind this way:

| Level 1 says | What you do |
| --- | --- |
| nothing (the value comes from the contract, a team dictionary or a format) | keep it, unless coherence between operations needs another one |
| "to review": generic value (`<field>-1`), deduced value (a required boolean, an error `code`) | replace it with a business value that fits the story |
| "to complete": a required field level 1 found no value for, a body "off its schema", an example Microcks rejected | propose a value, so that the example works |

Improve in this order:

1. **Every example works.** Fill every field left to complete and fix every body the checks flag, inside the
   contract's constraints (types, formats, enums, bounds, patterns): an example Microcks rejects is worth nothing.
2. **Coherence between operations.** The identifier a creation returns is the one the reads, updates and deletes of
   that resource use. Examples of the same resource share their values, so that the mock replays a story.
3. **Each error response mapped to the request that causes it.** For every 4xx or 5xx the contract declares, add an
   example whose request causes it: a missing required field for 400, an unknown identifier for 404. Add no status
   the contract does not declare; level 1 lists the expected errors the contract does not declare, leave them to a
   person. The body of an error follows the contract: when the response declares a schema of its own (an object with
   its own fields, such as `code` and `message`), fill that schema. Otherwise (no schema, a free-form object, or
   `application/problem+json`) write a Problem Details body (RFC 9457): `type` (a URI naming the kind of error, or
   `about:blank`), `title` (short, the same for every occurrence of that kind), `status` (the HTTP status, a number),
   `detail` (this occurrence, naming the value of the request) and `instance` (the request path), with the media type
   the contract declares, `application/problem+json` when it declares several.
4. **Business values instead of provisional ones.** Replace each value "to review" with a value that fits the domain
   the contract describes (a boolean that marks a state is `true` on the example that shows that state). Reuse the values of the examples a
   person wrote when they describe the same resource. Never keep a provisional value only because it passes the
   checks.
5. **Names that say the case.** Example names in kebab-case that say what is shown (`unknown-<identifier>`,
   `<resource>-<state>`), unique within the operation and different from the names already in the repository.
6. **A dispatcher when it opens a case, and only then.** Microcks infers how to pick an example from the contract
   (path parameters: `URI_PARTS`, query parameters: `URI_PARAMS`, both: `URI_ELEMENTS`); add nothing for that.
   Set an operation's dispatcher only when you are confident it gives the mock a case it cannot serve otherwise, and
   pick the one that expresses the whole case (an operation has one dispatcher):
   - `FALLBACK` around the dispatcher in place (the inferred one, or the one `<api>.metadata.yaml` sets), so that any
     unknown identifier answers the declared 404 example, not only the identifier that example names
     (`{"dispatcher": "URI_PARTS", "dispatcherRules": "<param>", "fallback": "<404 example name>"}`). That example
     then answers every unknown identifier: its body names none in particular;
   - `JSON_BODY` when the examples of a `POST`, `PUT` or `PATCH` differ only by their body: a JSON Pointer (`/field`)
     with an operator (`equals`, `range`, `regexp`, `size`, `presence`) maps each value to an example name;
   - `QUERY_HEADER` when they differ only by a request header;
   - `JS` when the case needs more than one of these: several criteria at once (path, query, headers and body), a
     computation or a relation between values (a total, a date, two fields that must agree), or a default answer for
     anything unknown across several criteria. A JavaScript dispatcher is the most powerful one: a short, readable
     script that returns an example name, with a default example at its end. When a single declarative dispatcher
     says the same thing, prefer it: a reviewer reads it at a glance.
   One operation's dispatcher lives in one APIMetadata file: Microcks keeps the one imported last, so the lint refuses
   two files that set it. When another APIMetadata file of the API already sets it, leave the operation alone and say
   in the pull request which dispatcher a person should set there.
   Every example name a rule returns exists in the API's examples. `<api>.metadata.yaml` is an APIMetadata document
   (`apiVersion: mocks.microcks.io/v1alpha1`, `kind: APIMetadata`, `metadata.name` and `metadata.version` equal to the
   contract's), its `dispatcherRules` a JSON string.

Never invent a real person, a real company identifier or a secret: use obviously fictitious values.
