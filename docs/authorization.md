# Authorization

Terraform runs as an IAM role with a short-lived sign-in. There is no IAM user and no access key to store, rotate, or leak.

## Roles

| Role | Used By | Can | Cannot |
| --- | --- | --- | --- |
| Plan | Environment `aws-plan`, `main` only | Read the relay and its state, and save a plan | Change anything in Lightsail, or write the state |
| Apply | Environment `aws-apply`, `main` only, after a reviewer approves | Create, change, and delete the relay, and write its state | Use IAM or other services, or another region |

GitHub proves which repository and environment a job runs in, and AWS checks that before it gives out credentials that last up to an hour. Pull requests get no AWS access, because planning runs the code in them and anyone can open one here.

## Who Creates the Roles

The project that manages the AWS account creates them with [modules/deploy-access](../modules/deploy-access). This repository never could: a deploy role that can edit IAM can give itself any permission.

That project also supplies:

- **The GitHub OIDC provider**, one per account, for `https://token.actions.githubusercontent.com` with the audience `sts.amazonaws.com`.
- **The state bucket**: private, encrypted, and versioned, with a lifecycle rule that deletes `lightsail-home-relay/plans/` after a day.
- **Optionally a budget** for the account. If it has one, leave `BUDGET_ALERT_EMAILS` unset here.

## Token Subjects

Repositories created after July 15, 2026 identify themselves with numeric IDs, so a deleted and recreated name cannot take over the role:

```text
repo:<owner>@<owner id>/<repository>@<repository id>:environment:aws-apply
```

Get the IDs with:

```sh
gh api repos/<owner>/<repository> --jq '"\(.owner.login)@\(.owner.id)/\(.name)@\(.id)"'
```

## Workstations

Day to day, nobody needs AWS access on a workstation. For emergencies, sign in with IAM Identity Center and add its role to `apply_operator_arns`. Terraform then uses the same narrow role:

```ini
[profile home-relay]
role_arn       = <apply role ARN>
source_profile = <Identity Center profile>
region         = us-east-1
```

## Known Gaps

AWS offers no finer limit for these:

- **Server size.** No IAM condition limits the Lightsail plan, so the apply role could create a large server. The reviewer and the budget alert are the checks.
- **Static addresses.** Terraform cannot tag them, so the apply role can change every Lightsail static address in its region.
- **Account boundary.** Both gaps end at the account. A separate AWS account for the relay removes them for everything else you run.
