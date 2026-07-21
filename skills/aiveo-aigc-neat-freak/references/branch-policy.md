# Branch, Approval And Remote Policy

## Branches

| Event | Branch |
|---|---|
| Capture governed content | `intake/<prompt|workflow|skill|asset>/<id>` |
| Promote approved content | `promote/<prompt|workflow|asset>/<id>` |
| Create Skill | `skill/create/<name>-<timestamp>` |
| Modify Skill | `skill/modify/<name>-<timestamp>` |
| Delete Skill | `skill/delete/<name>-<timestamp>` |
| Governance change | `governance/<topic>-<timestamp>` |

Start from a clean worktree. Promotion starts from its intake branch so the source commit remains in ancestry; Skill lifecycle branches start from `main`. Skill candidates are reviewed inputs, not directly promotable content: rebuild them on `skill/create/*` after approval.

## Approval Evidence

Valid approval names the pending item or makes it unambiguous in the current conversational turn. The receipt records:

- intake ID and source SHA-256;
- approved target domain/category;
- approving user label and absolute UTC time;
- target path.

The `-UserApproved` switch is not evidence by itself. It is allowed only after conversational evidence exists.

## Remote State

Always distinguish:

```text
local commit -> remote branch -> pull request -> merged main -> local main synchronized
```

If GitHub authentication is required, use a device flow and show the user only the official verification URL and one-time code. Never print or persist an access token in repository files or logs.

## Cleanup

Deleting an active Skill, branch, worktree, source artifact or unique evidence is destructive. First report the completed work and cleanup candidates. Execute cleanup only after the user confirms with that report available.
