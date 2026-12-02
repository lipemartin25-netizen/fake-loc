#!/usr/bin/env bash
set -Eeuo pipefail

usage() { echo "Uso: scripts/publish-github.sh [--dry-run]"; }
dry_run=false
while (($#)); do
  case "$1" in
    --dry-run) dry_run=true; shift ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
  esac
done

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)
cd "$ROOT"
BRANCH=codex/fake-loc-rebuild
EXPECTED_REPO=lipemartin25-netizen/fake-loc
gh_git() {
  GIT_TERMINAL_PROMPT=0 timeout 30 git \
    -c credential.helper= \
    -c 'credential.helper=!gh auth git-credential' \
    -c 'url.https://github.com/.insteadOf=git@github.com:' \
    -c 'url.https://github.com/.insteadOf=ssh://git@github.com/' \
    "$@"
}

if [[ $(git rev-parse --show-toplevel) != "$ROOT" ]]; then echo 'Erro: raiz Git inesperada.' >&2; exit 2; fi
if [[ $(git branch --show-current) != "$BRANCH" ]]; then echo "Erro: faça checkout de $BRANCH sem descartar alterações." >&2; exit 2; fi
remote=$(git remote get-url origin)
case "$remote" in
  "git@github.com:$EXPECTED_REPO.git"|"https://github.com/$EXPECTED_REPO.git"|"ssh://git@github.com/$EXPECTED_REPO.git") ;;
  *) echo 'Erro: origin não corresponde ao repositório Fake Loc esperado.' >&2; exit 2 ;;
esac

# Explicit allowlist: no glob, git add ., or automatic inclusion of user files.
approved=(
  README.md docs/ACCEPTANCE.md docs/ARCHITECTURE.md docs/DEPLOY.md docs/PRIVACY.md
  docs/STATE.md docs/TEST-REPORT.md docs/SUPABASE_SETUP.md docs/THIRD-PARTY.md .gitignore
  supabase/schema.sql supabase/remove_legacy_hooks.sql supabase/restrict_rls_event_trigger_execution.sql
  web/package.json web/package-lock.json web/vite.config.ts web/index.html web/src/main.tsx
  web/public/manifest.webmanifest web/public/sw.js
  web/public/icons/apple-touch-icon.png web/public/icons/icon-192.png web/public/icons/icon-512.png web/public/icons/icon-1024.png
  web/src/geo.ts web/src/geo.test.ts web/src/fileFormats.ts web/src/fileFormats.test.ts
  web/src/cloud.ts web/src/cloud.test.ts web/src/vite-env.d.ts web/.env.example
  web/src/ui/App.tsx web/src/ui/App.test.tsx web/src/ui/RealMap.tsx web/src/ui/Joystick.tsx web/src/ui/style.css
  scripts/doctor.sh scripts/publish-github.sh scripts/serve-ipad.sh
  .github/workflows/web.yml .github/workflows/android.yml .github/workflows/desktop.yml .github/workflows/ios.yml
  android/build.gradle.kts android/app/build.gradle.kts
  android/app/src/main/java/br/com/fakeloc/app/Geo.kt
  android/app/src/test/java/br/com/fakeloc/app/GeoTest.kt
  desktop/package.json desktop/package-lock.json desktop/main.js desktop/preload.js
  ios/README.md ios/package.json ios/package-lock.json ios/capacitor.config.json
  ios/xcode/.gitignore ios/xcode/debug.xcconfig
  ios/xcode/App/App.xcodeproj/project.pbxproj
  ios/xcode/App/App.xcodeproj/project.xcworkspace/xcshareddata/IDEWorkspaceChecks.plist
  ios/xcode/App/App/AppDelegate.swift ios/xcode/App/App/SceneDelegate.swift ios/xcode/App/App/Info.plist
  ios/xcode/App/App/Base.lproj/LaunchScreen.storyboard ios/xcode/App/App/Base.lproj/Main.storyboard
  ios/xcode/App/App/Assets.xcassets/Contents.json
  ios/xcode/App/App/Assets.xcassets/AppIcon.appiconset/Contents.json
  ios/xcode/App/App/Assets.xcassets/AppIcon.appiconset/AppIcon-512@2x.png
  ios/xcode/App/App/Assets.xcassets/Splash.imageset/Contents.json
  ios/xcode/App/App/Assets.xcassets/Splash.imageset/splash-2732x2732.png
  ios/xcode/App/App/Assets.xcassets/Splash.imageset/splash-2732x2732-1.png
  ios/xcode/App/App/Assets.xcassets/Splash.imageset/splash-2732x2732-2.png
  ios/xcode/App/CapApp-SPM/.gitignore ios/xcode/App/CapApp-SPM/Package.swift ios/xcode/App/CapApp-SPM/README.md
  ios/xcode/App/CapApp-SPM/Sources/CapApp-SPM/CapApp-SPM.swift
)

