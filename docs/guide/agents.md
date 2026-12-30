# Working with an agent

*Agent › Invite an agent* lets an AI agent on your computer read the diagram you have open. It works with any program that supports MCP, the Model Context Protocol. The dialog shows the setting to add.

- The agent proposes changes and cannot make them. A proposal shows on the diagram, with your checks before and after.
- You accept all of it, part of it, or none, and can leave a note. Accepting is one step for `Ctrl Z`.
- If you changed something else in the meantime, both changes are kept. If you both changed the same thing, you are told and nothing is overwritten.
- A proposal that changes your checks is marked as such and judged by your original ones.

OpenDynamics itself sends nothing over the network. The agent program may send what it reads to its own provider, so check its terms before sharing confidential models.

Agents can also work on files alone, without the editor. [The guide for agents and scripts](../agents.md) is written for them.
