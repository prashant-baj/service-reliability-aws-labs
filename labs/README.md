# Labs

One lab per Phase 2 session, all on the same reference app. Each lab is 60 minutes, followed by a 20-minute debrief. No coding: you deploy, observe, run controlled experiments and decide.

Read [../docs/ARCHITECTURE.md](../docs/ARCHITECTURE.md) first. Each lab below links to its architecture view.

| # | Date | Session | Lab | Deliverable |
| --- | --- | --- | --- | --- |
| 0 | Tue 5 Jan | Deployment slot | [s00-deploy](s00-deploy/README.md) | Running app in your group's account |
| 1 | Wed 6 Jan | SRE as a Strategic Capability | [s01-sre](s01-sre/README.md) | SLO sheet, error-budget policy, draft SRE adoption roadmap |
| 2 | Fri 8 Jan | Observability Architecture | [s02-observability](s02-observability/README.md) | Signal and topology map, gap list, platform scorecard |
| 3 | Mon 18 Jan | Resilience Part 1 | [s03-resilience-1](s03-resilience-1/README.md) | DR decision record, failure-domain map, trade-offs |
| 4 | Wed 20 Jan | Resilience Part 2 | [s04-resilience-2](s04-resilience-2/README.md) | Experiment card, escalation path, runbook, post-incident review |
| 5 | Fri 22 Jan | Automation Strategy | [s05-automation](s05-automation/README.md) | Automation priority matrix, closed-loop remediation flow |
| 6 | Wed 27 Jan | AIOps, AIRE, GenAI & AgentOps | [s06-aiops-agentops](s06-aiops-agentops/README.md) | AIOps/AgentOps use case with guardrails and success measures |
| 7 | Fri 29 Jan | Security Architecture | [s07-security](s07-security/README.md) | Threat model and control matrix |
| 8 | Mon 1 Feb | Transformation Part 1 | [s08-transformation-1](s08-transformation-1/README.md) | Evidence-based opportunity map |
| 9 | Thu 4 Feb | Transformation Part 2 | [s09-transformation-2-finops](s09-transformation-2-finops/README.md) | Phased roadmap, KPI baseline, AI FinOps summary |
| 10 | Wed 10 Feb | Designing for Managed Services | [s10-managed-services](s10-managed-services/README.md) | Operating model and SRE adoption roadmap |

## Rules for every lab

- Work in your own group's account only.
- Name what you create `<group>-<initials>-<purpose>`, for example `G1-PB-slo-report`.
- One person runs `terraform apply` at a time. Everyone else watches the plan.
- Turn switches back to `off` at the end of the lab.
- Save your deliverable in your group folder on the LMS. Keep it: you will adapt it for Immerse 2.
- Stuck for more than 5 minutes? Ask the lab assistant.

## Timing inside the 3-hour session

| Minutes | Segment |
| --- | --- |
| 0–75 | Prep check, opener, concepts |
| 75–85 | Break |
| 85–145 | Lab (this guide) |
| 145–165 | Debrief |
| 165–180 | Close |

## How labs are released

Each session has its own folder. Folders for future sessions are listed in the repo's `.gitignore`, so they do not appear when you pull. Before each session the facilitator releases that session's folder; at the start of the lab you run `git pull` and open `labs/<folder>/README.md`.

Some labs have an `addon/` folder: Terraform files you copy into `terraform/` and apply when the guide says so. Add-ons only add resources; `terraform plan` should never show anything to destroy.
