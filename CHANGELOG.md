# Changelog

Format theo [Keep a Changelog](https://keepachangelog.com), version theo [Semantic Versioning](https://semver.org).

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
