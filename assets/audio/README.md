# Assets/Audio — Sound Game

Kumpulan MP3 untuk prototype **2D Horror / Puzzle / Adventure** (10–15 menit) sesuai GDD: seorang anak terbangun di rumah dan lingkungan masa kecilnya, dua kondisi dunia (Remembered / Forgotten), **The Eraser**, dan **3 Memory Fragment: Toy, Clock, Door**.

**152 file MP3.** Semua sudah berbentuk MP3 dan siap dimasukkan ke engine.

## Struktur folder

| Folder | Isi | Jumlah |
| --- | --- | --- |
| `01_musik_ambience/` | BGM Remembered & Forgotten (music box), ambience void, title screen, bisikan dunia | 13 |
| `02_ambience/` | Interior rumah (room tone, lantai kayu, perapian) + luar rumah (jangkrik, angin, hutan) | 16 |
| `03_memory_shift/` | Transisi ke Forgotten & kembali, denyut, gagal pindah | 14 |
| `04_fragment/` | Pickup umum + memori **Toy / Clock / Door** + puzzle solved | 22 |
| `05_eraser/` | Kehadiran, muncul, gerakan, menghapus, kejar, tertangkap, lolos, **exposure** | 25 |
| `06_pemain_stealth/` | Langkah kaki, napas, heartbeat, jatuh | 17 |
| `07_interaksi_puzzle/` | Pintu, kayu, logam, gear, objek muncul/hilang, ambil barang | 18 |
| `08_ui_menu/` | Klik, notifikasi, win/lose, game over, level complete | 21 |
| `09_ending/` | Morning birds, hutan, laut | 6 |

Nama file memakai pola `kategori_detail_variasi.mp3` supaya mudah dicari di engine.

## Peta GDD → file

Tiap bagian rancangan game dipetakan ke file yang sudah tersedia. Kolom terakhir adalah yang dipakai engine.

