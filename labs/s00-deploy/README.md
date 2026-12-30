# Session 0 · Deploy the reference app · Tue 5 Jan

**Goal:** every group has the app running in its own AWS account before the first lab.

**Time:** 30–40 minutes, supervised by the lab assistant. Architecture view: [01-deployment](../../docs/diagrams/01-deployment.png).

## Before you start

- You can sign in to your VDI.
- The lab team has given you the AWS access portal URL and your group number (G1 to G6).
- Git, AWS CLI v2, Terraform (1.10 or later) and VS Code are on the VDI.
- The lab team has created your group's state bucket, `refapp-tfstate-<account id>`.

## Steps

| Step | Minutes | Who |
| --- | --- | --- |
| 1–3 Sign-in set-up | 10 | Every member, on their own VDI |
| 4–7 Deploy | 25 | One member runs the commands; others watch on screen-share |
| 8 Check | 5 | Everyone |

1. Open a terminal and clone the repo:
   ```bash
   git clone https://github.com/prashant-baj/service-reliability-aws-labs.git
   cd service-reliability-aws-labs
   ```
2. Set up sign-in (once per person):
   ```bash
   aws configure sso
   ```
   Enter the portal URL, choose your group's account and the `LabParticipant` role, region `ap-south-1`, profile name `lab`.
3. Sign in:
   ```bash
   aws sso login --profile lab
   export AWS_PROFILE=lab        # PowerShell: $env:AWS_PROFILE="lab"
   ```
4. Open `terraform/terraform.tfvars` in VS Code and set `group = "G1"` (your group).
5. Connect Terraform to your group's state bucket:
   ```bash
   ./scripts/init.sh          # PowerShell: .\scripts\init.ps1
   ```
6. Read the plan with your group:
   ```bash
   terraform -chdir=terraform plan
   ```
   **You should see:** about 50 resources to add, 0 to change, 0 to destroy.
7. Build:
   ```bash
   terraform -chdir=terraform apply
   ```
   Type `yes`. It takes 20–30 minutes; most of the time is the database.
8. Check:
   - Open the `app_url` output in a browser. The home page loads. (The servers need about 5 minutes after apply to install and start.)
   - In the console: CloudWatch → Application Signals → Service map. After about 10 minutes you see `refapp-web`, `refapp-report` and the database.

## If something goes wrong

| Problem | What to do |
| --- | --- |
| `aws sso login` opens no browser | Copy the link shown in the terminal into the VDI browser |
| `Error acquiring the state lock` | Someone else is running apply. Wait, or ask the lab assistant |
| `AccessDenied` | Check you chose the `LabParticipant` role in your own group's account |
| Apply fails part-way | Run `plan` again and read the error; ask the lab assistant before running `apply` again |

**Fallback:** the one-click CloudFormation link on the LMS.

## For the facilitator

- Before 5 Jan (lab team, every account): state bucket `refapp-tfstate-<account id>` with versioning; Identity Center users; Application Signals enabled once (CloudWatch → Application Signals → Enable); AWS Config recorder, Security Hub and GuardDuty on; VDI tools installed.
- During: watch all 6 groups' stacks; the lab assistant fixes failures.
- After: confirm 6 app URLs load. Between sessions the lab team runs `scripts/scale.sh G1 down` (and `up` before the next session).
