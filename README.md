# howls-devops

Plugin Claude Code gồm **4 skill cho vai DevOps**, dùng cho mọi dự án, mọi tech stack, mọi hệ CI: dựng và giữ gate CI/CD, deploy môi trường test sau merge, release theo semver, health check và báo sự cố sau deploy. Hệ CI (GitHub Actions, GitLab CI, Jenkins, …) và công cụ build/deploy được phát hiện từ repo; lệnh lấy từ `.howl/config.yaml`.

Dùng độc lập được qua `/devops-*`; trong `howls-team`, `pm-orchestrate` (howls-pm) bật vai DevOps ở Gate 1, truyền đường dẫn `file:` trong brief và nhận báo sự cố. Cả 4 skill đặt `disable-model-invocation: true` để không tốn context load khi DevOps tắt. DevOps không sửa code tính năng, test hay SRS: lỗi code/test/coverage chuyển về PM để giao dev.

## Skill

| Skill | Gọi khi nói | Việc |
|---|---|---|
| `devops-pipeline` | "dựng CI", "CI đỏ", "thêm gate coverage" | `audit` / `setup` / `fix`: gate lint → typecheck → build → unit test → C1 ≥ 90%; lỗi hạ tầng CI thì sửa, lỗi code/test thì báo PM. |
| `devops-deploy` | "deploy test", "deploy prod", "rollback" | `prepare` / `deploy` / `rollback` theo `envs`; deploy test sau merge, prod và rollback chỉ khi bạn xác nhận. |
| `devops-release` | "release", "chốt version", "tag" | Chọn semver từ các mục `[Unreleased]` do `dev-docs` viết, chốt CHANGELOG, bump version, viết release notes, đối chiếu ba nơi ghi version (`release.mjs verify`) rồi mới tag. Tài liệu chưa cập nhật thì không chốt được version. |
| `devops-monitor` | "test/prod còn sống không", "xem log lỗi" | Health check sau deploy, gom log lỗi (đã che secret), ghi sự cố và báo PM (`pm-orchestrate`). |

Luồng: `devops-pipeline` (Gate 1) → mỗi merge: `devops-deploy deploy test` → `devops-monitor check test` → tài liệu đã cập nhật và nghiệm thu xong: `devops-release cut` → `devops-deploy deploy prod` (bạn xác nhận) → `devops-monitor check prod`.

## An toàn

- Secret chỉ qua biến môi trường / kho secret của CI; không ghi vào file, commit, log hay báo cáo (chỉ ghi tên biến).
- Deploy prod, rollback, `git push`, push tag luôn chờ bạn xác nhận.

## Cài đặt

Script trong `skills/*/scripts/` cần skill **`howls-lib`** (thư viện script dùng chung của bộ howls): cài cạnh các skill này (`~/.agents/skills/howls-lib` hoặc `~/.claude/skills/howls-lib`), hoặc đặt biến `HOWLS_LIB` trỏ tới thư mục `howls-lib/scripts`. Mỗi script có `--help` và `--self-check`.

```bash
claude plugin marketplace add https://github.com/howls-skills/howls-skills-marketplace.git
claude plugin install howls-devops@howls-skills
```

Repo: https://github.com/howls-skills/howls-devops.git

## Cài bằng npx skills (claude, codex, agy)

Cài vào dự án (bản gốc ở `.agents/skills/`: codex và agy đọc trực tiếp, claude qua symlink `.claude/skills/`):

```bash
npx skills add https://github.com/howls-skills/howls-devops.git -a claude-code -a codex -a antigravity-cli -y
```

Cài global (bản gốc `~/.agents/skills`, symlink sang `~/.claude/skills`, `~/.codex/skills`): thêm `-g`.

```bash
npx skills add https://github.com/howls-skills/howls-devops.git -a claude-code -a codex -a antigravity-cli -y -g
```

agy global: agy không đọc `~/.gemini/antigravity-cli/skills`; tạo một lần (thư mục config dùng chung cho mọi account `howl agy`):

```bash
printf '{"entries":[{"path":"%s/.agents/skills"}]}\n' "$HOME" > ~/.gemini/config/skills.json
```

## Cấu hình: `.howl/config.yaml`

Schema đầy đủ nằm ở [README howls-dev](https://github.com/howls-skills/howls-dev), mục `.howl/config.yaml`. Ví dụ phần DevOps dùng:

```yaml
commands: {lint: npm run lint, typecheck: npx tsc --noEmit, build: npm run build, test: npm test, coverage: npm run coverage}
envs:
  test: {deploy: "make deploy-test", url: "https://test.example", health: "/health"}
  prod: {deploy: "make deploy-prod", url: "https://example", health: "/health"}
```

`health` là đường dẫn (`/health`, nối vào `url`) hoặc URL tuyệt đối (`https://…`, dùng nguyên); cả hai đều hợp lệ.

## File sinh ra trong dự án (`.howl/devops/`, nên commit vào git)

```
.howl/devops/pipeline.md                 hệ CI, bảng gate, quyết định nới gate
.howl/devops/deploys/<date>-<env>.md     nhật ký deploy / rollback
.howl/devops/releases/<version>.html     release notes (HTML, mở bằng trình duyệt)
.howl/devops/incidents/<date>.md         sự cố sau deploy
```

## Mở rộng theo dự án

Có `.claude/skills/<skill>-x-*` trong dự án (tạo qua `pm-evolve` của howls-pm) thì skill đọc trước, luật trong đó thắng.
