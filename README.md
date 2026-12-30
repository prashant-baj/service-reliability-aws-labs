# Service Reliability AWS Labs

Hands-on AWS labs for designing, running and improving a reliable managed service: SLOs, observability, resilience, automation, AIOps and cost, on one realistic reference app.

A reference application and ten hands-on labs, built around one realistic customer case: a core business app whose nightly backup and month-end reports clash on the same database. In each lab you observe the system, run a controlled experiment and make an architecture decision. No coding needed.

Start with [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md): the scenario, the overview, the deployment steps, the lab switches and one architecture view per session. Then open the lab for your session in [labs/](labs/README.md).

## The labs

| # | Session | What you do |
| --- | --- | --- |
| 0 | Deploy | Build the app in your group's AWS account with Terraform |
| 1 | SRE as a strategic capability | Set SLOs and watch the error budget burn on a month-end night |
| 2 | Observability architecture | Trace a late report to its cause, then add a read replica |
| 3 | Resilience, part 1 | Assess recovery targets, time a real restore, choose a DR pattern |
| 4 | Resilience, part 2 | Fail one Availability Zone on purpose, with a stop condition |
| 5 | Automation | Run a closed-loop fix with a human approval gate |
| 6 | AIOps and AgentOps | Let an AI agent investigate; approve or reject its fix |
| 7 | Security | Threat-model the service and triage real findings |
| 8 | Transformation, part 1 | Review the estate with evidence and map the opportunities |
| 9 | Transformation, part 2 | Cost the solution and order the roadmap |
| 10 | Managed services | Run a service review and design the operating model |

Lab folders are released one session at a time.

## Repository layout

| Folder | Contents | Status |
| --- | --- | --- |
| `docs/` | Architecture document | Ready |
| `docs/diagrams/` | One diagram per view (PNG), editable deck (PPTX), YAML sources | Ready |
| `terraform/` | Infrastructure as code for the app | Ready |
| `app/` | Sample application, report job, backup export, load generator, seed data | Ready |
| `scripts/` | `init.sh` / `init.ps1` (connect to the state bucket), `scale.sh` (lab team) | Ready |
| `labs/` | One folder per session: `README.md` (the guide), and where needed `addon/` (Terraform you copy into `terraform/`) and `assets/` | Released one session at a time |

## Quick start (from the VDI)

```bash
git clone https://github.com/prashant-baj/service-reliability-aws-labs.git && cd service-reliability-aws-labs
aws configure sso          # once: portal URL, your group's account, role LabParticipant, profile "lab"
aws sso login --profile lab
export AWS_PROFILE=lab                 # PowerShell: $env:AWS_PROFILE="lab"
./scripts/init.sh                      # PowerShell: .\scripts\init.ps1
terraform -chdir=terraform plan
terraform -chdir=terraform apply
```

## At the start of every lab

```bash
git pull                               # gets the new lab folder
cat labs/<session folder>/README.md    # or open it in VS Code
```

If a lab has an `addon/` folder, its guide tells you when to copy it into `terraform/` and apply.

No coding is needed in any lab. You deploy, observe, run controlled experiments and decide.
