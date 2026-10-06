# howls-devops

Plugin Claude Code độc lập (4 skill trong `skills/`: `devops-pipeline`, `devops-deploy`, `devops-release`, `devops-monitor`); marketplace `howls-skills` ở repo riêng: https://scm.howlpendragon.io.vn/howls-skills/howls-skills.git.

## Nguồn version

- `.claude-plugin/plugin.json` → `version`.
- Sau khi release: sync `version` của entry `howls-devops` trong `.claude-plugin/marketplace.json` của repo marketplace.

## Quy tắc bump version + changelog (bắt buộc)

- Mọi commit sửa nội dung ⇒ cùng commit đó nâng version + thêm mục `CHANGELOG.md`. Không bump khi chỉ sửa `CLAUDE.md`, `.gitignore`.
- Semver: patch = fix, docs, refactor không đổi hành vi; minor = thêm skill/reference/lệnh/tính năng, đổi hành vi tương thích ngược; major = đổi tên skill, đường dẫn `.howl/`, khoá `.howl/config.yaml`, định dạng file output, hành vi mặc định.
- Nhiều thay đổi một commit ⇒ lấy mức cao nhất, bump một lần.
- Mục changelog: `## [x.y.z] - YYYY-MM-DD` (ngày hôm nay, ISO), nhóm `### Added / Changed / Fixed / Removed`, mỗi dòng nói việc gì thay đổi cho người dùng.
- Không có smoke test (plugin chỉ gồm Markdown); trước khi commit kiểm tra frontmatter và link còn đúng.
- Sau khi commit: `git tag v<version>`.
- Commit message theo Conventional Commits, tiếng Việt.

## Quy ước

- Nội dung SKILL.md, reference: tiếng Anh. README, CHANGELOG, CLAUDE.md: tiếng Việt.
- `SKILL.md` ≤ 150 dòng; chỉ thêm `references/` khi thật cần.
- Không ghi tên dự án, URL thật, tên người, đường dẫn máy, tech stack cụ thể vào skill: lệnh lấy từ `.howl/config.yaml` hoặc phát hiện từ repo.
- Tên skill theo hiến pháp `pm-evolve/references/constitution.md` (howls-pm): `<vai>-<chức năng>`; skill dự án `<skill>-x-<slug>`.
- An toàn: secret chỉ qua biến môi trường; deploy prod, rollback, push, push tag luôn chờ người dùng xác nhận; không sửa code tính năng, test, SRS.
- Một quy tắc chỉ nằm ở một skill; nơi khác link theo tên skill.
