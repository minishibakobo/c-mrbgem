# c-mrbgem

c-mrbgem makes a C or C++ library callable from PicoRuby. You write a short `mrbgem.rake` that names the library's
headers and sources; the binding is written while PicoRuby is being built, for both PicoRuby VMs, mruby and mruby/c.
The library stays as it is, in its own repository or directory.

## Quick start

With [Claude Code](https://code.claude.com/docs), in your project:

```sh
git clone https://github.com/minishibakobo/c-mrbgem vendor/c-mrbgem
mkdir -p .claude/skills
ln -s ../../vendor/c-mrbgem/.claude/skills/c-mrbgem-wrap .claude/skills/c-mrbgem-wrap
```

Then give the skill a library, as the URL of its git repository or a path, and what you want from it:

```
/c-mrbgem-wrap https://github.com/wooorm/levenshtein.c
```

It writes the `mrbgem.rake`, builds PicoRuby, and calls the library from Ruby. When a function you want is
[left out](#limits), it reads the library and writes a small C [adapter](#an-adapter) for it.

## Wrap a library by hand

This wraps [levenshtein.c](https://github.com/wooorm/levenshtein.c), a C library that counts the edits that turn one
string into another. Your project gets one new file, `mrbgem.rake`, and c-mrbgem itself as a clone or a submodule:

```
my-project/
  build_config.rb
  vendor/c-mrbgem/
  mrbgems/picoruby-levenshtein/
    mrbgem.rake
```

1. Get c-mrbgem.

   ```sh
   git clone https://github.com/minishibakobo/c-mrbgem vendor/c-mrbgem
   ```

2. Write `mrbgems/picoruby-levenshtein/mrbgem.rake`: where the library is, and which of its files to use.

   ```ruby
   require_relative "../../vendor/c-mrbgem/lib/c_mrbgem"

   lib = CMrbgem::Build.fetch("https://github.com/wooorm/levenshtein.c", "ca084af84e591ec126093dc1607c235fbf00d6db")

   CMrbgem::Build.gem("levenshtein",
     headers: ["#{lib}/levenshtein.h"],
     sources: ["#{lib}/levenshtein.c"],
     tool: CMrbgem::Build.fetch("https://github.com/minishibakobo/spinel-mrbgem", "c5b55d6ee5a2e48f02e0fd56270b058248d6aadf"))
   ```

3. Add the gem to `build_config.rb`, and build PicoRuby.

   ```ruby
   conf.gem gemdir: "#{__dir__}/mrbgems/picoruby-levenshtein"
   ```

4. Call it.

   ```ruby
   Levenshtein.levenshtein("kitten", "sitting")   # => 3
   ```

On mruby the module is there when the VM starts. On mruby/c, `require "levenshtein"` first (this needs
`picoruby-require`).

### A library on your disk

`lib` is a directory, so a library that you have locally, your own C included, needs only its path:

```ruby
lib = "/path/to/your-library"
```

### A static library

A library that comes as a `.a` file, or is written in another language, is wrapped by its C header. This is a Rust crate
built as a `staticlib`, whose functions are `extern "C"`:

```ruby
CMrbgem::Build.gem("words",
  headers: ["#{__dir__}/words.h"],
  archives: ["#{__dir__}/#{MRuby::Build.current.name}/libwords.a"],
  tool: ...)
```

c-mrbgem does not build the `.a`. It must be for the target of the PicoRuby build, so a project with a host build and a
board build has one for each. What the library's language needs at the link goes in `libs:`, such as `stdc++` for C++, or `c++`
on macOS.

The gem's objects and what they use of the `.a` are linked into one object that shows only the gem's own functions. So
two libraries with functions of the same name, or two of the same language, do not collide, and a firmware that links
only `libmruby.a`, such as an ESP-IDF one, gets the library with it.

## Requirements
## Requirements

- Ruby 3.2 or later, `git`, and `clang` to read the headers, on the machine that builds PicoRuby. A cross compiler
  still compiles the code.
- [spinel-mrbgem](https://github.com/minishibakobo/spinel-mrbgem), which c-mrbgem uses to write the binding. The `tool:`
  line above fetches it.

## How it works

A C header already says nearly everything a binding needs. From

```c
size_t levenshtein(const char *a, const char *b);
```

c-mrbgem knows the function's name, that it takes two strings, and that it returns an integer. The binding follows from
that: check that Ruby passed two Strings, hand them to C, call, and turn the result into an Integer. Each type is
converted the same way in every function, so the declaration is enough to write the code.

While PicoRuby is being built, `CMrbgem::Build.gem`

1. has clang parse the headers, and takes the functions and enum constants they declare;
2. writes the binding for each function whose types it can convert, for mruby and mruby/c;
3. has clang list the headers that the sources include, and copies both, and the static libraries, into the build directory;
4. hands the result to the build, as an ordinary mrbgem.

What is left for `mrbgem.rake` is what no header says: where the library is, and which of its files to use.

### What you keep in version control

Your `mrbgem.rake` and its line in `build_config.rb`; also the c-mrbgem submodule if you use one, and [an
adapter](#an-adapter) if you write one. The binding, the copies of the sources and the fetched repositories are all in
`c-mrbgem/` of PicoRuby's build directory. The build writes them again, so there is no generated code to commit, review
or update.

## Limits

Only what a declaration states is used, and nothing is guessed. These types cross:

| C | Ruby |
|---|---|
| integers up to `long`, enums | Integer |
| `bool` | true, false |
| `float`, `double` | Float |
| `const char *` | String; a returned `NULL` is `nil` |
| a pointer to a struct the headers leave incomplete | Integer, the address |

A function with anything else is left out, and the build names it with the reason:

| Left out | Because |
|---|---|
| `char *`, `uint8_t *`, `void *` and other pointers to memory | the declaration does not say how large the memory is, or whether C reads or writes it |
| callbacks | it does not say when, or on which task, C calls back, and C must not call the VM |
| structs, by value or with their members in the header | they have no Ruby value |
| 64-bit integers | an integer crosses in the width of a pointer, 32 bits on a 32-bit board |
| variable arguments | the declaration does not say what they are |
| `static` and `inline` functions | there is no symbol to call |
| plain `char` | it can be a number or a letter |

To use such a function, write [an adapter](#an-adapter), or have the skill `c-mrbgem-wrap` write it.

What a declaration does not say about the functions that do cross is left to you:

- An error code is returned as it is, and raises nothing.
- A handle is a plain address. Ruby neither frees it nor checks it, so a wrong one crashes the program.
- A String argument ends at its first NUL byte, and C must not keep its pointer after the call. Binary data cannot be
  returned as a String.

And about the library as a whole:

- C++ is reached through functions its header declares `extern "C"`. A C++ class needs an adapter, and an exception must
  not leave it. It is compiled as C++17.
- Constants come from enums. A `#define` does not reach Ruby.
- The library's own build (configure, CMake) is not run. What it would set goes in `sources:`, `includes:`, `defines:` and
  `libs:`.
- The Ruby name is the C name without `prefix:`: `levenshtein_n` is `Levenshtein.n`. A name that every Ruby module
  already has, such as `hash`, keeps the prefix.

### An adapter

An adapter is C of your own that calls the library and whose header uses the types above. It belongs to your gem, so it
goes beside `mrbgem.rake`; the library stays where it is:

```ruby
CMrbgem::Build.gem("name",
  headers: ["#{__dir__}/name_adapter.h"],
  sources: ["#{lib}/src/name.c", "#{__dir__}/name_adapter.c"],
  includes: [__dir__, "#{lib}/include"],
  tool: ...)
```

## Reference

`CMrbgem::Build.fetch(url, sha)` gives the directory of a git repository's checkout at a commit.

`CMrbgem::Build.gem(name, ...)` writes the gem `picoruby-<name>`. It takes:

| Argument | |
|---|---|
| `headers:` | the headers whose functions and enum constants Ruby gets. What they include is read for its types only |
| `sources:` | `.c`, `.cc`, `.cpp` and `.cxx` files to build into the gem, with the headers they include. Leave it out when the firmware links the C |
| `archives:` | [static libraries](#a-static-library), `.a` files, to build into the gem |
| `includes:`, `defines:`, `libs:` | include directories, macros, and libraries to link |
| `prefix:` | what the Ruby names leave out; `<name>_` when not given |
| `license:` | `spec.license` |
| `tool:` | a checkout of spinel-mrbgem. When the build has already loaded a spinel-mrbgem, that one is used. `archives:` needs `b11ad25` or later |

### For a caller other than the VM

`CMrbgem::Build.entries(spec, name, dir:, headers:, tool:, ...)` builds the same C without a binding, inside the spec block of
another gem. It returns the functions as spinel-mrbgem's `Library`, one object, and the include directory of the header that
declares them. The object holds a copy of the C of its own, with its own static variables.
[picoruby-multicore](https://github.com/minishibakobo/picoruby-multicore) runs C on another core this way.

## Boards

### ESP32

Add the `conf.gem` line to the build_config of the `picoruby-esp32` component. C that an ESP-IDF component already
builds needs no `sources:`; give its header, its include directories and that of the project's `sdkconfig.h`, and the
firmware's link finds the functions.

An app larger than 2 MB needs a larger app partition: see ["On a board"](examples/speech/README.md#on-a-board) of `examples/speech`.

### Other boards

Nothing here is specific to the ESP32, and code for the Cortex-M33 has been compiled and linked. No program has run there.

## Examples

| | |
|---|---|
| [`examples/kana`](examples/kana/README.md) | Japanese text to its reading: [kana-c-mini](https://github.com/kyoro/kana-c-mini), in C |
| [`examples/koyori`](examples/koyori/README.md) | kana to speech: [Koyori-TTS Nano](https://github.com/yossy79/Koyori-TTS-Nano), in C++ |
| [`examples/speech`](examples/speech/README.md) | PicoRuby speaks Japanese: the two above, together |
| `examples/live` | the protocol core of [openai-live-esp32](https://github.com/openai/openai-live-esp32): a config struct, callbacks and output buffers behind an adapter. Built from [the command line](#the-command-line) |

`examples/kana` and `examples/koyori` take `tool:` from the environment variable `SPINEL_MRBGEM` when it is set, for a
build that has a spinel-mrbgem of its own.

## What has been checked

PicoRuby 4.1.0.

| | Host, mruby | Host, mruby/c | ESP32-S3 in QEMU, mruby |
|---|---|---|---|
| levenshtein.c, as above | from git | from git; on macOS from a local directory | no |
| the small C library of the tests | yes | yes | yes |
| two C++ static libraries with functions of the same names | yes | yes | one behind the VM, one on the other core |
| a Rust static library (`std`, a caught panic) | yes | yes | no |
| `examples/live` | yes | yes | yes |
| `examples/kana`, 65 readings of kana-c-mini's own table | all right | all right | all right |
| `examples/koyori` | yes | yes | yes |
| `examples/speech` | yes | yes | yes |

- The host columns hold on macOS too, with Xcode's clang, but for the two rows of static libraries, which have been tried on
  Linux only (2026-12-27).
- The skill `c-mrbgem-wrap` was tried on macOS, on mruby, with two libraries that need an adapter:
  [stmr.c](https://github.com/wooorm/stmr.c) and [tiny-regex-c](https://github.com/kokke/tiny-regex-c). Both give the results of
  the library's own test data, 23,531 words and 82 patterns.
- On a real board, an M5Stack CoreS3, [stackchan-picoruby](https://github.com/minishibakobo/stackchan-picoruby) speaks with
  kana-c-mini and Koyori-TTS Nano, wrapped by c-mrbgem with an adapter of its own. The examples here have run on none.
- QEMU says nothing about speed, sound or peripherals.
- The QEMU column and the sizes below ran with Koyori-TTS Nano 2.0.2. The code that the commit in `examples/koyori` compiles
  for the ESP32-S3 is the same.

## Cost

The binding calls the C function itself, so a gem costs its library and a small binding for each function. Three gems
(`examples/live`, one over ESP-IDF calls, and the C of the tests) add 26,192 bytes to the image of an ESP32-S3 firmware
(ESP-IDF v5.5.4, mruby VM), their C included.

To compile Ruby, and not C, into a gem, use [spinel-mrbgem](https://github.com/minishibakobo/spinel-mrbgem).

## The command line

The same gem can be written once, to look at or to build elsewhere:

```sh
SPINEL_MRBGEM=/path/to/spinel-mrbgem ruby c-mrbgem.rb levenshtein.h --source levenshtein.c -o levenshtein -d build
```

```
c-mrbgem <header.h>... [--source file]... [--archive lib.a]... [-I dir]... [-D macro]... [--lib name]... [--prefix p] [-o name] [-d out_dir] [--license id]
```

`examples/live` is built from the command line:

```sh
LIVE_ROOT=/path/to/openai-live-esp32/components/live
CJSON_ROOT=/path/to/cJSON
ruby c-mrbgem.rb $LIVE_ROOT/include/live.h examples/live/live_adapter.h \
  --source $LIVE_ROOT/live.c --source examples/live/live_adapter.c --source $CJSON_ROOT/cJSON.c \
  -I $LIVE_ROOT/include -I $CJSON_ROOT -I examples/live -o live -d build --license Apache-2.0
```

## Development

```sh
bundle install
rake lint test
```

`rake` and [`picorake`](https://github.com/minishibakobo/picorake) run the same tasks. The gems go to `.bundle/gems`, and
`.ruby-version` names the CRuby. `rake test` runs the tests side by side in processes of their own.

`test_picoruby_integration.rb` builds PicoRuby with the gems and runs a program for each, when these are set:
`PICORUBY_ROOT` (a PicoRuby checkout), `SPINEL_MRBGEM`, and for the examples `LIVE_ROOT` (`components/live` of
openai-live-esp32), `CJSON_ROOT`, `KANA_ROOT` and `KOYORI_ROOT`. The Rust static library needs `rustc`. A test that lacks one
is omitted.

Each PicoRuby build stays in `.cache/builds/`, under a digest of all it reads: the written gems, the build config, the
PicoRuby checkout, `lib/`, `examples/`, spinel-mrbgem, the compilers' versions, Ruby and the compiler variables of the environment. A
test builds again only when one of them differs. Delete `.cache/builds/` to free the space.

The code here is under the MIT License. The libraries it fetches keep their own.
