# Speak Japanese from PicoRuby

This example adds two libraries to PicoRuby: [kana-c-mini](https://github.com/kyoro/kana-c-mini),  which turns Japanese text
into its reading, and [Koyori-TTS Nano](https://github.com/yossy79/Koyori-TTS-Nano), which turns the reading into speech, 24 kHz
and 16 bits. No API key is needed, and nothing goes over the network when the program runs.

## Start on a PC

You need Ruby, `git`, `clang` and a C and C++ compiler, on Linux or macOS. It has been run on Linux.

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
     conf.gem github: "minishibakobo/c-mrbgem", path: "examples/koyori"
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
   build/host/bin/picoruby ../c-mrbgem/examples/koyori/prog.rb | ruby ../c-mrbgem/examples/koyori/wav.rb out
   ```

   ```
   true
   speech 129920 12月24日、午後7時30分に東京駅で待ち合わせです。
   speech 38656 今日は良い天気です。
   unread おんどじょーしょーを検知しました。
   speech 57472 ピコルビーが日本語を話しました。
   ```

   Play `out/1.wav`, `out/2.wav` and `out/3.wav`. The third text is not spoken: the dictionary lacks 検知.

To say something else, change the `say` lines at the end of `prog.rb`.

## In your own project

Add the same line to your project's build_config:

```ruby
conf.gem github: "minishibakobo/c-mrbgem", path: "examples/koyori"
```

It brings `Kana` and `Koyori`. On mruby they are there when the VM starts; on mruby/c, `require "kana"` and
`require "koyori"` first, with `picoruby-require` in the build.

| | |
|---|---|
| `Kana.start` | opens the dictionary; `Kana::OK` when it did. Call it once |
| `Kana.read(text, flags)` | the reading. `Kana::SPOKEN` is how it is pronounced, `Kana::NUMBERS` reads numbers, dates and times, `Kana::KEEP_ASCII` leaves Latin letters for Koyori |
| `Kana.status` | `Kana::OK` when all of the last text was read |
| `Kana.chunk(kana, bytes)` | how many bytes to speak next, cut at a pause |
| `Koyori.prepare(kana)` | takes a piece of up to 64 phonemes; `false`, and `Koyori.error`, when it cannot |
| `Koyori.play` | makes the samples of the piece, after those already there, and gives how many there are; -1 when it failed |
| `Koyori.pcm(at)` | 64 samples from `at` on, each as four hexadecimal digits |
| `Koyori.clear` | drops the samples |

- When `Kana.status` is not `Kana::OK`, a word was not read. Do not speak that text.
- Koyori spells Latin letters out, so write a name in kana: `ピコルビー`, not `PicoRuby`.
- Another dictionary, or another version of a library, is a change to `examples/kana/mrbgem.rake` or `mrbgem.rake` here.

## On a board

**These gems make the samples and drive no speaker, and no real board has run them.** The ESP32-S3 emulated by QEMU has, and
its samples differ from the PC's by 4 of 32,767 at most.

1. Add the line to the board's build_config. For R2P2-ESP32 that is the one in its `picoruby-esp32` component. The machine
   that builds the firmware needs `clang` too.
2. Make room. The two gems add 910,400 bytes to the image, most of it the dictionary, and about 92 KB to static RAM. An
   ESP32 app larger than 2 MB needs a larger app partition with `storage` after it, and `LFS_FLASH_TARGET_OFFSET`
   defined as the new offset of `storage`: PicoRuby does not read it from the partition table, and a mismatch stops
   the boot with `Corrupted dir pair`.
3. Write the way to the speaker. `Koyori.play` returns only when the whole piece is made, and the VM waits. For a program
   that does something else meanwhile, change `koyori_adapter.cpp`: run the synthesis on a task of its own and write the
   samples to I2S in `keep`, which gets them 128 at a time.

Koyori-TTS Nano's own notes give synthesis a 16 KiB stack, and 2.58 times real time on an ESP32-S3 at 240 MHz (Atom S3R).

## What has been checked

- The PC's samples are those of the same C++ called without PicoRuby, byte for byte, in the two texts compared.
- Offline speech recognition gives back the three texts of `prog.rb` that the ESP32-S3 in QEMU spoke, but for
  punctuation.

## Terms

This repository holds none of the libraries' code, dictionary or model: the build fetches them, so its MIT License covers
what is here and theirs cover what is fetched. Building for yourself asks nothing more of you. This is a summary, and
the texts decide.

A firmware or a program that you give to others carries these, so send them along:

| In it | Terms | Where |
|---|---|---|
| kana-c-mini's code | MIT | its `LICENSE` |
| its dictionary | BSD-style notices of NAIST, the UniDic Consortium and the NIT/HTS group | its `dictionaries/NOTICE-dictionary.txt` |
| Koyori-TTS Nano's code | Apache-2.0 | its `LICENSE` and `NOTICE` |
| its model and voice | Koyori Model License 2.0 and Koyori Voice Terms 1.0; state what you changed, and pass the same terms on | its `LICENSE-model.md` and `speakers/koyori/NOTICE.md` |
| what it was trained on | credits | its `THIRD_PARTY_NOTICES.md` |

A device or a service that speaks to others shows them the speaker, Koyori, and the voice's terms.

The speech itself may be used in finished works such as an article, a video or a game, commercial ones too, and a credit
is welcome but not required: 「音声合成：Koyori-TTS Nano（Koyori）」. It must not be given out as sound material or as
training data for others, nor used to pass for a real person or to deceive.
