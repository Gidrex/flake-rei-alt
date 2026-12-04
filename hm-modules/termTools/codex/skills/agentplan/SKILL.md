---
name: agentplan
description: Plan a goal and delegate implementation to Sol and Luna after the user approves the plan. Use when explicitly invoked as $agentplan.
---

1. Give `agentplan-sol` a read-only planning assignment with the user's goal. Ask it to inspect the relevant code and propose the fewest tasks that satisfy the goal. Keep a single task intact when it can be handled by one agent. Each task needs an outcome, editable paths, a check, and any dependencies.
2. Present the plan and the model for each task. Wait for the user to approve before starting implementation. Use `agentplan-luna` for bounded work with clear steps, such as a small edit or targeted check. Use `agentplan-sol` for design, unclear bugs, and changes across components. Use only these two agent roles and let their configured models take effect.
3. Give each worker a self-contained brief with the goal, its assignment, editable paths, checks, and completed dependencies. Workers share the worktree. Run tasks concurrently only when they have no unresolved dependencies and their changes cannot conflict. The coordinator handles sequencing and verification.
4. Review each task's diff and run its check. Retry a failed Luna task once with Sol, including the failure and the current state in the brief. If Sol fails, stop and report what is blocked.
5. Run the project's combined checks and summarize what changed, what passed, and what remains.
