# 0004. Deploy from a self-hosted runner that uses the instance role

## Status
Accepted

## Context
CD has to push images to ECR and deploy to the cluster. The Learner Lab cannot create the IAM
role and OIDC provider that GitHub-hosted runners need, and its session credentials expire
after a few hours, so storing them in GitHub secrets means pasting new values after every
"Start Lab". The repository is public.

## Decision
A GitHub Actions runner runs on the k3s server VM (label `lab-server`) as an unprivileged user
and gets credentials from the VM's instance role: no cloud keys exist in GitHub. Only the deploy
workflows use it, and they start only on a push to `main`, a `v*.*.*` tag or a manual run, never
on `pull_request`, so code from a fork cannot reach the runner. Production releases wait for
approval in the GitHub Environment `prod`. All pull request checks run on GitHub-hosted runners.

## Alternatives
- Lab credentials in GitHub secrets: documented as allowed, but needs a manual refresh every
  session and the secrets are long-lived enough to matter if leaked.
- Hosted runner with OIDC: not possible in the lab.
- A separate runner VM: cleaner isolation, but one more VM to pay for.

## Consequences
The runner shares a host with the cluster and the instance role is broad (LabRole). After a
destroy and apply the runner is registered again with `ops/register-runner.sh`. Image builds
happen on the server and use some of its CPU for a minute or two.
