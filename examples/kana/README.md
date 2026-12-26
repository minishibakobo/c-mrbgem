# Read Japanese text from PicoRuby

This example wraps [kana-c-mini](https://github.com/kyoro/kana-c-mini), a C library that turns Japanese text into its reading
in kana. Its dictionary is built into the gem, and nothing goes over the network when the program runs.

## Add it

In your build_config:

```ruby
conf.gem github: "minishibakobo/c-mrbgem", path: "examples/kana"
```

The build fetches kana-c-mini. On mruby the module is there when the VM starts; on mruby/c, `require "kana"` first, with
`picoruby-require` in the build.

## Use it

```ruby
Kana.start
Kana.read("今日は良い天気です。", Kana::SPOKEN | Kana::NUMBERS)   # => "きょーわよいてんきです。"
```

| | |
|---|---|
| `Kana.start` | opens the dictionary; `Kana::OK` when it did. Call it once |
| `Kana.read(text, flags)` | the reading |
| `Kana.status` | `Kana::OK` when all of the last text was read |
| `Kana.chunk(kana, bytes)` | how many bytes of the reading `kana` to take first, `bytes` at most, cut at a pause when there is one |

| Flag | |
|---|---|
| `Kana::SPOKEN` | the reading as it is pronounced: `きょーわ`, not `きょうは` |
| `Kana::NUMBERS` | reads numbers, dates and times |
| `Kana::KEEP_ASCII` | leaves Latin letters as they are |

To use another dictionary or another version of the library, clone this repository, change its `examples/kana/mrbgem.rake`,
and add that directory with `gemdir:`.

To speak the reading, see [`examples/speech`](../speech/README.md).

## Terms

This repository holds neither the library nor its dictionary: the build fetches them. A firmware or a program that you
give to others carries these, so send them along:

| In it | Terms | Where |
|---|---|---|
| kana-c-mini's code | MIT | its `LICENSE` |
| its dictionary | BSD-style notices of NAIST, the UniDic Consortium and the NIT/HTS group | its `dictionaries/NOTICE-dictionary.txt` |

This is a summary, and the texts decide.
