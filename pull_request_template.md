## What does this PR change?

<!-- One or two sentences. What problem does this solve? -->

## Checklist

- [ ] `pytest` passes locally (`docker-compose run --rm app pytest`)
- [ ] If this touches `infra/`, I read the `terraform plan` comment this PR generates before requesting review
- [ ] If this is a rollback-worthy change, I know the exact `workflow_dispatch` input I'd use to revert it
- [ ] No static AWS credentials were added anywhere in this diff

## Type of change

- [ ] App code (`src/`)
- [ ] Infra (`infra/`)
- [ ] CI/CD (`.github/`)
- [ ] Docs only