if ! git check-ignore -q web/.env.local; then echo 'Erro: web/.env.local não está ignorado pelo Git.' >&2; exit 3; fi
if git check-ignore -q web/.env.example; then echo 'Erro: web/.env.example foi excluído por uma regra ignore.' >&2; exit 3; fi
[[ -s web/.env.example ]] || { echo 'Erro: web/.env.example está ausente ou vazio.' >&2; exit 3; }

changed=()
for file in "${approved[@]}"; do
  if ! git ls-files --error-unmatch -- "$file" >/dev/null 2>&1 || ! git diff --quiet -- "$file" || ! git diff --cached --quiet -- "$file"; then
    if [[ -e "$file" || -L "$file" ]]; then changed+=("$file"); else echo "Erro: caminho aprovado ausente: $file" >&2; exit 3; fi
  fi
done
if ((${#changed[@]})); then
  echo 'Arquivos aprovados para publicação:'
  printf '  %s\n' "${changed[@]}"
  echo 'Outras alterações do checkout serão preservadas e não serão incluídas.'
  git diff --stat HEAD -- "${changed[@]}"
else
  echo 'Nenhum arquivo aprovado pendente; verificarei commits locais existentes.'
fi

# Report filenames only; never print a possible credential value.
if ! python3 - "${changed[@]}" <<'PY'
import pathlib, re, sys
patterns = [
    re.compile(rb"sb_secret_[A-Za-z0-9_-]{20,}"),
    re.compile(rb"gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}"),
    re.compile(rb"AKIA[0-9A-Z]{16}"),
    re.compile(rb"-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----"),
    re.compile(rb'"role"\s*:\s*"service_role"'),
]
bad=[]
for name in sys.argv[1:]:
    path=pathlib.Path(name)
    if not path.is_file():
        continue
    data=path.read_bytes()
    if any(p.search(data) for p in patterns):
        bad.append(name)
if bad:
    print("Possible secret detected in approved file(s): " + ", ".join(bad), file=sys.stderr)
    sys.exit(1)
PY
then
  echo 'Publicação interrompida pelo scanner de segredos.' >&2
  exit 4
fi

if ! command -v gh >/dev/null 2>&1 || ! gh auth status >/dev/null 2>&1; then
  echo 'GitHub CLI não autenticado. Execute gh auth login --web no terminal normal.' >&2
  exit 5
fi

if $dry_run; then
  if remote_line=$(gh_git ls-remote --heads origin "$BRANCH"); then
    remote_hash=${remote_line%%$'\t'*}
    if [[ -n "$remote_hash" ]]; then echo "DRY-RUN remoto consultado: ${remote_hash:0:12}"; else echo 'DRY-RUN remoto consultado: branch ainda não existe no remoto'; fi
  else
    echo 'DRY-RUN: remoto inacessível nesta sessão; nenhuma alteração foi feita.'
  fi
  echo 'DRY-RUN: nenhum arquivo foi staged, nenhum commit/push/PR foi criado.'
  echo "Branch alvo: $BRANCH. Arquivos aprovados pendentes: ${#changed[@]}"
  exit 0
fi

remote_hash=""
if remote_line=$(gh_git ls-remote --heads origin "$BRANCH"); then
  remote_hash=${remote_line%%$'\t'*}
  if [[ -n "$remote_hash" ]]; then
    if ! gh_git fetch --no-tags origin "$BRANCH"; then
      echo 'Remote consultado, mas fetch falhou; nenhum commit remoto será sobrescrito.' >&2
      exit 6
    fi
    remote_hash=$(git rev-parse FETCH_HEAD)
    if ! git merge-base --is-ancestor "$remote_hash" HEAD; then
      echo 'Branch local e remota divergiram ou remoto está adiante; nada será sobrescrito.' >&2
      echo 'Integre a branch remota com merge/rebase revisado e rode novamente.' >&2
      exit 7
    fi
  fi
else
  echo 'Aviso: origin não pôde ser consultado; será feito apenas o commit local, sem tentativa cega de push.' >&2
fi

if ((${#changed[@]})); then
  git add -- "${changed[@]}"
  echo 'Revisão do diff staged:'
  git diff --cached --check
  git diff --cached --stat -- "${changed[@]}"
  if ! git diff --cached --quiet -- "${changed[@]}"; then
    commit_message='Add iPadOS/iOS support via Safari PWA and Capacitor Xcode project'
    git commit --only -m "$commit_message" -- "${changed[@]}"
  fi
fi

if ! remote_line=$(gh_git ls-remote --heads origin "$BRANCH"); then
  echo 'Commit local preservado; push bloqueado porque origin segue inacessível. Execute scripts/doctor.sh no terminal normal.' >&2
  exit 6
fi
remote_hash=${remote_line%%$'\t'*}
if [[ -n "$remote_hash" ]]; then
  if ! gh_git fetch --no-tags origin "$BRANCH"; then
    echo 'Commit local preservado; fetch remoto falhou e o push foi cancelado.' >&2
    exit 8
  fi
  remote_hash=$(git rev-parse FETCH_HEAD)
  if ! git merge-base --is-ancestor "$remote_hash" HEAD; then
    echo 'O remoto avançou/divergiu durante a preparação; commit local preservado e push cancelado.' >&2
    exit 8
  fi
fi
gh_git push -u origin "$BRANCH"

local_hash=$(git rev-parse HEAD)
verify_line=$(gh_git ls-remote --heads origin "$BRANCH") || { echo 'Push enviado, mas a verificação remota falhou.' >&2; exit 9; }
verify_hash=${verify_line%%$'\t'*}
[[ "$verify_hash" == "$local_hash" ]] || { echo 'Hash remoto não corresponde ao commit local.' >&2; exit 9; }
echo "Push verificado: $BRANCH $local_hash"

base=$(gh repo view "$EXPECTED_REPO" --json defaultBranchRef --jq '.defaultBranchRef.name')
[[ -n "$base" && "$base" != "$BRANCH" ]] || { echo 'Não foi possível determinar a branch base do PR.' >&2; exit 10; }
pr_url=$(gh pr list --repo "$EXPECTED_REPO" --head "$BRANCH" --json url --jq '.[0].url // ""')
if [[ -z "$pr_url" ]]; then
  body_file=$(mktemp)
  trap 'rm -f "$body_file"' EXIT
  cat > "$body_file" <<'EOF'
## Fake Loc iPadOS / iOS Support (Safari PWA + Capacitor Xcode)

- Configures Safari/iPadOS PWA support (`manifest.webmanifest`, Apple touch/PNG icons, safe Service Worker for HTTP/HTTPS, and `safeUuid` fallback for non-HTTPS LAN testing).
- Improves iPadOS touch ergonomics (`touch-action: none`, callout/selection suppression, 16px inputs, tablet responsive layout, and inline favorite saving).
- Adds Capacitor 8 iOS/iPadOS wrapper in `ios/` (`TARGETED_DEVICE_FAMILY = "1,2"`, iOS 15.0+, Swift Package Manager) and `.github/workflows/ios.yml` to build `FakeLoc-iOS-unsigned.ipa` on `macos-latest`.
- Preserves internal simulation scope (iPadOS does not allow apps to alter system-wide GPS).

No automatic merge. Verify GitHub Actions builds and test on physical iPad before merging.
EOF
  pr_url=$(gh pr create --repo "$EXPECTED_REPO" --base "$base" --head "$BRANCH" --title 'Add iPadOS/iOS support via Safari PWA and Capacitor Xcode project' --body-file "$body_file")
fi
echo "PR: $pr_url"