| Bagian GDD | Kebutuhan audio | File |
| --- | --- | --- |
| Premis: rumah & lingkungan masa kecil | Room tone interior (latar utama) | `02_ambience/rumah_room_tone_loop.mp3` |
| Premis: benda familiar tapi bentuk/posisinya salah | objek berubah | `07_interaksi_puzzle/objek_muncul_sparkle.mp3`, `07_interaksi_puzzle/objek_hilang_glitch.mp3` |
| Premis: "sesuatu terus menghapus bagian dunia" | goresan menghapus | `05_eraser/eraser_erase_glitch_static.mp3`, `eraser_erase_paper_*.mp3` |
| **Remembered Reality** — struktur utuh, benda familiar | BGM hangat + langkah kayu | `01_musik_ambience/bgm_remembered_musicbox_*.mp3`, `06_pemain_stealth/langkah_kayu_creak.mp3` |
| **Forgotten Reality** — objek hilang, struktur berubah | BGM rusak + ruang dingin | `01_musik_ambience/bgm_forgotten_musicbox_*.mp3`, `02_ambience/rumah_room_tone_dark.mp3`, `01_musik_ambience/ambience_void_*.mp3` |
| Contoh GDD: Remembered punya pintu tanpa tangga / Forgotten punya tangga tanpa pintu | bunyi pintu & lantai saat struktur berubah | `07_interaksi_puzzle/pintu_*.mp3`, `02_ambience/rumah_lantai_kayu_creak.mp3` |
| "Dunia berubah berdasarkan ingatan yang didapat" | fragment tersimpan → dunia bergeser | `04_fragment/fragment_solved_chime.mp3` lalu `03_memory_shift/shift_ke_*.mp3` |
| **Memory Shift** | transisi dua arah | `03_memory_shift/shift_ke_forgotten_*.mp3` (masuk), `03_memory_shift/shift_ke_remembered_*.mp3` (keluar) |
| Denyut saat berpindah | tension sesaat | `03_memory_shift/shift_denyut_*.mp3` |
| Gagal pindah dunia | penolakan | `03_memory_shift/shift_gagal_*.mp3` |
| **Memory Fragment** — diambil | pickup umum | `04_fragment/fragment_pickup_*.mp3` |
| Fragment **Toy** — ingatan masa kecil | mainan, music box, mekanisme | `04_fragment/fragment_toy_music_box_lullaby.mp3`, `fragment_toy_winding_up.mp3`, `fragment_toy_drums_bell.mp3`, `fragment_toy_fairy_arcade_sparkle.mp3` |
| Fragment **Clock** — ingatan tentang waktu | tik-tok, lonceng | `04_fragment/fragment_clock_tick_tock.mp3`, `fragment_clock_chime_antik.mp3`, `fragment_clock_pendulum.mp3` |
| Fragment **Door** — ingatan tentang rumah | ketukan, kriet | `04_fragment/fragment_door_knock.mp3`, `fragment_door_creaky_open.mp3`, `fragment_door_scary_open.mp3` |
| Eraser **tidak berbicara** | tidak ada file vokal di `05_eraser/` | bisikan manusia dipindah ke `01_musik_ambience/ambience_dunia_bisikan.mp3` sebagai suara **dunia**, bukan Eraser |
| Eraser **muncul di area tertentu** | tanda kehadiran (belum terlihat) | `05_eraser/eraser_hadir_drone_terror.mp3`, `eraser_hadir_organ_panjang.mp3`, `eraser_presence_*.mp3` |
| Eraser terlihat | sting muncul | `05_eraser/eraser_appear_*.mp3` |
| Eraser bergerak | langkah berat / gesekan | `05_eraser/eraser_move_*.mp3` |
| **"Ancaman ketika pemain terlalu lama di area terbuka"** | eskalasi 3 tahap | `05_eraser/eraser_expose_suspense_ambience.mp3` → `eraser_expose_swell.mp3` → `eraser_expose_riser.mp3` / `eraser_expose_glitch_hit.mp3` |
| Eraser mengejar | musik kejar | `05_eraser/eraser_chase_haunted_orchestra.mp3` |
| Tertangkap / lolos | akhir encounter | `05_eraser/eraser_caught_broken_signal.mp3`, `eraser_safe_scared_breathing.mp3` |
| **Stealth** | langkah per permukaan, napas, detak | `06_pemain_stealth/*` |
| **Eksplorasi** | pintu, kayu, logam, gear | `07_interaksi_puzzle/*` |
| UI / menu / game over | klik, notifikasi, win/lose | `08_ui_menu/*` |
| "Kembali pulang ke dunia sebenarnya" | penutup | `09_ending/ending_morning_birds.mp3` |

## Aturan audio per mekanik GDD

**1. Kehadiran Eraser = perubahan suara lingkungan.**
GDD menyebut kehadirannya *ditandai perubahan suara dan lingkungan*. Implementasinya bukan sekadar menambah suara baru, tapi mengubah mixer:

| Kondisi | BGM dunia | Layer tambahan |
| --- | --- | --- |
| Normal | volume penuh, low-pass mati | room tone saja |
| Eraser di area (belum terlihat) | low-pass 800 Hz + turun 3 dB | `eraser_hadir_drone_terror` (loop, -18 dB) |
| Terlalu lama di area terbuka | BGM turun 9 dB, low-pass 400 Hz | `eraser_expose_*` bertahap + `06_pemain_stealth/heartbeat_slow` |
| Kejar | BGM mati | `eraser_chase_haunted_orchestra` |

Efek "dunia kehilangan suaranya" inilah yang membuat pemain merasa Eraser sedang menghapus, bukan cuma lewat.

**2. Arah transisi tidak boleh tertukar.**
Masuk ke Forgotten = `shift_ke_forgotten_*` (sweep/impact, terpotong). Keluar ke Remembered = `shift_ke_remembered_*` (sparkle/chime yang tumbuh). Selalu pasang berurutan dalam satu event supaya pemain bisa membedakan arah.

**3. Tiga fragment harus bisa dibedakan tanpa melihat UI.**
Toy = music box + mekanisme mainan. Clock = tik-tok + lonceng. Door = ketukan/kriet kayu. Ketiganya sudah punya keluarga nada masing-masing, dan tetap konsisten saat dipakai di dua dunia.

