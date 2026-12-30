# Session 1 · SRE as a Strategic Capability · Wed 6 Jan

**Lab:** set the promises and watch the error budget burn.

**Goal:** choose SLIs the customer cares about, set SLOs, see the budget burn on a month-end night and agree what happens when it runs out.

**Time:** 60 minutes lab, 20 minutes debrief. Architecture view: [02-session1-sre](../../docs/diagrams/02-session1-sre.png).

## Before the session (30 minutes)

- SLI, SLO, SLA: one-page refresher.
- Error-budget arithmetic: 99.9% over 30 days allows about 43 minutes of failure.
- Case recap: [ARCHITECTURE.md, section 1](../../docs/ARCHITECTURE.md#1-the-scenario).

## Lab plan

| Minutes | Step |
| --- | --- |
| 0–10 | 1. Explore the app and its service map |
| 10–20 | 2. Choose the SLIs |
| 20–35 | 3. Create the SLOs and the burn-rate alarm |
| 35–45 | 4. Turn on month-end night and watch the budget |
| 45–60 | 5. Agree the policy, rank the toil, draft the roadmap |

## Steps

1. **Explore the app (10 min)**
   - Open the app URL from your group's Terraform output.
   - Console: CloudWatch → Application Signals → Service map. Find the app servers, the report job and the database.
   - You should see: all services healthy; latency low.
2. **Choose the SLIs (10 min).** As a group, pick what the customer actually feels. Start from these three and change them if you disagree:

   | SLI | Good event | Data source |
   | --- | --- | --- |
   | Report ready | Month-end report finished in time ("by 6 am") | Metric `RefApp` → `ReportCompletedOnTime` (1 = on time) |
   | Backup complete | Backup export finished within the RPO | Metric `RefApp` → `BackupWithinRPO` (1 = within) |
   | App latency | Request answered in under 1 second | Application Signals, service `refapp-web` |

   In the lab a whole night is squeezed into about 10 minutes: "by 6 am" means within 4 minutes, the RPO means within 5 minutes.
3. **Create the SLOs (15 min).** Each member creates one SLO, named with their initials.
   - Console: CloudWatch → Application Signals → SLOs → Create SLO.
   - Latency SLO: choose service `refapp-web`, operation `GET /orders`, latency under 1000 ms, 95%.
   - Report and backup SLOs: choose "CloudWatch metric", namespace `RefApp`, metric `ReportCompletedOnTime` (or `BackupWithinRPO`), dimension `Group = G1`; good when the value is 1; target 99%; rolling 1 day so the lab moves the budget visibly.
   - Create a burn-rate alarm on one SLO: CloudWatch → Alarms → Create alarm on the SLO burn rate.
   - Build a group dashboard `G1-dash-slo` with the three SLOs.
4. **Month-end night (10 min).**
   - Turn on the switch: Systems Manager → Parameter Store → `/refapp/G1/month-end` → Edit → `on`.
   - Watch the dashboard for 8–10 minutes.
   - A night starts within a minute and runs every 10 minutes while the switch is on. Watch log group `/refapp/G1/report-job` for `report_end`.
   - You should see: report and backup SLIs drop; the budget falls fast; the burn-rate alarm fires. App latency may also rise.
   - Turn the switch back to `off`.
5. **Decide (15 min).**
   - What happens when the budget runs out? Who decides? What is frozen?
   - List the top 3 sources of toil in running this app today. Rank by hours a month.
   - Sketch the first three steps of an SRE adoption roadmap for this customer.

## Decide

- Which SLI matters most to the customer's compliance team, and to its CFO?
- Is 99% right for the report, or should it be stricter? What would that cost?
- What is your release policy when the budget is below 25%?

## Deliverable (save in your group folder)

**SLO sheet**

| SLI | SLO (target, window) | Data source | Owner | Alert (fast/slow burn) |
| --- | --- | --- | --- | --- |
| | | | | |

**Error-budget policy:** when the budget is below ___%, we ___; when it is used up, we ___. Decided by ___.

**Draft SRE adoption roadmap:** three steps, each with an owner and a KPI.

## Debrief prompts

- Which SLI did you drop, and why?
- Who decides when the budget runs out: the provider or the customer?
- Which toil item would you remove first?

## If something goes wrong

| Problem | What to do |
| --- | --- |
| No data in Application Signals | Check the load switch `/refapp/G1/load` is `normal`; wait 5 minutes; the lab team must have enabled Application Signals once |
| Budget does not move | Check the month-end switch is `on` |
| Cannot create an SLO | Check you are in `ap-south-1` and signed in with `LabParticipant` |

## For the facilitator

- Before: app servers scaled to 2 by 8:30 am; load generator running; dry run done on 4 Jan.
- During: show your own dashboard on screen at step 4 so slower groups can follow.
- After: confirm all month-end switches are `off`.
