# Prompt Antigravity CLI (`agy`) — Implementasi Chapter 3 Homebound

Jalankan prompt di bawah secara berurutan dari **Fase 1** sampai **Fase 5** di workspace `/home/chenlian/Projects/game/GAME/homebound` saat Editor Godot 4.7.1 + plugin `godot-mcp-toolkit` sedang terbuka. Setiap prompt sudah menyertakan guard **Map Freeze** dan langkah verifikasi otomatis.

---

## Prompt Fase 1 — Infrastruktur Scene, NavMesh & `Chapter3PuzzleManager`

```text
Konteks proyek: Homebound (Godot 4.7.1, Forward Plus, Jolt Physics) di /home/chenlian/Projects/game/GAME/homebound. Kita mulai implementasi res://scenes/levels/chapter_3.tscn menggunakan Godot MCP.

ATURAN WAJIB (MAP FREEZE):
- DILARANG menggeser, memutar, men-scale, atau menghapus node/mesh/prop map existing di chapter_3.tscn (termasuk key, key2, key3, key4, key5, pintu lantai 1/2/3, 7 pintu koridor Lt 3, wardrobe2, loker, meja, kabinet, vas, lampu, dan dinding).
- Hanya buat/edit skrip di res://scripts/ dan tambahkan node teknis non-destruktif (Node, Area3D, Marker3D, NavigationRegion3D, AudioStreamPlayer3D, Camera3D, CanvasLayer).

TUGAS FASE 1:
1. Inspeksi tree res://scenes/levels/chapter_3.tscn via Godot MCP dan catat path eksak untuk:
   - Player / MC, CinematicCameraRig, WorldManager (pasang jika belum ada, samakan pola chapter_2.tscn)
   - Node kunci: key, key2, key3, key4, key5
   - Pintu keluar awal, pintu partisi koridor (puzzle non-kunci), trio pintu (pintu lantai 1, pintu lantai 2, pintu lantai 3), dan 7 pintu berdiri di koridor Lt 3
   - Loker sembunyi (wardrobe2 dan deretan loker koridor)
2. Buat res://scripts/core/chapter3_puzzle_manager.gd sebagai koordinator state Chapter 3:
   - Signal: initial_door_unlocked, knock_puzzle_completed, trap_door_triggered(door_id), main_key_obtained, falling_doors_triggered, chase_started, chapter_completed.
   - Simpan state: active_carried_key (maksimal 1 kunci), initial_door_open, knock_puzzle_solved, main_key_picked, falling_doors_done, chase_active.
   - Metode get_save_state() dan restore_state(data) yang siap dipakai SaveSystem di Fase 5.
3. Tambahkan NavigationRegion3D di chapter_3.tscn dengan NavigationMesh (cell_size = 0.16, cell_height = 0.15 agar sama persis dengan project.godot dan bebas warning navmesh) mencakup Lantai 1, tangga, hingga koridor Lantai 3.
4. Tambahkan Marker3D:
   - SoftResetSpawnMarker di depan ruang 3 pintu (pintu lantai 1/2/3)
   - EraserSpawnMarker di salah satu pintu koridor Lantai 3 (untuk cutscene spawn Fase 4)

VERIFIKASI:
- Jalankan script_check pada chapter3_puzzle_manager.gd (0 error).
- Simpan scene dengan editor_save_scene.
- Jalankan uji headless: godot --headless --quit-after 30 res://scenes/levels/chapter_3.tscn dan pastikan bersih tanpa error.
- Laporkan daftar path eksak node kunci, pintu, dan loker yang ditemukan.
```

---

## Prompt Fase 2 — Sistem `FloatingKey` (Orbit Ala Genshin, Skala Kecil `0.4x`, Max 1 Kunci)

