# Jericho

A to-do list in your Mac's menu bar that your coding agents fill in when they need you. Check off a step, and the agent that was waiting gets back to work.

![A demo of Jericho. An agent can't finish a deploy because it needs a Tailscale access rule, so it adds a to-do to the menu bar. You open it, copy the rule, paste it into Tailscale and save. Then you check the to-do off, and the agent tries again and finishes the deploy](docs/demo.webp)

A coding agent can write your deploy workflow, but it can't sign in to Tailscale and add the access rule the deploy needs. So it tells you at the end of a long reply, in a window you may not look at for hours, and the work waits until you do.

With Jericho, that step goes on your list with the page to open, what to do there and the exact value to paste. When you've done it, click its circle. Jericho reopens the Claude Code or Codex session, or messages the T3 Code thread, and asks the agent to check that it worked and carry on. When it can't reach the agent, or that Claude Code session is still open, it copies the message for you to paste.

![The Jericho menu with made-up to-dos, grouped by project, each with a circle to check it off. The first is open: it says which rule to add in the Tailscale admin console, then offers "Open login.tailscale.com" and the exact rule, which has just been copied. Under Done Today, a checked-off to-do says "T3 Code resumed"](docs/list.png)

## Install

Jericho needs macOS 14.4 or later. For now you build it yourself, with Xcode 27 or later:

```sh
git clone https://github.com/zhamann/jericho.git
cd jericho
bin/build
mv build/Jericho.app /Applications/
open /Applications/Jericho.app
```

Click the horn in the menu bar, then **Connect Agents…**. That adds three things, and **Settings > Disconnect Agents** removes them:

- `~/.local/bin/jericho`, the command agents run
- `~/.claude/skills/jericho` and `~/.agents/skills/jericho`, the [skill](skill/SKILL.md) that tells them when to run it

Agents pick up the skill in their next session.

## What checking off does

Click the circle beside a to-do. The to-do moves to **Done Today**, and its agent gets back to work:

| The to-do came from | What happens |
|---|---|
| Claude Code | Its session reopens in your terminal and carries on. If it's still open somewhere, the message is copied for you to paste there. |
| Codex | Its session reopens in your terminal and carries on. |
| T3 Code | The message goes to the thread. |
| Another agent | The message is copied for you to paste. |

Check off several at once and an agent waiting on more than one gets a single message. Click the circle under **Done Today** to put a to-do back.

## Ask what's on your list

Ask any connected agent "What open tasks do I have?" and it reads you the list, with the links, steps and values to paste. Tell it what you've finished and it checks that off, and says if the chat that was waiting still needs to be told. If you can reach an agent on your Mac from your phone, this works from there too.

Any agent can use the list if it runs commands on your Mac and reads skills from one of those two folders. Chats that run in the cloud can't.

## Privacy

Your list stays on your Mac, in `~/Library/Application Support/Jericho`. When an agent's sandbox can't write there, its to-do waits in your temporary folder until the app picks it up. Jericho has no account and no analytics, and makes no network requests of its own.

Whatever an agent reads goes to its AI provider, so the skill has agents look only at the open to-dos that agents added for the project they're in. They read the rest, including the ones you typed, only when you ask about your list or a to-do from somewhere else. The command refuses to-dos that look like they contain a password, key or token. Finished to-dos are deleted after 30 days.

## Limits

- Agents decide when to add a to-do, and sometimes they forget.
- Jericho doesn't watch your screen, so a to-do stays open until you check it off or an agent learns that it's done.

## Author

Built by [Zac Hamann](https://zhamann.com), with a [write-up](https://zhamann.com/projects/jericho/) of how it's built. Zac also makes [jethro](https://github.com/zhamann/jethro), which is cron for AI agents, [goshen](https://github.com/zhamann/goshen), which deploys web apps to your own server, [yehi](https://github.com/zhamann/yehi), which renders video from JSON on the GPU, [beka](https://github.com/zhamann/beka), which keeps household finances for an AI agent, and [manna](https://github.com/zhamann/manna), a self-hosted recipe app.

## License

[MIT](LICENSE)
