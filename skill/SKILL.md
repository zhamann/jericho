---
name: jericho
description: Keep the to-do list in the person's menu bar current, and tell them what's on it. A to-do is the last resort for a step only they can do, after any tool you have that could do it or ask them for it, such as one that asks for a secret, a sign-in, an approval or an answer. When no tool can, always use this before you send a reply that asks them to do something so work they asked for can finish, such as changing a setting, getting access or paying, even if the reply already explains how. Always use it too when they say they've done a step like that, or you find out that it's done, and when they ask what to-dos or open tasks they have, or what's waiting on them.
allowed-tools: Bash(~/.local/bin/jericho *)
---

The person has a to-do list in their menu bar, for steps that would otherwise get lost in a reply they may not read for hours. Checking off a to-do can bring you back to carry on.

A to-do is the last resort, because they have to leave the chat and do the step by hand. First use any tool you have that could do the step or ask them for it, such as one that asks for a secret, a sign-in, an approval or an answer. If the step is to get a value and put it somewhere, ask for the value with that tool, link to where they get it, and put it there yourself. A step you've asked for that way doesn't need a to-do too.

Before you finish a turn, if work they asked for still needs a step from them that no tool could handle, run `~/.local/bin/jericho list`. If the step isn't there, add it:

```sh
~/.local/bin/jericho add 'Short action' --where 'Site or app' --link 'https://page-where-it-is-done' --details 'The steps, in order' --copy 'exact value to paste'
```

Give each step its own to-do, with how to do it in `--details`, written in Markdown. Only the action is required. Repeat `--copy` for each value. Write for someone who hasn't read this conversation.

When they tell you a step is done, or you can see that it is, find it with `list` and run `~/.local/bin/jericho done <id>`.

`list` shows only the to-dos agents added for this project. When they ask about their list, or about a to-do that isn't in this project, run `~/.local/bin/jericho list --all`. It includes other projects and to-dos they typed themselves, so leave it alone the rest of the time.

Leave out work you can do, optional suggestions, questions they can answer in the chat, and instructions they only asked to read. Never include a password, key or token. Say where to find it instead.
