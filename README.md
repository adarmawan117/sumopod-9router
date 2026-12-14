# Sumopod (Aria Router) + 9Router Proxy Helper

Panduan lengkap menghubungkan layanan token AI **Sumopod / Aria Router** (`https://router.ariaseta.com/v1`) ke **9Router Proxy** (`http://localhost:20128`) untuk dipakai di **Antigravity IDE (MITM Proxy)**, beserta script patch & rollback untuk mengatasi error JSON Schema `400 maxItems` pada `9Router v0.5.128`.

```text
Antigravity IDE  --->  9Router MITM Proxy (localhost:20128)  --->  Sumopod / Aria Router (router.ariaseta.com/v1)
```

---

## Isi Repository

| File | Fungsi |
| :--- | :--- |
| `9router-patch-sumopod.cmd` | Membuat backup `5330.js.bak` (jika belum ada), menerapkan patch `coerceToolSchemaNumbers` khusus untuk `openai-compatible-*` / `anthropic-compatible-*`, dan memverifikasi sintaks dengan `node --check`. |
| `9router-rollback-sumopod.cmd` | Mengembalikan `5330.js` ke kondisi asli dari `5330.js.bak` dan memverifikasi sintaks dengan `node --check`. |

> **Catatan Path Script:** Script `.cmd` menargetkan instalasi 9Router pada FlyEnv Windows (`%ProgramFiles%\FlyEnv-Data\env\node\node_modules\9router\app\.next-cli-build\server\chunks\5330.js`). Jika Anda memakai instalasi npm standar (`%APPDATA%\npm\node_modules\9router\...`), sesuaikan variabel `TARGET` dan `NODE_EXE` di dalam script.

---

## 1. Informasi Dasar API & Tes Awal (PowerShell)

Aria Router kompatibel dengan format **OpenAI** dan **Anthropic**:

- **Base URL (OpenAI-compatible):** `https://router.ariaseta.com/v1`
- **Header Autentikasi:** `Authorization: Bearer <API_KEY>`
- **Endpoint utama:** `GET /v1/models` dan `POST /v1/chat/completions`

Tes koneksi langsung via PowerShell untuk memastikan API key aktif dan paket token memotong kuota (`usage.cost = 0.0`) meskipun saldo USD `$0.00`:

```powershell
$API_KEY = "MASUKKAN_API_KEY_ANDA"
$headers = @{
    "Authorization" = "Bearer $API_KEY"
    "Content-Type"  = "application/json"
}

# 1. Cek daftar model DeepSeek yang tersedia
$models = Invoke-RestMethod -Uri "https://router.ariaseta.com/v1/models" -Headers $headers
$models.data | Where-Object { $_.id -like "*deepseek*" } | Select-Object id, context_length, supports_vision, supports_reasoning | Format-Table -AutoSize

# 2. Tes kirim chat singkat (pastikan usage.cost = 0.0)
$body = @{
    model    = "deepseek-v4.1-flash-1017"
    messages = @(@{ role = "user"; content = "Halo, balas singkat saja: tes berhasil." })
} | ConvertTo-Json -Depth 5

Invoke-RestMethod -Uri "https://router.ariaseta.com/v1/chat/completions" -Method Post -Headers $headers -Body $body | ConvertTo-Json -Depth 8
```

> **Keamanan:** Jangan pernah menuliskan atau meng-commit API key asli ke dalam file repository. Jika ingin menyimpan key untuk skrip lokal, gunakan Environment Variable Windows (mis. `SUMOPOD_API_KEY`).

---

## 2. Perbandingan Model DeepSeek di Aria Router

Semua 8 varian DeepSeek pada `GET /v1/models` mendukung `context_length: 1.000.000` dan `supports_reasoning: true`, dengan perbedaan berikut (diurutkan dari yang paling tinggi):

| Model ID | Kelas | Vision | Catatan |
| :--- | :--- | :---: | :--- |
| `deepseek-v4-pro` | Pro (Flagship) | Tidak | Paling pintar, tarif dasar ~6,6x–8,8x Flash. Umumnya **tidak termasuk** paket token Flash (berisiko `402` jika saldo USD `$0.00`). |
| `deepseek-v4.1-flash-1017` | V4.1 Flash | Ya | **Pilihan utama #1.** Generasi V4.1 lengkap (reasoning + vision), `input_cache_write` terendah (`$0.15/1M`). |
| `deepseek-flash` | V4.1 Flash (Alias) | Ya | Setara #1 (alias default Flash `deepseek`), terbukti `cost: 0.0` pada paket token. |
| `deepseek-v4.1-flash:fast` | V4.1 Flash (Fast) | Ya | Jalur prioritas cepat untuk V4.1 Flash (tarif dasar 2x reguler). |
| `deepseek-v4.1-flash:night` | V4.1 Flash (Night) | Tidak | `owned_by: sumopod`, teks/coding saja (tanpa vision). Dapat mengembalikan `502` di luar jam aktif. |
| `deepseek-v4-flash` | V4.0 Flash | Ya | Generasi sebelumnya (V4.0), satu tingkat di bawah seri V4.1 Flash. |

---

## 3. Menghubungkan ke 9Router Proxy

Buka dashboard lokal 9Router di `http://localhost:20128/dashboard/providers`.

### A. Buat Node Provider Baru

