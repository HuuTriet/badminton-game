# Badminton 3D — Chibi Arcade Badminton (Godot 4.8)

Game cầu lông 3D góc nhìn sau lưng (Behind-the-Back) phong cách Chibi Anime viền mực đen, hỗ trợ đầy đủ **luật cầu lông chuẩn BWF cho Đánh Đơn (1v1) & Đánh Đôi (2v2)**, chế độ **Tập Luyện**, **Tủ Đồ** (Vợt & Sân), **Bảng Xếp Hạng** đồng bộ PostgreSQL 16 + Redis, tách riêng profile điều khiển **PC** và **Mobile**.

---

## 1. Yêu cầu cài đặt

Toàn bộ tài nguyên game (model 3D, nhân vật, vợt, cầu, sân, shader, font, âm thanh) đã có sẵn trong repo — **không cần tải thêm asset bên ngoài**.

### A. Chỉ để chạy & chơi game ngay (bắt buộc)
- **Godot Engine 4.8 (bản Standard, không cần .NET)** — GPU hỗ trợ OpenGL 3.3 (`GL Compatibility`).
- Cài nhanh trên Windows (`cmd.exe`):
  ```bat
  winget install GodotEngine.GodotEngine
  ```
  *(Hoặc tải bản giải nén tại https://godotengine.org/download/windows/)*

### B. Chạy Full Stack (lưu tài khoản, Xu, Tủ Đồ, Bảng Xếp Hạng & Dedicated Server — tùy chọn)
- **Docker Desktop** (bật WSL2 trên Windows):
  ```bat
  winget install Docker.DockerDesktop
  ```
  *(Không cần cài PostgreSQL, Redis hay Python riêng — Docker Compose tự dựng toàn bộ 5 container.)*

### C. Chạy lại script tạo/sửa asset trong `tools/` (không bắt buộc)
- **Python 3.10+** và `pip install pillow`.

---

## 2. Hướng dẫn tải & chạy nhanh

### Bước 1: Clone source code
```bat
git clone https://github.com/Minh3132004/badminton-game.git
cd badminton-game
```

### Bước 2: (Tùy chọn) Bật Backend + Database + Game Server
Mở **Docker Desktop**, sau đó chạy trong thư mục dự án:
```bat
docker compose up -d --build
```
Các dịch vụ sẽ chạy tại:
- **FastAPI Backend (Swagger Docs):** http://localhost:8001/docs
- **PostgreSQL 16:** `localhost:5434` (`badminton_db`)
- **Redis 7:** `localhost:6380`
- **Adminer (Quản lý DB):** http://localhost:8090
- **Dedicated Game Server (ENet UDP):** cổng `7778`

> **Lưu ý:** Nếu không bật Docker, game vẫn chơi đầy đủ `1v1`, `2v2`, `TẬP LUYỆN` ở chế độ offline fallback (chỉ không lưu điểm xếp hạng / mua đồ về DB).

### Bước 3: Chạy game
**Cách 1 — Chạy nhanh bằng script (khi đã cài Godot qua WinGet hoặc có `godot` trong `PATH`):**
```bat
play_pc.bat
```
*(Để xem trước chế độ cảm ứng Mobile: chạy `play_mobile.bat`.)*

**Cách 2 — Mở trực tiếp bằng Godot Editor (nếu tải Godot bản `.zip`):**
1. Mở Godot 4.8 -> bấm **Import** -> chọn file `project.godot` trong thư mục `badminton-game`.
2. Đợi Godot import tài nguyên (~5 giây cho lần đầu).
3. Bấm **F5** (Play) để vào game.

---

## 3. Điều khiển (Bản PC)

| Phím / Chuột | Chức năng |
|---|---|
| `W` `A` `S` `D` hoặc Phím mũi tên | Di chuyển 8 hướng trên sân |
| Di chuyển chuột | Đưa tâm ngắm trực tiếp lên nửa sân đối thủ |
| `Chuột trái` / `J` (dưới đất) | **Clear** — Phông cầu sâu / Giao cầu |
| `Chuột phải` / `K` (dưới đất) | **Drop** — Bỏ nhỏ sát lưới / Giao cầu ngắn |
| `Space` | **Nhảy** (chỉ nhảy, không tự đánh) |
| `Space` -> `Chuột trái` (trên không) | **Jump Smash** — Nhảy đập cầu cắm sân |
| `Space` -> `Chuột phải` (trên không) | **Jump Drop** — Nhảy giả đập chặt sát lưới |
| `R` | Giao lại pha bóng / đặt lại cầu tập |
| `⚙` (góc trên phải) | Mở **Cài Đặt Âm Thanh** (tăng/giảm Master, SFX, Khán giả) |
| `ESC` | Đóng bảng cài đặt / về sảnh chính |

---

## 4. Luật Cầu Lông Chuẩn BWF đã áp dụng

- **Tính điểm & Set:** Đánh tới **21 điểm**, hòa `20–20` phải dẫn cách **2 điểm**, hòa `29–29` chạm **30 điểm thắng luôn**; thi đấu **3 set thắng 2**.
- **Giao cầu chẵn/lẻ & Ô giao chéo:**
  - Điểm bên giao **chẵn** -> đứng **ô phải**, giao chéo sang ô phải đối thủ.
  - Điểm bên giao **lẻ** -> đứng **ô trái**, giao chéo sang ô trái đối thủ.
  - Ô giao cầu hợp lệ được **tô khung vàng trực tiếp trên mặt sân** khi chuẩn bị giao.
  - Giao ngắn dưới vạch `1.98m` -> `NGẮN!`, sai ô chéo -> `SAI Ô GIAO`, vượt vạch sau -> `OUT`.
- **Đánh Đơn (`1v1`):** *"Hẹp & Dài"* — chỉ tính biên dọc trong (2 dải biên ngoài được tô tối và tính `OUT`), tính hết vạch cuối sân.
- **Đánh Đôi (`2v2`):**
  - **Khi giao cầu:** *"Rộng & Ngắn"* — tính ra biên dọc ngoài nhưng **không vượt quá vạch giao cầu sau đánh đôi** (`OUT (ĐÔI)`).
  - **Khi đánh qua lại:** *"Rộng & Dài"* — tính toàn bộ sân.
  - **Đổi ô chuẩn BWF Law 11:** Chỉ khi bên đang giao ghi điểm thì 2 người bên giao mới đổi ô trái/phải và cùng người đó giao tiếp; mất quyền giao thì giữ nguyên vị trí, người đang đứng đúng ô chẵn/lẻ bên nhận lên giao. Chỉ người đứng chéo ô được đỡ quả giao cầu.

---

## 5. Cấu trúc thư mục

```text
badminton-game/
├── assets/                 # Models 3D (.glb), textures, shaders, fonts, âm thanh (.wav/.ogg)
├── backend/api/            # FastAPI + psycopg3 + Redis + JWT API + smoke tests
├── data/tuning/            # Thông số vật lý cầu & nhân vật (default_physics.tres)
├── docs/                   # Tài liệu kiến trúc hệ thống
├── infra/                  # Dockerfiles & PostgreSQL migrations (001_schema, 002_seed_catalogs)
├── src/
│   ├── app/                # AppRoot + Autoloads (AudioManager, GameBus, UserSettings)
│   ├── core/               # PlatformProfile (tách biệt PC / Mobile)
│   ├── data/               # BadmintonPhysics, MatchModeData (kích thước & luật BWF)
│   ├── gameplay/           # CourtArena, CrowdManager, PlayerUnit, Shuttlecock, SwingVFX, MatchController
│   ├── input/              # PCInputProvider, MobileInputProvider, BotInputProvider
│   ├── net/                # BackendClient (REST API)
│   ├── server/             # Dedicated ENet 60Hz game server
│   ├── sim/                # MatchRules (luật BWF), ShuttleSolver, InputFrame
│   ├── storage/            # CatalogDB, ProfileStore
│   ├── tests/              # Bộ test tự động (run_sim_tests.gd)
│   └── ui/                 # TitleScreen, LockerScreen, MatchHUD, SettingsModal
├── tools/                  # Script sinh asset 3D & âm thanh vợt
├── docker-compose.yml      # Full stack 5 containers
├── play_pc.bat             # Khởi chạy nhanh bản PC
├── play_mobile.bat         # Khởi chạy xem trước bản Mobile
└── project.godot           # Cấu hình Godot 4.8
```

---

## 6. Kiểm thử tự động (dành cho dev)

Chạy bộ test vật lý, luật BWF Đơn/Đôi và xác thực tài nguyên (headless):
```bat
"%LOCALAPPDATA%\Microsoft\WinGet\Links\godot_console.exe" --headless --path . -s "res://src/tests/run_sim_tests.gd"
```

Kiểm thử backend stack (khi Docker đang chạy):
```bat
python backend\api\tests\smoke_test.py
```
