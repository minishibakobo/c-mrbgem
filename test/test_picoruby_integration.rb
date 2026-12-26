require "test_helper"

class TestPicorubyIntegration < Test::Unit::TestCase
  ROOT = ENV.fetch("PICORUBY_ROOT", "")
  LIVE = ENV.fetch("LIVE_ROOT", "")
  CJSON = ENV.fetch("CJSON_ROOT", "")
  KANA = ENV.fetch("KANA_ROOT", "")
  KOYORI = ENV.fetch("KOYORI_ROOT", "")
  KOYORI_EXAMPLE = File.expand_path("../examples/koyori", __dir__)
  SPEECH_EXAMPLE = File.expand_path("../examples/speech", __dir__)
  KANA_EXAMPLE = File.expand_path("../examples/kana", __dir__)
  EXAMPLE = File.expand_path("../examples/live", __dir__)

  PROGRAM = <<~'RUBY'
    c = Counter.new(3)
    puts Counter.add(c, 4) == Counter::OK, Counter.add(c, 101) == Counter::FULL
    puts Counter.is_even(c), Counter.half(c), Counter.label(c, "n=", 2)
    p Counter.label(c, "", 0)
    puts Counter.label(c, "abcdef"[1, 3], 9), Counter.label(c, "no=".dup, 3)
    puts Counter.scale(1.5, true), Counter.scale(1.5, false), Counter.counter_hash(c)
    begin
      Counter.add(c, "1")
    rescue TypeError
      puts "TypeError"
    end
    Counter.free(c)
  RUBY
  EXPECTED = "true\ntrue\nfalse\n3.5\nn=7\nnil\nbcd7\nno=7\n3.0\n1.5\n7\nTypeError\n"

  VMS = {
    mruby: ["picoruby", <<~RUBY],
      conf.cc.defines.concat(%w[MRB_INT64 MRB_NO_BOXING MRB_UTF8_STRING])
      conf.picoruby(alloc_estalloc: false)
      conf.gembox "minimum"
      conf.gem core: "picoruby-bin-picoruby"
    RUBY
    mrubyc: ["femtoruby", <<~RUBY]
      conf.cc.defines.concat(%w[PICORB_INT64 MRBC_TICK_UNIT=4 MRBC_TIMESLICE_TICK_COUNT=3 MRBC_USE_STRING_UTF8])
      conf.femtoruby
      conf.gembox "minimum"
      conf.gem core: "picoruby-require"
    RUBY
  }.freeze

  VMS.keys.product([[], ["--direct"]]).each do |vm, way|
    define_method(["test_c_code_runs_on_#{vm}", *way].join) do
      run_gem(vm, "counter", PROGRAM, EXPECTED, Fixtures::COUNTER_H, "--source", "#{Fixtures::COUNTER}/counter.c", "-I", "#{Fixtures::COUNTER}/include", *way)
    end

    define_method(["test_the_live_example_runs_on_#{vm}", *way].join) do
      omit("LIVE_ROOT and CJSON_ROOT are required") if LIVE.empty? || CJSON.empty?
      run_gem(vm, "live", File.read("#{EXAMPLE}/prog.rb"), File.read("#{EXAMPLE}/prog.out"),
              "#{LIVE}/include/live.h", "#{EXAMPLE}/live_adapter.h", "--source", "#{LIVE}/live.c", "--source", "#{EXAMPLE}/live_adapter.c",
              "--source", "#{CJSON}/cJSON.c", "-I", "#{LIVE}/include", "-I", CJSON, "-I", EXAMPLE, *way)
    end

    define_method(["test_the_kana_example_runs_on_#{vm}", *way].join) do
      omit("KANA_ROOT is required") if KANA.empty?
      Dir.mktmpdir do |dir|
        system(RbConfig.ruby, "#{KANA_EXAMPLE}/prepare.rb", KANA, dir, exception: true)
        run_gem(vm, "kana", File.read("#{dir}/prog.rb"), "true\n65 readings, 0 wrong\n", *kana(dir), *way)
      end
    end

    define_method(["test_the_koyori_example_runs_on_#{vm}", *way].join) do
      omit("KOYORI_ROOT is required") if KOYORI.empty?
      run_gem(vm, "koyori", File.read("#{KOYORI_EXAMPLE}/prog.rb"), File.read("#{KOYORI_EXAMPLE}/prog.out"), *koyori, *way)
    end

    define_method(["test_the_speech_example_runs_on_#{vm}", *way].join) do
      omit("KANA_ROOT and KOYORI_ROOT are required") if KANA.empty? || KOYORI.empty?
      Dir.mktmpdir do |dir|
        system(RbConfig.ruby, "#{KANA_EXAMPLE}/prepare.rb", KANA, dir, exception: true)
        capture_output { CMrbgem::CLI.run([*kana(dir), "-o", "kana", "-d", dir, *way]) }
        run_gem(vm, "koyori", File.read("#{SPEECH_EXAMPLE}/prog.rb"), File.read("#{SPEECH_EXAMPLE}/prog.out"), *koyori, *way, with: { "kana" => dir }) { |out| out.gsub(/^\h{4,}\n/, "") }
      end
    end
  end

  VMS.each_key do |vm|
    define_method("test_the_speech_example_is_one_line_of_a_build_config_on_#{vm}") do
      omit("PICORUBY_ROOT is required") if ROOT.empty?
      Dir.mktmpdir do |dir|
        out = build_and_run(vm, dir, "  conf.gem gemdir: #{SPEECH_EXAMPLE.inspect}\n", %w[kana koyori], File.read("#{SPEECH_EXAMPLE}/prog.rb"))
        assert_equal File.read("#{SPEECH_EXAMPLE}/prog.out"), out.gsub(/^\h{4,}\n/, "")
      end
    end
  end

  # The arguments for the kana gem, whose dictionary is in +dir+.
  #: (String) -> Array[String]
  def kana(dir)
    sources = [*%w[jdict kana_c kana_num].map { "#{KANA}/src/#{_1}.c" }, "#{KANA_EXAMPLE}/kana_adapter.c", "#{dir}/kana_dictionary.c"]
    ["#{KANA}/include/kana_c.h", "#{KANA_EXAMPLE}/kana_adapter.h", *sources.flat_map { ["--source", _1] }, "-I", "#{KANA}/include", "-I", KANA_EXAMPLE]
  end

  # The arguments for the koyori gem.
  #: () -> Array[String]
  def koyori
    sources = ["#{KOYORI_EXAMPLE}/koyori_adapter.cpp", *%w[koyori KoyoriVoice frontend/reading].map { "#{KOYORI}/src/#{_1}.cpp" }]
    ["#{KOYORI_EXAMPLE}/koyori_adapter.h", *sources.flat_map { ["--source", _1] }, "-I", "#{KOYORI}/src", "-I", KOYORI_EXAMPLE]
  end

  # Writes the gem that +args+ describe, builds PicoRuby for +vm+ with it and the gems of +with+, each the directory
  # that holds a gem by the gem's name, and runs +program+. The block changes the output before the comparison.
  #: (Symbol, String, String, String, *String, ?with: Hash[String, String]) ?{ (String) -> String } -> void
  def run_gem(vm, name, program, expected, *args, with: {})
    omit("SPINEL, SPINEL_MRBGEM and PICORUBY_ROOT are required") if ROOT.empty? || !ENV["SPINEL"] || !ENV["SPINEL_MRBGEM"]
    Dir.mktmpdir do |dir|
      capture_output { CMrbgem::CLI.run([*args, "-o", name, "-d", dir]) }
      gems = { **with, name => dir }.map { |gem, at| "  conf.gem gemdir: \"#{at}/picoruby-#{gem}\"\n" }.join
      out = build_and_run(vm, dir, gems, [*with.keys, name], program)
      assert_equal expected, block_given? ? yield(out) : out
    end
  end

  # Builds PicoRuby for +vm+ in +dir+ with the build_config lines +gems+, and returns what +program+ prints. On
  # mruby/c the program requires +names+ first.
  #: (Symbol, String, String, Array[String], String) -> String
  def build_and_run(vm, dir, gems, names, program)
    bin, config = VMS.fetch(vm)
    dir = File.realpath(dir)
    File.write("#{dir}/build.rb", <<~RUBY)
      MRuby::Build.new do |conf|
        conf.toolchain
        conf.cc.defines << "PICORB_PLATFORM_POSIX"
      #{config.gsub(/^/, '  ')}#{gems}end
    RUBY
    out, status = Open3.capture2e({ "MRUBY_CONFIG" => "#{dir}/build.rb", "MRUBY_BUILD_DIR" => "#{dir}/build" }, "rake", "-j4", chdir: ROOT)
    assert status.success?, out.lines.last(30).join
    File.write("#{dir}/prog.rb", (vm == :mrubyc ? names.map { %(require "#{_1}"\n) }.join : "") + program)
    Open3.capture2e("#{dir}/build/host/bin/#{bin}", "#{dir}/prog.rb").first
  end
end
