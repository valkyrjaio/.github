<!--
=============================================================================
BEFORE YOU SUBMIT
=============================================================================

Title format: [Root] type: Description of change
- A root says what the change is about; a type says what kind of change it is.
- Types: feat, fix, deprecate, docs, test, refactor, perf, style, build, ci,
  chore, revert. Add ! before the colon for a breaking change.
- Commits end with a period:  [Container] feat: Add contextual bindings.
- PR titles do NOT:           [Container] feat(#123): Add contextual bindings
- Put (#123) in the PR title when an issue tracks the work.
- See CONTRIBUTING.md for the root rules and worked examples.

Branch targeting (see CONTRIBUTING.md for the full table):
- Improvements / Bug fixes → lowest major affected ??.x branch
- New features / Deprecations / Breaking changes → master
- Documentation → lowest major affected branch the docs apply to
- Unsure? Target master and a maintainer will redirect if needed.

Temporary: the targeting above is not followed today. 26.x is the development
branch while the framework has no real users, so every change targets the
current-year ??.x branch, a new feature, a deprecation and a breaking change
included. This paragraph is removed when adoption begins.

Before submitting, please confirm:
- You've read CONTRIBUTING.md
  https://github.com/valkyrjaio/.github/blob/26.x/CONTRIBUTING.md
- You've targeted the correct base branch
- You've added tests proving your fix or feature works
- All CI checks pass locally
- Commits follow the [Root] type: Message. format
- A PR doesn't already exist covering this change

Writing your description:
- What do you want to achieve with this PR?
- Why did you write this code?
- What problem does this PR solve?

Say what changed and why. The diff carries the how. See PR_DESCRIPTION.md in
the architecture repository for the rules.

If an issue tracks the work, write "Closes #123" in the description — this body
becomes the squash commit's body, so that is what closes the issue on merge.

Writing your changes list:
- One bullet per file or logical change.
- Bold the file path or component, then say what changed.
- Example: **`_release.yml`** — marks a release candidate as a prerelease

Put an `x` in all the boxes that apply in the types of changes section. Check
the carry forward box only when the change must not reach later branches.

By submitting a PR you grant the project the right to include and distribute
your written code under the MIT license.

Delete this entire comment block before submitting.
=============================================================================
-->

# Description

<!-- Replace this line with your description. -->

## Types of changes

- [ ] Improvement _(non-breaking change which improves code)_
- [ ] Bug fix _(non-breaking change which fixes an issue)_
- [ ] New feature _(non-breaking change which adds functionality)_
- [ ] Deprecation _(breaking change which removes functionality)_
- [ ] Breaking change _(fix or feature that would cause existing functionality to change)_
- [ ] Documentation improvement

## Carry forward

- [ ] Keep this change on its base branch _(skip the automatic cherry-pick to later branches and master)_

## Changes

<!-- Replace this line with a bulleted list of changes. -->
