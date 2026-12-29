---
name: jericho
description: Keep the to-do list in the person's menu bar current, by adding steps they need to do and checking off steps they've done, and tell them what's on it. Always use it before you send a reply that asks them to do something so work they asked for can finish, such as running a command, changing a setting, getting access, approving, signing in or paying, even if the reply already explains how. Always use it too when they say they've done a step like that, or you find out that it's done, and when they ask what to-dos or open tasks they have, or what's waiting on them.
allowed-tools: Bash(~/.local/bin/jericho *)
---

The person has a to-do list in their menu bar. They may not read your reply for hours, so a step that's only in the reply gets lost. Checking off a to-do can bring you back to carry on, so give each thing you need from them its own to-do, with how to do it in `--details`, written in Markdown.

Before you finish a turn, if work they asked for still needs a step from them, whatever stopped you, run `~/.local/bin/jericho list`. If the step isn't there, add it:

```sh
~/.local/bin/jericho add 'Short action' --where 'Site or app' --link 'https://page-where-it-is-done' --details 'The steps, in order' --copy 'exact value to paste'
```

Only the action is required. Repeat `--copy` for each value. Write for someone who hasn't read this conversation.

When they tell you a step is done, or you can see that it is, find it with `list` and run `~/.local/bin/jericho done <id>`.

`list` shows only the to-dos agents added for this project. When they ask about their list, or about a to-do that isn't in this project, run `~/.local/bin/jericho list --all`. It includes other projects and to-dos they typed themselves, so leave it alone the rest of the time.

Leave out work you can do, optional suggestions, questions they can answer in the chat, and instructions they only asked to read. Never include a password, key or token. Say where to find it instead.
