# Tugas-Individu-RTL-Apsisdig
# `pin_lock_core` — Tugas Individu RTL-to-GDSII

Repository ini berisi implementasi **Digital Keypad PIN Lock Core** menggunakan SystemVerilog, verifikasi fungsional, dan perancangan sistem digital untuk implementasi FPGA dan ASIC menggunakan LibreLane.

## Struktur Repository

```text
.
├── key_debouncer.sv    # Sinkronisasi dan debounce tombol
├── pin_lock_core.sv    # Modul utama pengendali PIN
├── tb_pin_lock_core.sv # Testbench verifikasi fungsional
├── tick_gen.sv         # Pembangkit pulsa tick
└── README.md
```

## Ringkasan Isi File

### 1. `pin_lock_core.sv`
Modul utama dengan FSM 6 state (`S_IDLE`, `S_COLLECT`, `S_CHECK`, `S_UNLOCKED`, `S_LOCKOUT`, dan `S_SETPIN`). Mendukung PIN bawaan 1234, batas tiga kali kesalahan, lockout selama 30 detik, auto-relock, penggantian PIN, dan reset administrator.

### 2. `key_debouncer.sv`
Modul sinkronisasi dua flip-flop dan filter debounce untuk memastikan setiap penekanan tombol menghasilkan satu pulsa yang valid.

### 3. `tick_gen.sv`
Modul pembangkit pulsa tick setiap 1 ms pada frekuensi clock 50 MHz sebagai acuan waktu sistem.

### 4. `tb_pin_lock_core.sv`
Testbench self-checking untuk menguji fungsi verifikasi PIN, penguncian otomatis, lockout, penggantian PIN, dan reset sistem menggunakan data pengujian dari `tb/vectors.txt`.

## Cara Menjalankan Simulasi

Jalankan perintah berikut dari direktori utama repository menggunakan Icarus Verilog. Pastikan `tb/vectors.txt` sudah tersedia.

```bash
iverilog -g2012 -Wall -s tb_pin_lock_core \
-o sim_pin_lock_core \
tick_gen.sv key_debouncer.sv pin_lock_core.sv tb_pin_lock_core.sv

vvp sim_pin_lock_core
```

Untuk menampilkan waveform menggunakan GTKWave:

```bash
gtkwave tb/pin_lock_core.vcd
```

## Perangkat Lunak

- Icarus Verilog
- GTKWave
- Intel Quartus Prime Lite
- LibreLane
- KLayout
- SKY130A PDK