```text
Lanjutkan implementasi res://scenes/levels/chapter_3.tscn di /home/chenlian/Projects/game/GAME/homebound.

ATURAN WAJIB (MAP FREEZE):
- Jangan ubah transform asal node map/prop di chapter_3.tscn secara permanen di editor. Perubahan posisi/skala kunci saat mengambang hanya terjadi saat runtime lewat script, dan kunci harus bisa kembali ke home_global_transform saat di-swap atau di-reset.

TUGAS FASE 2:
1. Baca res://scripts/gameplay/floating_relic.gd (dari Chapter 2) untuk meniru mekanik orbit item mengambang di belakang bahu MC (RelicFloatAnchor / bobbing halus ala Genshin Impact).
2. Buat res://scripts/gameplay/floating_key.gd (extend Node3D) dengan fitur:
   - @export var key_id: String = "" (isi: "key_start" untuk key3, "key_left_trap" untuk key di meja, "key_right_trap" untuk key4 di loker, "key_true_center" untuk key5 di Lt 3, dan "key_main_exit" untuk Main Key)
   - @export var float_scale_multiplier: float = 0.4 (memperkecil ukuran kunci saat mengambang mengikuti player agar proporsional)
   - @export var glow_color: Color = Color(0.92, 0.78, 0.45) (tambahkan OmniLight3D kecil / rim subtle saat runtime agar mudah terlihat)
   - Simpan _home_transform dan _home_scale di _ready().
   - Interaksi tombol [E] (interact) via Area3D child:
     * Pemain hanya bisa membawa MAKSIMAL 1 kunci dalam satu waktu (dicek lewat Chapter3PuzzleManager.active_carried_key).
     * Jika pemain sudah membawa kunci lain lalu menekan [E] di kunci baru, lakukan AUTO-SWAP: kunci lama langsung dilepas dan melayang mulus (Tween 0.35s) kembali ke _home_transform & _home_scale aslinya, lalu kunci baru langsung mengorbit di bahu MC dengan skala _home_scale * float_scale_multiplier.
   - Metode consume_key() (saat dipakai membuka pintu yang cocok) dan return_to_home(immediate: bool = false) (untuk Soft-Reset).
3. Pasang floating_key.gd (dan Area3D interaksi non-destruktif) ke node key3, key, key4, key5, serta Main Key di chapter_3.tscn.
4. Hubungkan pintu awal (jalan keluar yang dikunci di awal) dan pintu akses awal yang dibuka oleh key3 menggunakan static_door.gd atau wrapper kecil agar pintu keluar utama terkunci sampai pemain membawa "key_main_exit".

VERIFIKASI:
- Jalankan script_check pada floating_key.gd dan chapter3_puzzle_manager.gd.
- Simpan scene dengan editor_save_scene.
- Jalankan playtest singkat via Godot MCP / headless check untuk memastikan tidak ada error runtime, ukuran kunci saat mengambang mengecil rapi, dan auto-swap 1 kunci berjalan mulus.
```

---

## Prompt Fase 3 — Puzzle Pintu Non-Kunci ("Ketukan Balasan") & Trio Pintu Jebakan + Soft-Reset

