# Speak Japanese from PicoRuby

This example puts two others together: [`examples/kana`](../kana/README.md), which turns Japanese text into its reading, and
[`examples/koyori`](../koyori/README.md), which turns the reading into speech, 24 kHz and 16 bits. No API key is needed, and
nothing goes over the network when the program runs.

## Start on a PC

You need Ruby, `git`, `clang` and a C and C++ compiler, on Linux or macOS.

1. Get PicoRuby and this repository, side by side.

   ```sh
   git clone --recursive --branch 4.1.0 https://github.com/picoruby/picoruby
   git clone https://github.com/minishibakobo/c-mrbgem
   ```

2. Write `speech.rb`, a build_config. The last line is the one that adds speech.

   ```ruby
   MRuby::Build.new do |conf|
     conf.toolchain
     conf.cc.defines.concat(%w[PICORB_PLATFORM_POSIX MRB_INT64 MRB_NO_BOXING MRB_UTF8_STRING])
     conf.picoruby(alloc_estalloc: false)
     conf.gembox "minimum"
     conf.gem core: "picoruby-bin-picoruby"
     conf.gem github: "minishibakobo/c-mrbgem", path: "examples/speech"
   end
   ```

3. Build. The first build fetches the libraries.

   ```sh
   cd picoruby
   MRUBY_CONFIG=$PWD/../speech.rb rake
   ```

4. Speak. Each text becomes a WAV file.

   ```sh
   mkdir out
   build/host/bin/picoruby ../c-mrbgem/examples/speech/prog.rb | ruby ../c-mrbgem/examples/speech/wav.rb out
   ```

   ```
   true
   speech 129920 12月24日、午後7時30分に東京駅で待ち合わせです。
   speech 38656 今日は良い天気です。
   unread おんどじょーしょーを検知しました。
   speech 57472 ピコルビーが日本語を話しました。
   ```

   `true` says that the dictionary is open. Play `out/1.wav`, `out/2.wav` and `out/3.wav`. The third text is not spoken:
   the dictionary lacks 検知.

To say something else, change the `say` lines at the end of `prog.rb`.

## In your own project

Add the same line to your project's build_config:

```ruby
conf.gem github: "minishibakobo/c-mrbgem", path: "examples/speech"
```

It brings `Kana` and `Koyori`. On mruby they are there when the VM starts; on mruby/c, `require "kana"` and
`require "koyori"` first, with `picoruby-require` in the build.

- The methods are in the READMEs of [`examples/kana`](../kana/README.md#use-it) and [`examples/koyori`](../koyori/README.md#use-it).
- Read with `Kana::SPOKEN | Kana::NUMBERS | Kana::KEEP_ASCII`, and take the reading in pieces with `Kana.chunk`, as `say` in
  `prog.rb` does: `Koyori.prepare` takes up to 64 phonemes.
- When `Kana.status` is not `Kana::OK`, a word was not read. Do not speak that text.

## On a board

**These gems make the samples and drive no speaker, and no real board has run them.** The ESP32-S3 emulated by QEMU has, and
its samples differ from the PC's by 4 of 32,767 at most.

1. Add the line to the board's build_config. For R2P2-ESP32 that is the one in its `picoruby-esp32` component. The machine
   that builds the firmware needs `clang` too.
2. Make room. The two gems add 910,400 bytes to the image, most of it the dictionary, and about 92 KB to static RAM. An
   ESP32 app larger than 2 MB needs a larger app partition with `storage` after it, and `LFS_FLASH_TARGET_OFFSET`
   defined as the new offset of `storage`, in `add_definitions` of the component's `CMakeLists.txt`: PicoRuby does not
   read it from the partition table, and a mismatch stops the boot with `Corrupted dir pair`.
3. Give the task that runs PicoRuby a larger stack, as the synthesis alone needs 16 KiB. For R2P2-ESP32, build with the
   environment variable `PICORB_TASK_STACK_SIZE=24576`, with which it ran in QEMU.
4. Write the way to the speaker. `Koyori.play` returns only when the whole piece is made, and the VM waits. For a program
   that does something else meanwhile, clone this repository, add `examples/speech` of the clone with `gemdir:`, and change
   its `examples/koyori/koyori_adapter.cpp`: run the synthesis on a task of its own and write the samples to I2S in
   `keep`, which gets them 128 at a time.

## What has been checked

- The PC's samples are those of the same C++ called without PicoRuby, byte for byte, in the two texts compared.
- Offline speech recognition gives back the three texts of `prog.rb` that the ESP32-S3 in QEMU spoke, but for
  punctuation.

## Terms

A firmware or a program that you give to others carries both libraries, the dictionary and the voice: see the terms of
[`examples/kana`](../kana/README.md#terms) and of [`examples/koyori`](../koyori/README.md#terms).
