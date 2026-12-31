# Jericho

Jericho is a macOS menu bar app that holds the steps coding agents can't do themselves. An agent adds a to-do with the `jericho` command, the person does it, and one click sends the agent back to work. It's for anyone who uses coding agents on a Mac, whichever agents those are.

It stays small. Before adding a feature, show why the person or their agent can't already do it.

## Private data

The repository is meant to be public. A real person's to-dos, paths, projects and sessions never enter it. Examples, tests and screenshots use made-up ones.

Set `JERICHO_HOME` to a throwaway folder when you run the app or the command, so neither touches the real list or the real agent folders. The app's login item and the sessions it resumes are real whatever `JERICHO_HOME` says.

## Layout

- `Sources/JerichoCore`: the list, its storage, and what's known about each agent. No interface.
- `Sources/jericho`: the command agents run.
- `Sources/JerichoApp`: the menu bar app and its interface.
- `skill/SKILL.md`: when agents add and check off to-dos. The app installs it.
- `Packaging`: the app's `Info.plist`, its icon and the menu bar icon. Open `AppIcon.icon` in Icon Composer. Both icons draw the same horn, so change them together.

## Commands

- `bin/verify` runs every check: formatting, SwiftLint, the tests and shellcheck. Run it after a change and read its whole output. The pre-push hook runs it too.
- `swift format --in-place --recursive Package.swift Sources Tests` fixes formatting.
- `bin/build` makes `build/Jericho.app`.
- `git config core.hooksPath .githooks`, once per clone, turns on the Git hooks.

## How it holds together

- Only the app writes the list. The command drops each change in an inbox folder and the app applies it, so applying a change twice must do nothing.
- There are two inboxes because Codex's sandbox can't write to Application Support, but can write to the temporary folder.
- Sandboxed agents can write to an inbox, so nothing in it is trusted. The app never runs a path or command that came from a to-do. It takes only an agent it knows, a checked session ID, a folder and a title, and quotes them.
- The interface is a standard `NSMenu`, so macOS supplies the glass, spacing and highlights. Use its own items, and don't restyle them. `MenuRow` is the exception, for rows whose click must leave the menu open. It copies the native metrics, so compare the two side by side after changing it.
- `Session` and `Resumption` are the only places that know how an agent names or resumes a session.

## Code

- No comments, apart from a single-line `// WARNING:` for a hazard someone will step on again. Make the code explain itself with names, types and small functions. Reasons go in the pull request.
- `JerichoCore` never reads the environment or the clock. It takes them as parameters.
- Warnings are errors.
- Listing any rule in `.swift-format` turns off every rule it leaves out, so it names all of them.

## Tests

- Use the real implementation with a temporary home folder. Command tests run the built command.
- Never start a real agent in a test. Put a fake one on the `PATH`.
- After changing the skill, try it with real agents: cases where they get stuck, cases where nothing is left to do, and a step that was just finished. Run each more than once.
- After changing how a session resumes, resume a real one by hand.

## Git and pull requests

- All changes land through pull requests; never push to `main`.
- Branch names: `<type>/<short-description>`, e.g. `feat/notifications`.
- PR titles and commit messages follow Conventional Commits (`feat:`, `fix:`, `chore:`, `build:`, `docs:`, `test:`, `refactor:`).