```text
Lanjutkan implementasi res://scenes/levels/chapter_3.tscn di /home/chenlian/Projects/game/GAME/homebound.

ATURAN WAJIB (MAP FREEZE):
- Jangan mengubah transform permanen mesh pintu/dinding/prop di chapter_3.tscn. Animasi getar pintu dan buka engsel dilakukan saat runtime via pivot/Tween, lalu kembali rapi saat reset.

TUGAS FASE 3:
1. Puzzle Pintu Non-Kunci bertema Pintu — "Ketukan Balasan" (res://scripts/gameplay/knock_door_puzzle.gd):
   - Pasang pada pintu putih di dinding partisi koridor (yang diapit loker dan vas bunga).
   - Mekanik berbasis WorldManager ([T] Remembered vs Forgotten):
     * Saat pemain berada di dekat pintu di dimensi FORGOTTEN, sistem memutar pola ketukan dari balik pintu (Ronde 1: 3 ketukan [TOK-TOK ... TOK], Ronde 2: 4 ketukan [TOK ... TOK-TOK ... TOK]) disertai getaran halus daun pintu (Tween rotasi ±1.5 deg) dan kedipan cahaya tipis di celah bawah pintu agar tetap terbaca tanpa audio keras.
     * Pemain berpindah ke dimensi REMEMBERED ([T]) lalu menekan [E] untuk mengetuk balik sesuai jumlah ketukan ronde aktif (dengan toleransi jeda nyaman 1.6 detik setelah ketukan terakhir untuk evaluasi).
     * Jika salah: pintu bergetar keras, SFX geraman/benturan rendah, lampu koridor meredup 0.5s, lalu ronde mengulang (tidak membunuh pemain).
     * Jika 2 ronde selesai: bunyi gerendel terbuka, pintu mengayun terbuka permanen, dan emit Chapter3PuzzleManager.knock_puzzle_completed.
2. Trio Pintu Jebakan vs Pintu Benar (res://scripts/gameplay/trap_door_trio.gd):
   - Hubungkan ke 3 pintu sejajar (pintu lantai 1, pintu lantai 2, pintu lantai 3):
     * Pintu Kiri -> dibuka oleh "key_left_trap" (key di meja) -> ZONK / JEBAKAN.
     * Pintu Kanan -> dibuka oleh "key_right_trap" (key4 di loker) -> ZONK / JEBAKAN.
     * Pintu Tengah -> dibuka oleh "key_true_center" (key5 di Lt 3) -> BENAR, membuka akses ke Main Key ("key_main_exit").
   - Petunjuk Dimensi [T] agar adil (bukan tebak-tebakan buta):
     * Di dimensi REMEMBERED, ketiga pintu tampak identik dan tenang.
     * Di dimensi FORGOTTEN, 2 pintu zonk memancarkan efek bahaya halus (kabut gelap / SpotLight dingin berkedip / SFX napas berat & garukan pelan dari dalam), sedangkan pintu tengah memancarkan celah cahaya amber redup yang tenang.
   - Mekanik Jumpscare & Soft-Reset jika membuka pintu ZONK:
     * Kunci input MC, putar jumpscare 3D camera shake + kemunculan singkat The Eraser / siluet dari balik pintu + efek Consciousness Blackout (2.2s, ikuti pola Chapter 2).
     * Teleport MC kembali ke SoftResetSpawnMarker.
     * SOFT-RESET: tutup dan kunci kembali HANYA 3 pintu sejajar ini, serta kembalikan kunci yang dibawa (return_to_home(true)). JANGAN me-reset pintu pembuka awal (key3) maupun puzzle Ketukan Balasan jika sudah selesai.

VERIFIKASI:
- Jalankan script_check pada knock_door_puzzle.gd, trap_door_trio.gd, dan chapter3_puzzle_manager.gd.
- Simpan scene via editor_save_scene dan uji headless tanpa error.
```

---

## Prompt Fase 4 — 7 Pintu Jatuh "Jedem-Jedem-Jedem" Lt 3, Cutscene Spawn Monster, Chase & Loker

```text
Lanjutkan implementasi res://scenes/levels/chapter_3.tscn di /home/chenlian/Projects/game/GAME/homebound.

ATURAN WAJIB (MAP FREEZE):
- Jangan mengubah posisi akhir 7 pintu di koridor Lantai 3 ataupun posisi loker (wardrobe2) di file .tscn. Penyembunyian awal 7 pintu di langit-langit WAJIB dilakukan saat runtime di _ready().

TUGAS FASE 4:
1. Rangkaian 7 Pintu Jatuh "Jedem-Jedem-Jedem" (res://scripts/gameplay/falling_doors_sequence.gd):
   - Di _ready(), simpan global_position akhir setiap 7 pintu di koridor Lt 3, nonaktifkan collision sementara, set visible = false, dan naikkan posisi y sebesar +9.5 meter.
   - Trigger otomatis saat pemain mengambil key5 di kabinet Lt 3 (atau melewati Area3D trigger tepat di koridor Lt 3 saat perjalanan balik):
     * Kedipkan lampu koridor 0.35s.
     * Jatuhkan 7 pintu satu per satu secara beruntun (delay 0.22s antar pintu, durasi jatuh 0.28s memakai Tween TRANS_QUAD + EASE_IN).
     * Tiap kali satu pintu mendarat di posisi aslinya: aktifkan kembali collision-nya, picu camera shake seluruh bangunan pada CinematicCameraRig (trauma 0.55–0.7), tampilkan semburan partikel debu lantai singkat, dan mainkan SFX dentuman berat (pitch sedikit bervariasi agar tidak monoton).
2. Cutscene Spawn The Eraser & Fase Chase:
   - Reuse langsung AI monster Chapter 2 (res://scripts/ai/the_eraser_ai.gd dan aset res://assets/characters/enemies/slender_figure.glb) di chapter_3.tscn (awalnya inactive/hidden di EraserSpawnMarker).
   - Begitu pemain mengambil Main Key ("key_main_exit"):
     * Kunci input MC selama ~1.8s dan arahkan kamera cutscene ke salah satu pintu koridor yang baru jatuh.
     * Daun pintu bergetar lalu terbanting terbuka lebar, The Eraser melangkah keluar, lalu kamera kembali ke MC dan The Eraser langsung masuk state CHASE.
     * Pastikan chase camera shake berbasis jarak di cinematic_camera_rig.gd aktif seperti Chapter 2.
3. Hiding di Loker (Reuse Chapter 2):
   - Pasang res://scripts/gameplay/closet_hide_spot.gd (dengan Area3D + Marker3D non-destruktif) pada wardrobe2 dan minimal 2 loker strategis lain sepanjang jalur turun dari Lt 3 ke Lt 1.
   - Verifikasi bahwa saat MC masuk loker ([E]), The Eraser beralih dari CHASE ke SEARCH/PATROL dan menjauh sehingga pemain punya jendela aman untuk kabur membawa Main Key ke pintu keluar Lantai 1.

VERIFIKASI:
- Jalankan script_check pada falling_doors_sequence.gd dan seluruh script yang disentuh.
- Simpan scene via editor_save_scene.
- Lakukan playtest runtime via MCP (game_start, runtime_screenshot, debugger_get_log, game_stop) untuk mengecek animasi jatuh 7 pintu, cutscene spawn monster, dan fungsi masuk/keluar loker tanpa error debugger.
```

