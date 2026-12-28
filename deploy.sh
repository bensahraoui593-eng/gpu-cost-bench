#!/usr/bin/env bash
# Deploy the bench to GitHub Pages. Requires `gh auth login` completed.
set -euo pipefail

REPO="${1:-gpu-cost-bench}"
DIR="/home/user/Doubao/chats/38462452158096386/bench"

gh auth status >/dev/null 2>&1 || { echo "NOT_AUTHED"; exit 1; }
OWNER=$(gh api user -q .login)
echo "owner=$OWNER repo=$REPO"

cd "$DIR"
[ -d .git ] || { git init -q; git checkout -q -b main; }
git add -A
git -c user.email="bench@local" -c user.name="bench" commit -qm "gpu-cost-bench" || true

if gh repo view "$OWNER/$REPO" >/dev/null 2>&1; then
  echo "repo exists"
else
  gh repo create "$OWNER/$REPO" --public --description "Per-term frame cost bench for weak Android GPUs" >/dev/null
  echo "repo created"
fi

git remote remove origin 2>/dev/null || true
git remote add origin "https://github.com/$OWNER/$REPO.git"
gh auth setup-git 2>/dev/null || true
git push -u origin main --force -q && echo "pushed"

# Enable Pages from main / root
gh api -X POST "repos/$OWNER/$REPO/pages" \
  -f "source[branch]=main" -f "source[path]=/" >/dev/null 2>&1 || \
gh api -X PUT "repos/$OWNER/$REPO/pages" \
  -f "source[branch]=main" -f "source[path]=/" >/dev/null 2>&1 || \
echo "pages API: may already be enabled"

echo "URL: https://$OWNER.github.io/$REPO/"