1. Klik **`+ Add OpenAI Compatible`** *(pilih ini daripada Anthropic Compatible, karena validator Anthropic di 9Router menempelkan `/v1/messages` yang berisiko menggandakan `/v1`)*.
2. Isi form:
   - **Name:** `Sumopod DeepSeek` *(bebas)*
   - **Prefix:** `sumopod` *(menentukan awalan model: `sumopod/<model-id>`)*
   - **API Type:** `Chat Completions` *(bukan `Responses API`)*
   - **Base URL:** `https://router.ariaseta.com/v1`
   - **API Key (for Check):** masukkan API key untuk pengetesan awal
   - **Model ID (optional):** `deepseek-v4.1-flash-1017` atau kosongkan
3. Klik **Check** sampai muncul badge **Valid**, lalu klik **Create**.

> **Penting:** Kolom `API Key (for Check)` pada modal awal **tidak disimpan**. API key wajib dimasukkan lagi pada langkah B di bawah.

### B. Simpan API Key & Daftarkan Model Manual

1. Klik kartu provider **Sumopod DeepSeek** yang baru dibuat.
2. Klik **`Add API Key`** di kanan atas, lalu isi:
   - **Name:** mis. `Key 1`
   - **API Key:** masukkan API key `sk-...` Anda
   - **Default Model:** `deepseek-v4.1-flash-1017` *(wajib diisi agar tombol simpan aktif)*
3. Tambahkan model secara **manual** (ketik nama model di kolom **Model ID** lalu klik **Add**), misalnya `deepseek-v4.1-flash-1017` dan `deepseek-flash`.
   - **Jangan klik `Import from /models`** karena akan mengimpor 50+ model berbayar USD (GPT, Claude, Gemini, dll.) yang bukan bagian dari paket token Anda.
4. Klik ikon **Test** (tabung reaksi) di samping model dan pastikan berubah hijau.

---

## 4. Setup Combo & MITM Proxy Antigravity

1. **Combo (`http://localhost:20128/dashboard/combos`):**
   - Buat/edit combo (mis. `deepseek-sumopod`) dengan strategi `Fallback`.
   - Isi modelnya dengan **`sumopod/deepseek-v4.1-flash-1017`** (dan opsional `sumopod/deepseek-flash` sebagai cadangan).
   - Pastikan tidak tertinggal placeholder `sumopod/model-id` (memicu error `404: model 'model-id' not found`).
2. **MITM Proxy (`http://localhost:20128/dashboard/mitm`):**
   - Aktifkan MITM Proxy dan pastikan DNS `antigravity` aktif.
   - Petakan tier Antigravity yang akan dipakai (mis. **Gemini 4 Hydrogen (Low)**) ke `deepseek-sumopod` atau langsung `sumopod/deepseek-v4.1-flash-1017`.
3. Di **Antigravity IDE**, pilih tier model yang sama saat mengirim chat.

---

## 5. Patch `400 maxItems` & Cara Pakai Script CMD

### Penyebab Error
Secara bawaan di **9Router v0.5.128**, request dari Antigravity mengirim keyword batas JSON Schema pada tool `update_steps` (`tools[5].properties.steps.maxItems`) sebagai string `"12"`, bukan angka `12`. Upstream Aria Router / LiteLLM menolaknya dengan:

```text
HTTP 400: JSON Schema keyword at 'properties/steps/maxItems' is not accepted by the model.
```

Modul `74379` di `chunks/5330.js` milik 9Router sebenarnya sudah memiliki fungsi `h(c.tools)` (`coerceToolSchemaNumbers`), tetapi baru diaktifkan untuk `provider: "nvidia"`. Patch ini mengaktifkan fungsi yang sama **khusus** untuk `openai-compatible-*` dan `anthropic-compatible-*`, sehingga provider bawaan lain (`antigravity`, `claude`, `codex`, dll.) tidak ikut berubah.

### Cara Menjalankan

1. **Double-klik** `9router-patch-sumopod.cmd`.
2. Pastikan muncul pesan **`[SUKSES] Patch aktif dan lolos verifikasi sintaks.`** lalu tutup jendela CMD.
3. **Restart `9router`** (`Ctrl + C` di terminal `9router`, lalu jalankan ulang `9router` dan pastikan MITM Proxy menyala kembali).
4. Jika suatu saat ingin membatalkan patch, **double-klik** `9router-rollback-sumopod.cmd` lalu restart `9router`.

---

## 6. Troubleshooting & Pemeliharaan

- **Setelah `npm update -g 9router`:**
  Update npm akan menimpa file di `node_modules\9router`. Jika error `400 maxItems` muncul kembali, double-klik ulang `9router-patch-sumopod.cmd` lalu restart `9router` (jika nama file chunk `5330.js` berubah di versi baru, periksa folder `app\.next-cli-build\server\chunks\` untuk modul `coerceToolSchemaNumbers`).
- **Console Log spam `MITM server is already running`:**
  Klik **Stop** di halaman MITM Proxy, matikan `9router` di terminal (`Ctrl + C`), jalankan ulang `9router`, lalu nyalakan kembali MITM Proxy.
- **Error `402 Out of credits`:**
  Model di luar cakupan paket token 100jt (misalnya `deepseek-v4-pro` atau model non-DeepSeek saat saldo USD `$0.00`).
- **Error `502` pada `deepseek-v4.1-flash:night`:**
  Model tidak aktif di jam tersebut; gunakan `deepseek-v4.1-flash-1017` atau `deepseek-flash`.
- **Menghapus Environment Variable `SUMOPOD_API_KEY` (opsional):**
  ```powershell
  [Environment]::SetEnvironmentVariable("SUMOPOD_API_KEY", $null, "User")
  # Atau jika diset di Machine (jalankan PowerShell sebagai Administrator):
  # [Environment]::SetEnvironmentVariable("SUMOPOD_API_KEY", $null, "Machine")
  ```
