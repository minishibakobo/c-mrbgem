# Make speech from kana with PicoRuby

This example wraps [Koyori-TTS Nano](https://github.com/yossy79/Koyori-TTS-Nano), a C++ library that turns kana into Japanese
speech, 24 kHz and 16 bits. No API key is needed, and nothing goes over the network when the program runs.

## Add it

In your build_config:

```ruby
conf.gem github: "minishibakobo/c-mrbgem", path: "examples/koyori"
```

The build fetches Koyori-TTS Nano. On mruby the module is there when the VM starts; on mruby/c, `require "koyori"` first,
with `picoruby-require` in the build.

## Use it

```ruby
Koyori.prepare("きょーわよいてんきです。")   # => true
Koyori.play                                 # => 38656, the number of samples: 1.6 seconds
```

| | |
|---|---|
| `Koyori.prepare(kana)` | takes a piece of up to 64 phonemes; `false`, and `Koyori.error`, when it cannot |
| `Koyori.phones` | the phonemes of the piece |
| `Koyori.play` | makes the samples of the piece, after those already there, and gives how many there are; -1 when it failed |
| `Koyori.pcm(at)` | 64 samples from `at` on, each as four hexadecimal digits |
| `Koyori.clear` | drops the samples |

- It takes kana, not kanji. To speak ordinary Japanese text, see [`examples/speech`](../speech/README.md).
- It spells Latin letters out, so write a name in kana: `ピコルビー`, not `PicoRuby`.
- It makes the samples and drives no speaker. [`examples/speech`](../speech/README.md) writes them to a WAV file.
- Koyori-TTS Nano's own notes give synthesis a 16 KiB stack, and 2.58 times real time on an ESP32-S3 at 240 MHz
  (Atom S3R).

## Terms

This repository holds neither the library's code nor its model: the build fetches them. A firmware or a program that you
give to others carries these, so send them along:

| In it | Terms | Where |
|---|---|---|
| Koyori-TTS Nano's code | Apache-2.0 | its `LICENSE` and `NOTICE` |
| its model and voice | Koyori Model License 2.0 and Koyori Voice Terms 1.0; state what you changed, and pass the same terms on | its `LICENSE-model.md` and `speakers/koyori/NOTICE.md` |
| what it was trained on | credits | its `THIRD_PARTY_NOTICES.md` |

A device or a service that speaks to others shows them the speaker, Koyori, and the voice's terms.

The speech itself may be used in finished works such as an article, a video or a game, commercial ones too, and a credit
is welcome but not required: 「音声合成：Koyori-TTS Nano（Koyori）」. It must not be given out as sound material or as
training data for others, nor used to pass for a real person or to deceive.

This is a summary, and the texts decide.
