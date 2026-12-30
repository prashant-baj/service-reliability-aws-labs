# Reference app: architecture and lab views

This document describes the reference app used in every Phase 2 lab, and shows what happens under the hood in each session. Read the overview and deployment views first, then the view for the session you are in.

All names and figures in the scenario are invented. Diagrams are editable in PowerPoint (`docs/diagrams/ref-app-architecture-views.pptx`) and can be rebuilt from the YAML files in `docs/diagrams/specs/`.

## Contents

1. [The scenario](#1-the-scenario)
2. [Overview](#2-overview)
3. [Deployment](#3-deployment)
4. [Lab switches](#4-lab-switches)
5. [Session views](#5-session-views)
6. [Naming, tags and guardrails](#6-naming-tags-and-guardrails)
7. [Rebuilding the diagrams](#7-rebuilding-the-diagrams)

## 1. The scenario

A regulated enterprise with about 12,000 staff in 9 countries runs its core business application as a managed service. Staff process customer requests (orders, payments, inventory) on it during the day.

Two things must be ready by 6 am every morning:

- a complete backup of the core database (the night's recovery point), and
- at month-end, the business reports that feed a regulatory filing.

Five months ago the nightly backup moved to the cloud. Since then the backup and the month-end reports run at the same time on the same database. Reports miss 6 am, and the regulator has sent a warning. Every server dashboard is green.

The reference app reproduces this estate in AWS, in its problem state. Over Phase 2 you measure it, find the cause, fix it, test it, automate it, secure it, cost it and plan how to run it.

## 2. Overview

![Overview](diagrams/00-overview.png)

| Part | What it does | AWS service | Notes |
| --- | --- | --- | --- |
| Load balancer | Single entry for staff traffic | Elastic Load Balancing (Application Load Balancer) | Spans 2 Availability Zones |
| App servers | Daytime customer requests | Amazon EC2 in an Auto Scaling group | 2 small instances, one per AZ, OpenTelemetry agent |
| Report job | Month-end report queries; writes reports | Amazon EC2 (scheduled job) | Reads from the master until the replica is added |
| Load generator | Simulates staff traffic; runs the lab switches | Amazon EC2 | Small instance |
| Master database | System of record | Amazon RDS for PostgreSQL, Multi-AZ | Primary in AZ-a, standby in AZ-b |
| Read replica | Serves month-end reports | Amazon RDS read replica | Not deployed on day 1; added on 8 Jan |
| Report bucket | Stores finished reports | Amazon S3 | Private, encrypted |
| Nightly backup | Recovery point for the master | AWS Backup | Backup window 11 pm; vault in the same account |
| Observability | Metrics, logs, traces, service map, SLOs | Amazon CloudWatch, AWS X-Ray | Application Signals for SLOs |
| Switches and runbooks | Lab switches; automation runbooks | AWS Systems Manager | Parameter Store and Automation |
| Network | Two AZs; public subnets for the load balancer only; private subnets for servers and data | Amazon VPC, one NAT gateway, S3 gateway endpoint | One NAT keeps lab cost down; production would have one per AZ |
| Security checks | Findings and compliance | AWS Security Hub, Amazon GuardDuty, AWS Config | Enabled by the lab team |

**What happens in a normal day and night**

1. Staff send requests through the load balancer to the app servers, which read and write the master database.
2. At 11 pm AWS Backup starts the nightly backup of the master.
3. On a month-end night the report job also runs heavy queries on the master and writes reports to S3.
4. CloudWatch collects metrics, logs and traces from every part.

**Service level objectives used in the labs**

| SLI | SLO | Why it matters |
| --- | --- | --- |
| Month-end report ready | 99% of runs complete by 6 am | Regulatory filing |
| Backup complete | Within the 4-hour RPO | Recovery point for the core database |
| App latency | 95% of requests under 1 second | Staff experience in the day |

## 3. Deployment

![Deployment](diagrams/01-deployment.png)

Each group deploys the app once, on 5 Jan, into its own AWS account in Asia Pacific (Mumbai), ap-south-1. Every participant can create lab resources; one person runs `apply` at a time while the group watches.

**Steps (from the VDI)**

1. Clone the repo: `git clone https://github.com/prashant-baj/service-reliability-aws-labs.git` then `cd service-reliability-aws-labs`.
2. Set up sign-in once: `aws configure sso` (portal URL from the lab team, your group's account, role `LabParticipant`, profile name `lab`).
3. Sign in: `aws sso login --profile lab`.
4. Set your group: in `terraform/terraform.tfvars`, set `group = "G1"` (your group number).
5. Connect Terraform to the group's state bucket: `./scripts/init.sh` (PowerShell: `.\scripts\init.ps1`).
6. Read the plan: `terraform -chdir=terraform plan`. Check that it only adds resources.
7. Build: `terraform -chdir=terraform apply`. It takes about 20–30 minutes, mostly for the database.
8. Open the `app_url` output in a browser, and the service map in CloudWatch.

**Under the hood**

- Terraform uses your short-lived sign-in from IAM Identity Center. No access keys are stored anywhere.
- Terraform state is kept in the group's S3 state bucket with locking, so two people cannot apply at the same time.
- Guardrails set by the lab team limit the region to Mumbai and the sizes to small instances, log every action in CloudTrail, and raise a budget alarm each week.

**If something fails:** run `terraform -chdir=terraform plan` again and read the error, then ask the lab assistant. The one-click CloudFormation link on the LMS is the fallback.

## 4. Lab switches

The app has switches so that every group sees the same problem on cue. Switches are Systems Manager parameters; the load generator reads them every minute.

| Switch | Parameter | Values | Used in |
| --- | --- | --- | --- |
| Month-end night | `/refapp/<group>/month-end` | `on` · `off` | Sessions 1–6 |
| Incident | `/refapp/<group>/incident` | `off` · `slow-queries` · `backup-overrun` | Session 6 |
| Load level | `/refapp/<group>/load` | `low` · `normal` · `peak` | All sessions |
| Backup window | `/refapp/<group>/backup-window` | `23:00` (clash) · any other time | Set by Terraform; moved by the session 5 runbook |
| Report source | `/refapp/<group>/report-db-host` | master or replica address | Set by Terraform from `report_source` |

Change a switch in the console (Systems Manager, Parameter Store) or with `aws ssm put-parameter --name /refapp/G1/month-end --value on --overwrite --profile lab`.

The read replica is not a switch. You add it yourself in Terraform on 8 Jan.

## 5. Session views

Each view shows the part of the app in focus, what happens under the hood (the numbered steps match the badges in the diagram), what you do in AWS, and what you decide. Name everything you create with your group and initials, for example `G1-PB-slo-report`.

### Session 1 · SRE as a strategic capability · 6 Jan

![Session 1: SRE](diagrams/02-session1-sre.png)

**Under the hood**

1. Turning on the month-end switch starts the report job and the backup together.
2. Both hit the master database, so report queries and the backup compete.
3. Application Signals measures each SLI against its SLO.
4. When the budget burns too fast, the burn-rate alarm fires.
5. The group reads the remaining budget on its dashboard and applies its policy.

**What you do in AWS:** create 3 SLOs in CloudWatch Application Signals; turn on the month-end switch; create a burn-rate alarm and a group dashboard.

**What you decide:** which SLIs matter to the customer, and what happens when the error budget runs out.

**Deliverable:** SLO sheet, error-budget policy, draft SRE adoption roadmap.

### Session 2 · Observability architecture · 8 Jan

![Session 2: Observability](diagrams/03-session2-observability.png)

**Under the hood**

1. The OpenTelemetry agent on each server sends metrics, logs and traces.
2. Server dashboards stay green, because CPU and memory are fine.
3. The trace of a report run shows slow queries waiting on the master.
4. Logs Insights shows the backup running in the same window.
5. The group adds the read replica with Terraform and points the report job at it; the report SLO recovers.

**What you do in AWS:** build a dashboard; run and save a Logs Insights query; open the slow trace in X-Ray; then in `terraform/database.tf` change the replica's `count = 0` to `count = 1`, run `plan` and `apply` (15–20 minutes); set `report_source = "replica"` and apply again; turn on the month-end switch and check the report SLO.

**What you decide:** which signals were missing, and whether the platform you would choose for the customer covers them.

**Deliverable:** signal and topology map, gap list, platform scorecard.

### Session 3 · Resilience and reliability, part 1 · 18 Jan

![Session 3: Resilience 1](diagrams/04-session3-resilience-1.png)

**Under the hood**

1. Resilience Hub reads the Terraform state file to learn what the app is made of.
2. The group sets an RTO/RPO policy.
3. Resilience Hub assesses the app against the policy and shows where targets are missed.
4. AWS Backup restores last night's recovery point to a new database; the group times it.
5. The group compares DR options: second AZ only, a copy in the Chennai data centre, or a second region.

**What you do in AWS:** add the app to Resilience Hub from the state file; create a policy; run an assessment; start a restore in AWS Backup and time it; check the restored database, then delete it.

**What you decide:** the DR pattern and the RTO/RPO the business can accept, at what cost.

**Deliverable:** DR decision record with RTO/RPO, failure-domain map, trade-offs.

### Session 4 · Resilience and reliability, part 2 (chaos as validation) · 20 Jan

![Session 4: Resilience 2](diagrams/05-session4-resilience-2.png)

**Under the hood**

1. The group writes the hypothesis, steady state and limits.
2. Fault Injection Service stops the app server in AZ-a and forces a database failover, during a month-end run.
3. The load balancer sends traffic to AZ-b and Auto Scaling starts a new server.
4. The database standby in AZ-b becomes the primary.
5. If the SLO alarm fires, the experiment stops itself.

**What you do in AWS:** create an experiment template from the provided example; set the SLO alarm as the stop condition; start the experiment; watch the dashboard; stop it if needed.

**What you decide:** whether the system behaved as designed, and what to fix, escalate or add to the runbook.

**Deliverable:** experiment card, escalation path, runbook, post-incident review.

### Session 5 · Automation strategy and architecture · 22 Jan

![Session 5: Automation](diagrams/06-session5-automation.png)

**Under the hood**

1. Replica lag crosses its limit and the alarm fires.
2. An EventBridge rule starts the Systems Manager Automation runbook.
3. The runbook pauses at its approval step and asks the group.
4. On approval it moves the backup window; if lag does not recover, the rollback step restores the old window.
5. AWS Config keeps checking that the backup plan exists and flags drift.

**What you do in AWS:** create the lag alarm; enable the EventBridge rule; turn on the month-end switch; approve or reject the runbook step; check the AWS Config rule and re-evaluate it; read in CloudTrail who approved what.

**What you decide:** what to automate, what to keep human, and where the approval gates sit.

**Deliverable:** automation priority matrix and closed-loop fix flow.

### Session 6 · AIOps, AIRE, GenAI and AgentOps · 27 Jan

![Session 6: AIOps and AgentOps](diagrams/07-session6-aiops-agentops.png)

**Under the hood**

1. The incident switch makes reports late again.
2. CloudWatch anomaly detection flags unusual backup time and replica lag.
3. AWS DevOps Agent investigates, using metrics, logs, traces and recent changes from CloudTrail.
4. It proposes a root cause, with evidence, and the runbook from session 5.
5. The group approves or rejects. An approved runbook runs under the agent's least-privilege role, and every step is logged.

A separate GenAI feature, a report summary on Amazon Bedrock with Guardrails, shows token use for the FinOps lab.

**What you do in AWS:** create 2 anomaly detectors; turn on the incident switch; start an investigation; check the agent's root cause against the evidence; approve or reject; view the agent's role in IAM; run one report summary in the Bedrock playground.

**What you decide:** what the agent may do on its own, where a human must approve, and how you will measure the result (for example MTTR).

**Deliverable:** AIOps/AgentOps use case with guardrails and success measures.

### Session 7 · Security architecture for modern services · 29 Jan

![Session 7: Security](diagrams/08-session7-security.png)

**Under the hood**

1. Only the load balancer faces the internet.
2. App servers and data sit in private subnets, encrypted, in Mumbai only.
3. GuardDuty (flow logs, DNS, CloudTrail) and AWS Config checks raise findings.
4. Security Hub brings the findings together for the group to rank.
5. IAM Access Analyzer shows who can reach what, including the agent role and the reporting DBAs.

**What you do in AWS:** sort and rank Security Hub findings and set their status; open a GuardDuty finding and trace it to the resource; review Access Analyzer findings. You do not change security settings.

**What you decide:** the main threats to a regulated, multi-country service with an AI agent, and the controls for each.

**Deliverable:** threat model and control matrix (residency, PII, approvals).

### Session 8 · Transformation and optimization, part 1 · 1 Feb

![Session 8: Transformation 1](diagrams/09-session8-transformation-1.png)

**Under the hood**

1. The group defines the app as a workload in the Well-Architected Tool.
2. It answers the review using evidence from sessions 1 to 7.
3. The tool lists high and medium risks.
4. The group maps each risk to technical debt, toil, automation or SLO gaps.
5. The result is the opportunity map.

**What you do in AWS:** create one Well-Architected workload per group; answer the questions for the relevant pillars; read the risk report. Nothing is built.

**What you decide:** where transformation would pay off most.

**Deliverable:** evidence-based transformation opportunity map.

### Session 9 · Transformation and optimization, part 2 (roadmap, AI FinOps) · 4 Feb

![Session 9: Transformation 2](diagrams/10-session9-transformation-2-finops.png)

**Under the hood**

1. Every resource carries the tags `Group`, `Session` and `Component` from day 1.
2. Cost Explorer splits the group's cost by component.
3. The group compares a replica in every geography with replicas only where needed (the decision in ADR 1.1).
4. It works out the cost per month-end run and the token cost of the AI report summary.
5. These numbers decide the order of the roadmap.

**What you do in AWS:** filter Cost Explorer by tag; compare replica cost; note the tokens used by one Bedrock summary; view the group budget.

**What you decide:** quick wins versus strategic bets, and the KPIs you will report.

**Deliverable:** phased roadmap, KPI baseline, AI FinOps summary.

### Session 10 · Designing for managed services · 10 Feb

![Session 10: Managed services](diagrams/11-session10-managed-services.png)

**Under the hood**

1. Each group account stands for one customer.
2. The facilitator account acts as the provider's operations centre.
3. CloudWatch dashboards, the Config aggregator and the organisation trail roll up across accounts.
4. A monthly service review per customer uses SLOs and incidents.
5. Actions go to the improvement backlog.

**What you do in AWS:** search CloudTrail for changes in your account; read the Config compliance summary; review your dashboard as if in a service review. The facilitator shows the cross-account roll-up.

**What you decide:** the operating model after transition: roles, cadence, handoff and continual improvement.

**Deliverable:** managed services operating model and SRE adoption roadmap.

## 6. Naming, tags and guardrails

**Naming:** `<group>-<initials>-<purpose>`, for example `G1-PB-dash-month-end`. Shared app resources use `<group>-refapp-<part>`, for example `G1-refapp-master`.

**Tags on every resource**

| Tag | Example | Used for |
| --- | --- | --- |
| `Group` | `G1` | Cost and access per group |
| `Session` | `S02` | Cost per lab |
| `Component` | `master-db` | Cost per part of the app |

**Guardrails (set by the lab team, not changeable by participants)**

- Region: Asia Pacific (Mumbai) only, plus global services.
- Small instance and database sizes only.
- No IAM users or access keys; sign-in through IAM Identity Center with MFA.
- CloudTrail, Config and GuardDuty cannot be switched off.
- Weekly budget alarm in each account.
- Between sessions the lab team scales the app servers to 0 and stops the load generator; the databases stay up.

## 7. Rebuilding the diagrams

The diagrams are drawn with [archdiagrams](https://github.com/prashant-baj/pptx-archdiagrams) from the YAML files in `docs/diagrams/specs/`.

```bash
pip install "git+https://github.com/prashant-baj/pptx-archdiagrams"
cd docs/diagrams/specs
archdiagrams render 00-overview.yaml 01-deploy.yaml 02-sre.yaml 03-observability.yaml \
  04-resilience1.yaml 05-resilience2.yaml 06-automation.yaml 07-aiops.yaml \
  08-security.yaml 09-transformation1.yaml 10-transformation2.yaml 11-managed.yaml \
  -o ../ref-app-architecture-views.pptx --png
```

The PNG files are then renamed to match the names used in this document.
