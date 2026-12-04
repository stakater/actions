# helm-gh-pages

Packages the Helm charts in a directory and publishes them, with a merged `index.yaml`, to a GitHub Pages
branch. Replaces [`stefanprodan/helm-gh-pages`](https://github.com/stefanprodan/helm-gh-pages) v1.7.0
(same flow: dependency update, lint, package, merge index, commit, push). Input names are kept as
upstream (snake_case) so migration is a `uses:` change.

**Needs `helm` on `PATH`** (upstream downloaded Helm 3.10.0 itself, unverified). Use
`stakater/actions/setup-helm` or the runner's Helm.

## Usage

```yaml
- uses: stakater/actions/helm-gh-pages@<full-commit-sha> # <tag>
  with:
    token: ${{ secrets.GHCR_TOKEN }}
    owner: stakater
    repository: stakater-charts
    branch: master
    target_dir: docs
    charts_dir: deployments/kubernetes/chart/
    charts_url: https://stakater.github.io/stakater-charts
    linting: on
    commit_username: stakater-user
    commit_email: stakater@gmail.com
```

## Inputs

| Input | Default | Description |
|---|---|---|
| `token` | (required) | Contents write on `owner/repository`. Sent as an HTTP header, never put in a URL. |
| `charts_dir` | `charts` | Immediate subdirectories with a `Chart.yaml` are packaged. |
| `charts_url` | `https://<owner>.github.io/<repository>` | Base URL in `index.yaml`; `/<target_dir>` is appended unless `target_dir` is `.` or `docs`. |
| `owner` | repository owner | |
| `repository` | current repository name | |
| `branch` | `gh-pages` | Must be a valid branch name. |
| `target_dir` | `.` | Where packages and `index.yaml` go. Relative, without `..`. |
| `linting` | `on` | Exactly `on` or `off` (upstream's values); `off` skips `helm lint`. |
| `commit_username` / `commit_email` | `github.actor` | Commit identity. |

No outputs.

## Not supported (no caller uses them)

`helm_version` (helm comes from `PATH`), `app_version`, `chart_version`, `index_dir` (always `target_dir`),
`enterprise_url`, `dependencies` (add repos with `helm repo add` in an earlier step).