---

## Prompt Fase 5 — Integrasi `QuestGuide`, `SaveSystem`, `DoorPortal` & Verifikasi Akhir

```text
Selesaikan integrasi sistem global untuk res://scenes/levels/chapter_3.tscn di /home/chenlian/Projects/game/GAME/homebound.

ATURAN WAJIB:
- Pertahankan Map Freeze di chapter_3.tscn.
- Jangan merusak progres, autosave, atau objektif Chapter 1 dan Chapter 2 yang sudah stabil.

TUGAS FASE 5:
1. Quest Guide & Hint Objective (res://quest_guide.gd dan res://ui/ui_manager.gd):
   - Tambahkan bab baru "BAB III / DOORS" dengan 5 objektif yang sinkron dengan sinyal Chapter3PuzzleManager:
     1) "Temukan kunci awal (key3) untuk membuka akses ruangan"
     2) "Pecahkan misteri ketukan pintu koridor ([T] dengar & [E] ketuk balik)"
     3) "Cari kunci yang tepat untuk 3 pintu sejajar (periksa petunjuk dengan [T])"
     4) "Ambil Main Key & selamatkan diri dari The Eraser (sembunyi di loker [E])"
     5) "Buka pintu keluar utama dengan Main Key"
   - Pastikan tidak ada teks tutorial 3D melayang yang mengotori viewport; semua panduan kontrol cukup di Quest Guide.
2. Autosave System (res://scripts/core/save_system.gd & res://ui/ui_manager.gd):
   - Tambahkan serialisasi state Chapter 3 (posisi MC, dimensi [T], initial_door_open, knock_puzzle_solved, active_carried_key, falling_doors_done, main_key_picked).
   - Pastikan guard is_safe_to_autosave memblokir autosave saat The Eraser dalam state CHASE/ATTACK/CUTSCENE, saat jumpscare pintu zonk berlangsung, atau saat transisi DoorPortal.
   - Uji tombol CONTINUE dari main_menu.tscn agar bisa langsung memuat progres Chapter 3.
3. Transisi Pintu Keluar & Akhir Chapter:
   - Hubungkan pintu keluar awal di Lantai 1 dengan res://scripts/door_portal.gd (terkunci sampai player membawa "key_main_exit", lalu saat dibuka memicu efek cahaya putih portal & transisi ke main_menu.tscn atau credits sesuai konfigurasi akhir).
   - Pastikan transisi dari ujung chapter_2.tscn (DoorPortal) sekarang mengarah ke res://scenes/levels/chapter_3.tscn.

VERIFIKASI AKHIR:
- Jalankan script_check pada seluruh skrip baru dan yang dimodifikasi (0 error, 0 warning kritis).
- Simpan semua scene yang diubah via editor_save_scene.
- Jalankan headless test untuk chapter_2.tscn dan chapter_3.tscn serta uji round-trip SaveSystem.
- Catat ringkasan perubahan ke bagian Log Sesi Harian di context.md jika diminta.
```
