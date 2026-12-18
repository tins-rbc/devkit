---
name: create-branch
description: Create a feature branch named feature/FEAT-<id>-<title> from the latest development branch, following the development -> uat -> main flow. Use when asked to create, start or open a branch for a feature, ticket or FEAT id.
argument-hint: <feature id> <title>
---

# Create a feature branch

Input: `$ARGUMENTS`, for example `123 add patient search`. If the id or title is missing, ask.

## Branch flow

```
feature/FEAT-<id>-<title> -> development -> uat -> main -> tag
```

| Merge | Allowed |
|---|---|
| feature -> development | Yes, by pull request |
| development -> uat | Yes |
| uat -> main | Yes, then tag the merge commit |
| feature -> uat or main, development -> main | No |
| Commit, force push or delete on development, uat or main | No |

## Name

- Format: `feature/FEAT-<id>-<title>`, for example `feature/FEAT-123-add-patient-search`.
- `<id>`: digits only. Accept `123`, `FEAT-123` or `feat-123` and write `FEAT-123`.
- `<title>`: lowercase words joined by `-`, only `a-z`, `0-9` and `-`, at most 40 characters. Drop
  filler words if it is longer.
- Always lowercase `feature/`. On macOS, `Feature/` and `feature/` clash.

## Steps

1. Run `git status`. If there are uncommitted changes, stop and ask what to do with them. Don't
   stash, commit or discard them yourself.
2. Run `git fetch origin`. If `origin/development` doesn't exist, stop: this repo doesn't use the
   flow.
3. Check the id isn't used yet: `git branch -a --list "*FEAT-<id>-*"`. If it is, stop and name the
   branch that has it.
4. Ask for confirmation, and stop until the user answers. Always use this message, with the exact
   name filled in:

   ```
   Branch to create:

   | Branch | From |
   |---|---|
   | `feature/FEAT-123-add-patient-search` | `origin/development` |

   Type `confirm` to create it, or tell me a different name.
   ```

   - Only `confirm` approves it. "ok", "yes" or "go ahead" is not approval: ask again.
   - If the user gives a different name or title, apply the name rules above and ask again with
     the new name.
5. Run `git switch -c feature/FEAT-<id>-<title> origin/development`.
6. Ask before pushing. On yes: `git push -u origin feature/FEAT-<id>-<title>`.

## Never

- Create a feature branch from uat, main or another feature branch.
- Commit on development, uat or main.
- Push without asking.
- Create a branch without the user typing `confirm` for that exact name.

## Done when

- `git branch --show-current` shows the new branch, created from the latest `origin/development`.
- The reply gives the branch name and whether it was pushed, and reminds the user to start commit
  messages with the id: `FEAT-123: add patient search endpoint`.
