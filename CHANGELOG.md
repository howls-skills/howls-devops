# Changelog

Format theo [Keep a Changelog](https://keepachangelog.com), version theo [Semantic Versioning](https://semver.org).

## [Unreleased]

## [4.0.0] - 2026-12-17

### Added

- `release.mjs verify`: trước khi tag, đối chiếu version mới nhất trong `CHANGELOG.md` với mọi file version và file release notes. Lệch nhau hoặc thiếu file thì thoát mã 1 và nêu tên file.

### Changed

- **BREAKING:** `release.mjs cut` bị chặn khi dự án có `.howl/index.html` mà `wiki.mjs check` của `howls-lib` chưa đạt. Dự án chưa có wiki không bị ảnh hưởng.
- `devops-release`: sau khi bump version, đóng dấu lại các trang wiki trích dẫn file version rồi build lại wiki trước khi commit.
- `[Unreleased]` chỉ có nhóm `Internal` thì tăng patch.

## [3.0.0] - 2026-12-15

### Changed

- **BREAKING:** `devops-release cut --apply` ghi release notes ra `.howl/devops/releases/<version>.html` thay cho `.md`. Trang dựng từ `templates/notes.template.html` qua `html-doc.mjs` của `howls-lib`, có đoạn tóm tắt bằng lời thường, mục `Changes` chuyển từ CHANGELOG sang HTML và chỗ đặt ảnh chụp màn hình cho thay đổi người dùng nhìn thấy. Release notes `.md` của các bản cũ giữ nguyên.
- `release.mjs` nhận thêm `--lang <DOC_LANG>` (mặc định `vi`) cho ngôn ngữ trang release notes; cần bản `howls-lib` có `html-doc.mjs`.

## [2.1.1] - 2026-12-14

### Security

- `devops-monitor/scripts/health.sh`, `devops-deploy/scripts/prepare.sh`: truyền URL cho curl bằng `--url` và chỉ nhận `http(s)://`; `env.mjs` từ chối url/health không phải http(s) — chặn chèn tham số curl (vd `-K`) từ `.howl/config.yaml`.

## [2.1.0] - 2026-12-14

### Added

- Bước tất định chuyển vào script (mỗi script có `--help`, `--self-check`, mã thoát 0/1/2): `devops-release/scripts/release.mjs plan|cut [--apply]` (version từ tag cuối hoặc file version, bump semver có luật pre-1.0, chặn khi `[Unreleased]` rỗng, chốt CHANGELOG + khung release notes, chỉ in lệnh bump/commit/tag); `devops-monitor/scripts/` `health.sh`, `group-logs.sh`, `incident.sh`; `devops-deploy/scripts/` `env.mjs`, `detect-deploy.sh`, `prepare.sh` (chỉ in tên biến), `record.sh add|history`; `devops-pipeline/scripts/` `detect-ci.sh`, `ci-log.sh`.

### Changed

- 4 SKILL.md chỉ còn điều phối + phán đoán, gọi script thay cho lệnh viết tay; lệnh cổng lấy từ `howls-lib` `resolve-cmds.mjs`.
- Plugin nay phụ thuộc skill `howls-lib` (`changelog.mjs`, `mask-secrets.sh`, `append-record.sh`, `howl-config.mjs`); tìm theo `HOWLS_LIB` → thư mục skills chứa skill → `~/.agents/skills` → `~/.claude/skills`.

## [2.0.0] - 2026-12-04

### Changed

- **BREAKING:** đặt `disable-model-invocation: true` (+ `agents/openai.yaml`) và mô tả 1 dòng ngắn cho cả 4 skill `devops-pipeline`, `devops-deploy`, `devops-release`, `devops-monitor` để cắt hoàn toàn always-loaded context load khi DevOps không bật; PM gọi qua đường dẫn `file:` trong brief hoặc người dùng gọi trực tiếp `/devops-*`.

## [1.2.1] - 2026-11-24

### Changed

- README: account agy gọi bằng `howl agy` thay cho `hag`.

## [1.2.0] - 2026-11-18

Cô đọng: mỗi luật một chủ.

### Added

- `devops-pipeline`: check do `pm-case-study retro` đề xuất được thêm thành một mục `commands:` và một bước CI.

### Changed

- `devops-pipeline`: lỗi code / test / coverage chuyển qua PM sang `dev-implement` (trước đây ghi `dev-bugfix`, vốn chỉ nhận bug batch của tester).
- Cấu hình `envs` và luật `health` (đường dẫn nối vào `url`, hoặc dùng nguyên khi bắt đầu bằng `http`) có một chủ là `devops-deploy` `## Config`; `devops-monitor` trỏ về đó.
- Cổng C1 và thứ tự tìm lệnh trỏ về `dev-implement` `coverage.md` và `dev-review` `check.md`; cách ghi thống nhất `C1: statement-only (<tool>)`.
- Mô tả của 4 skill rút từ ~570–760 xuống ≤ 450 ký tự.

## [1.1.0] - 2026-11-13

### Added

- `devops-monitor check <env> [<slug>]`: khi có `<slug>` và `.howl/ba/design/<slug>.md` có chuỗi kiểm tra sau deploy, chạy danh sách đó sau health check và báo từng bước; không có thì báo rõ, không đoán.

### Changed

- Link cài đặt và link repo trỏ về GitHub (`github.com/howls-skills`, nguồn chuẩn); scm là bản dự phòng.
- `health` trong `.howl/config.yaml` nhận đường dẫn hoặc URL tuyệt đối; ví dụ cấu hình trong `devops-deploy` và README ghi rõ cả hai dạng.

### Fixed

- `devops-monitor check`: `health` là URL đầy đủ (bắt đầu bằng `http`) được dùng nguyên, không còn bị nối thêm vào `url`.

## [1.0.1] - 2026-10-12

### Changed

- README: thêm hướng dẫn cài bằng `npx skills` cho claude, codex, agy (project và global, kèm cấu hình agy global).

## [1.0.0] - 2026-10-07

### Added

- Skill `devops-pipeline`: phát hiện hệ CI (GitHub Actions, GitLab CI, Jenkins, …), `audit` / `setup` / `fix` gate lint → typecheck → build → unit test → độ phủ C1 ≥ 90%; lỗi hạ tầng CI tự sửa, lỗi code/test báo PM; ghi `.howl/devops/pipeline.md`.
- Skill `devops-deploy`: `prepare` / `deploy` / `rollback` theo `envs` trong `.howl/config.yaml`; deploy test sau merge, prod và rollback chỉ khi người dùng xác nhận; nhật ký `.howl/devops/deploys/<date>-<env>.md`.
- Skill `devops-release`: chọn version semver từ `[Unreleased]` của CHANGELOG, chốt CHANGELOG, bump version, tag, release notes `.howl/devops/releases/<version>.md`; push chỉ khi người dùng xác nhận.
- Skill `devops-monitor`: health check sau deploy, gom log lỗi đã che secret, ghi sự cố `.howl/devops/incidents/<date>.md` và báo PM (`pm-orchestrate`).
- Mỗi skill đọc skill dự án `.claude/skills/<skill>-x-*` trước khi chạy; secret chỉ qua biến môi trường.