**4. Exposure bertahap, bukan loop tunggal.**
`eraser_expose_suspense_ambience` diputar loop sejak pemain masuk area terbuka (volume 0 → naik perlahan). Setelah ±8 detik, `eraser_expose_swell` sekali. Setelah ±15 detik, `eraser_expose_riser` + heartbeat. Kalau pemain masuk ke tempat tertutup, semuanya fade-out 0,5 detik.

## Pasangan dua dunia yang sudah disiapkan

| Remembered | Forgotten |
| --- | --- |
| `bgm_remembered_musicbox_cute.mp3` | `bgm_forgotten_musicbox_spooky.mp3` |
| `bgm_remembered_musicbox_happy.mp3` | `bgm_forgotten_musicbox_sad.mp3` |
| `bgm_remembered_musicbox_bedtime.mp3` | `ambience_void_dark.mp3` |
| `02_ambience/rumah_room_tone_loop.mp3` | `02_ambience/rumah_room_tone_dark.mp3` |
| `02_ambience/luar_summer_crickets.mp3` | `02_ambience/luar_graveyard_wind.mp3` |
| `shift_ke_remembered_fairy_sparkle.mp3` | `shift_ke_forgotten_sweep_darkness.mp3` |

Music box-nya berasal dari satu set yang sama (empat track, satu pembuat), jadi melodinya terasa satu keluarga — persis yang dibutuhkan agar pemain merasa "ini dunia yang sama, tapi sudah dirusak". Room tone pun sekarang berpasangan: versi terang untuk rumah yang diingat, versi gelap untuk rumah yang terlupakan.

## Lisensi

- **OpenGameArt.org** (12 file): CC0, kecuali 2 file **CC-BY 3.0** yang wajib dikreditkan — `bgm_remembered_musicbox_bedtime.mp3` dan `title_screen_horror_ambient.mp3`.
- **Mixkit** (140 file): Mixkit License — boleh komersial, tanpa wajib kredit.

Detail per file ada di [`CREDITS.md`](CREDITS.md), termasuk teks kredit siap tempel.

## Yang belum ada di folder ini

| Situs | Alasan | Yang masih kurang |
| --- | --- | --- |
| **Freesound.org** | Wajib login (OAuth), tidak bisa diakses tanpa akunmu | Goresan pensil penghapus asli ("Pencil Eraser"), music box tua rekaman asli, door creak rumah 1830-an |
| **Pixabay** | Memblokir permintaan otomatis (HTTP 403) | Whoosh reverse, drone gelap Pixabay |
| **Kenney.nl** | Link ZIP menolak hotlink (HTTP 403) | Paket UI Audio / Interface Sounds / Impact Sounds |

Room tone rumah yang tadinya kosong **sudah terisi** dari Mixkit. Untuk tiga situs di atas, buka dokumen **"Daftar Sound Game — Link, Pembuat & Lisensi"**: link halaman Freesound/Pixabay/Kenney untuk kebutuhan tersebut ada di sana, tinggal download manual setelah login, lalu simpan dengan pola nama yang sama.

## Catatan pemakaian di engine

1. **Loop** — ambience OpenGameArt (Dark Ambience Loop, Ambience Pack 1) dan room tone Mixkit dibuat untuk loop mulus. Set `loop = true`.
2. **Normalisasi** — volume antar file belum diseragamkan. Set SFX sekitar -16 LUFS dan ambience -20 LUFS.
3. **Langkah kaki** — `langkah_*` masih rekaman utuh. Potong jadi 4–6 langkah tunggal, acak pitch ±5% dan volume ±10%.
4. **Versi Forgotten** — untuk langkah kaki, ambil file Remembered lalu turunkan pitch 3–5 semitone + reverb besar (decay 2–3 detik) + potong frekuensi tinggi.
5. **Duplikat disengaja** — `04_fragment/fragment_door_knock.mp3` adalah salinan `07_interaksi_puzzle/pintu_knock.mp3`, supaya memori Door punya bunyi sendiri tanpa mengubah file puzzle.
6. **Bitrate** — semua 128 kbps. Cukup untuk prototype; kalau nanti mau rilis, ganti track musik dengan versi OGG 256 kbps dari halaman OpenGameArt yang sama.
